import FrameTail
import PaidEmission

namespace Retransmit
open Budget Decomposition FrameTail Octets

/- A-F2. An independent Encode call for the same admitted raw
   representation. Reconstruct nested lengths from values only.
   The old window, its raw length, the tail record and all previous
   physical coverage are absent from the request. -/
abbrev Plan := Emission.Plan
def size (a : Plan) := (Emission.widths a).sum

def prefixWord (f : Envelope.Site) (n : Nat) (body : Plan) : Plan :=
  .seq (.word f.order f.width n) body

theorem word_size (f : Envelope.Site) (n : Nat) (body : Plan) :
    size (prefixWord f n body) = f.width + size body := by
  simp [size,prefixWord,Emission.widths]

def rebuild : Shape → Trace → Nat → Option Plan
  | .absent,.absent,_ => some .empty
  | .raw w,.data bits,_ =>
    if bits.length = w then some (.payload w (BitSlice.pack bits)) else none
  | .pair a b,.pair x y,p => do
    let l ← rebuild a x p
    let r ← rebuild b y (p+size l)
    return .seq l r
  | .box f _ _ a,.box _ x,p => do
    let body ← rebuild a x (p+f.width)
    let n ← Frames.measure f.included (size body) f.scale
    if f.included ≤ f.extra+f.width ∧ f.extra ≤ p ∧ n ≤ f.maximum then
      some (prefixWord f n body)
    else none
  | _,_,_ => none

theorem reconstructed {bs : Bytes} {a : Shape} {p q : Nat} {x : Trace}
    (ok : Reads bs a p x q) :
    ∃ r, rebuild a x p = some r ∧ Emission.legal r ∧ p + size r = q := by
  induction ok with
  | absent => exact ⟨_,rfl,trivial,rfl⟩
  | @raw p w fit =>
    have len := BitSlice.slice_size bs p w fit
    rw [rebuild,if_pos len]
    refine ⟨_,rfl,?_,rfl⟩
    have packed := BitSlice.pack_valid (BitSlice.slice bs p w)
    rw [len] at packed
    exact packed
  | @pair a b p m q x y _ _ ha hb =>
    obtain ⟨l,first,vl,left⟩ := ha
    obtain ⟨r,second,vr,right⟩ := hb
    refine ⟨.seq l r,?_,⟨vl,vr⟩,?_⟩
    · simp [rebuild,first,left,second]
    · rw [size,Emission.widths,Emission.sum_join]
      unfold size at left right
      omega
  | @box f hu hz a p x w ord start value inc prior limit last tr ih =>
    obtain ⟨r,body,legal,len⟩ := ih
    have safe : p+f.width ≤ bs.length*8 := by
      have avail := extent tr
      omega
    have rep : w.count < 2^f.width := by
      have bound := ScalarOrder.number_bound f.order (BitSlice.slice bs p f.width)
      rw [BitSlice.slice_size _ _ _ safe] at bound
      rw [value]
      exact bound
    have measured := (Frames.measure_exact f.included (size r) f.scale w.count hu).mpr
      (by omega)
    rw [start] at body
    refine ⟨prefixWord f w.count r,?_,⟨⟨ord,rep⟩,legal⟩,?_⟩
    · simp [rebuild,body,measured,inc,prior,limit]
    · rw [word_size]; omega

structure Carrier where
  order : ScalarOrder.Order
  width : Nat
  unit : Nat
  positive : 0 < unit

def packet (f : Envelope.Site) (c : Carrier) (n m : Nat) (body : Plan) : Plan :=
  .seq (.word c.order c.width n) (prefixWord f m body)

def prepared (d : Target) (c : Carrier) (x : Trace) (p cap : Nat) : Option (Plan × Nat) := do
  let body ← rebuild d.layout x (p+c.width+d.frame.width)
  let m ← Envelope.measure d.frame (p+c.width) cap body none
  return (body,m)

def outer (d : Target) (c : Carrier) (claim : Option Nat) (preparedValue : Plan × Nat) :
    Option Plan := do
  let n ← Frames.measure 0 (d.frame.width + size preparedValue.1) c.unit
  if claim = none ∨ claim = some n then
    some (packet d.frame c n preparedValue.2 preparedValue.1) else none

def select (d : Target) (c : Carrier) (x : Trace) (claim : Option Nat) (p cap : Nat) :
    Option Plan := (prepared d c x p cap).bind (outer d c claim)

/- This fixed, previously decoded layout has no branch selection
   or disputed expression. Visit node entries and live C2 edges.
   Each C3 length computation follows the measured descendants.
   Rejection at the enclosing frame blocks carrier computation. -/
