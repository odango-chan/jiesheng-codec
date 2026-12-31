import Adjacent
import Regions

namespace Emission
open Octets BitSlice ScalarOrder

/- §4.4, QC-P5, VB-P2. The selected representation is private and
   immutable between passes. Word receives the checked carrier code
   from Scalars. Bits includes byte strings, private delegated output
   and spare masks in physical order. A borrow has no write. This
   layer describes content, independently of budget admission. -/
inductive Plan where
  | empty
  | word (order : Order) (width code : Nat)
  | payload (width : Nat) (value : Bits)
  | seq (left right : Plan)

def widths : Plan → List Nat
  | .empty => []
  | .word _ w _ | .payload w _ => [w]
  | .seq a b => widths a ++ widths b

def legal : Plan → Prop
  | .empty => True
  | .word o w n => allowed o w = true ∧ n < 2^w
  | .payload w v => Valid w v
  | .seq a b => legal a ∧ legal b

def emit (cap : Nat) : Plan → Bytes → Nat → Option (Bytes × Nat)
  | .empty,bs,p => if p ≤ cap ∧ p ≤ bs.length*8 then some (bs,p) else none
  | .word o w n,bs,p => putWord o bs p w cap n
  | .payload w v,bs,p => encode bs p w cap v
  | .seq a b,bs,p => (emit cap a bs p).bind fun m => emit cap b m.1 m.2

/- Independent EncSpec by ordered bit cuts. -/
def Writes (cap : Nat) : Plan → Bytes → Nat → Bytes → Nat → Prop
  | .empty,bs,p,out,q => p ≤ cap ∧ p ≤ bs.length*8 ∧ out = bs ∧ q = p
  | .word o w n,bs,p,out,q =>
    allowed o w = true ∧ n < 2^w ∧ p+w ≤ cap ∧ p+w ≤ bs.length*8 ∧ q = p+w ∧
      stream out = (stream bs).take p ++ (digits o w n ++ (stream bs).drop q)
  | .payload w v,bs,p,out,q =>
    p+w ≤ cap ∧ p+w ≤ bs.length*8 ∧ q = p+w ∧ Valid w v ∧
      stream out = (stream bs).take p ++ ((stream v.data).take w ++ (stream bs).drop q)
  | .seq a b,bs,p,out,q =>
    ∃ mid m, Writes cap a bs p mid m ∧ Writes cap b mid m out q

theorem faithful (cap : Nat) (a : Plan) (bs : Bytes) (p : Nat) (out : Bytes) (q : Nat) :
    emit cap a bs p = some (out,q) ↔ Writes cap a bs p out q := by
  induction a generalizing bs p out q with
  | empty =>
    simp only [emit,Writes]
    split
    · rename_i fit
      simp [fit.1,fit.2,eq_comm]
    · rename_i bad
      exact iff_of_false (by simp) (fun h => bad ⟨h.1,h.2.1⟩)
  | word => exact put_spec _ _ _ _ _ _ _ _
  | payload => exact encoded _ _ _ _ _ _ _
  | seq a b ha hb =>
    rw [emit,Writes,Option.bind_eq_some_iff]
    constructor
    · rintro ⟨⟨mid,m⟩,h,k⟩
      exact ⟨mid,m,(ha _ _ _ _).mp h,(hb _ _ _ _).mp k⟩
    · rintro ⟨mid,m,h,k⟩
      exact ⟨(mid,m),(ha _ _ _ _).mpr h,(hb _ _ _ _).mpr k⟩

theorem sum_join (a b : List Nat) : (a ++ b).sum = a.sum + b.sum := by
  induction a with
  | nil => simp
  | cons x xs ih => simp [ih,Nat.add_assoc]

theorem measured {cap : Nat} {a : Plan} {bs out : Bytes} {p q : Nat}
    (ok : Writes cap a bs p out q) :
    legal a ∧ Adjacent.Frame bs out p (widths a).sum cap q := by
  induction a generalizing bs p out q with
  | empty =>
    rw [Writes] at ok
    obtain ⟨hc,hb,rfl,rfl⟩ := ok
    exact ⟨trivial,rfl,hc,hb,rfl,fun _ _ => rfl⟩
  | word o w n =>
    rw [Writes] at ok
    obtain ⟨ho,hn,hc,hb,rfl,cut⟩ := ok
    exact ⟨⟨ho,hn⟩,Adjacent.frame_of_cut _ (digits_width o w n) hc hb cut⟩
  | payload w v =>
    rw [Writes] at ok
    obtain ⟨hc,hb,rfl,hv,cut⟩ := ok
    exact ⟨hv,Adjacent.frame_of_cut _ (payload_size hv) hc hb cut⟩
  | seq a b ha hb =>
    rw [Writes] at ok
    obtain ⟨mid,m,h,k⟩ := ok
    obtain ⟨la,hm,_,_,lm,fa⟩ := ha h
    obtain ⟨lb,hq,hc,hs,ls,fb⟩ := hb k
    rw [widths,sum_join]
    exact ⟨⟨la,lb⟩,by omega,hc,by rw [← lm]; exact hs,ls.trans lm,
      fun i away => (fb i (by omega)).trans (fa i (by omega))⟩

theorem exists_write (cap : Nat) (a : Plan) (bs : Bytes) (p : Nat)
    (ha : legal a) (hc : p + (widths a).sum ≤ cap)
    (hb : p + (widths a).sum ≤ bs.length*8) :
    ∃ out, Writes cap a bs p out (p + (widths a).sum) := by
  induction a generalizing bs p with
  | empty => exact ⟨bs,hc,hb,rfl,rfl⟩
  | word o w n =>
    change p+w ≤ bs.length*8 at hb
    have cut := copy_frame bs p (digits o w n) (by rw [digits_width]; exact hb)
    rw [digits_width] at cut
    exact ⟨_,ha.1,ha.2,hc,hb,rfl,cut⟩
  | payload w v =>
    change Valid w v at ha
    change p+w ≤ bs.length*8 at hb
    have cut := copy_frame bs p ((stream v.data).take w) (by rw [payload_size ha]; exact hb)
    rw [payload_size ha] at cut
    exact ⟨_,hc,hb,rfl,ha,cut⟩
  | seq a b left right =>
    rw [widths,sum_join] at hc hb ⊢
    obtain ⟨mid,h⟩ := left bs p ha.1 (by omega) (by omega)
    have len := (measured h).2.2.2.2.1
    obtain ⟨out,k⟩ := right mid (p+(widths a).sum) ha.2 (by omega) (by rw [len]; omega)
    rw [← Nat.add_assoc]
    exact ⟨out,mid,_,h,k⟩

def items : List Plan → Plan
  | [] => .empty
  | a :: xs => .seq a (items xs)

theorem count_width (xs : List Plan) :
    (widths (items xs)).sum = (xs.map fun x => (widths x).sum).sum ∧
    (legal (items xs) ↔ ∀ a ∈ xs, legal a) := by
  induction xs with
  | nil => simp [items,widths,legal]
  | cons a xs ih => simp [items,widths,legal,sum_join,ih.1,ih.2]

end Emission
