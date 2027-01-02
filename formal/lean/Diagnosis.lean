import Funding

namespace Diagnosis
open Funding Budget Prefixes

/- Lower numerical rank wins. The loaded binding supplies a stable
   rule identity at each physical location. The full path is carried
   with the candidate. A tie keeps the earlier evidence. -/
structure Fault where
  priority : Nat
  pos : Nat
  rule : Nat
  path : List Nat
  deriving DecidableEq

def Earlier (x y : Fault) : Prop :=
  x.priority < y.priority ∨ x.priority = y.priority ∧
    (x.pos < y.pos ∨ x.pos = y.pos ∧ x.rule ≤ y.rule)

instance (x y : Fault) : Decidable (Earlier x y) := by unfold Earlier; infer_instance

def best (x y : Fault) := if Earlier x y then x else y

theorem best_pair (x y : Fault) : Earlier (best x y) x ∧ Earlier (best x y) y := by
  unfold best
  split <;> unfold Earlier at * <;> omega

theorem trans {x y z : Fault} (h : Earlier x y) (k : Earlier y z) : Earlier x z := by
  unfold Earlier at *
  omega

def winner (first : Fault) : List Fault → Fault
  | [] => first
  | f :: fs => winner (best first f) fs

theorem minimal (first : Fault) (fs : List Fault) :
    winner first fs ∈ first :: fs ∧ ∀ x ∈ first :: fs, Earlier (winner first fs) x := by
  induction fs generalizing first with
  | nil => simp [winner,Earlier]
  | cons f fs ih =>
    rw [winner]
    obtain ⟨mem,all⟩ := ih (best first f)
    have le := all _ (List.mem_cons_self ..)
    constructor
    · rcases List.mem_cons.mp mem with eq|tail
      · rw [eq]
        unfold best
        split <;> simp
      · exact List.mem_cons_of_mem _ (List.mem_cons_of_mem _ tail)
    · intro x hx
      rcases List.mem_cons.mp hx with eq|rest
      · subst x
        exact trans le (best_pair first f).1
      · rcases List.mem_cons.mp rest with eq|tail
        · subst x
          exact trans le (best_pair first f).2
        · exact all x (List.mem_cons_of_mem _ tail)

inductive Stop where
  | unsafeExtent (site : Nat)
  | protocol (fault : Fault)

structure Inspection where
  event : Event
  start : Nat
  width : Nat
  detect : Unit → List Fault

def fitsAt (bound : Nat) (i : Inspection) :=
  decide (i.start ≤ bound ∧ i.width ≤ bound - i.start)

def inspect (bound : Nat) (first : Fault) : List Inspection → Program Unit Stop
  | [] => .reject (.protocol first)
  | i :: rest =>
    if fitsAt bound i then
      .pay i.event (fun _ => inspect bound (winner first (i.detect ())) rest)
    else .reject (.unsafeExtent i.event.site)

theorem blocked (bound : Nat) (first : Fault) (i : Inspection) (rest : List Inspection)
    (lim : Vector) (s : Book) (bad : bound < i.start + i.width) :
    actual lim s (inspect bound first (i :: rest)) =
      (s,.result (.error (.unsafeExtent i.event.site))) := by
  have no : fitsAt bound i ≠ true := by simp [fitsAt]; omega
  rw [inspect,if_neg no]
  rfl

theorem refused (bound : Nat) (first : Fault) (i : Inspection) (rest : List Inspection)
    (lim : Vector) (s : Book) (d : Dim) (fit : i.start+i.width ≤ bound)
    (no : scan lim (release s i.event) i.event.demand order = some d) :
    actual lim s (inspect bound first (i :: rest)) =
      (release s i.event,.refused i.event.site d) := by
  have ok : fitsAt bound i = true := by simp [fitsAt]; omega
  rw [inspect,if_pos ok,actual,no]

theorem append (first : Fault) (xs ys : List Fault) :
    winner first (xs ++ ys) = winner (winner first xs) ys := by
  induction xs generalizing first with
  | nil => rfl
  | cons x xs ih => exact ih (best first x)

theorem all_safe (bound : Nat) (first : Fault) (xs : List Inspection)
    (fit : ∀ i ∈ xs, i.start+i.width ≤ bound) :
    reference (inspect bound first xs) =
      (xs.map Inspection.event,.error (.protocol
        (winner first (xs.flatMap (fun i => i.detect ()))))) := by
  induction xs generalizing first with
  | nil => rfl
  | cons i rest ih =>
    obtain ⟨inRange,later⟩ := List.forall_mem_cons.mp fit
    have ok : fitsAt bound i = true := by simp [fitsAt]; omega
    rw [inspect,if_pos ok,reference,ih _ later,List.flatMap_cons,append]
    rfl

theorem decision (bound : Nat) (first : Fault) (xs : List Inspection)
    (fit : ∀ i ∈ xs, i.start+i.width ≤ bound) (lim : Vector) (s : Book)
    (funds : ∀ d, required s (xs.map Inspection.event) d ≤ lim d) :
    ∃ f, actual lim s (inspect bound first xs) =
        (finish s (xs.map Inspection.event),.result (.error (.protocol f))) ∧
      f ∈ first :: xs.flatMap (fun i => i.detect ()) ∧
      ∀ x ∈ first :: xs.flatMap (fun i => i.detect ()), Earlier f x := by
  refine ⟨_,?_,minimal first _⟩
  rw [result_iff,all_safe bound first xs fit]
  exact ⟨funds,rfl,rfl⟩

theorem controls :
    let a : Fault := ⟨2,0,1,[3]⟩
    let b : Fault := ⟨1,8,5,[4]⟩
    let c : Fault := ⟨1,8,2,[7]⟩
    winner a [b,c] = c ∧ winner a [b,{b with pos := 7}] = {b with pos := 7} ∧
      winner b [{b with path := [9]}] = b := by decide

end Diagnosis
