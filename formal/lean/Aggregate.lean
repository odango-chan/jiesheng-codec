import Verdict
import Witnesses

namespace Aggregate
open Verdict Located

/- FM-P3, IR-P4, CL-P3. A fresh accumulator for one completed
   projection. Supply predicate operations with their own sites.
   Fixed witness capacity is reserved by the enclosing owner. Every
   retained witness costs a step. A full accumulator still executes
   later tests and propagates unavailable dependencies. -/
variable {V : Type}

abbrev Predicate (V : Type) := Site → V → Check Bool

def tag (s : Site) (op : Nat) := {s with operation := op}

def collect (k : Nat) (test : Predicate V) : List Site → List (Site × V) → Check (List Site)
  | acc,[] => .stop (.ok acc)
  | acc,(p,x) :: xs => .ask (tag p 1) fun _ =>
    seq (test p x) fun yes =>
      if yes then
        if acc.length < k then .ask (tag p 2) fun _ => collect k test (acc ++ [p]) xs
        else collect k test acc xs
      else collect k test acc xs

def Total (test : Predicate V) (f : V → Bool) (xs : List (Site × V)) :=
  ∀ x ∈ xs, result (test x.1 x.2) = .ok (f x.2)

def work (test : Predicate V) : List (Site × V) → Nat
  | [] => 0
  | (p,x) :: xs => 1 + (sites (test p x)).length + work test xs

theorem fold (k : Nat) (test : Predicate V) (f : V → Bool)
    (acc : List Site) (xs : List (Site × V)) (defined : Total test f xs) :
    let p := collect k test acc xs
    result p = .ok (Matches.scan k f acc xs) ∧
    (sites p).length + acc.length = work test xs + (Matches.scan k f acc xs).length := by
  induction xs generalizing acc with
  | nil => exact ⟨rfl,by simp [collect,sites,work,Matches.scan]⟩
  | cons x xs ih =>
    obtain ⟨p,x⟩ := x
    obtain ⟨known,more⟩ := List.forall_mem_cons.mp defined
    change result (test p x) = .ok (f x) at known
    obtain ⟨same,cost⟩ := ih acc more
    simp only [collect,result,sites,(sequence _ _).1,(sequence _ _).2,known,Except.bind,
      Matches.scan,work,List.length_cons,List.length_append]
    cases h : f x with
    | false =>
      simp [same]
      omega
    | true =>
      by_cases room : acc.length < k
      · obtain ⟨next,n⟩ := ih (acc ++ [p]) more
        simp [room,Matches.push,result,sites,next]
        simp only [List.length_append,List.length_cons,List.length_nil] at n
        omega
      · simp [room,Matches.push,same]
        omega

theorem exact_count (k : Nat) (test : Predicate V) (f : V → Bool) (xs : List (Site × V))
    (defined : Total test f xs) :
    let p := collect k test [] xs
    result p = .ok ((Matches.hits f xs).take k) ∧
    (sites p).length = work test xs + min k (Matches.hits f xs).length ∧
    xs.length ≤ (sites p).length := by
  obtain ⟨eq,cost⟩ := fold k test f [] xs defined
  rw [Matches.first_paths] at eq cost
  simp only [List.length_nil,Nat.add_zero,List.length_take] at cost
  have le : ∀ ys : List (Site × V), ys.length ≤ work test ys := by
    intro ys
    induction ys with
    | nil => exact Nat.le_refl _
    | cons y ys ih =>
      obtain ⟨q,v⟩ := y
      rw [List.length_cons,work]
      omega
  exact ⟨eq,cost,Nat.le_trans (le xs) (by rw [cost]; omega)⟩

theorem dependency (k : Nat) (test : Predicate V) (acc : List Site)
    (pre post : List (Site × V)) (p : Site) (x : V) (d : Fault)
    (ready : ∀ y ∈ pre, ∃ b, result (test y.1 y.2) = .ok b)
    (bad : result (test p x) = .error d) :
    result (collect k test acc (pre ++ (p,x) :: post)) = .error d := by
  induction pre generalizing acc with
  | nil => simp [collect,result,(sequence _ _).1,bad,Except.bind]
  | cons y ys ih =>
    obtain ⟨i,v⟩ := y
    obtain ⟨⟨b,h⟩,tail⟩ := List.forall_mem_cons.mp ready
    change result (test i v) = .ok b at h
    cases b <;> by_cases room : acc.length < k <;>
      simp [collect,result,(sequence _ _).1,h,Except.bind,room,ih _ tail]

def upper (r : Site) (m : Nat) (test : Predicate V) (xs : List (Site × V)) : Check Unit :=
  .ask r fun _ => seq (collect (m+1) test [] xs) fun paths =>
    .ask (tag r 3) fun _ =>
      match paths[m]? with
      | none => .stop (.ok ())
      | some p => .stop (.error (.violation r p none))

theorem threshold (r : Site) (m : Nat) (test : Predicate V) (f : V → Bool) (xs : List (Site × V))
    (defined : Total test f xs) :
    let p := upper r m test xs
    (result p = .ok () ↔ (Matches.hits f xs).length ≤ m) ∧
    (∀ i, (Matches.hits f xs)[m]? = some i →
      result p = .error (.violation r i none)) ∧
    (sites p).length = 2 + work test xs + min (m+1) (Matches.hits f xs).length := by
  obtain ⟨eq,cost,_⟩ := exact_count (m+1) test f xs defined
  simp only [upper,result,sites,(sequence _ _).1,(sequence _ _).2,eq,Except.bind,
    List.getElem?_take,Nat.lt_succ_self,if_true,List.length_cons,List.length_append]
  cases h : (Matches.hits f xs)[m]? with
  | none =>
    have le := List.getElem?_eq_none_iff.mp h
    simp [result,sites,le]
    omega
  | some i =>
    obtain ⟨lt,_⟩ := List.getElem?_eq_some_iff.mp h
    simp [result,sites]
    omega

structure Value where
  branch : Nat
  scalar : Option Nat

def guarded (chosen n : Nat) : Predicate Value := fun p x =>
  .ask (tag p 4) fun _ =>
    if x.branch = chosen then
      .ask (tag p 5) fun _ =>
        match x.scalar with
        | none => .stop (.error (.missing p))
        | some y => .ask (tag p 6) (fun _ => .stop (.ok (y == n)))
    else .stop (.ok false)

theorem active (p : Site) (chosen n y : Nat) :
    result (guarded chosen n p ⟨chosen,some y⟩) = .ok (y == n) ∧
    sites (guarded chosen n p ⟨chosen,some y⟩) = [tag p 4,tag p 5,tag p 6] ∧
    result (guarded chosen n p ⟨chosen,none⟩) = .error (.missing p) := by
  simp [guarded,result,sites]

theorem inactive (p : Site) (chosen other n : Nat) (no : other ≠ chosen) :
    result (guarded chosen n p ⟨other,none⟩) = .ok false ∧
    sites (guarded chosen n p ⟨other,none⟩) = [tag p 4] := by
  simp [guarded,no,result,sites]

theorem late (r p q : Site) :
    let xs := [(p,Value.mk 1 (some 0)),(q,Value.mk 1 none)]
    result (upper r 0 (guarded 1 0) xs) = .error (.missing q) ∧
    sites (upper r 0 (guarded 1 0) xs) =
      [r,tag p 1,tag p 4,tag p 5,tag p 6,tag p 2,tag q 1,tag q 4,tag q 5] := ⟨rfl,rfl⟩

end Aggregate
