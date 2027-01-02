import CheckedTail

namespace PrefixRun
open Budget Continuation Comparisons PaidTail Decomposition Octets
open Funding (reference actual)
abbrev Output := CheckedTail.Output

/- A-F2. A finite, selected and self-delimiting Decode prefix.
   Every raw bit or owned length word is acquired once. The second
   half of a pair starts at the paid return of the first. A nested
   C3 body has its own exact end, never the owner's residual. -/
def hit (p n : Nat) : Coverage.Hit := ⟨.input,p,n,n,0,0⟩

def cost (p n : Nat) (s : Data) : Prefixes.Event :=
  ⟨p,zero,zero,Coverage.demand ⟨Budget.initial,s.seen⟩ (hit p n)⟩

def mark (p n : Nat) (s : Data) : Data :=
  {s with seen := (Coverage.pay ⟨Budget.initial,s.seen⟩ (hit p n)).seen}

def raw (bs : Bytes) (p n : Nat) (s : Data) : Output :=
  let bits := BitSlice.slice bs p n
  ⟨p+n,{mark p n s with prefixValue := .data bits},ScalarOrder.number ⟨false,false⟩ bits⟩

def wrap (w : Envelope.Window) (x : Output) : Effect :=
  if x.stop = w.stop then .accept
    ⟨w.stop,{x.data with prefixValue := .box w x.data.prefixValue},w.count⟩
  else .reject (.inner (.child x.stop))

abbrev Opened := Funding.Program Envelope.Window (Comparisons.Fault Reason)

def beginBox (bs : Bytes) (f : Envelope.Site) (p cap : Nat) (s : Data) : Opened :=
  .pay (charge p) fun _ =>
  .pay (charge p) fun _ =>
    if p+f.width+f.reserve ≤ cap ∧ p+f.width ≤ bs.length*8 then
      .pay (cost p f.width s) fun _ =>
        let head := Envelope.acquire f p cap bs
        .pay (charge (p+f.width)) fun _ =>
          match (do
            let (n,start) ← head
            let q ← Regions.receive start (f.extra+f.width) f.included f.scale n
              f.maximum cap f.reserve
            if q ≤ bs.length*8 then some (Envelope.Window.mk n start q) else none) with
          | none => .reject (.inner (.overrun p))
          | some w => .accept w
    else .reject (.inner (.child p))

theorem opened (bs : Bytes) (f : Envelope.Site) (p cap : Nat) (s : Data)
    (w : Envelope.Window) (hu : 0 < f.scale) :
    (reference (beginBox bs f p cap s)).2 = .ok w ↔
    Envelope.read f p cap bs = some w := by
  let guard := p+f.width+f.reserve ≤ cap ∧ p+f.width ≤ bs.length*8
  by_cases valid : guard
  · change p+f.width+f.reserve ≤ cap ∧ p+f.width ≤ bs.length*8 at valid
    simp only [beginBox,reference,if_pos valid]
    change (reference (match Envelope.read f p cap bs with
        | none => Funding.Program.reject (Comparisons.Fault.inner (Reason.overrun p))
        | some k => Funding.Program.accept k)).2 = .ok w ↔ _
    cases Envelope.read f p cap bs <;> simp [reference]
  · change ¬ (p+f.width+f.reserve ≤ cap ∧ p+f.width ≤ bs.length*8) at valid
    simp only [beginBox,reference,if_neg valid]
    refine iff_of_false (by intro h; contradiction) ?_
    intro read
    obtain ⟨_,start,_,_,_,_,fits,bound,avail,_⟩ := (Envelope.read_exact _ _ _ _ _ hu).mp read
    omega

/- C2 transitions belong to the parent. A missing child does not
   start a node or spend a transition. -/
def move (a : Shape) (p : Nat) (child : Unit → Effect) : Effect :=
  match a with
  | .absent => child ()
  | _ => .pay (charge p) child

theorem move_eq (a : Shape) (p : Nat) (child : Unit → Effect) :
    (reference (move a p child)).2 = (reference (child ())).2 := by
  cases a <;> rfl