def tick (site : Located.Site) (p : Nat) : Located.Tick :=
  ⟨{site with pos := some p},Comparisons.charge p⟩

def edge (p : Nat) : Shape → List Nat
  | .absent => []
  | _ => [p]

def visit : Shape → Nat → List Nat
  | .absent,_ => []
  | .raw _,p => [p]
  | .pair a b,p =>
    let q := p+lower a
    p :: (edge p a ++ visit a p ++ edge q b ++ visit b q)
  | .box f _ _ a,p => [p,p] ++ visit a (p+f.width) ++ [p]

def bill (site : Located.Site) (k : Unit → PaidEmission.Program) : List Nat → PaidEmission.Program
  | [] => k ()
  | p :: ps => .action (tick site p) fun _ => bill site k ps

theorem admitted (site : Located.Site) (k : Unit → PaidEmission.Program) (ps : List Nat)
    (lim : Vector) (b h : Book) (t : PaidEmission.Output)
    (ok : Located.run lim b (bill site k ps) = (h,.done (.ok t))) :
    ∃ j, Located.run lim j (k ()) = (h,.done (.ok t)) := by
  induction ps generalizing b with
  | nil => exact ⟨b,ok⟩
  | cons p ps ih =>
    rw [bill,Located.run] at ok
    split at ok
    · simp at ok
    · exact ih _ ok

def send (d : Target) (c : Carrier) (site : Located.Site) (x : Trace) (claim : Option Nat)
    (cap : Nat) (s : PaidEmission.Output) : PaidEmission.Program :=
  let p := s.pos
  let q := p+c.width
  let steps := [p,p,p,q,q,q] ++ visit d.layout (q+d.frame.width) ++ [q]
  bill site (fun _ =>
    match prepared d c x p cap with
    | none => .done (.error .outOfDomain)
    | some part =>
      bill site (fun _ =>
        match outer d c claim part with
        | none => .done (.error .outOfDomain)
        | some plan => PaidEmission.write site cap plan s)
        (if claim.isSome then [p,p] else [p])) steps

theorem started (d : Target) (c : Carrier) (site : Located.Site) (x : Trace) (claim : Option Nat)
    (cap : Nat) (s t : PaidEmission.Output) (lim : Vector) (b h : Book)
    (ok : Located.run lim b (send d c site x claim cap s) = (h,.done (.ok t))) :
    ∃ j plan, select d c x claim s.pos cap = some plan ∧
      Located.run lim j (PaidEmission.write site cap plan s) = (h,.done (.ok t)) := by
  unfold send at ok
  obtain ⟨j,next⟩ := admitted _ _ _ _ _ _ _ ok
  cases part : prepared d c x s.pos cap with
  | none => simp [part,Located.run] at next
  | some y =>
    rw [part] at next
    obtain ⟨k,rest⟩ := admitted _ _ _ _ _ _ _ next
    cases picked : outer d c claim y with
    | none => simp [picked,Located.run] at rest
    | some plan =>
      rw [picked] at rest
      exact ⟨k,plan,by simp [select,part,picked],rest⟩
theorem emitted (d : Target) (c : Carrier) (site : Located.Site) (x : Trace) (claim : Option Nat)
    (cap : Nat) (s t : PaidEmission.Output) (lim : Vector) (b h : Book)
    (ok : Located.run lim b (send d c site x claim cap s) = (h,.done (.ok t))) :
    ∃ n m body, rebuild d.layout x (s.pos+c.width+d.frame.width) = some body ∧
      (claim = none ∨ claim = some n) ∧
      Emission.emit cap (packet d.frame c n m body) s.bs s.pos = some (t.bs,t.pos) ∧
      t.pos = s.pos+c.width+d.frame.width+size body ∧ t.pos + d.frame.reserve ≤ cap ∧
      d.frame.included + size body = m*d.frame.scale ∧ t.pos = s.pos+c.width+n*c.unit := by
  obtain ⟨j,plan,picked,write⟩ := started _ _ _ _ _ _ _ _ _ _ _ ok
  unfold select at picked
  obtain ⟨value,input,rest⟩ := Option.bind_eq_some_iff.mp picked
  unfold prepared at input
  obtain ⟨body,source,tail⟩ := Option.bind_eq_some_iff.mp input
  obtain ⟨m,measure,eq⟩ := Option.bind_eq_some_iff.mp tail
  have pair : (body,m) = value := Option.some.inj eq
  subst value
  unfold outer at rest
  obtain ⟨n,outerMeasure,final⟩ := Option.bind_eq_some_iff.mp rest
  split at final
  · rename_i assertion
    obtain rfl := Option.some.inj final
    obtain ⟨written,_,pos,_⟩ := PaidEmission.frame _ _ _ _ _ _ _ _ write
    obtain ⟨_,_,_,bound,inner,_⟩ :=
      (Regions.send_exact _ _ _ _ _ _ _ _ _ _ d.units).mp measure
    have full := (Frames.measure_exact _ _ _ _ c.positive).mp outerMeasure
    have len : (Emission.widths (packet d.frame c n m body)).sum =
        c.width + (d.frame.width + size body) := by
      simp [packet,prefixWord,Emission.widths,size]
    rw [len] at pos
    change s.pos+c.width+d.frame.width + size body + d.frame.reserve ≤ cap at bound
    change 0+(d.frame.width + size body) = n*c.unit at full
    refine ⟨n,m,body,source,assertion,written,by omega,by omega,inner,by omega⟩
  · contradiction

