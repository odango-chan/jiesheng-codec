import Projection

namespace Matches

/- A3-COMMON-017, §4.3.2 and FM-P3. One owner and one direction.
   P denotes the full indexed path, V a reached effective or proposed
   value. The admitted test is total here. Duplicates remain distinct.
   The accumulator stores paths in traversal order. -/
variable {P V : Type}

def hits (test : V → Bool) (xs : List (P × V)) : List P :=
  (xs.filter (fun x => test x.2)).map Prod.fst

def push (cap : Nat) (seen : List P) (path : P) :=
  if seen.length < cap then seen ++ [path] else seen

def scan (cap : Nat) (test : V → Bool) : List P → List (P × V) → List P
  | seen, [] => seen
  | seen, (p,v) :: xs =>
    scan cap test (if test v then push cap seen p else seen) xs

theorem push_exact (cap : Nat) (xs : List P) (p : P) :
    push cap (xs.take cap) p = (xs ++ [p]).take cap := by
  by_cases small : xs.length < cap
  · have h : (xs ++ [p]).length ≤ cap := by simp <;> omega
    rw [List.take_of_length_le (Nat.le_of_lt small),List.take_of_length_le h]
    simp [push,small]
  · have le : cap ≤ xs.length := by omega
    rw [List.take_append_of_le_length le]
    simp [push,Nat.min_eq_left le]

theorem scan_exact (cap : Nat) (test : V → Bool) (before : List P)
    (xs : List (P × V)) :
    scan cap test (before.take cap) xs = (before ++ hits test xs).take cap := by
  induction xs generalizing before with
  | nil => simp [scan,hits]
  | cons x xs ih =>
    obtain ⟨p,v⟩ := x
    cases h : test v with
    | false => simpa [scan,h,hits] using ih before
    | true => simpa [scan,h,hits,push_exact,List.append_assoc] using ih (before ++ [p])

theorem first_paths (cap : Nat) (test : V → Bool) (xs : List (P × V)) :
    scan cap test [] xs = (hits test xs).take cap := by
  simpa using scan_exact cap test [] xs

theorem count_where (cap : Nat) (test : V → Bool) (xs : List (P × V)) :
    (scan cap test [] xs).length = min cap (xs.filter (fun x => test x.2)).length := by
  rw [first_paths]
  simp [hits]

theorem truncated_right (k m : Nat) (xs ys : List P) (fit : k ≤ m) :
    (xs ++ ys.take m).take k = (xs ++ ys).take k := by
  induction xs generalizing k with
  | nil =>
    rw [List.nil_append,List.nil_append,List.take_take]
    congr 1
    omega
  | cons x xs ih =>
    cases k with
    | zero => rfl
    | succ k =>
      simp only [List.cons_append,List.take_succ_cons]
      rw [ih k (by omega)]

theorem merge_paths (k : Nat) (a b : List P) :
    (a ++ b).take k = (a.take k ++ b.take k).take k := by
  rw [truncated_right k k _ b (Nat.le_refl _)]
  by_cases h : k ≤ a.length
  · rw [List.take_append_of_le_length h,
        List.take_append_of_le_length (show k ≤ (a.take k).length by simp [h])]
    rw [List.take_take,Nat.min_self]
  · rw [List.take_of_length_le (show a.length ≤ k by omega)]

def merge (k a b : Nat) := if k-a ≤ b then k else a+b

theorem merge_count (k a b : Nat) :
    merge k (min k a) (min k b) = min k (a+b) := by
  unfold merge
  split <;> omega

theorem merge_kept (k : Nat) (test : V → Bool) (a b : List (P × V)) :
    scan k test [] (a ++ b) =
      (scan k test [] a ++ scan k test [] b).take k := by
  rw [first_paths,first_paths,first_paths]
  have h : hits test (a ++ b) = hits test a ++ hits test b := by simp [hits]
  rw [h]
  exact merge_paths _ _ _

theorem upper_safe (k m : Nat) (test : V → Bool) (xs : List (P × V)) (fit : m < k) :
    (scan k test [] xs).length ≤ m ↔ (hits test xs).length ≤ m := by
  rw [first_paths,List.length_take]
  omega

theorem first_excess (k m : Nat) (test : V → Bool) (xs : List (P × V)) (fit : m < k) :
    (scan k test [] xs)[m]? = (hits test xs)[m]? := by
  rw [first_paths,List.getElem?_take]
  simp [fit]

theorem excludes_pair (us ds : List P) :
    (min 1 us.length = 0 ∨ min 1 ds.length = 0) ↔ us = [] ∨ ds = [] := by
  cases us <;> cases ds <;> simp <;> omega

theorem physical_gaps (f : Nat) (v : V) :
    let skipAt := fun p => (⟨some f,none,p,p+8,.skip 1 2⟩ : Occurrences.Item V)
    let takeAt := fun p => (⟨some f,none,p,p+8,.keep v⟩ : Occurrences.Item V)
    scan 1 (fun _ => true) [] (Projection.project f 0 [skipAt 0,takeAt 8]) = [1] ∧
    scan 1 (fun _ => true) [] (Projection.project f 0 [takeAt 0,skipAt 8]) = [0] := by
  obtain ⟨_,_,h,g⟩ := Projection.gaps f v
  dsimp only
  rw [h,g]
  exact ⟨rfl,rfl⟩

end Matches
