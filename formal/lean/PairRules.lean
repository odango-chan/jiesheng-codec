import Verdict
import Pairs
import ExitInputs

namespace PairRules
open Located Verdict

/- RV-04. A pending left key retains its physical path, including at
   end of list. The first incompatible next key is paid before deciding.
   In the converse-only failure branch the stray right key owns the path. -/
def pairs (r : Site) (both : Bool) (a b : Nat) : Option Site → List (Site × Nat) → Check Unit
  | none,[] => .stop (.ok ())
  | some prev,[] => .stop (.error (.violation r prev none))
  | pending,(i,x) :: xs =>
    .ask i fun _ =>
      if Pairs.accept both pending.isSome (x == b) then
        pairs r both a b (if x == a then some i else none) xs
      else .stop (.error (.violation r (pending.getD i) none))

theorem pass (r : Site) (both : Bool) (a b : Nat)
    (pending : Option Site) (xs : List (Site × Nat)) :
    result (pairs r both a b pending xs) = .ok () ↔
      Pairs.AllCuts both a b pending.isSome (xs.map Prod.snd) := by
  induction xs generalizing pending with
  | nil => cases pending <;> simp [pairs,result,← Pairs.pairing,Pairs.scan]
  | cons x xs ih =>
    obtain ⟨i,x⟩ := x
    rw [List.map_cons,Pairs.cuts_cons]
    cases h : Pairs.accept both pending.isSome (x == b) with
    | false => simp [pairs,result,h]
    | true => cases key : x == a <;> simp [pairs,result,h,key,ih]

theorem inspected (r : Site) (both : Bool) (a b : Nat)
    (pending : Option Site) (xs : List (Site × Nat)) :
    sites (pairs r both a b pending xs) =
      match Pairs.scan both a b pending.isSome (xs.map Prod.snd) with
      | none => xs.map Prod.fst
      | some n => (xs.map Prod.fst).take (n+1) := by
  induction xs generalizing pending with
  | nil => cases pending <;> rfl
  | cons x xs ih =>
    obtain ⟨i,x⟩ := x
    cases h : Pairs.accept both pending.isSome (x == b) with
    | false => simp [pairs,sites,h,Pairs.scan]
    | true =>
      have k := ih (if x == a then some i else none)
      have flag : (if x == a then some i else none).isSome = (x == a) := by
        cases x == a <;> rfl
      rw [flag] at k
      simp only [pairs,sites,List.map_cons,Pairs.scan,h,if_true,k]
      cases Pairs.scan both a b (x == a) (xs.map Prod.snd) <;> rfl

def exclusive (r : Site) : Bool → List (Site × Bool) → Check Unit
  | _,[] => .stop (.ok ())
  | seen,(i,b) :: xs =>
    .ask i fun _ =>
      if seen && b then .stop (.error (.violation r i none))
      else exclusive r (seen || b) xs

theorem at_most (r : Site) (seen : Bool) (xs : List (Site × Bool)) :
    result (exclusive r seen xs) = .ok () ↔
      (if seen then 1 else 0) + ((xs.map Prod.snd).filter id).length ≤ 1 := by
  rw [← Pairs.at_most_one]
  induction xs generalizing seen with
  | nil => simp [exclusive,result,Pairs.one]
  | cons x xs ih =>
    obtain ⟨i,b⟩ := x
    cases seen <;> cases b <;> simp [exclusive,result,Pairs.one,ih]

theorem second (r i : Site) (left right : List (Site × Bool)) (seen : Bool)
    (one : (if seen then 1 else 0) + ((left.map Prod.snd).filter id).length = 1) :
    let p := exclusive r seen (left ++ (i,true) :: right)
    result p = .error (.violation r i none) ∧ sites p = left.map Prod.fst ++ [i] := by
  induction left generalizing seen with
  | nil =>
    cases seen
    · contradiction
    · exact ⟨rfl,rfl⟩
  | cons x xs ih =>
    obtain ⟨j,b⟩ := x
    have allowed : (seen && b) = false := by
      cases seen <;> cases b <;> try rfl
      simp at one <;> omega
    have tail : (if seen || b then 1 else 0) + ((xs.map Prod.snd).filter id).length = 1 := by
      cases seen <;> cases b <;> simp at one ⊢ <;> omega
    obtain ⟨bad,cost⟩ := ih _ tail
    simp [exclusive,result,sites,allowed,bad,cost]

structure Facts where
  key : ExitInputs.Projection → Nat → Option (List (Site × Nat))
  slot : Operands.Binding → Site × Option Bool

def slots (r : Site) : Bool → List (Site × Option Bool) → Check Unit
  | _,[] => .stop (.ok ())
  | seen,(i,b) :: xs => .ask i fun _ =>
    match b with
    | none => .stop (.error (.missing i))
    | some x => if seen && x then .stop (.error (.violation r i none))
      else slots r (seen || x) xs

theorem available (r : Site) (seen : Bool) (xs : List (Site × Bool)) :
    slots r seen (xs.map fun x => (x.1,some x.2)) = exclusive r seen xs := by
  induction xs generalizing seen with
  | nil => rfl
  | cons x xs ih => obtain ⟨i,b⟩ := x; simp [slots,exclusive,ih]

def bind (facts : Facts) (expression : Site → Expressions.Result → Check Unit)
    (r : Site) (b : ExitInputs.Bound) : Check Unit :=
  .ask r fun _ =>
    match b with
    | .predicates p => expression r p
    | .exclusive xs => slots r false (xs.map facts.slot)
    | .ordered mode i a b projection =>
      match facts.key projection i with
      | none => .stop (.error (.missing r))
      | some xs => pairs r (mode == .adjacent) a b none xs

theorem projection (facts : Facts) (expression : Site → Expressions.Result → Check Unit)
    (r : Site) (mode : ExitInputs.KindOf) (i a b : Nat) (view : ExitInputs.Projection)
    (xs : List (Site × Nat)) (known : facts.key view i = some xs) :
    let p := bind facts expression r (.ordered mode i a b view)
    (result p = .ok () ↔ Pairs.AllCuts (mode == .adjacent) a b false (xs.map Prod.snd)) ∧
    sites p = r :: sites (pairs r (mode == .adjacent) a b none xs) := by
  simp only [bind,result,sites,known]
  exact ⟨pass _ _ _ _ _ _,True.intro⟩

def source (n : Nat) : Site := ⟨1,2,3,[4],[n],5,none,some 0,some n⟩

theorem controls :
    let r := source 8
    let xs := [(source 0,1),(source 3,4),(source 7,2)]
    let p := pairs r true 1 2 none xs
    result p = .error (.violation r (source 0) none) ∧
    sites p = [source 0,source 3] ∧
    result (pairs r false 1 2 none [(source 7,2)]) = .ok () ∧
    result (pairs r true 1 2 none [(source 7,2)]) =
      .error (.violation r (source 7) none) ∧
    result (pairs r false 1 2 none [(source 7,1)]) =
      .error (.violation r (source 7) none) ∧
    result (slots r false [(source 0,some true),(source 9,none)]) =
      .error (.missing (source 9)) := ⟨rfl,rfl,rfl,rfl,rfl,rfl⟩

end PairRules