def run (bs : Bytes) : Shape → Nat → Nat → Data → Effect
  | .absent,p,cap,s =>
    if p ≤ cap ∧ p ≤ bs.length*8 then .accept ⟨p,{s with prefixValue := .absent},0⟩
    else .reject (.inner (.child p))
  | .raw n,p,cap,s =>
    .pay (charge p) fun _ =>
      if p+n ≤ cap ∧ p+n ≤ bs.length*8 then
        .pay (cost p n s) fun _ => .accept (raw bs p n s)
      else .reject (.inner (.child p))
  | .pair a b,p,cap,s =>
    .pay (charge p) fun _ =>
      if p+lower b ≤ cap then
        plug (pass fun x : Output => plug (pass (CheckedTail.pair x))
          (move b x.stop (fun _ => run bs b x.stop cap x.data)))
            (move a p (fun _ => run bs a p (cap-lower b) s))
      else .reject (.inner (.child p))
  | .box f _ _ a,p,cap,s =>
    plug (pass fun w : Envelope.Window => plug (pass (wrap w))
      (run bs a w.start w.stop (mark p f.width s))) (beginBox bs f p cap s)

/- Exact mask change, including shared boundary octets and zero width. -/
def Covers (s t : Data) (p q : Nat) :=
  ∀ i, t.seen .input i = true ↔ s.seen .input i = true ∨
    ∃ j, p ≤ j ∧ j < q ∧ j/8 = i

theorem marked (s : Data) (p n : Nat) : Covers s (mark p n s) p (p+n) := by
  intro i
  simp [mark,Coverage.paid_seen,Coverage.touches,hit]

theorem join (s t u : Data) (p q r : Nat) (left : Covers s t p q) (right : Covers t u q r)
    (lo : p ≤ q) (hi : q ≤ r) : Covers s u p r := by
  intro i
  rw [right i,left i]
  constructor
  · rintro ((old | ⟨j,l,h,idx⟩) | ⟨j,l,h,idx⟩)
    · exact Or.inl old
    · exact Or.inr ⟨j,l,by omega,idx⟩
    · exact Or.inr ⟨j,by omega,h,idx⟩
  · rintro (old | ⟨j,l,h,idx⟩)
    · exact Or.inl (Or.inl old)
    · by_cases test : j < q
      · exact Or.inl (Or.inr ⟨j,l,test,idx⟩)
      · exact Or.inr ⟨j,by omega,h,idx⟩


theorem sound (bs : Bytes) (a : Shape) (p cap : Nat) (s : Data) (x : Output)
    (ok : (reference (run bs a p cap s)).2 = .ok x) :
    Reads bs a p x.data.prefixValue x.stop ∧ x.stop ≤ cap ∧
    x.data.records = s.records ∧ Covers s x.data p x.stop := by
  induction a generalizing p cap s x with
  | absent =>
    rw [run] at ok
    split at ok
    · rename_i good
      obtain rfl := Except.ok.inj ok
      refine ⟨.absent good.2,good.1,rfl,?_⟩
      intro i
      change s.seen .input i = true ↔ s.seen .input i = true ∨
        ∃ j, p ≤ j ∧ j < p ∧ j/8 = i
      exact ⟨Or.inl,fun h => h.resolve_right (by rintro ⟨j,_,_,_⟩; omega)⟩
    · contradiction
  | raw n =>
    simp only [run,reference] at ok
    split at ok
    · rename_i good
      obtain rfl := Except.ok.inj ok
      exact ⟨.raw good.2,good.1,rfl,marked s p n⟩
    · contradiction
  | pair a b first second =>
    simp only [run,reference] at ok
    split at ok
    · obtain ⟨y,left,rest⟩ := CheckedTail.passed _ _ _ ok
      obtain ⟨z,right,done⟩ := CheckedTail.passed _ _ _ rest
      rw [move_eq] at left right
      obtain ⟨l,_,prev,mask⟩ := first p (cap-lower b) s y left
      obtain ⟨r,fit,post,next⟩ := second y.stop cap y.data z right
      have eq : CheckedTail.finish y z = x := Except.ok.inj done
      subst x
      have low := (extent l).1
      have high := (extent r).1
      exact ⟨.pair l r,fit,post.trans prev,join s y.data z.data p y.stop z.stop mask next (by omega) (by omega)⟩
    · contradiction
  | box f hu hz a ih =>
    rw [run] at ok
    obtain ⟨w,read,inside⟩ := CheckedTail.passed _ _ _ ok
    obtain ⟨y,child,closed⟩ := CheckedTail.passed _ _ _ inside
    obtain ⟨ord,start,value,inc,prior,limit,lo,fit,_,last⟩ :=
      (Envelope.read_exact _ _ _ _ _ hu).mp ((opened _ _ _ _ _ _ hu).mp read)
    obtain ⟨tr,_,prev,mask⟩ := ih w.start w.stop (mark p f.width s) y child
    rw [wrap] at closed
    split at closed
    · rename_i same
      rw [same] at tr mask
      obtain rfl := Except.ok.inj closed
      have front : Covers s (mark p f.width s) p w.start := by
        rw [start]
        exact marked _ _ _
      exact ⟨.box ord start value inc prior limit last tr,(show w.stop ≤ cap by omega),prev,
        join _ _ _ _ _ _ front mask (by omega) lo⟩
    · contradiction

