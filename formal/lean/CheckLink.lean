import BoundChecks
import BoundExit

namespace CheckLink
open BoundChecks

/- The loaded CHECK list is independent of the actual facts. Its
   scalar projection and direction must be legal before an exit can
   run. Connect each annotated binding to the operational list. -/
variable {V : Type}

def execute (s : Snapshot V) (e : ProofBind.Env V) (send : Bool)
    (pair : ExitInputs.Rule × CheckPlans.Binding) : C2Gate.Rule :=
  match pair.2 with
  | .test f => ProofBind.rule e send pair.1.id f
  | .exclusive bs => applyRule s send e.ctx.source e.whereAt pair.1 (.exclusive bs)
  | .ordered m i _ x y p => applyRule s send e.ctx.source e.whereAt pair.1 (.ordered m i x y p)

theorem same (s : Snapshot V) (e : ProofBind.Env V) (cols : Nat → List Nat)
    (send : Bool) (r : ExitInputs.Rule) (b : CheckPlans.Binding)
    (checked : CheckPlans.compile ⟨e.ctx,cols⟩ send r = some b) :
    ProofBind.compile (program s e) send r = some (execute s e send (r,b)) := by
  rw [CheckPlans.compile] at checked
  rw [ProofBind.compile]
  split at checked
  · rename_i mode
    rw [if_pos mode]
    split at checked
    · rename_i t shape slots left right phys
      obtain ⟨f,h,rfl⟩ := Option.map_eq_some_iff.mp checked
      simp only [shape,slots,left,right,phys,program,h,Option.map_some,execute] <;> rfl
    · contradiction
  · rename_i mode
    rw [if_neg mode]
    obtain ⟨z,h,ok⟩ := Option.bind_eq_some_iff.mp checked
    change ExitInputs.bind e.ctx.source e.ctx.depth send r = some z at h
    simp only [program,BoundChecks.bind,h,Option.map_some]
    cases z with
    | predicates => contradiction
    | exclusive =>
      obtain rfl := Option.some.inj ok
      rfl
    | ordered =>
      rw [CheckPlans.nonTest] at ok
      split at ok
      · split at ok
        · obtain rfl := Option.some.inj ok
          rfl
        · contradiction
      · contradiction

theorem linked (s : Snapshot V) (e : ProofBind.Env V) (cols : Nat → List Nat)
    (send : Bool) (ts : List Vocabulary.Tree) (p : CheckPlans.Plan)
    (checked : CheckPlans.build ⟨e.ctx,cols⟩ send ts = some p) :
    ProofBind.load (program s e) send ts = some (p.map (execute s e send)) := by
  obtain ⟨rs,h,ids,layout,each⟩ := (CheckPlans.plan_exact _ _ _ _).mp checked
  apply (ProofBind.selected _ _ _ _).mpr
  refine ⟨rs,h,ids,?_⟩
  rw [← layout]
  clear checked layout
  induction p with
  | nil => rfl
  | cons x xs ih =>
    obtain ⟨r,b⟩ := x
    obtain ⟨first,rest⟩ := List.forall_mem_cons.mp each
    simp [same s e cols send r b first,ih rest]

end CheckLink
