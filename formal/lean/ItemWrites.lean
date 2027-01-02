import ItemSources
import ProbeLoop
import Emission

namespace ItemWrites
open ItemSources Occurrences Projection Octets

/- §§4.7–4.7.2. An outgoing item here has an optional primary key,
   optional unsigned body length in bits and a fresh list of bit
   fields. The item use fixes the two header formats and admissible
   field values independently of any received ledger. Count and
   marker are distinct modes. All writes are private content actions
   after resource admission, with no external publication. -/
abbrev Request := Write Value
abbrev Bits := List Bool

structure Word where
  order : ScalarOrder.Order
  width : Nat

def fits (w : Word) (n : Nat) : Bool :=
  ScalarOrder.allowed w.order w.width && decide (1 ≤ w.width ∧ w.width ≤ 64 ∧ n < 2^w.width)

def digits (w : Word) (n : Nat) := ScalarOrder.digits w.order w.width n

structure Format where
  key : Nat → Option Word
  size : Nat → Option Word
  accepts : Nat → Value → Bool

def valid (d : Format) (x : Request) : Bool :=
  let k := match d.key x.field, x.key with
    | some w, some v => fits w v
    | none, none => true
    | _, _ => false
  let n := match d.size x.field with
    | some w => fits w x.value.flatten.length
    | none => true
  k && n && d.accepts x.field x.value

def header (d : Format) (x : Request) : Bits :=
  let k := match d.key x.field, x.key with
    | some w, some v => digits w v
    | _, _ => []
  let n := match d.size x.field with
    | some w => digits w x.value.flatten.length
    | none => []
  k ++ n

def part (d : Format) (x : Request) : Bits := header d x ++ x.value.flatten
def stage (d : Format) (xs : List Request) := (xs.map (part d)).flatten

def width (d : Format) (x : Request) :=
  ((d.key x.field).map Word.width).getD 0 + ((d.size x.field).map Word.width).getD 0 +
    x.value.flatten.length

theorem measure (d : Format) (x : Request) (ok : valid d x = true) :
    (part d x).length = width d x := by
  cases k : d.key x.field <;> cases v : x.key <;> cases n : d.size x.field <;>
    simp [valid,k,v,n] at ok <;> simp [part,header,k,v,n,width,digits,ScalarOrder.digits_width,Nat.add_assoc]

theorem total (d : Format) (xs : List Request) (ok : xs.all (valid d) = true) :
    (stage d xs).length = (xs.map (width d)).sum := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    rw [List.all_cons,Bool.and_eq_true] at ok
    obtain ⟨head,tail⟩ := ok
    change ((part d x) ++ stage d xs).length = _
    rw [List.length_append,measure d x head,ih tail,List.map_cons,List.sum_cons]

def store (bs : Bytes) (p cap : Nat) (data : Bits) :=
  Emission.emit cap (.payload data.length (BitSlice.pack data)) bs p

theorem recorded (bs out : Bytes) (p cap q : Nat) (data : Bits) :
    store bs p cap data = some (out,q) ↔
    Adjacent.Frame bs out p data.length cap q ∧
    BitSlice.stream out = (BitSlice.stream bs).take p ++ (data ++ (BitSlice.stream bs).drop q) := by
  have h : (BitSlice.stream (BitSlice.pack data).data).take data.length = data := by
    rw [(BitSlice.packed data).2.2]
    simp
  constructor
  · intro ok
    obtain ⟨hc,hb,rfl,_,cut⟩ :=
      (BitSlice.encoded bs out p data.length cap (BitSlice.pack data) q).mp ok
    rw [h] at cut
    exact ⟨Adjacent.frame_of_cut data rfl hc hb cut,cut⟩
  · rintro ⟨⟨rfl,capFit,bufFit,_⟩,eq⟩
    apply (BitSlice.encoded bs out p data.length cap (BitSlice.pack data) _).mpr
    exact ⟨capFit,bufFit,rfl,BitSlice.pack_valid _,by rw [h]; exact eq⟩

/- This maps directly to the private buffer that will pass to the
   successor. No independent list of estimated lengths occurs. -/
structure Count where
  constraints : Mapped.Constraints
  rows : List Mapped.Row
  logical : Nat
  claim : Option Nat

def write (d : Format) (c : Count) (policy : Sender) (raw : List (Nat × Value))
    (order : Order) (bs : Bytes) (p cap : Nat) :
    Option (List Request × Nat × Bytes × Nat) := do
  let xs ← prepare policy raw order
  let code ← Mapped.send c.constraints c.rows c.logical xs c.claim
  if xs.all (valid d) then
    let (out,q) ← store bs p cap (stage d xs)
    return (xs,code,out,q)
  else none

