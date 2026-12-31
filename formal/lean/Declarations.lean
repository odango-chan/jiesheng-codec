import NasReuse

namespace Declarations
open PlacementProof

/- A2-COMMON-001. Slots are grouped by exact option identity and type.
   Absence contributes the declared default, if any. No last-write rule. -/
def slot {α : Type} (fallback : Option α) : List α → Option (Option α)
  | [] => some fallback
  | [x] => some (some x)
  | _ => none

inductive Meaning {α : Type} (fallback : Option α) : List α → Option α → Prop
  | absent : Meaning fallback [] fallback
  | given (x : α) : Meaning fallback [x] (some x)

theorem interpretation_exact {α : Type} (d : Option α) (xs : List α) (y : Option α) :
    Meaning d xs y ↔ slot d xs = some y := by
  constructor
  · intro h
    cases h <;> rfl
  · cases xs with
    | nil =>
      intro h
      have e : d = y := Option.some.inj h
      subst y
      exact .absent
    | cons x xs =>
      cases xs with
      | nil =>
        intro h
        have e : some x = y := Option.some.inj h
        subst y
        exact .given x
      | cons => simp [slot]

theorem interpretation_unique {α : Type} {d : Option α} {xs : List α} {x y : Option α}
    (hx : Meaning d xs x) (hy : Meaning d xs y) : x = y :=
  Option.some.inj (((interpretation_exact _ _ _).mp hx).symm.trans
    ((interpretation_exact _ _ _).mp hy))

theorem duplicate_rejected {α : Type} (d : Option α) (x y : α) (xs : List α) :
    ¬ ∃ z, Meaning d (x :: y :: xs) z := by
  simp [interpretation_exact, slot]

theorem explicit_defaults :
    slot (none : Option Nat) [0] ≠ slot none [] ∧
    slot (none : Option Bool) [false] ≠ slot none [] ∧
    slot (some false) [] = some (some false) := by decide

def narrow (a b c d : Nat) : Option (Nat × Nat) :=
  if max a c ≤ min b d then some (max a c, min b d) else none

theorem constraint_intersection (a b c d n : Nat) :
    (∃ lo hi, narrow a b c d = some (lo, hi) ∧ lo ≤ n ∧ n ≤ hi) ↔
      (a ≤ n ∧ n ≤ b) ∧ (c ≤ n ∧ n ≤ d) := by
  unfold narrow
  split
  · simp only [Option.some.injEq, Prod.mk.injEq]
    constructor
    · rintro ⟨lo, hi, ⟨e, f⟩, h, k⟩
      omega
    · intro h
      exact ⟨_, _, ⟨rfl, rfl⟩, by omega, by omega⟩
  · simp only [reduceCtorEq, false_and, exists_false, false_iff]
    omega

/- A2-COMMON-003. Interned names and member IDs. The type environment
   supplies edges only for available singular messages. No outer fallback. -/
structure Env where
  fields : Nat → Scope
  child : Nat → Option Nat
  ready : Nat → Bool

def step (env : Env) (frame key : Nat) : Option Nat :=
  match lookupInScope key (env.fields frame) with
  | .found id => if env.ready id then some id else none
  | _ => none

def descend (env : Env) (frame : Nat) : List Nat → Option Nat
  | [] => none
  | [key] => step env frame key
  | key :: k :: ks => (step env frame key).bind fun id =>
      (env.child id).bind fun child => descend env child (k :: ks)

def resolve (env : Env) (stack : List Nat) (up : Nat) (path : List Nat) :=
  stack[up]?.bind fun frame => descend env frame path

theorem explicit_ancestor (env : Env) (inner outer : List Nat) (f : Nat) (p : List Nat) :
    resolve env (inner ++ f :: outer) inner.length p = descend env f p := by
  induction inner with
  | nil => rfl
  | cons x xs ih => exact ih

theorem above_root (env : Env) (stack : List Nat) (n : Nat) (p : List Nat)
    (h : stack.length ≤ n) : resolve env stack n p = none := by
  simp [resolve, List.getElem?_eq_none h]

theorem local_missing (env : Env) (f k : Nat) (outer : List Nat)
    (h : scopeMatches k (env.fields f) = []) :
    resolve env (f :: outer) 0 [k] = none := by
  change step env f k = none
  simp [step, lookup_scope_missing _ _ h]

theorem local_duplicate (env : Env) (f k : Nat) (a b : Binding) (rest : Scope)
    (h : scopeMatches k (env.fields f) = a :: b :: rest) :
    step env f k = none := by
  simp [step, lookup_scope_ambiguous _ _ _ _ _ h]

theorem unique_step (env : Env) (f k : Nat) (b : Binding)
    (h : scopeMatches k (env.fields f) = [b]) :
    step env f k = if env.ready b.value then some b.value else none := by
  simp [step, lookup_scope_unique _ _ _ h]

inductive Path (env : Env) : Nat → List Nat → Nat → Prop
  | last {f k id} : step env f k = some id → Path env f [k] id
  | more {f k id next ks out} : step env f k = some id →
      env.child id = some next → Path env next ks out → Path env f (k :: ks) out

theorem path_sound {env : Env} {f id : Nat} {ks : List Nat}
    (h : Path env f ks id) : descend env f ks = some id := by
  induction h with
  | last h => exact h
  | @more f k mid next ks out h e _ ih =>
    cases ks with
    | nil => simp [descend] at ih
    | cons => simp [descend, h, e, ih]

theorem path_complete (env : Env) (f : Nat) (ks : List Nat) (id : Nat)
    (h : descend env f ks = some id) : Path env f ks id := by
  induction ks generalizing f with
  | nil => simp [descend] at h
  | cons k ks ih =>
    cases ks with
    | nil => exact .last h
    | cons j rest =>
      cases e : step env f k with
      | none => simp [descend, e] at h
      | some mid =>
        cases edge : env.child mid with
        | none => simp [descend, e, edge] at h
        | some next =>
          apply Path.more e edge
          apply ih
          simpa [descend, e, edge] using h

theorem path_unique {env : Env} {f i j : Nat} {ks : List Nat}
    (a : Path env f ks i) (b : Path env f ks j) : i = j :=
  Option.some.inj ((path_sound a).symm.trans (path_sound b))

end Declarations
