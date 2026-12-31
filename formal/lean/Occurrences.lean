import Sequences

namespace Occurrences

/- §§4.7 and 4.7.1. The enclosing instance fixes the slot namespace.
   A key is resolved before ranking. Dispositions contain either a
   kept value or the reason and rule of an authorized omission. -/
inductive Decision (V : Type) where
  | keep (value : V)
  | skip (rule reason : Nat)

structure Item (V : Type) where
  field : Option Nat
  key : Option Nat
  start : Nat
  stop : Nat
  action : Decision V

variable {V : Type}

def kept : List (Item V) → List V
  | [] => []
  | x :: xs => match x.action with
    | .keep v => v :: kept xs
    | .skip _ _ => kept xs

def excluded : List (Item V) → List (Item V)
  | [] => []
  | x :: xs => match x.action with
    | .keep _ => excluded xs
    | .skip _ _ => x :: excluded xs

theorem physical_count (xs : List (Item V)) :
    xs.length = (kept xs).length + (excluded xs).length := by
  induction xs with
  | nil => rfl
  | cons x xs ih => cases h : x.action <;> simp [kept,excluded,h] <;> omega

def framed (f : Nat) (xs : List (Item V)) : List (Item V) :=
  xs.filter fun x => x.field == some f

theorem kept_append (xs ys : List (Item V)) :
    kept (xs ++ ys) = kept xs ++ kept ys := by
  induction xs with
  | nil => rfl
  | cons x xs ih => cases h : x.action <;> simp [kept,h,ih]

theorem stable (f : Nat) (xs ys : List (Item V)) :
    kept (framed f (xs ++ ys)) = kept (framed f xs) ++ kept (framed f ys) := by
  simp [framed,kept_append]

/- First(n) authorizes a body only in the first n matching raw slots.
   A local omission consumes the same ordinal as a successful body. -/
def rank (f : Nat) (xs : List (Item V)) := (framed f xs).length + 1

theorem next_rank (f : Nat) (xs : List (Item V)) (x : Item V)
    (matchSlot : x.field = some f) :
    rank f (xs ++ [x]) = rank f xs + 1 := by
  simp [rank,framed,matchSlot]

theorem skip_no_promotion (f : Nat) (xs : List (Item V)) (x : Item V) (rule reason : Nat)
    (matchSlot : x.field = some f) (ignored : x.action = .skip rule reason) :
    rank f (xs ++ [x]) = rank f xs + 1 ∧
    kept (framed f (xs ++ [x])) = kept (framed f xs) := by
  rw [next_rank f xs x matchSlot,stable]
  simp [framed,matchSlot,kept,ignored]

def first (n f : Nat) (xs : List (Item V)) := kept ((framed f xs).take n)

theorem no_replacement (n f : Nat) (xs ys : List (Item V))
    (full : n < rank f xs) : first n f (xs ++ ys) = first n f xs := by
  have le : n ≤ (framed f xs).length := Nat.le_of_lt_succ full
  have he : framed f (xs ++ ys) = framed f xs ++ framed f ys := by simp [framed]
  rw [first,he,List.take_append_of_le_length le]
  rfl

theorem first_limit (n f : Nat) (xs : List (Item V)) : (first n f xs).length ≤ n := by
  have h := physical_count ((framed f xs).take n)
  rw [List.length_take] at h
  unfold first
  omega

/- Physical identity is the ordinal within this instance, not the rank
   within a field or position within a filtered output list. -/
def indexed (i : Nat) : List (Item V) → List (Nat × Item V)
  | [] => []
  | x :: xs => (i,x) :: indexed (i+1) xs

theorem identity_at (i n : Nat) (x : Item V) (xs : List (Item V))
    (nth : xs[n]? = some x) : (indexed i xs)[n]? = some (i+n,x) := by
  induction xs generalizing i n with
  | nil => simp at nth
  | cons y ys ih =>
    cases n with
    | zero =>
      simp at nth
      simp [indexed,nth]
    | succ n =>
      simp only [List.getElem?_cons_succ] at nth
      simp only [indexed,List.getElem?_cons_succ]
      rw [show i + (n+1) = i+1+n by omega]
      exact ih (i+1) n nth

theorem distinct_indices (i : Nat) (xs : List (Item V)) :
    ((indexed i xs).map Prod.fst).Nodup := by
  have lower : ∀ (j : Nat) (ys : List (Item V)) (k : Nat),
      k ∈ (indexed j ys).map Prod.fst → j ≤ k := by
    intro j ys
    induction ys generalizing j with
    | nil => simp [indexed]
    | cons y ys ih =>
      intro k hk
      simp only [indexed,List.map_cons,List.mem_cons] at hk
      rcases hk with rfl | h
      · exact Nat.le_refl _
      · exact Nat.le_trans (Nat.le_succ _) (ih (j+1) k h)
  induction xs generalizing i with
  | nil => simp [indexed]
  | cons x xs ih =>
    rw [indexed,List.map_cons,List.nodup_cons]
    exact ⟨fun h => Nat.not_succ_le_self i (lower (i+1) xs i h),ih (i+1)⟩

end Occurrences