theorem write_iff (d : Format) (c : Count) (policy : Sender) (raw : List (Nat × Value))
    (order : Order) (bs : Bytes) (p cap : Nat) (xs : List Request) (code : Nat)
    (out : Bytes) (q : Nat) :
    write d c policy raw order bs p cap = some (xs,code,out,q) ↔
    (prepare policy raw order = some xs ∧
      Mapped.send c.constraints c.rows c.logical xs c.claim = some code) ∧
    xs.all (valid d) = true ∧ Adjacent.Frame bs out p (stage d xs).length cap q ∧
    BitSlice.stream out = (BitSlice.stream bs).take p ++
      (stage d xs ++ (BitSlice.stream bs).drop q) := by
  rw [← recorded]
  constructor
  · intro h
    cases e : prepare policy raw order with
    | none => simp [write,e] at h
    | some ys =>
      cases n : Mapped.send c.constraints c.rows c.logical ys c.claim with
      | none => simp [write,e,n] at h
      | some k =>
        cases good : ys.all (valid d) with
        | false => simp [write,e,n,-List.all_eq_true,good] at h
        | true =>
          cases emit : store bs p cap (stage d ys) with
          | none => simp [write,e,n,-List.all_eq_true,good,emit] at h
          | some result =>
            obtain ⟨dst,z⟩ := result
            simp [write,e,n,-List.all_eq_true,good,emit] at h
            obtain ⟨rfl,rfl,rfl,rfl⟩ := h
            exact ⟨⟨rfl,n⟩,good,emit⟩
  · rintro ⟨⟨e,n⟩,good,emit⟩
    simp [write,e,n,-List.all_eq_true,good,emit]

theorem sent (d : Format) (c : Count) (policy : Sender) (raw : List (Nat × Value))
    (order : Order) (bs : Bytes) (p cap : Nat) (xs : List Request)
    (code : Nat) (out : Bytes) (q : Nat) (unique : (c.rows.map Mapped.outgoingKey).Nodup)
    (ok : write d c policy raw order bs p cap = some (xs,code,out,q)) :
    xs.map Write.field = arrange raw order ∧ xs.length = raw.length ∧
    (∀ x ∈ xs, policy.primary x.field = some x.key ∧ valid d x = true) ∧
    (∀ f, output f xs = source raw f ∧ (output f xs).length ≤ policy.limit f) ∧
    (∃ row ∈ c.rows, row.logical = c.logical ∧ row.physical = xs.length ∧
      Mapped.valid c.constraints row = true ∧
      Counted.within c.constraints.projected xs.length = true ∧
      (c.claim = none ∨ c.claim = some code) ∧ row.code = code) ∧
    Adjacent.Frame bs out p (xs.map (width d)).sum cap q := by
  obtain ⟨chosen,validity,frame,_⟩ := (write_iff _ _ _ _ _ _ _ _ _ _ _ _).mp ok
  obtain ⟨⟨layout,count,primary,values⟩,row⟩ := (MappedRun.send _ _ _ _ _ _ _ _ _ unique).mp chosen
  rw [total d xs validity] at frame
  exact ⟨layout,count,fun x mem => ⟨primary x mem,List.all_eq_true.mp validity x mem⟩,
    values,row,frame⟩

theorem part_written (d : Format) (bs out : Bytes) (p cap q : Nat)
    (before after : List Request) (x : Request)
    (written : store bs p cap (stage d (before ++ x :: after)) = some (out,q)) :
    let start := p + (stage d before).length
    let body := start + (header d x).length
    let stop := body + x.value.flatten.length
    stop + (stage d after).length = q ∧ q ≤ cap ∧
    BitSlice.slice out body x.value.flatten.length = x.value.flatten := by
  obtain ⟨⟨pos,fit,within,_⟩,cut⟩ := (recorded _ _ _ _ _ _).mp written
  have size : p ≤ (BitSlice.stream bs).length := by
    unfold BitSlice.stream
    rw [view_size]
    omega
  have parts : stage d (before ++ x :: after) =
      stage d before ++ (header d x ++ x.value.flatten ++ stage d after) := by
    simp [stage,part]
  rw [parts,List.length_append,List.length_append,List.length_append] at pos
  let front := (BitSlice.stream bs).take p ++ stage d before ++ header d x
  have len : front.length = p + (stage d before).length + (header d x).length := by
    simp only [front,List.length_append,List.length_take,Nat.min_eq_left size]
  have content : BitSlice.stream out =
      front ++ (x.value.flatten ++ (stage d after ++ (BitSlice.stream bs).drop q)) := by
    rw [cut,parts]
    simp only [front,List.append_assoc]
  dsimp only
  refine ⟨by omega,fit,?_⟩
  rw [BitSlice.slice,content,← len]
  simp

theorem selected_count (items : List (Item Value))
    (defined : ∀ x ∈ items, ∀ v, x.action = .keep v → ∃ f, x.field = some f) :
    (writable items).length = (kept items).length := by
  induction items with
  | nil => rfl
  | cons x xs ih =>
    obtain ⟨head,tail⟩ := List.forall_mem_cons.mp defined
    cases h : x.action with
    | keep v =>
      obtain ⟨f,hf⟩ := head v h
      simp [writable,kept,hf,h,ih tail]
    | skip => cases k : x.field <;> simp [writable,kept,k,h,ih tail]

