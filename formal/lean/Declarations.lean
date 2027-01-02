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

structure Attach (α : Type) where
  accepts : α → Bool
  explicit : List α
  fallback : Option α

def agree [DecidableEq α] : List α → Bool
  | [] => true
  | [_] => true
  | x :: y :: ys => decide (x = y) && agree (y :: ys)

theorem agree_iff [DecidableEq α] (xs : List α) :
    agree xs = true ↔ ∀ x ∈ xs, ∀ y ∈ xs, x = y := by
  induction xs with
  | nil => simp [agree]
  | cons x xs ih =>
    cases xs with
    | nil => simp [agree]
    | cons y ys =>
      simp only [agree,Bool.and_eq_true,decide_eq_true_eq,ih]
      constructor
      · rintro ⟨hxy,rest⟩ a ha b hb
        rcases List.mem_cons.mp ha with rfl | ha'
        · rcases List.mem_cons.mp hb with rfl | hb'
          · rfl
          · exact hxy.trans (rest y (by simp) b hb')
        · rcases List.mem_cons.mp hb with rfl | hb'
          · exact (hxy.trans (rest y (by simp) a ha')).symm
          · exact rest a ha' b hb'
      · intro all
        exact ⟨all x (by simp) y (by simp),fun a ha b hb =>
          all a (List.mem_cons_of_mem x ha) b (List.mem_cons_of_mem x hb)⟩

theorem agree_cons_iff [DecidableEq α] (d : α) (rest : List α) :
    agree (d :: rest) = true ↔ ∀ e ∈ d :: rest, e = d := by
  constructor
  · intro h e he
    exact ((agree_iff _).mp h d (by simp) e he).symm
  · intro h
    apply (agree_iff _).mpr
    intro a ha b hb
    exact (h a ha).trans (h b hb).symm

def compose [DecidableEq α] (ls : List (Attach α)) : Option (Option α) :=
  let xs := ls.flatMap Attach.explicit
  let ds := ls.filterMap Attach.fallback
  match xs with
  | [] =>
    match ds with
    | [] => some none
    | [d] => if ls.all (fun l => l.accepts d) then some (some d) else none
    | _ => none
  | [x] =>
    match ds with
    | [] => if ls.all (fun l => l.accepts x) then some (some x) else none
    | [_] => if ls.all (fun l => l.accepts x) then some (some x) else none
    | _ => none
  | _ => none

theorem compose_single [DecidableEq α] (xs : List α) (d : Option α) :
    compose [⟨fun _ => true,xs,d⟩] = slot d xs := by
  cases d with
  | none =>
    cases xs with
    | nil => rfl
    | cons x xs =>
      cases xs with
      | nil => simp [compose,slot]
      | cons y ys => simp [compose,slot]
  | some a =>
    cases xs with
    | nil => simp [compose,slot]
    | cons x xs =>
      cases xs with
      | nil => simp [compose,slot]
      | cons y ys => simp [compose,slot]

theorem compose_accepts [DecidableEq α] (ls : List (Attach α)) (x : α)
    (h : compose ls = some (some x)) : ∀ l ∈ ls, l.accepts x = true := by
  unfold compose at h
  dsimp only at h
  cases hx : ls.flatMap Attach.explicit with
  | nil =>
    cases hd : ls.filterMap Attach.fallback with
    | nil => simp [hx,hd] at h
    | cons d rest =>
      cases rest with
      | cons d2 rest2 => simp [hx,hd] at h
      | nil =>
        simp only [hx,hd] at h
        split at h
        · rename_i ok
          have hdx : d = x := Option.some.inj (Option.some.inj h)
          subst x
          exact List.all_eq_true.mp ok
        · simp at h
  | cons x0 xs =>
    cases xs with
    | cons y ys => simp [hx] at h
    | nil =>
      cases hd : ls.filterMap Attach.fallback with
      | nil =>
        simp only [hx,hd] at h
        split at h
        · rename_i ok
          have hdx : x0 = x := Option.some.inj (Option.some.inj h)
          subst x0
          exact List.all_eq_true.mp ok
        · simp at h
      | cons d rest =>
        cases rest with
        | cons d2 rest2 => simp [hx,hd] at h
        | nil =>
          simp only [hx,hd] at h
          split at h
          · rename_i ok
            have hdx : x0 = x := Option.some.inj (Option.some.inj h)
            subst x0
            exact List.all_eq_true.mp ok
          · simp at h

theorem compose_duplicate_explicit [DecidableEq α] (ls : List (Attach α))
    (x y : α) (rest : List α)
    (h : ls.flatMap Attach.explicit = x :: y :: rest) : compose ls = none := by
  unfold compose
  dsimp only
  rw [h]

theorem compose_selected [DecidableEq α] (ls : List (Attach α)) (x : α)
    (h : compose ls = some (some x)) :
    (∀ l ∈ ls, l.accepts x = true) ∧
      ((ls.flatMap Attach.explicit = [x] ∧
          (ls.filterMap Attach.fallback).length ≤ 1) ∨
       (ls.flatMap Attach.explicit = [] ∧
          ls.filterMap Attach.fallback = [x])) := by
  unfold compose at h
  dsimp only at h
  cases hx : ls.flatMap Attach.explicit with
  | nil =>
    cases hd : ls.filterMap Attach.fallback with
    | nil => simp [hx,hd] at h
    | cons d rest =>
      cases rest with
      | cons d2 rest2 => simp [hx,hd] at h
      | nil =>
        simp only [hx,hd] at h
        split at h
        · rename_i ok
          have hdx : d = x := Option.some.inj (Option.some.inj h)
          subst x
          exact ⟨List.all_eq_true.mp ok,Or.inr ⟨rfl,rfl⟩⟩
        · simp at h
  | cons x0 xs =>
    cases xs with
    | cons y ys => simp [hx] at h
    | nil =>
      cases hd : ls.filterMap Attach.fallback with
      | nil =>
        simp only [hx,hd] at h
        split at h
        · rename_i ok
          have hdx : x0 = x := Option.some.inj (Option.some.inj h)
          subst x0
          exact ⟨List.all_eq_true.mp ok,Or.inl ⟨rfl,by simp⟩⟩
        · simp at h
      | cons d rest =>
        cases rest with
        | cons d2 rest2 => simp [hx,hd] at h
        | nil =>
          simp only [hx,hd] at h
          split at h
          · rename_i ok
            have hdx : x0 = x := Option.some.inj (Option.some.inj h)
            subst x0
            exact ⟨List.all_eq_true.mp ok,Or.inl ⟨rfl,by simp⟩⟩
          · simp at h

theorem compose_success_exact [DecidableEq α] (ls : List (Attach α)) (x : α) :
    compose ls = some (some x) ↔
      (∀ l ∈ ls, l.accepts x = true) ∧
      ((ls.flatMap Attach.explicit = [x] ∧
          (ls.filterMap Attach.fallback).length ≤ 1) ∨
       (ls.flatMap Attach.explicit = [] ∧
          ls.filterMap Attach.fallback = [x])) := by
  constructor
  · intro h
    exact compose_selected ls x h
  · rintro ⟨hacc,hcases⟩
    have hall : ls.all (fun l => l.accepts x) = true :=
      List.all_eq_true.mpr hacc
    rcases hcases with ⟨hx,hlen⟩ | ⟨hx,hf⟩
    · unfold compose
      dsimp only
      rw [hx]
      cases hd : ls.filterMap Attach.fallback with
      | nil => simp [hall]
      | cons d rest =>
        have hrest : rest = [] := by
          have := hlen
          rw [hd,List.length_cons] at this
          have hzero : rest.length = 0 := by omega
          exact List.length_eq_zero_iff.mp hzero
        subst hrest
        simp [hall]
    · unfold compose
      dsimp only
      rw [hx,hf]
      simp [hall]

theorem compose_absent_exact [DecidableEq α] (ls : List (Attach α)) :
    compose ls = some none ↔
      ls.flatMap Attach.explicit = [] ∧
        ls.filterMap Attach.fallback = [] := by
  unfold compose
  dsimp only
  cases hx : ls.flatMap Attach.explicit with
  | nil =>
    cases hd : ls.filterMap Attach.fallback with
    | nil => simp
    | cons d rest =>
      cases rest <;> simp
  | cons x xs =>
    cases xs with
    | cons y ys => simp
    | nil =>
      cases hd : ls.filterMap Attach.fallback with
      | nil =>
        by_cases h : ls.all (fun l => l.accepts x) = true <;> simp [h]
      | cons d rest =>
        cases rest with
        | cons d2 rest2 => simp
        | nil =>
          by_cases h : ls.all (fun l => l.accepts x) = true <;> simp [h]

theorem agree_false_of_distinct [DecidableEq α] (xs : List α) {d e : α}
    (hd : d ∈ xs) (he : e ∈ xs) (hne : d ≠ e) : agree xs = false := by
  cases h : agree xs with
  | false => rfl
  | true =>
    have eq := (agree_iff xs).mp h d hd e he
    contradiction

theorem two_le_length_of_distinct_mem [DecidableEq α] {xs : List α} {d e : α}
    (hd : d ∈ xs) (he : e ∈ xs) (hne : d ≠ e) : 2 ≤ xs.length := by
  cases xs with
  | nil => simp at hd
  | cons x xs =>
    cases xs with
    | nil =>
      simp only [List.mem_singleton] at hd he
      exact False.elim (hne (hd.trans he.symm))
    | cons y ys => simp

theorem compose_conflicting_fallbacks [DecidableEq α] (ls : List (Attach α))
    {d e : α} (hd : d ∈ ls.filterMap Attach.fallback)
    (he : e ∈ ls.filterMap Attach.fallback) (hne : d ≠ e) :
    compose ls = none := by
  have hlen : 2 ≤ (ls.filterMap Attach.fallback).length :=
    two_le_length_of_distinct_mem hd he hne
  unfold compose
  dsimp only
  cases hx : ls.flatMap Attach.explicit with
  | nil =>
    cases hdlist : ls.filterMap Attach.fallback with
    | nil =>
      rw [hdlist] at hlen
      simp at hlen
    | cons d' rest =>
      cases rest with
      | nil =>
        rw [hdlist] at hlen
        simp at hlen
      | cons d2 rest2 => simp
  | cons x xs =>
    cases xs with
    | cons y ys => simp
    | nil =>
      cases hdlist : ls.filterMap Attach.fallback with
      | nil =>
        rw [hdlist] at hlen
        simp at hlen
      | cons d' rest =>
        cases rest with
        | nil =>
          rw [hdlist] at hlen
          simp at hlen
        | cons d2 rest2 => simp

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
