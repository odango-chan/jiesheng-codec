import Evidence
import KeySpace
import Dispatch

namespace Completions
open ObjectRows

/- RP-P4, AV-P4, DC-P3. A decision can be moved to an earlier
   observation boundary exactly when every reachable continuation
   makes the same observation. The first result applies to infinite
   domains as well. It is an existence statement only. -/
variable {World Obs Target : Type}

def Determines (valid : World → Prop) (observe : World → Obs) (goal : World → Target) :=
  ∀ x y, valid x → valid y → observe x = observe y → goal x = goal y

theorem factor (valid : World → Prop) (observe : World → Obs) (goal : World → Target) :
    Determines valid observe goal ↔
      ∃ early : Obs → Option Target, ∀ x, valid x → early (observe x) = some (goal x) := by
  classical
  constructor
  · intro agree
    let existsAt := fun o => ∃ w, valid w ∧ observe w = o
    refine ⟨fun o => if h : existsAt o then some (goal (Classical.choose h)) else none,?_⟩
    intro x hx
    have hit : existsAt (observe x) := ⟨x,hx,rfl⟩
    dsimp only
    rw [dif_pos hit]
    obtain ⟨ok,eq⟩ := Classical.choose_spec hit
    exact congrArg some (agree _ _ ok hx eq)
  · rintro ⟨early,exec⟩ x y hx hy eq
    exact Option.some.inj ((exec x hx).symm.trans ((congrArg early eq).trans (exec y hy)))

theorem blocks (valid : World → Prop) (observe : World → Obs) (goal : World → Target)
    (x y : World) (hx : valid x) (hy : valid y) (same : observe x = observe y)
    (diff : goal x ≠ goal y) :
    ¬ ∃ early : Obs → Option Target, ∀ z, valid z → early (observe z) = some (goal z) :=
  fun h => diff ((factor _ _ _).mpr h x y hx hy same)

variable [DecidableEq Target]

def resolve (view : World → Target) : List World → Option Target
  | [] => none
  | x :: xs => if xs.all fun y => decide (view y = view x) then some (view x) else none

theorem uniform (view : World → Target) (xs : List World) (t : Target) :
    resolve view xs = some t ↔ xs ≠ [] ∧ ∀ x ∈ xs, view x = t := by
  cases xs with
  | nil => simp [resolve]
  | cons x xs =>
    constructor
    · intro ok
      rw [resolve] at ok
      split at ok
      · rename_i all
        obtain rfl := Option.some.inj ok
        simpa [List.all_eq_true] using all
      · contradiction
    · rintro ⟨_,ok⟩
      obtain ⟨first,rest⟩ := List.forall_mem_cons.mp ok
      rw [resolve,if_pos _,first]
      exact List.all_eq_true.mpr fun y hy => decide_eq_true ((rest y hy).trans first.symm)

theorem ambiguous (view : World → Target) (xs : List World) (x y : World)
    (hx : x ∈ xs) (hy : y ∈ xs) (diff : view x ≠ view y) :
    resolve view xs = none := by
  cases h : resolve view xs with
  | none => rfl
  | some t =>
    have all := ((uniform view xs t).mp h).2
    exact False.elim (diff ((all x hx).trans (all y hy).symm))

/- Supplied columns constrain a complete Load-time domain. A hole
   never means zero. Runtime key acquisition must still complete
   before a row event, even on a constant projection. -/
abbrev PartialKey := List (Option Nat)

def agrees : PartialKey → Key → Bool
  | [],[] => true
  | x :: xs,k :: ks => decide (x = none ∨ x = some k) && agrees xs ks
  | _,_ => false

def feasible (ws : List Nat) (staticOK : Key → Bool) (p : PartialKey) :=
  (KeySpace.domain ws).filter (fun k => staticOK k && agrees p k)

theorem member (ws : List Nat) (staticOK : Key → Bool) (p : PartialKey) (k : Key) :
    k ∈ feasible ws staticOK p ↔
    within ws k = true ∧ staticOK k = true ∧ agrees p k = true := by
  simp [feasible,KeySpace.covers]

inductive DecisionAt where
  | malformed
  | unavailable
  | missing
  | chosen (id : Nat) (owner : List Nat) (frame : Option Nat) (e : Inverse.Edge)
  deriving DecidableEq

variable {X : Type}

def outcome : Answer X → DecisionAt
  | .malformed => .malformed
  | .unavailable => .unavailable
  | .miss => .missing
  | .chosen e => .chosen e.id e.owner e.frame e.edge

def schedule (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X)) (k : Key) :=
  (Decision.visits k (rs.map compile),outcome (lookup ws rs fb (some k)))

theorem unanimous (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (staticOK : Key → Bool) (p : PartialKey) (t : List Nat × DecisionAt) :
    resolve (schedule ws rs fb) (feasible ws staticOK p) = some t ↔
    feasible ws staticOK p ≠ [] ∧
      ∀ k, within ws k = true → staticOK k = true → agrees p k = true →
        schedule ws rs fb k = t := by
  simp only [uniform,member,and_imp]

theorem unavailable (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (lim : Budget.Vector) (b : Budget.Book) :
    outcome (lookup ws rs fb none) = .unavailable ∧
    Funding.actual lim b (Dispatch.decideAt ws rs fb (.error .unavailable)) =
      (b,.result (.error .unavailable)) := ⟨rfl,rfl⟩

theorem controls :
    let rows := [row 1 0 0,row 2 0 1]
    let all := fun _ : Key => true
    resolve (schedule [1,1] rows none) (feasible [1,1] all [some 0,none]) = none ∧
    resolve (schedule [1,1] rows none) (feasible [1,1] all [some 0,some 1]) =
      some (schedule [1,1] rows none [0,1]) ∧
    resolve (schedule [1,1] rows none) (feasible [1,1] all [some 2,none]) = none ∧
    schedule [1,1] rows none [1,0] = ([1,2],.missing) :=
  ⟨rfl,rfl,rfl,rfl⟩

end Completions