theorem member_output (x : Request) (xs : List Request) (mem : x ∈ xs) :
    x.value ∈ output x.field xs := by
  induction xs with
  | nil => contradiction
  | cons y ys ih =>
    rcases List.mem_cons.mp mem with eq | tail
    · subst y
      simp [output]
    · rw [output]
      split
      · exact List.mem_cons_of_mem _ (ih tail)
      · exact ih tail

/- An explicit request to send the kept projection must use a new
   primary key. The payload is the real selected slice. No received
   key, skip, or enclosing received length is a send input. -/
theorem projected {A : Type} (r : TypedBody.Descriptor A) (wire : Bits) (a : A)
    (items : List (Item Value)) (hist : Justified r wire a items)
    (policy : Sender) (order : Order) (xs : List Request)
    (ok : prepare policy (writable items) order = some xs) :
    xs.length = (kept items).length ∧
    (∀ f, output f xs = first (r.policy.limit f) f items) ∧
    ∀ x ∈ xs, policy.primary x.field = some x.key ∧
      ∃ (n : Nat) (entry : Item Value) (h : Receivers.Header), items[n]? = some entry ∧
        entry.field = some x.field ∧ entry.action = .keep x.value ∧
        x.value.flatten = (wire.take h.stop).drop h.body ∧
        entry.start + (h.body-entry.start) + x.value.flatten.length = entry.stop := by
  obtain ⟨_,count,primary,_⟩ := prepared _ _ _ _ ok
  refine ⟨count.trans (selected_count _ ?_),fun f =>
    (send_projection _ _ _ _ ok f).1.trans (hist.2 f).1,?_⟩
  · intro x mem v keep
    obtain ⟨n,hit⟩ := List.mem_iff_getElem?.mp mem
    obtain ⟨_,_,_,_,_,_,_,_,src⟩ := hist.1 n x hit
    rw [keep] at src
    obtain ⟨f,slot,_⟩ := src
    exact ⟨f,slot⟩
  · intro x mem
    have h := member_output x xs mem
    rw [(send_projection _ _ _ _ ok x.field).1] at h
    obtain ⟨⟨n,v⟩,atIndex,eq⟩ := List.mem_map.mp h
    change v = x.value at eq
    subst v
    obtain ⟨entry,_,header,hit,_,_,slot,act,_,_,content,len⟩ :=
      effective _ _ _ _ hist _ _ _ atIndex
    exact ⟨primary x mem,n,entry,header,hit,slot,act,content,len⟩

def owned (d : Format) (xs : List Request) (m : ProbeLoop.Plan) :=
  stage d xs ++ (if m.parent then [] else m.marker)

/- Validate exactly the proposed private fragments in marker mode.
   The implicit following marker is visible to every window. Only
   the owned suffix enters this operation's output frame. -/
theorem marker_boundary (d : Format) (m : ProbeLoop.Plan) (policy : Sender)
    (raw : List (Nat × Value)) (order : Order) (xs : List Request)
    (bs out : Bytes) (p cap q limit : Nat) (lim : Budget.Vector) (s b : Budget.Book)
    (within : raw.length ≤ limit) (ok : prepare policy raw order = some xs)
    (legal : xs.all (valid d) = true) (nonempty : ∀ x ∈ xs, 0 < width d x)
    (paid : Funding.actual lim s (ProbeLoop.validate m (xs.map (part d)) p) =
      (b,.result (.ok ())))
    (written : store bs p cap (owned d xs m) = some (out,q)) :
    let endItems := p + (xs.map (width d)).sum
    Marker.seek m.marker limit (xs.map (width d)) (stage d xs ++ m.marker) 0 p =
      .hit xs.length endItems ∧
    b.current .steps = s.current .steps + (xs.length+1)*m.marker.length ∧
    b.current .output = s.current .output ∧ b.current .instances = s.current .instances ∧
    q = endItems + (if m.parent then 0 else m.marker.length) ∧
    BitSlice.stream out = (BitSlice.stream bs).take p ++
      (owned d xs m ++ (BitSlice.stream bs).drop q) := by
  have count := (prepared _ _ _ _ ok).2.1
  have pos : ∀ frag ∈ xs.map (part d), 0 < frag.length := by
    intro frag h
    obtain ⟨x,mem,rfl⟩ := List.mem_map.mp h
    rw [measure _ _ (List.all_eq_true.mp legal x mem)]
    exact nonempty x mem
  have widths : (xs.map (part d)).map List.length = xs.map (width d) := by
    rw [List.map_map]
    exact List.map_congr_left (fun x h => measure _ _ (List.all_eq_true.mp legal x h))
  have bound : (xs.map (part d)).length ≤ limit := by rw [List.length_map,count]; exact within
  obtain ⟨hit,steps,outputCost,instances⟩ := ProbeLoop.send_marker_fit m _ p limit lim s b pos bound paid
  rw [widths,List.length_map] at hit
  rw [List.length_map] at steps
  obtain ⟨frame,cut⟩ := (recorded _ _ _ _ _ _).mp written
  dsimp only
  rw [← total d xs legal]
  refine ⟨hit,steps,outputCost,instances,?_,cut⟩
  rw [frame.1,owned,List.length_append]
  cases e : m.parent <;> simp [Nat.add_assoc]

end ItemWrites
