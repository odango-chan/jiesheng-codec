import Matches

namespace Witnesses

/- One ordered projection. The first component of a witness gives
   traversal order. The second retains the original physical path. -/
variable {P V : Type}

def first (test : V → Bool) : Nat → List (P × V) → Option (Nat × P)
  | _, [] => none
  | i, (p,v) :: rest => if test v then some (i,p) else first test (i+1) rest

theorem absent (test : V → Bool) (i : Nat) (xs : List (P × V)) :
    first test i xs = none ↔ ∀ x ∈ xs, test x.2 = false := by
  induction xs generalizing i with
  | nil => simp [first]
  | cons x xs ih =>
    obtain ⟨p,v⟩ := x
    cases h : test v <;> simp [first,h,ih]

theorem evidence (test : V → Bool) (i n : Nat) (xs : List (P × V)) (p : P)
    (hit : first test i xs = some (n,p)) :
    ∃ left v right, xs = left ++ (p,v) :: right ∧ n = i + left.length ∧
      test v = true ∧ ∀ x ∈ left, test x.2 = false := by
  induction xs generalizing i with
  | nil => contradiction
  | cons x xs ih =>
    obtain ⟨q,v⟩ := x
    cases h : test v with
    | true =>
      simp [first,h] at hit
      obtain ⟨rfl,rfl⟩ := hit
      exact ⟨[],v,xs,rfl,rfl,h,by simp⟩
    | false =>
      simp [first,h] at hit
      obtain ⟨left,y,right,eq,idx,yes,no⟩ := ih (i+1) hit
      exact ⟨(q,v) :: left,y,right,by rw [List.cons_append,eq],
        by rw [List.length_cons]; omega,yes,List.forall_mem_cons.mpr ⟨h,no⟩⟩

theorem retained (test : V → Bool) (i : Nat) (xs : List (P × V)) :
    (first test i xs).map Prod.snd = (Matches.scan 1 test [] xs).head? := by
  rw [Matches.first_paths]
  induction xs generalizing i with
  | nil => rfl
  | cons x xs ih =>
    obtain ⟨p,v⟩ := x
    cases h : test v with
    | false => simpa [first,h,Matches.hits] using ih (i+1)
    | true => simp [first,h,Matches.hits]

def conflict (u d : V → Bool) (xs : List (P × V)) : Option (P × P × P) :=
  match first u 0 xs, first d 0 xs with
  | some (i,p), some (j,q) => some (p,q,if i ≤ j then q else p)
  | _,_ => none

theorem forbidden (u d : V → Bool) (xs : List (P × V)) :
    conflict u d xs = none ↔
      (∀ x ∈ xs, u x.2 = false) ∨ (∀ x ∈ xs, d x.2 = false) := by
  rw [← absent u 0 xs,← absent d 0 xs]
  cases hu : first u 0 xs with
  | none => simp [conflict,hu]
  | some a =>
    obtain ⟨i,p⟩ := a
    cases hd : first d 0 xs with
    | none => simp [conflict,hu,hd]
    | some b =>
      obtain ⟨j,q⟩ := b
      simp [conflict,hu,hd]

theorem later (u d : V → Bool) (xs : List (P × V)) (p q r : P)
    (bad : conflict u d xs = some (p,q,r)) :
    ∃ i j, first u 0 xs = some (i,p) ∧ first d 0 xs = some (j,q) ∧
      r = if i ≤ j then q else p := by
  cases hu : first u 0 xs with
  | none => simp [conflict,hu] at bad
  | some a =>
    obtain ⟨i,a⟩ := a
    cases hd : first d 0 xs with
    | none => simp [conflict,hu,hd] at bad
    | some b =>
      obtain ⟨j,b⟩ := b
      simp only [conflict,hu,hd,Option.some.injEq,Prod.mk.injEq] at bad
      obtain ⟨rfl,rfl,he⟩ := bad
      exact ⟨i,j,rfl,rfl,he.symm⟩

theorem witness_order :
    let u := fun n : Nat => n == 1
    let d := fun n : Nat => n == 2
    conflict u d [(9,2),(4,1),(7,2)] = some (4,9,4) ∧
    conflict u d [(2,1),(5,2),(6,1)] = some (2,5,5) ∧
    conflict u d [(0,1)] = none ∧ conflict u d [(1,2)] = none := by decide

end Witnesses
