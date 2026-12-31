import Sequences

namespace Pairs

/- RV-04. Fix distinct keys a and b in one selected order. Every cut
   has a left prefix and right suffix. A pending left a needs a right b.
   Only AdjacentPairs imposes the converse. A bad cut is numbered by
   the number of earlier keys, including the cut at the end. -/
def accept (both pending startsB : Bool) : Bool :=
  (!pending || startsB) && (!both || !startsB || pending)

theorem link (both p b : Bool) :
    accept both p b = true ↔
      (p = true → b = true) ∧ (both = true → b = true → p = true) := by
  cases both <;> cases p <;> cases b <;> decide

def pendingAt (a : Nat) (p : Bool) : List Nat → Bool
  | [] => p
  | x :: xs => pendingAt a (x == a) xs

def Good (both : Bool) (a b : Nat) (p : Bool) (left right : List Nat) : Prop :=
  (pendingAt a p left = true → right.head? = some b) ∧
  (both = true → right.head? = some b → pendingAt a p left = true)

def AllCuts (both : Bool) (a b : Nat) (p : Bool) (xs : List Nat) : Prop :=
  ∀ left right, xs = left ++ right → Good both a b p left right

def scan (both : Bool) (a b : Nat) : Bool → List Nat → Option Nat
  | p, [] => if p then some 0 else none
  | p, x :: xs =>
    if accept both p (x == b) then (scan both a b (x == a) xs).map Nat.succ
    else some 0

theorem head_good (both : Bool) (a b x : Nat) (p : Bool) (xs : List Nat) :
    Good both a b p [] (x :: xs) ↔ accept both p (x == b) = true := by
  simp [Good,pendingAt,link]

theorem cuts_cons (both : Bool) (a b x : Nat) (p : Bool) (xs : List Nat) :
    AllCuts both a b p (x :: xs) ↔
      accept both p (x == b) = true ∧ AllCuts both a b (x == a) xs := by
  constructor
  · intro h
    refine ⟨(head_good _ _ _ _ _ _).mp (h [] _ rfl),?_⟩
    intro left right eq
    exact h (x :: left) right (by rw [List.cons_append,eq])
  · rintro ⟨h,k⟩ left right eq
    cases left with
    | nil =>
      simp only [List.nil_append] at eq
      subst right
      exact (head_good _ _ _ _ _ _).mpr h
    | cons y ys =>
      obtain ⟨rfl,hr⟩ := List.cons.inj eq
      exact k ys right hr

theorem pairing (both : Bool) (a b : Nat) (p : Bool) (xs : List Nat) :
    scan both a b p xs = none ↔ AllCuts both a b p xs := by
  induction xs generalizing p with
  | nil => cases p <;> simp [scan,AllCuts,Good,pendingAt]
  | cons x xs ih =>
    rw [cuts_cons]
    cases h : accept both p (x == b) <;> simp [scan,h,ih]

theorem first_bad (both : Bool) (a b : Nat) (p : Bool) (xs : List Nat) (n : Nat)
    (bad : scan both a b p xs = some n) :
    (∃ left right, xs = left ++ right ∧ left.length = n ∧ ¬ Good both a b p left right) ∧
    ∀ left right, xs = left ++ right → left.length < n → Good both a b p left right := by
  induction xs generalizing p n with
  | nil =>
    cases p with
    | false => simp [scan] at bad
    | true =>
      simp [scan] at bad
      subst n
      exact ⟨⟨[],[],rfl,rfl,by simp [Good,pendingAt]⟩,by simp⟩
  | cons x xs ih =>
    by_cases hit : accept both p (x == b) = true
    · cases e : scan both a b (x == a) xs with
      | none => simp [scan,hit,e] at bad
      | some m =>
        simp [scan,hit,e] at bad
        subst n
        obtain ⟨⟨left,right,eq,len,fault⟩,prior⟩ := ih _ _ e
        refine ⟨⟨x :: left,right,by rw [List.cons_append,eq],by simp [len],fault⟩,?_⟩
        intro pre post same lt
        cases pre with
        | nil =>
          simp only [List.nil_append] at same
          subst post
          exact (head_good _ _ _ _ _ _).mpr hit
        | cons y ys =>
          obtain ⟨rfl,hs⟩ := List.cons.inj same
          exact prior ys post hs (Nat.lt_of_succ_lt_succ lt)
    · simp [scan,hit] at bad
      subst n
      exact ⟨⟨[],x::xs,rfl,rfl,mt (head_good _ _ _ _ _ _).mp hit⟩,by simp⟩

def one : Bool → List Bool → Bool
  | _, [] => true
  | seen, x :: xs => if seen && x then false else one (seen || x) xs

theorem at_most_one (seen : Bool) (xs : List Bool) :
    one seen xs = true ↔ (if seen then 1 else 0) + (xs.filter id).length ≤ 1 := by
  induction xs generalizing seen with
  | nil => cases seen <;> decide
  | cons x xs ih =>
    cases x with
    | false =>
      have e : (false :: xs).filter id = xs.filter id := by simp
      rw [e]
      cases seen <;> exact ih _
    | true =>
      have e : (true :: xs).filter id = true :: xs.filter id := by simp
      rw [e,List.length_cons]
      cases seen with
      | false =>
        change one true xs = true ↔ 0 + ((xs.filter id).length + 1) ≤ 1
        rw [ih]
        change 1 + (xs.filter id).length ≤ 1 ↔ _
        omega
      | true =>
        change false = true ↔ 1 + ((xs.filter id).length + 1) ≤ 1
        constructor
        · intro h
          contradiction
        · intro h
          omega

theorem ordered_controls :
    scan true 1 2 false [1,2,7,1,2] = none ∧
    scan true 1 2 false [1,7,2] = some 1 ∧
    scan true 1 2 false [2] = some 0 ∧
    scan false 1 2 false [2] = none ∧
    scan false 1 2 false [1] = some 1 ∧
    one false [] = true ∧ one false [true,false,true] = false := by decide

end Pairs
