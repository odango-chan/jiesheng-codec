import C2Evidence

namespace C2Members
open Budget CallWire C2Evidence

/- Bind exit checks to the staged message, including earlier children
   with no exported facts. The realization below is a proof index.
   Validation consumes the actual preceding answer exactly once. -/
abbrev Rule := List Value → C2Gate.Rule

def bind (rs : List Rule) (vs : List Value) : List C2Gate.Rule :=
  rs.map (fun r => r vs)

def members : Output → List Value
  | .fail .. => []
  | .ok _ _ _ vs => vs

def before (owner : Located.Site) (parts : List C2Scope.Child) (tail : C2Scope.Policy) :=
  C2Node.Term.pair (.gate (.enter owner))
    (.pair (C2Scope.children parts) (C2Scope.finish owner tail))

def check (lim : Vector) (rs : List Rule) (x : Output) : Output :=
  match x with
  | .fail .. => x
  | .ok t xs hs vs => append xs hs vs (gate lim (.checks (bind rs vs)) t)

def scope (lim : Vector) (dir : Coverage.Direction) (owner : Located.Site)
    (parts : List C2Scope.Child) (tail : C2Scope.Policy) (rs : List Rule) (s : StateAt) :=
  check lim rs (run lim dir (before owner parts tail) s)

def realized (lim : Vector) (dir : Coverage.Direction) (owner : Located.Site)
    (parts : List C2Scope.Child) (tail : C2Scope.Policy) (rs : List Rule) (s : StateAt) :=
  C2Scope.scope owner parts tail (bind rs (members (run lim dir (before owner parts tail) s)))

theorem associate (x : Output) (f g : StateAt → Output) :
    follow (follow x f) g = follow x (fun u => follow (f u) g) := by
  cases x with
  | fail => rfl
  | ok u xs hs vs =>
    simp only [follow]
    cases f u with
    | fail => rfl
    | ok t ys ks ws =>
      simp only [append]
      cases g t <;> simp [List.append_assoc]

theorem real (lim : Vector) (dir : Coverage.Direction) (i : Located.Site)
    (parts : List C2Scope.Child) (tail : C2Scope.Policy) (rs : List Rule) (s : StateAt) :
    scope lim dir i parts tail rs s = run lim dir (realized lim dir i parts tail rs s) s := by
  have eq (x : Output) :
      check lim rs x = follow x (gate lim (.checks (bind rs (members x)))) := by
    cases x <;> rfl
  rw [scope,eq]
  simp only [realized,before,C2Scope.scope,run,associate]

def observed (lim : Vector) (dir : Coverage.Direction) (k : Nat) (i : Located.Site)
    (parts : List C2Scope.Child) (tail : C2Scope.Policy) (rs : List Rule) (s : StateAt) :=
  match scan lim s.book (CallFunds.tariff k) order with
  | some d => Output.fail (CallStack.freeze s (.denied s.pos d)) s.book [] [] none
  | none => finish s (scope lim dir i parts tail rs (CallFunds.prepare s k))

theorem exact_run (lim : Vector) (dir : Coverage.Direction) (k : Nat) (i : Located.Site)
    (parts : List C2Scope.Child) (tail : C2Scope.Policy) (rs : List Rule) (s : StateAt) :
    observed lim dir k i parts tail rs s =
      C2Evidence.observed lim dir k (realized lim dir i parts tail rs (CallFunds.prepare s k)) s := by
  rw [observed,C2Evidence.observed,real]
  cases scan lim s.book (CallFunds.tariff k) order <;> rfl

theorem compatible (lim : Vector) (dir : Coverage.Direction) (k : Nat) (i : Located.Site)
    (parts : List C2Scope.Child) (tail : C2Scope.Policy) (rs : List Rule) (s : StateAt) :
    erase (observed lim dir k i parts tail rs s) =
      C2Node.observed lim dir k (realized lim dir i parts tail rs (CallFunds.prepare s k)) s := by
  rw [exact_run,projection]

theorem inspect (lim : Vector) (rs : List Rule) (t : StateAt) (xs : Log)
    (hs : Hits) (vs : List Value) :
    let observedExit := Verdict.ordered (rs.map fun (r : Rule) => r vs (C2Gate.facts t))
    check lim rs (.ok t xs hs vs) =
      append xs hs vs (let z := Located.run lim t.book (Verdict.lower observedExit); leaf (fun _ => []) (some z.2) (CallStack.stamp t (C2Gate.report t z.1 z.2),[])) := by
  simp only [check,gate,C2Gate.plan,bind,List.map_map,Function.comp_def]

end C2Members