theorem complete {bs : Bytes} {a : Shape} {p q : Nat} {t : Trace}
    (ok : Reads bs a p t q) (cap : Nat) (s : Data) (fit : q ≤ cap) :
    ∃ x, (reference (run bs a p cap s)).2 = .ok x ∧
      x.data.prefixValue = t ∧ x.stop = q := by
  induction ok generalizing s cap with
  | absent ok =>
    rw [run,if_pos (And.intro fit ok)]
    exact ⟨_,rfl,rfl,rfl⟩
  | raw ok =>
    simp only [run,reference,if_pos (And.intro fit ok)]
    exact ⟨_,rfl,rfl,rfl⟩
  | @pair a b p m q x y ra rb ha hb =>
    have lo := (extent ra).1
    have hi := (extent rb).1
    obtain ⟨l,left,ltr,ll⟩ := ha (cap-lower b) s (by omega)
    obtain ⟨r,right,rtr,rr⟩ := hb cap l.data fit
    have guard : p+lower b ≤ cap := by omega
    simp only [run,reference,if_pos guard,logical,move_eq,left,pass,ll,right,CheckedTail.pair]
    exact ⟨_,rfl,show Trace.pair l.data.prefixValue r.data.prefixValue = _ by rw [ltr,rtr],rr⟩
  | @box f hu hz a p t w ord start value inc prior limit last r ih =>
    have room := extent r
    have window := (Envelope.read_exact f p cap bs w hu).mpr
      ⟨ord,start,value,inc,prior,limit,by omega,by omega,room.2,last⟩
    have head := (opened bs f p cap s w hu).mpr window
    obtain ⟨x,child,tr,pos⟩ := ih w.stop (mark p f.width s) (Nat.le_refl _)
    simp only [run,logical,head,pass,child,wrap,if_pos pos,reference]
    exact ⟨_,rfl,congrArg (Trace.box w) tr,rfl⟩

theorem paid (bs : Bytes) (a : Shape) (p cap : Nat) (s : Data) (lim : Vector) (b c : Book)
    (t : Trace) (q : Nat) :
    (∃ x, actual lim b (run bs a p cap s) = (c,.result (.ok x)) ∧
      x.data.prefixValue = t ∧ x.stop = q) ↔
    let es := (reference (run bs a p cap s)).1
    Reads bs a p t q ∧ q ≤ cap ∧
    (∀ d, Prefixes.required b es d ≤ lim d) ∧ Prefixes.finish b es = c := by
  constructor
  · rintro ⟨x,ok,rfl,rfl⟩
    obtain ⟨funds,book,ret⟩ := (Funding.result_iff _ _ _ _ _).mp ok
    obtain ⟨tr,fit,_⟩ := sound _ _ _ _ _ _ ret
    exact ⟨tr,fit,funds,book⟩
  · rintro ⟨tr,fit,funds,book⟩
    obtain ⟨x,ret,value,pos⟩ := complete tr cap s fit
    exact ⟨x,(Funding.result_iff _ _ _ _ _).mpr ⟨funds,book,ret⟩,value,pos⟩

end PrefixRun
