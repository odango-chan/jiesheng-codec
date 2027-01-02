import Printable

namespace TreeBounds
open Vocabulary Types PrimitiveOptions

/- A2-COMMON-002. Derive descriptor admissibility of generated
   primitive aggregates from independent signed/unsigned value bounds.
   Both omitted endpoints and explicit zero endpoints are covered. -/
theorem singleton (n : Nat) (r : Record) (i : Nat) (t : Tree)
    (h : Typed n (member r i).kind t) :
    Typed (n+1) (.obj r) (.node [(i,t)]) := by
  apply Typed.record
  · unfold singular
    rw [List.map_cons,List.map_nil,List.filter_cons]
    split <;> simp
  · unfold arms
    rw [List.map_cons,List.map_nil,List.filter_cons]
    split <;> simp
  · intro p hp
    have eq := List.mem_singleton.mp hp
    subst p
    exact h

def machine (s : Bool) (x : Int) :=
  if s then -(2^63 : Int) ≤ x ∧ x < 2^63 else 0 ≤ x ∧ x < 2^64

def kind (s : Bool) : Kind := if s then .s64 else .u64

theorem numeral (n : Nat) (s : Bool) (x : Int) (h : machine s x) :
    Typed (n+1) (kind s) (literal s x) := by
  cases s with
  | true =>
    exact .leaf (decide_eq_true (show -(2^63 : Int) ≤ x ∧ x < 2^63 from h))
  | false =>
    have bounds : 0 ≤ x ∧ x < 2^64 := h
    exact .leaf (decide_eq_true (show x.toNat < 2^64 by omega))

def endpoints (s : Bool) : BoundRule → Prop
  | .fixed x => machine s x
  | .range a b => (∀ x, a = some x → machine s x) ∧ (∀ x, b = some x → machine s x)

theorem within (s : Bool) (lo hi : Int) (b : BoundRule) (h : inDomain lo hi b = true)
    (safe : ∀ x, lo ≤ x → x ≤ hi → machine s x) : endpoints s b := by
  simp only [inDomain,decide_eq_true_eq] at h
  cases b with
  | fixed x => exact safe x h.2.1 h.2.2.2
  | range a b =>
    constructor
    · rintro x rfl
      exact safe x h.2.1 (Int.le_trans h.2.2.1 h.2.2.2)
    · rintro x rfl
      exact safe x (Int.le_trans h.2.1 h.2.2.1) h.2.2.2

theorem interval (n : Nat) (s : Bool) (r : Record) (a b : Option Int)
    (first : member r 1 = one (kind s)) (second : member r 2 = one (kind s))
    (h : endpoints s (.range a b)) :
    Typed (n+2) (.obj r) (.node (fieldsOf s a b)) := by
  cases a with
  | none =>
    cases b with
    | none =>
      change Typed (n+2) (.obj r) (.node [])
      exact .record (by simp [singular]) (by simp [arms]) (by simp)
    | some y =>
      apply singleton n.succ r 2 _
      rw [second]
      exact numeral _ _ _ (h.2 _ rfl)
  | some x =>
    cases b with
    | none =>
      apply singleton n.succ r 1 _
      rw [first]
      exact numeral _ _ _ (h.1 _ rfl)
    | some y =>
      apply Typed.record
      · simp [singular,fieldsOf,first,second,one]
      · simp [arms,fieldsOf,first,second,one]
      · intro p hp
        simp [fieldsOf] at hp
        rcases hp with rfl | rfl
        · change Typed (n+1) (member r 1).kind (literal s x)
          rw [first]
          exact numeral _ _ _ (h.1 _ rfl)
        · change Typed (n+1) (member r 2).kind (literal s y)
          rw [second]
          exact numeral _ _ _ (h.2 _ rfl)

theorem size (n : Nat) (r : Record) (b : Option BoundRule)
    (field : (member r 1).kind = .obj .sizeConstraint) (h : sizeOK b = true) :
    Typed (n+4) (.obj r) (packSize b) := by
  cases b with
  | none =>
    change Typed (n+4) (.obj r) (.node [])
    exact .record (by simp [singular]) (by simp [arms]) (by simp)
  | some b =>
    have limits := within false 0 (2^64-1) b h (by
      intro x lo hi
      change 0 ≤ x ∧ x < 2^64
      omega)
    cases b with
    | fixed x =>
      apply singleton (n+3) r 1 _
      rw [field]
      apply singleton (n+2) .sizeConstraint 1 _
      exact numeral (n+1) false x limits
    | range a b =>
      apply singleton (n+3) r 1 _
      rw [field]
      apply singleton (n+2) .sizeConstraint 2 _
      exact interval n false .sizeRange a b rfl rfl limits

theorem integer (n : Nat) (r : IntegerRule)
    (h : match r with
      | .signed b => endpoints true b
      | .unsigned b => endpoints false b) :
    Typed (n+3) (.obj .integer) (packInteger r) := by
  cases r with
  | signed b =>
    cases b with
    | fixed x =>
      apply singleton (n+2) .integer 2 _
      exact numeral (n+1) true x h
    | range a b =>
      apply singleton (n+2) .integer 4 _
      exact interval n true .signedRange a b rfl rfl h
  | unsigned b =>
    cases b with
    | fixed x =>
      apply singleton (n+2) .integer 1 _
      exact numeral (n+1) false x h
    | range a b =>
      apply singleton (n+2) .integer 3 _
      exact interval n false .unsignedRange a b rfl rfl h

end TreeBounds