/- The new value starts at the same target position as the received
   occurrence. Only its required prefix is emitted. Length comparison
   on receive used the later endpoint, including any discarded bits. -/
theorem reissued (bs : Bytes) (d : Target) (cap : Nat) (input : PaidTail.Data)
    (lim : Vector) (b h : Book) (received : PrefixRun.Output)
    (c : Carrier) (site : Located.Site) (claim : Option Nat)
    (outCap : Nat) (s t : PaidEmission.Output) (fees : Vector) (j k : Book)
    (read : Funding.actual lim b (target bs d cap (s.pos+c.width) input) =
      (h,.result (.ok received)))
    (write : Located.run fees j (send d c site received.data.prefixValue claim outCap s) =
      (k,.done (.ok t))) :
    ∃ w n, Envelope.read d.frame (s.pos+c.width) cap bs = some w ∧
      Reads bs d.layout w.start received.data.prefixValue t.pos ∧
      t.pos ≤ received.stop ∧ w.stop = received.stop ∧
      (claim = none ∨ claim = some n) ∧ t.pos = s.pos+c.width+n*c.unit ∧
      (received.data.records = if t.pos = received.stop then input.records else
        input.records ++ [⟨t.pos,received.stop,none⟩]) := by
  obtain ⟨w,q,window,prefixRead,fit,stop,_,_,_,records⟩ := consumed _ _ _ _ _ _ _ _ _ read
  obtain ⟨_,start,_⟩ := (Envelope.read_exact _ _ _ _ _ d.units).mp window
  obtain ⟨r,rebuilt,_,last⟩ := reconstructed prefixRead
  obtain ⟨n,_,body,picked,assertion,_,pos,_,_,full⟩ := emitted _ _ _ _ _ _ _ _ _ _ _ write
  rw [start] at rebuilt last
  have same := Option.some.inj (picked.symm.trans rebuilt)
  subst body
  have eq := pos.trans last
  rw [← eq] at prefixRead fit records
  exact ⟨w,n,window,prefixRead,fit,stop.symm,assertion,full,records⟩

theorem refusal (d : Target) (c : Carrier) (site : Located.Site) (x : Trace) (claim : Option Nat)
    (cap : Nat) (s : PaidEmission.Output) (lim : Vector) (b h : Book) (atSite : Located.Site)
    (dim : Dim) :
    let op := send d c site x claim cap s
    Located.run lim b op = (h,.refused atSite dim) ↔
      Located.Cut lim b h atSite dim (Located.trace op).1 :=
  Located.denied _ _ _ _ _ _

def sampleCarrier : Carrier := ⟨⟨false,false⟩,8,8,by decide⟩
def sampleSite : Located.Site := ⟨0,1,1,[],[],0,none,none,none⟩
def blank : PaidEmission.Output := ⟨[0#8,0#8,0#8],0,fun _ _ => false⟩

def fixture (keep : Bool) (steps : Nat) :=
  match (exampleRun [3#8,2#8,7#8,255#8] true 38).2 with
  | .result (.ok t) =>
    let assertion := if keep then some (t.history 0).value else none
    let op := send sample sampleCarrier sampleSite t.data.prefixValue assertion 24 blank
    let result := Located.run (fun k : Budget.Dim => if k = Budget.Dim.steps then steps else 3) Budget.initial op
    match result.2 with
    | .done (.ok out) => some (out.bs,result.1.current .steps,result.1.current .output)
    | .done (.error _) => some ([],result.1.current .steps,result.1.current .output)
    | .refused _ _ => none
  | _ => none

theorem controls :
    fixture false 33 = some ([2#8,1#8,7#8],33,3) ∧
    fixture true 33 = some ([],10,0) ∧ fixture false 32 = none :=
  ⟨rfl,rfl,rfl⟩

end Retransmit
