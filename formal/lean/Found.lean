import Reached

namespace Found
open Verdict Located ExitTests MatchInputs Reached

/- Carry the evidence that explains each Boolean through negation
   and short-circuit composition. For two existence tests on the
   same downward field path, the first differing repetition ordinal
   orders the witnesses, even at equal physical positions. -/
structure Answer where
  truth : Bool
  first : Option Site
  both : Option (Site × Site)

def plain (b : Bool) : Answer := ⟨b,none,none⟩

def compare (t : Threshold) (xs : List Site) : Answer :=
  let i := match t with
    | .below n => n-1
    | .above n => n
    | .equal n => if xs.length = n then n-1 else n
  ⟨test t xs.length,xs[i]?,none⟩

def earlier : List Nat → List Nat → Bool
  | [],_ => true
  | _ :: _,[] => false
  | i :: xs,j :: ys => if i = j then earlier xs ys else decide (i < j)

theorem ordinal (pre xs ys : List Nat) (i j : Nat) (lt : i < j) :
    earlier (pre ++ i :: xs) (pre ++ j :: ys) = true ∧
    earlier (pre ++ j :: ys) (pre ++ i :: xs) = false := by
  induction pre with
  | nil => simp [earlier,Nat.ne_of_lt lt,Nat.ne_of_gt lt,lt,Nat.not_lt_of_ge (Nat.le_of_lt lt)]
  | cons x rest ih => simpa [earlier] using ih

def later (p q : Site) := if earlier p.path q.path then q else p

def combine (a b : Answer) : Answer :=
  if a.truth = b.truth then
    match a.first,b.first with
    | some p,some q => ⟨b.truth,some (later p q),some (p,q)⟩
    | _,_ => b
  else b

theorem truth (a b : Answer) : (combine a b).truth = b.truth := by
  unfold combine
  split
  · split <;> rfl
  · rfl

def verdict (i : Site) (a : Answer) : Check Unit :=
  if a.truth then .stop (.ok ())
  else .stop (.error (.violation i (a.first.getD i) a.both))

variable {V : Type}

def evaluate (a : Input V) : Formula → Check Answer
  | .ordinary t r => seq (a.model.ordinary t r) fun b => .stop (.ok (plain b))
  | .compare _ t m =>
    seq (witnesses a m) fun ps =>
      .ask (Aggregate.tag a.model.owner 3) fun _ => .stop (.ok (compare t ps))
  | .neg f => seq (evaluate a f) fun b => .stop (.ok {b with truth := !b.truth})
  | .conj x y => seq (evaluate a x) fun b =>
    if b.truth then seq (evaluate a y) fun c => .stop (.ok (combine b c))
    else .stop (.ok b)
  | .disj x y => seq (evaluate a x) fun b =>
    if b.truth then .stop (.ok b)
    else seq (evaluate a y) fun c => .stop (.ok (combine b c))
  | .branch x y z => seq (evaluate a x) fun b =>
    if b.truth then evaluate a y else evaluate a z

def assertion (i : Site) (a : Input V) (f : Formula) : Check Unit :=
  .ask i fun _ => seq (evaluate a f) (verdict i)

def mathematical (a : Input V) (spec : Spec V) : Facts Fault where
  ordinary := spec.ordinary
  count m := (reference a spec m).bind fun xs => .ok xs.length

def forget : Except Fault Answer → Except Fault Bool
  | .ok x => .ok x.truth
  | .error d => .error d

theorem exact_result (a : Input V) (spec : Spec V) (ok : Correct a spec) (f : Formula) :
    forget (result (evaluate a f)) = ExitTests.run (mathematical a spec) true f := by
  induction f with
  | ordinary t r =>
    rw [ExitTests.run,evaluate,(sequence _ _).1,ok.1]
    simp only [mathematical]
    cases spec.ordinary t r <;> rfl
  | compare xs t m =>
    rw [ExitTests.run,evaluate,(sequence _ _).1,retained a spec ok]
    simp only [mathematical]
    cases reference a spec m with
    | error => rfl
    | ok ps =>
      change (Except.ok (test t (ps.take m.parameter.cap).length) : Except Fault Bool) =
        Except.ok (test t (min m.parameter.cap ps.length))
      rw [List.length_take]
  | neg x ih =>
    rw [ExitTests.run,evaluate,(sequence _ _).1,← ih]
    cases result (evaluate a x) <;> rfl
  | conj x y ix iy =>
    rw [ExitTests.run,evaluate,(sequence _ _).1,← ix,← iy]
    cases result (evaluate a x) with
    | error => rfl
    | ok b =>
      cases b with
      | mk bit p q =>
        cases bit with
        | false => rfl
        | true =>
          simp only [Except.bind,if_true,(sequence _ _).1]
          cases result (evaluate a y) with
          | error => rfl
          | ok c => exact congrArg Except.ok (truth ⟨true,p,q⟩ c)
  | disj x y ix iy =>
    rw [ExitTests.run,evaluate,(sequence _ _).1,← ix,← iy]
    cases result (evaluate a x) with
    | error => rfl
    | ok b =>
      cases b with
      | mk bit p q =>
        cases bit with
        | true => rfl
        | false =>
          simp only [Except.bind,Bool.false_eq_true,if_false,(sequence _ _).1]
          cases result (evaluate a y) with
          | error => rfl
          | ok c => exact congrArg Except.ok (truth ⟨false,p,q⟩ c)
  | branch x y z ix iy iz =>
    rw [ExitTests.run,evaluate,(sequence _ _).1,← ix,← iy,← iz]
    cases result (evaluate a x) with
    | error => rfl
    | ok b => obtain ⟨b,p,q⟩ := b; cases b <;> rfl

theorem approved (i : Site) (a : Input V) (spec : Spec V) (ok : Correct a spec)
    (ctx : Context) (t : Vocabulary.Tree) (f : Formula)
    (accepted : analyzeTest ctx t = some f) :
    result (assertion i a f) = .ok () ↔
      ExitTests.run (mathematical a spec) false f = .ok true := by
  rw [← (ExitTests.accepted ctx (mathematical a spec) t f accepted).2,
    ← exact_result a spec ok f,assertion,result,(sequence _ _).1]
  cases result (evaluate a f) with
  | error => simp [Except.bind,forget]
  | ok b =>
    obtain ⟨b,p,q⟩ := b
    cases b <;> simp [Except.bind,verdict,result,forget]

end Found
