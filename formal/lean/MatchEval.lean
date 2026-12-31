import MatchReach

namespace MatchEval
open Verdict Located MatchInputs MatchReach ExitTests

/- §4.3.2. Keep the complete list in the mathematical specification
   only. The operational fold carries at most k witnesses. Its errors
   are compared before projecting to counts, including missing values
   in later instances and erroring subexpressions. -/
variable {V : Type}

def allHits (f : Aggregate.Predicate V) : List (Site × V) → Except Fault (List Site)
  | [] => .ok []
  | (i,v) :: xs =>
    (result (f i v)).bind fun hit =>
      (allHits f xs).bind fun rest => .ok (if hit then i :: rest else rest)

theorem first_paths (f : Aggregate.Predicate V) (k : Nat) (xs : List (Site × V))
    (before : List Site) :
    result (Aggregate.collect k f (before.take k) xs) =
      (allHits f xs).bind fun ps => .ok ((before ++ ps).take k) := by
  induction xs generalizing before with
  | nil => simp [Aggregate.collect,result,allHits,Except.bind]
  | cons x xs ih =>
    obtain ⟨i,v⟩ := x
    simp only [Aggregate.collect,result,(sequence _ _).1,allHits]
    cases h : result (f i v) with
    | error => rfl
    | ok yes =>
      cases yes with
      | false =>
        simp only [Except.bind,Bool.false_eq_true,if_false,ih]
        cases allHits f xs <;> rfl
      | true =>
        have next :
            (if (before.take k).length < k then
              result (Aggregate.collect k f (before.take k ++ [i]) xs)
             else result (Aggregate.collect k f (before.take k) xs)) =
              result (Aggregate.collect k f ((before ++ [i]).take k) xs) := by
          rw [← Matches.push_exact]
          unfold Matches.push
          split <;> rfl
        simp only [Except.bind,if_true]
        split
        · rename_i room
          rw [result]
          rw [if_pos room] at next
          rw [next,ih]
          cases allHits f xs <;> simp [Except.bind,List.append_assoc]
        · rename_i full
          rw [if_neg full] at next
          rw [next,ih]
          cases allHits f xs <;> simp [Except.bind,List.append_assoc]

structure Model (V : Type) where
  owner : Site
  root : V
  slots : V → Nat → Downward.Slot V
  predicate : Checked → Aggregate.Predicate V
  ordinary : Vocabulary.Tree → Expressions.Result → Check Bool

def items (m : Model V) (a : Checked) : Check (List (Site × V)) :=
  seq (project m.owner m.slots a.edges ([],m.root)) fun xs =>
    .stop (.ok (xs.map fun x => (location m.owner x.1,x.2)))

def reference (m : Model V) : Facts Fault where
  ordinary t r := result (m.ordinary t r)
  count a := (result (items m a)).bind fun xs =>
    (allHits (m.predicate a) xs).bind fun paths => .ok paths.length

def compare (m : Model V) (t : Threshold) (a : Checked) : Check Bool :=
  seq (items m a) fun xs =>
    seq (Aggregate.collect a.parameter.cap (m.predicate a) [] xs) fun paths =>
      .ask (Aggregate.tag m.owner 3) fun _ => .stop (.ok (test t paths.length))

theorem counted (m : Model V) (t : Threshold) (a : Checked) :
    result (compare m t a) = ((reference m).count a).bind
      (fun x => .ok (test t (min a.parameter.cap x))) := by
  simp only [compare,(sequence _ _).1,reference]
  cases result (items m a) with
  | error => rfl
  | ok xs =>
    have h := first_paths (m.predicate a) a.parameter.cap xs []
    simp only [List.take_nil,List.nil_append] at h
    simp only [Except.bind,h]
    cases allHits (m.predicate a) xs <;> simp [Except.bind,result]

def execute (m : Model V) : Formula → Check Bool
  | .ordinary t r => m.ordinary t r
  | .compare _ t a => compare m t a
  | .neg x => seq (execute m x) fun b => .stop (.ok (!b))
  | .conj x y => seq (execute m x) fun b => if b then execute m y else .stop (.ok false)
  | .disj x y => seq (execute m x) fun b => if b then .stop (.ok true) else execute m y
  | .branch x y z => seq (execute m x) fun b => if b then execute m y else execute m z

theorem evaluation (m : Model V) (f : Formula) :
    result (execute m f) = ExitTests.run (reference m) true f := by
  induction f with
  | ordinary => rfl
  | compare xs t a => exact counted m t a
  | neg x ih =>
    rw [ExitTests.run,execute,(sequence _ _).1,ih] <;> rfl
  | conj x y ix iy =>
    rw [ExitTests.run,execute,(sequence _ _).1,ix]
    cases ExitTests.run (reference m) true x with
    | error => rfl
    | ok b => cases b <;> first | rfl | exact iy
  | disj x y ix iy =>
    rw [ExitTests.run,execute,(sequence _ _).1,ix]
    cases ExitTests.run (reference m) true x with
    | error => rfl
    | ok b => cases b <;> first | rfl | exact iy
  | branch x y z ix iy iz =>
    rw [ExitTests.run,execute,(sequence _ _).1,ix]
    cases ExitTests.run (reference m) true x with
    | error => rfl
    | ok b => cases b <;> first | exact iy | exact iz

theorem accepted (m : Model V) (c : Context) (t : Vocabulary.Tree) (f : Formula)
    (valid : analyzeTest c t = some f) :
    result (execute m f) = ExitTests.run (reference m) false f :=
  (evaluation _ _).trans (ExitTests.accepted _ _ _ _ valid).2

end MatchEval
