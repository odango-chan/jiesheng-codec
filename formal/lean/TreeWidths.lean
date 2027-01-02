import Printable

namespace TreeWidths
open PrimitiveOptions Vocabulary Types

/- Scalar payloads inside complete RC1 option trees. The number of
   enclosing record levels is fixed. An arbitrary extra depth budget
   remains available for the independent repeated payload. -/
theorem one_child (n : Nat) (r : Record) (i : Nat) (x : Tree)
    (h : Typed n (member r i).kind x) :
    Typed (n+1) (.obj r) (.node [(i,x)]) := by
  apply Typed.record
  · have sub : (singular r [(i,x)]).Sublist [i] := List.filter_sublist
    exact sub.nodup (by simp)
  · have sub : (arms r [(i,x)]).Sublist [i] := List.filter_sublist
    exact sub.length_le
  · intro p hp
    have he : p = (i,x) := List.mem_singleton.mp hp
    subst p
    exact h

theorem two_children (n : Nat) (r : Record) (x y : Tree)
    (h₁ : (member r 1).mode = .single) (h₂ : (member r 2).mode = .single)
    (hx : Typed n (member r 1).kind x) (hy : Typed n (member r 2).kind y) :
    Typed (n+1) (.obj r) (.node [(1,x),(2,y)]) := by
  apply Typed.record
  · have sub : (singular r [(1,x),(2,y)]).Sublist [1,2] := List.filter_sublist
    exact sub.nodup (by decide)
  · simp [arms,h₁,h₂]
  · intro p hp
    rcases List.mem_cons.mp hp with he | he
    · subst p; exact hx
    · have eq := List.mem_singleton.mp he
      subst p; exact hy

def kind (s : Bool) := if s then Kind.s64 else Kind.u64

def machine (s : Bool) (x : Int) :=
  if s then -(2^63 : Int) ≤ x ∧ x < 2^63 else 0 ≤ x ∧ x < 2^64

theorem literal_kind (n : Nat) (s : Bool) (x : Int) (h : machine s x) :
    Typed (n+1) (kind s) (literal s x) := by
  cases s with
  | true =>
    change Typed (n+1) .s64 (.atom (.signed x))
    exact .leaf (decide_eq_true h)
  | false =>
    change 0 ≤ x ∧ x < 2^64 at h
    change Typed (n+1) .u64 (.atom (.unsigned x.toNat))
    exact .leaf (decide_eq_true (show x.toNat < 2^64 by omega))

theorem bounded (n : Nat) (s : Bool) (r : Record) (a b : Option Int) (low high : Int)
    (h₁ : member r 1 = one (kind s)) (h₂ : member r 2 = one (kind s))
    (ok : inDomain low high (.range a b) = true)
    (hm : ∀ x, low ≤ x → x ≤ high → machine s x) :
    Typed (n+2) (.obj r) (.node (fieldsOf s a b)) := by
  simp only [inDomain,decide_eq_true_eq] at ok
  cases a with
  | none =>
    cases b with
    | none => exact False.elim (ok.1 rfl)
    | some y =>
      apply one_child
      rw [h₂]
      exact literal_kind n s y (hm y ok.2.2.1 ok.2.2.2)
  | some x =>
    cases b with
    | none =>
      apply one_child
      rw [h₁]
      exact literal_kind n s x (hm x ok.2.1 ok.2.2.1)
    | some y =>
      apply two_children
      · rw [h₁]; rfl
      · rw [h₂]; rfl
      · rw [h₁]
        exact literal_kind n s x (hm x ok.2.1 (Int.le_trans ok.2.2.1 ok.2.2.2))
      · rw [h₂]
        exact literal_kind n s y (hm y (Int.le_trans ok.2.1 ok.2.2.1) ok.2.2.2)

theorem machine_size (x : Int) (lo : 0 ≤ x) (hi : x ≤ 2^64-1) : machine false x :=
  ⟨lo,by omega⟩

theorem size (n : Nat) (r : Record) (o : Option BoundRule)
    (kindAt : (member r 1).kind = .obj .sizeConstraint) (h : sizeOK o = true) :
    Typed (n+4) (.obj r) (packSize o) := by
  cases o with
  | none =>
    change Typed (n+4) (.obj r) (.node [])
    exact .record (by simp [singular]) (by simp [arms]) (by simp)
  | some b =>
    change inDomain 0 (2^64-1) b = true at h
    cases b with
    | fixed x =>
      simp only [inDomain,decide_eq_true_eq] at h
      apply one_child
      rw [kindAt]
      apply one_child
      exact literal_kind (n+1) false x (machine_size x h.2.1 h.2.2.2)
    | range a b =>
      apply one_child
      rw [kindAt]
      apply one_child
      exact bounded n false .sizeRange a b 0 (2^64-1) rfl rfl h machine_size

theorem two_power (i j : Nat) (h : i ≤ j) : (2 : Int)^i ≤ 2^j := by
  induction j generalizing i with
  | zero =>
    have hz : i = 0 := by omega
    subst i
    exact Int.le_refl _
  | succ j ih =>
    cases i with
    | zero =>
      have ok := ih 0 (Nat.zero_le _)
      rw [Int.pow_succ]
      omega
    | succ i =>
      have ok := ih i (by omega)
      rw [Int.pow_succ,Int.pow_succ]
      omega

theorem typed_integer (n : Nat) (s : Bool) (low high : Int) (b : BoundRule)
    (ok : inDomain low high b = true)
    (hm : ∀ x, low ≤ x → x ≤ high → machine s x) :
    Typed (n+4) (.obj .integer) (packInteger (if s then .signed b else .unsigned b)) := by
  cases b with
  | fixed x =>
    simp only [inDomain,decide_eq_true_eq] at ok
    have good := literal_kind (n+2) s x (hm x ok.2.1 ok.2.2.2)
    cases s <;> apply one_child <;> exact good
  | range a b =>
    cases s with
    | false =>
      apply one_child
      exact bounded (n+1) false .unsignedRange a b low high rfl rfl ok hm
    | true =>
      apply one_child
      exact bounded (n+1) true .signedRange a b low high rfl rfl ok hm

end TreeWidths
