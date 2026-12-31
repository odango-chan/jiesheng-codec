import Denotation

namespace Reject
open Denotation Structure Dynamic Budget Sequences

/- MC-P1/5. Local rejection in one direction, under the same restricted
   constructor interfaces as Denotation. Preserve first reason, spent
   book and ordered attempts. No failed action returns a child state. -/
variable {V : Type}
abbrev Bad (V : Type) := State V Book → Fault → Book → List Event → Prop

def Rejects (op : Action V) (r : Bad V) :=
  ∀ s d b xs, op s = .fail d b xs ↔ r s d b xs

def thenBad (good : Rel V) (left right : Bad V) : Bad V := fun s d b xs =>
  left s d b xs ∨ ∃ t ys zs, good s t ys ∧ right t d b zs ∧ xs = ys ++ zs

theorem next (a z : Action V) (good : Rel V) (left right : Bad V)
    (ha : Implements a good) (fa : Rejects a left) (fz : Rejects z right) :
    Rejects (fun s => Sequences.bind (a s) z) (thenBad good left right) := by
  intro s d b xs
  unfold Rejects at fa fz
  unfold Implements at ha
  simp only [thenBad,← fa,← fz,← ha]
  cases h : a s with
  | fail => simp [Sequences.bind]
  | ok t ys =>
    constructor
    · intro bad
      cases hz : z t with
      | ok => simp [Sequences.bind,hz,prepend] at bad
      | fail u v zs =>
        simp only [Sequences.bind,hz,prepend,Result.fail.injEq] at bad
        obtain ⟨rfl,rfl,rfl⟩ := bad
        exact Or.inr ⟨t,ys,zs,rfl,hz,rfl⟩
    · rintro (no|⟨u,us,zs,first,second,rfl⟩)
      · contradiction
      · obtain ⟨rfl,rfl⟩ := Result.ok.inj first
        simp [Sequences.bind,second,prepend]

def FirstDenied (lim : Vector) (b : Book) (a : Demand) (d : Dim) :=
  ∃ before after, order = before ++ d :: after ∧
    (∀ k ∈ before, need b a k ≤ lim k) ∧ lim d < need b a d

theorem denied (lim : Vector) (b : Book) (a : Demand) (d : Dim) :
    scan lim b a order = some d ↔ FirstDenied lim b a d := by
  refine ⟨first_denied _ _ _ _ _,?_⟩
  rintro ⟨before,after,splitAt,fit,short⟩
  rw [splitAt]
  clear splitAt
  induction before with
  | nil =>
    have no := mt (fits_exact lim b a d).mp (Nat.not_le.mpr short)
    simp [scan,no]
  | cons x xs ih =>
    obtain ⟨ok,rest⟩ := List.forall_mem_cons.mp fit
    rw [List.cons_append,scan,if_pos ((fits_exact _ _ _ _).mpr ok)]
    exact ih rest

def Valid (s t : State V Book) (q n : Nat) :=
  s.pos+n ≤ t.pos ∧ t.pos ≤ q ∧ t.cap = q

def Entry (s : State V Book) (q n : Nat) :=
  s.pos+n ≤ q ∧ q ≤ s.cap

def fault (u : State V Book) (q n : Nat) (exactEnd : Bool)
    (t : State V Book) (d : Fault) :=
  (¬ Valid u t q n ∧ d = .invariant t.pos) ∨
  (Valid u t q n ∧ exactEnd = true ∧ t.pos ≠ q ∧ d = .trailing t.pos)

def after (s : State V Book) (e : Event) (q n : Nat) (exactEnd : Bool)
    (good : Rel V) (bad : Bad V) (d : Fault) (b : Book) (xs : List Event) :=
  ∃ ys, xs = e :: ys ∧
    (bad (narrow s e q) d b ys ∨
     ∃ t, good (narrow s e q) t ys ∧ b = t.book ∧ fault s q n exactEnd t d)

def atCall (lim : Vector) (e : Event) (q n : Nat) (exactEnd : Bool)
    (good : Rel V) (bad : Bad V) : Bad V := fun s d b xs =>
  (¬ Entry s q n ∧ d = .short s.pos ∧ b = s.book ∧ xs = []) ∨
  (Entry s q n ∧
    ((∃ i, FirstDenied lim s.book (fee e) i ∧ d = .denied s.pos i ∧
      b = s.book ∧ xs = [e]) ∨
      (∀ i, need s.book (fee e) i ≤ lim i) ∧ after s e q n exactEnd good bad d b xs))

theorem call (lim : Vector) (e : Event) (q n : Nat) (exactEnd : Bool)
    (op : Action V) (good : Rel V) (bad : Bad V)
    (hg : Implements op good) (hb : Rejects op bad) :
    Rejects (invoke lim e q n exactEnd op) (atCall lim e q n exactEnd good bad) := by
  intro s d b xs
  have entry : Entry s q n ↔ s.pos ≤ q ∧ q ≤ s.cap ∧ n ≤ q-s.pos := by
    unfold Entry
    omega
  unfold Implements at hg
  unfold Rejects at hb
  simp only [invoke,atCall,entry,← denied,← grant,after,← hg,← hb]
  by_cases fit : s.pos ≤ q ∧ q ≤ s.cap ∧ n ≤ q-s.pos
  · rw [if_pos fit]
    cases pay : scan lim s.book (fee e) order with
    | some dim => simp [fit,eq_comm]
    | none =>
      cases answer : op (narrow s e q) with
      | fail => simp [fit] <;> grind
      | ok u ys =>
        by_cases valid : s.pos+n ≤ u.pos ∧ u.pos ≤ q ∧ u.cap = q
        · by_cases tail : exactEnd = true ∧ u.pos ≠ q
          · simp only [if_pos valid,if_pos tail,fault,Valid,Result.fail.injEq,Result.ok.injEq]
            grind
          · simp only [if_pos valid,if_neg tail,fault,Valid,Result.ok.injEq]
            grind
        · simp only [if_neg valid,fault,Valid,Result.fail.injEq,Result.ok.injEq]
          grind
  · simp [fit,eq_comm]

def admittedCall (lim : Vector) (e : Event) (q n : Nat) (exactEnd : Bool)
    (good : Rel V) : Rel V := fun s t xs =>
  Entry s q n ∧ (∀ i, need s.book (fee e) i ≤ lim i) ∧
  ∃ u ys, good (narrow s e q) u ys ∧ Valid s u q n ∧
    (exactEnd = true → u.pos = q) ∧ t = {u with cap := s.cap} ∧ xs = e :: ys

theorem accepted (lim : Vector) (e : Event) (q n : Nat) (exactEnd : Bool)
    (op : Action V) (good : Rel V) (hg : Implements op good) :
    Implements (invoke lim e q n exactEnd op) (admittedCall lim e q n exactEnd good) := by
  intro s t xs
  have entry : Entry s q n ↔ s.pos ≤ q ∧ q ≤ s.cap ∧ n ≤ q-s.pos := by
    unfold Entry
    omega
  unfold Implements at hg
  simp only [granted,admittedCall,entry,Valid,hg]

end Reject
