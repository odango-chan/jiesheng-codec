import ObjectSets
import BoundRows

namespace ObjectAdmission
open ObjectSets RowOptions Vocabulary ObjectRows BoundRows Inverse

/- A2/REL-P1 interface. A source row is lowered to one ObjectRows rule
   once its masked test columns, static owner/frame, action edge and
   payload acceptance are fixed. The test columns are not invented:
   they are the checked result of TableKeys.ordinary. -/
structure RowSpec (ws : List Nat) (X : Type) where
  row : RowOptions.Row
  tests : List ObjectRows.Test
  testExact : TableKeys.ordinary ws row.key row.mask = some tests
  owner : List Nat
  frame : Option Nat
  edge : Inverse.Edge
  accepts : X → Prop

variable {X : Type} {ws : List Nat}

theorem mask_fits_columns {ws ks ms : List Nat} {ts : List ObjectRows.Test}
    (h : TableKeys.Columns ws ks ms ts) : ObjectRows.MaskFits ws ts := by
  induction h with
  | nil => trivial
  | next lo hi hk hm masked tail ih => exact ⟨hm,masked,ih⟩

theorem mask_fits_ordinary {key masks : List Nat} {ts : List ObjectRows.Test}
    (h : TableKeys.ordinary ws key masks = some ts) : ObjectRows.MaskFits ws ts := by
  unfold TableKeys.ordinary at h
  split at h
  · exact mask_fits_columns ((TableKeys.exact_columns _ _ _ _).mp h)
  · contradiction

def compileFrom : Nat → List (RowSpec ws X) → List (ObjectRows.Rule X)
  | _, [] => []
  | i, s :: ss =>
      ⟨s.tests,⟨i,s.owner,s.frame,s.edge,s.accepts⟩⟩ :: compileFrom (i+1) ss

def compile (specs : List (RowSpec ws X)) : List (ObjectRows.Rule X) :=
  compileFrom 0 specs

theorem compileFrom_ids_mem {specs : List (RowSpec ws X)} {i j : Nat}
    (h : j ∈ (compileFrom i specs).map (fun r => r.entry.id)) : i ≤ j := by
  induction specs generalizing i with
  | nil => simp [compileFrom] at h
  | cons s ss ih =>
    simp only [compileFrom,List.map_cons,List.mem_cons] at h
    rcases h with rfl | h
    · omega
    · have := ih (i := i+1) h
      omega

theorem compileFrom_ids_nodup (specs : List (RowSpec ws X)) (i : Nat) :
    ((compileFrom i specs).map (fun r => r.entry.id)).Nodup := by
  induction specs generalizing i with
  | nil => simp [compileFrom]
  | cons s ss ih =>
    simp only [compileFrom,List.map_cons,List.nodup_cons]
    constructor
    · intro mem
      have ge := compileFrom_ids_mem (specs := ss) (i := i+1) mem
      omega
    · exact ih (i+1)

theorem compile_ids_nodup (specs : List (RowSpec ws X)) :
    ((compile specs).map (fun r => r.entry.id)).Nodup := by
  simpa [compile] using compileFrom_ids_nodup specs 0

theorem compileFrom_mem {specs : List (RowSpec ws X)} {i : Nat}
    {r : ObjectRows.Rule X} (h : r ∈ compileFrom i specs) :
    ∃ s ∈ specs, r.tests = s.tests ∧ r.entry.edge = s.edge := by
  induction specs generalizing i with
  | nil => simp [compileFrom] at h
  | cons s ss ih =>
    simp only [compileFrom,List.mem_cons] at h
    rcases h with rfl | h
    · exact ⟨s,by simp,rfl,rfl⟩
    · obtain ⟨t,ht,htests,hedge⟩ := ih (i := i+1) h
      exact ⟨t,by simp [ht],htests,hedge⟩

theorem compiled_send_admitted (specs : List (RowSpec ws X))
    (dom : List ObjectRows.Key) (arm : Inverse.Arm)
    (evidence : ObjectRows.Key → Bool)
    (hDom : ObjectRows.DomainSound ws dom)
    (hEv : ObjectRows.EvidenceSound ws evidence)
    (hEdge : ∀ s ∈ specs, s.edge.action = .value arm ∧ s.edge.writable = true) :
    ObjectRows.SendAdmitted ws (compile specs) none dom arm evidence := by
  have hRows : ObjectRows.RowsFits ws (compile specs) := by
    intro r hr
    obtain ⟨s,hs,htests,_⟩ := compileFrom_mem (i := 0) hr
    rw [htests]
    exact mask_fits_ordinary s.testExact
  have hIds : ObjectRows.IdsDistinct (compile specs) none := by
    refine ⟨compile_ids_nodup specs,?_⟩
    intro r hr e he
    contradiction
  have hArm : ObjectRows.ArmBound (compile specs) none arm := by
    constructor
    · intro r hr
      obtain ⟨s,hs,_,hedge⟩ := compileFrom_mem (i := 0) hr
      rw [hedge]
      exact (hEdge s hs).1
    · intro e he
      contradiction
  have hWrite : ObjectRows.WritableRows (compile specs) none := by
    constructor
    · intro r hr
      obtain ⟨s,hs,_,hedge⟩ := compileFrom_mem (i := 0) hr
      rw [hedge]
      exact (hEdge s hs).2
    · intro e he
      contradiction
  exact ⟨⟨hRows,hIds,hDom,hEv,hArm⟩,hWrite⟩

theorem compiled_evaluation_contract (specs : List (RowSpec ws X))
    (dom : List ObjectRows.Key) (arm : Inverse.Arm)
    (evidence : ObjectRows.Key → Bool)
    (hDom : ObjectRows.DomainSound ws dom)
    (hEv : ObjectRows.EvidenceSound ws evidence)
    (hEdge : ∀ s ∈ specs, s.edge.action = .value arm ∧ s.edge.writable = true)
    (child : ObjectRows.Entry X → X → Bool) (s : BoundRows.Instance X)
    (body : ∀ e x, child e x = true ↔ e.accepts x)
    (supplied : BoundRows.Supplied dom evidence s) :
    BoundRows.evaluate ws (compile specs) none child s = true ↔
      s.bodies s.whereAt = none ∨
      ∃ k x e, s.bodies s.whereAt = some x ∧ s.keys s.whereAt = some k ∧
        ObjectRows.within ws k = true ∧
        ObjectRows.lookup ws (compile specs) none (some k) = .chosen e ∧
          ObjectRows.Payload x e := by
  exact (BoundRows.admitted_execution_contract ws (compile specs) none dom arm evidence
    (compiled_send_admitted specs dom arm evidence hDom hEv hEdge)
    child s body supplied).2.2.1

end ObjectAdmission
