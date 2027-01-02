import ObjectSets
import BoundRows
import OneChoice
import CallPaths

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

theorem compileFrom_lookup {specs : List (RowSpec ws X)} {i j : Nat}
    {r : ObjectRows.Rule X} (h : (compileFrom i specs)[j]? = some r) :
    ∃ s, specs[j]? = some s ∧ r.entry.id = i + j ∧ r.tests = s.tests ∧
      r.entry.owner = s.owner ∧ r.entry.frame = s.frame ∧
      r.entry.edge = s.edge ∧ r.entry.accepts = s.accepts := by
  induction specs generalizing i j with
  | nil => simp [compileFrom] at h
  | cons s ss ih =>
    cases j with
    | zero =>
        simp only [compileFrom,List.getElem?_cons_zero,Option.some.injEq] at h
        subst r
        exact ⟨s,rfl,by simp,rfl,rfl,rfl,rfl,rfl⟩
    | succ j =>
        simp only [compileFrom,List.getElem?_cons_succ] at h
        obtain ⟨t,ht,hid,htests,howner,hframe,hedge,haccept⟩ :=
          ih (i := i+1) (j := j) h
        refine ⟨t,?_,?_,htests,howner,hframe,hedge,haccept⟩
        · simpa using ht
        · rw [hid]
          omega

theorem compile_lookup {specs : List (RowSpec ws X)} {j : Nat} {r : ObjectRows.Rule X}
    (h : (compile specs)[j]? = some r) :
    ∃ s, specs[j]? = some s ∧ r.entry.id = j ∧ r.tests = s.tests ∧
      r.entry.owner = s.owner ∧ r.entry.frame = s.frame ∧
      r.entry.edge = s.edge ∧ r.entry.accepts = s.accepts := by
  simpa [compile] using compileFrom_lookup (i := 0) h

theorem compileFrom_ids_lt {specs : List (RowSpec ws X)} {i j : Nat}
    (h : j ∈ (compileFrom i specs).map (fun r => r.entry.id)) :
    j < i + specs.length := by
  induction specs generalizing i with
  | nil => simp [compileFrom] at h
  | cons s ss ih =>
    simp only [compileFrom,List.map_cons,List.mem_cons] at h
    rcases h with rfl | h
    · simp only [List.length_cons]
      omega
    · have := ih (i := i+1) h
      simp only [List.length_cons] at this ⊢
      omega

theorem ordered_test_some (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (r : RowOptions.Row)
    (hr : r ∈ t.ordered) :
    (TableKeys.ordinary t.widths r.key r.mask).isSome = true := by
  have adm := ObjectSets.table_admission a site n keys xs t ht
  obtain ⟨_,_,_,perm,keyOK⟩ := adm
  have hmem := (perm.mem_iff).mp hr
  obtain ⟨hsrc,hnon⟩ := List.mem_filter.mp hmem
  have hfalse : r.otherwiseFlag.getD false = false := by
    simpa using hnon
  have hk := (keyOK r hsrc).2
  unfold RowOptions.keyOK at hk
  rw [hfalse] at hk
  exact hk

theorem table_plan (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) :
    ObjectSets.plan t.widths keys (ObjectSets.ordinary t.source) = some t.ordered := by
  unfold ObjectSets.table at ht
  split at ht
  · obtain ⟨name,_,ht⟩ := Option.bind_eq_some_iff.mp ht
    obtain ⟨ws,_,ht⟩ := Option.bind_eq_some_iff.mp ht
    split at ht
    · obtain ⟨rs,_,ht⟩ := Option.bind_eq_some_iff.mp ht
      split at ht
      · obtain ⟨ss,hs,rfl⟩ := (Codebooks.mapped _ _ _).mp ht
        simp [hs]
      · contradiction
    · contradiction
  · contradiction

theorem ordered_plan_contract (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) :
    t.ordered.Perm (ObjectSets.ordinary t.source) ∧
    ((ObjectSets.Sorted t.ordered ∧
      ((ObjectSets.ordinary t.source).map ObjectSets.rank).Nodup ∧
      ∀ r ∈ ObjectSets.ordinary t.source, r.priority.isSome = true) ∨
     (t.ordered = ObjectSets.ordinary t.source ∧
      (∀ r ∈ ObjectSets.ordinary t.source, r.priority = none) ∧
      ∃ rows, ObjectSets.tests t.widths (ObjectSets.ordinary t.source) = some rows ∧
        rows.Pairwise (fun a b => ∀ k ∈ keys,
          ObjectRows.matchesKey a k → ¬ ObjectRows.matchesKey b k))) := by
  exact (ObjectSets.plan_exact t.widths keys (ObjectSets.ordinary t.source)
    t.ordered (table_plan a site n keys xs t ht))

structure Lowering (ws : List Nat) (X : Type) (t : ObjectSets.Table) where
  arm : Inverse.Arm
  owner : RowOptions.Row → List Nat
  frame : RowOptions.Row → Option Nat
  edge : RowOptions.Row → Inverse.Edge
  accepts : RowOptions.Row → X → Prop
  edgeOK : ∀ r ∈ t.ordered, (edge r).action = .value arm ∧ (edge r).writable = true
  fallbackSource : Option RowOptions.Row
  fallbackSourceEq : fallbackSource = t.otherwiseRows.head?
  fallback : Option (ObjectRows.Entry X)
  fallbackBuild : fallbackSource.bind
      (fun r => some ⟨t.ordered.length,owner r,frame r,edge r,accepts r⟩) = fallback
  fallbackOK : ∀ r, fallbackSource = some r →
    (edge r).action = .value arm ∧ (edge r).writable = true

noncomputable def specOf (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t)
    (L : Lowering t.widths X t) (r : RowOptions.Row) (hr : r ∈ t.ordered) :
    RowSpec t.widths X :=
  let h := ordered_test_some a site n keys xs t ht r hr
  let ts := Classical.choose (Option.isSome_iff_exists.mp h)
  { row := r
    tests := ts
    testExact := Classical.choose_spec (Option.isSome_iff_exists.mp h)
    owner := L.owner r
    frame := L.frame r
    edge := L.edge r
    accepts := L.accepts r }

noncomputable def specsOf (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t) :
    List (RowSpec t.widths X) :=
  t.ordered.attach.map fun r => specOf a site n keys xs t ht L r.1 r.2

theorem specsOf_rows (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t) :
    (specsOf (X := X) a site n keys xs t ht L).map RowSpec.row = t.ordered := by
  simp [specsOf,specOf]

theorem specsOf_edge (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (r : RowSpec t.widths X) (hr : r ∈ specsOf (X := X) a site n keys xs t ht L) :
    r.edge = L.edge r.row := by
  simp only [specsOf,List.mem_map] at hr
  obtain ⟨a,ha,rfl⟩ := hr
  simp [specOf]

theorem specsOf_fields (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (s : RowSpec t.widths X)
    (hs : s ∈ specsOf (X := X) a site n keys xs t ht L) :
    s.owner = L.owner s.row ∧ s.frame = L.frame s.row ∧
      s.edge = L.edge s.row ∧ ∀ x, s.accepts x ↔ L.accepts s.row x := by
  simp only [specsOf,List.mem_map] at hs
  obtain ⟨p,hp,rfl⟩ := hs
  simp [specOf]

theorem specsOf_edgeOK (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t) :
    ∀ s ∈ specsOf (X := X) a site n keys xs t ht L,
      s.edge.action = .value L.arm ∧ s.edge.writable = true := by
  intro s hs
  have hrowmem : s.row ∈ t.ordered := by
    have hmem : s.row ∈ (specsOf (X := X) a site n keys xs t ht L).map RowSpec.row :=
      List.mem_map.mpr ⟨s,hs,rfl⟩
    simpa [specsOf_rows (X := X) a site n keys xs t ht L] using hmem
  rw [specsOf_edge a site n keys xs t ht L s hs]
  exact L.edgeOK s.row hrowmem

theorem specsOf_length (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t) :
    (specsOf (X := X) a site n keys xs t ht L).length = t.ordered.length := by
  simp [specsOf]

theorem specsOf_source (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t) :
    ∀ r ∈ specsOf (X := X) a site n keys xs t ht L, r.row ∈ t.source := by
  intro r hr
  have hrowmem : r.row ∈ t.ordered := by
    have hmem : r.row ∈ (specsOf (X := X) a site n keys xs t ht L).map RowSpec.row :=
      List.mem_map.mpr ⟨r,hr,rfl⟩
    simpa [specsOf_rows (X := X) a site n keys xs t ht L] using hmem
  have adm := ObjectSets.table_admission a site n keys xs t ht
  have perm := adm.2.2.2.1
  exact (List.mem_filter.mp ((perm.mem_iff).mp hrowmem)).1

theorem specsOf_ids_nodup (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t) :
    ((specsOf (X := X) a site n keys xs t ht L).map (fun s => s.row.id)).Nodup := by
  have adm := ObjectSets.table_admission a site n keys xs t ht
  have hsrc : (t.source.map RowOptions.Row.id).Nodup := adm.1
  have perm : t.ordered.Perm (t.source.filter fun r => !(r.otherwiseFlag.getD false)) :=
    adm.2.2.2.1
  have hfil : ((t.source.filter fun r => !(r.otherwiseFlag.getD false)).map RowOptions.Row.id).Nodup :=
    List.Sublist.nodup
      ((List.filter_sublist (p := fun r : RowOptions.Row => !(r.otherwiseFlag.getD false))).map RowOptions.Row.id)
      hsrc
  have hord : (t.ordered.map RowOptions.Row.id).Nodup :=
    (perm.map RowOptions.Row.id).nodup_iff.mpr hfil
  have hrows : (specsOf (X := X) a site n keys xs t ht L).map (fun s => s.row.id) =
      t.ordered.map RowOptions.Row.id := by
    rw [← specsOf_rows (X := X) a site n keys xs t ht L]
    simp [List.map_map]
  rw [hrows]
  exact hord

theorem specsOf_fallback_mem (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (_ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    {r : RowOptions.Row} (h : L.fallbackSource = some r) : r ∈ t.otherwiseRows := by
  have hhead : t.otherwiseRows.head? = some r := by
    rw [← L.fallbackSourceEq]
    exact h
  cases rows : t.otherwiseRows with
  | nil => simp [rows] at hhead
  | cons x xs =>
      simp only [rows,List.head?] at hhead
      have eq : x = r := Option.some.inj hhead
      rw [eq]
      exact List.mem_cons_self

structure SourceView (X : Type) where
  arm : Inverse.Arm
  owner : RowOptions.Row → List Nat
  frame : RowOptions.Row → Option Nat
  edge : RowOptions.Row → Inverse.Edge
  accepts : RowOptions.Row → X → Prop
  fallback : Option RowOptions.Row

def LoweringExact (L : Lowering ws X t) (S : SourceView X) : Prop :=
  L.arm = S.arm ∧
    (∀ r, L.owner r = S.owner r ∧ L.frame r = S.frame r ∧
      L.edge r = S.edge r ∧ ∀ x, L.accepts r x ↔ S.accepts r x) ∧
    L.fallbackSource = S.fallback ∧
    (∀ r, L.fallbackSource = some r →
      L.fallback = some ⟨t.ordered.length,S.owner r,S.frame r,S.edge r,S.accepts r⟩)

theorem lowering_exact_owner (L : Lowering ws X t) (S : SourceView X)
    (h : LoweringExact L S) (r : RowOptions.Row) : L.owner r = S.owner r :=
  (h.2.1 r).1

theorem lowering_exact_frame (L : Lowering ws X t) (S : SourceView X)
    (h : LoweringExact L S) (r : RowOptions.Row) : L.frame r = S.frame r :=
  (h.2.1 r).2.1

theorem lowering_exact_edge (L : Lowering ws X t) (S : SourceView X)
    (h : LoweringExact L S) (r : RowOptions.Row) : L.edge r = S.edge r :=
  (h.2.1 r).2.2.1

theorem lowering_exact_accepts (L : Lowering ws X t) (S : SourceView X)
    (h : LoweringExact L S) (r : RowOptions.Row) (x : X) :
    L.accepts r x ↔ S.accepts r x :=
  (h.2.1 r).2.2.2 x

theorem compile_lookup_source_exact (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (S : SourceView X) (hExact : LoweringExact L S)
    {j : Nat} {r : ObjectRows.Rule X} (h : (compile (specsOf (X := X) a site n keys xs t ht L))[j]? = some r) :
    ∃ s : RowSpec t.widths X, (specsOf (X := X) a site n keys xs t ht L)[j]? = some s ∧
      r.entry.id = j ∧ r.entry.owner = S.owner s.row ∧
      r.entry.frame = S.frame s.row ∧ r.entry.edge = S.edge s.row ∧
      ∀ x, r.entry.accepts x ↔ S.accepts s.row x := by
  obtain ⟨s,hs,hid,htests,howner,hframe,hedge,haccept⟩ := compile_lookup h
  obtain ⟨hsowner,hsframe,hsedged,hacc⟩ :=
    specsOf_fields a site n keys xs t ht L s (List.mem_of_getElem? hs)
  have heowner : r.entry.owner = S.owner s.row := by
    rw [howner,hsowner]
    exact (hExact.2.1 s.row).1
  have heframe : r.entry.frame = S.frame s.row := by
    rw [hframe,hsframe]
    exact (hExact.2.1 s.row).2.1
  have heedge : r.entry.edge = S.edge s.row := by
    rw [hedge,hsedged]
    exact (hExact.2.1 s.row).2.2.1
  have heaccept : ∀ x, r.entry.accepts x ↔ S.accepts s.row x := by
    intro x
    rw [haccept, hacc]
    exact (hExact.2.1 s.row).2.2.2 x
  exact ⟨s,hs,hid,heowner,heframe,heedge,heaccept⟩

theorem fallback_source_exact (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (S : SourceView X) (hExact : LoweringExact L S)
    {e : ObjectRows.Entry X} (he : L.fallback = some e) :
    ∃ r : RowOptions.Row, L.fallbackSource = some r ∧ S.fallback = some r ∧
      r ∈ t.otherwiseRows ∧
      e.id = t.ordered.length ∧ e.owner = S.owner r ∧
      e.frame = S.frame r ∧ e.edge = S.edge r ∧
      ∀ x, e.accepts x ↔ S.accepts r x := by
  cases hs : L.fallbackSource with
  | none =>
      have hb : L.fallback = none := by simpa [hs] using L.fallbackBuild.symm
      rw [hb] at he
      contradiction
  | some r =>
      have hb : L.fallback = some ⟨t.ordered.length,S.owner r,S.frame r,S.edge r,S.accepts r⟩ :=
        (hExact.2.2.2 r hs)
      have eeq : e = ⟨t.ordered.length,S.owner r,S.frame r,S.edge r,S.accepts r⟩ :=
        Option.some.inj (he.symm.trans hb)
      refine ⟨r,rfl,?_⟩
      rw [eeq]
      exact ⟨(hExact.2.2.1.symm.trans hs),
        specsOf_fallback_mem a site n keys xs t ht L hs,rfl,rfl,rfl,rfl,fun _ => Iff.rfl⟩

theorem compiled_identity_resolves_source {specs : List (RowSpec ws X)}
    {j : Nat} {r : ObjectRows.Rule X} (h : (compile specs)[j]? = some r) :
    ∃ s, specs[j]? = some s ∧ r.entry.id = j ∧
      (specs[j]?).map (fun s => s.row.id) = some s.row.id := by
  obtain ⟨s,hs,hid,_,_,_,_,_⟩ := compile_lookup h
  refine ⟨s,hs,hid,?_⟩
  simp [hs]

theorem compiled_tests_exact (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    {j : Nat} {r : ObjectRows.Rule X}
    (h : (compile (specsOf (X := X) a site n keys xs t ht L))[j]? = some r) :
    ∃ s : RowSpec t.widths X, (specsOf (X := X) a site n keys xs t ht L)[j]? = some s ∧
      r.tests = s.tests ∧
      TableKeys.ordinary t.widths s.row.key s.row.mask = some s.tests := by
  obtain ⟨s,hs,_,htests,_,_,_,_⟩ := compile_lookup h
  exact ⟨s,hs,htests,s.testExact⟩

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

theorem compiled_send_admitted_fb (specs : List (RowSpec ws X))
    (fb : Option (ObjectRows.Entry X)) (dom : List ObjectRows.Key)
    (arm : Inverse.Arm) (evidence : ObjectRows.Key → Bool)
    (hDom : ObjectRows.DomainSound ws dom)
    (hEv : ObjectRows.EvidenceSound ws evidence)
    (hEdge : ∀ s ∈ specs, s.edge.action = .value arm ∧ s.edge.writable = true)
    (hFbId : ∀ e, fb = some e → e.id = specs.length)
    (hFbEdge : ∀ e, fb = some e →
      e.edge.action = .value arm ∧ e.edge.writable = true) :
    ObjectRows.SendAdmitted ws (compile specs) fb dom arm evidence := by
  have hRows : ObjectRows.RowsFits ws (compile specs) := by
    intro r hr
    obtain ⟨s,hs,htests,_⟩ := compileFrom_mem (i := 0) hr
    rw [htests]
    exact mask_fits_ordinary s.testExact
  have hIds : ObjectRows.IdsDistinct (compile specs) fb := by
    refine ⟨compile_ids_nodup specs,?_⟩
    intro r hr e he
    have hid := hFbId e he
    have hmem : r.entry.id ∈ (compile specs).map (fun r => r.entry.id) :=
      List.mem_map.mpr ⟨r,hr,rfl⟩
    have hlt : r.entry.id < specs.length := by
      have := compileFrom_ids_lt (specs := specs) (i := 0) (j := r.entry.id) (by simpa [compile] using hmem)
      simpa using this
    omega
  have hArm : ObjectRows.ArmBound (compile specs) fb arm := by
    constructor
    · intro r hr
      obtain ⟨s,hs,_,hedge⟩ := compileFrom_mem (i := 0) hr
      rw [hedge]
      exact (hEdge s hs).1
    · intro e he
      exact (hFbEdge e he).1
  have hWrite : ObjectRows.WritableRows (compile specs) fb := by
    constructor
    · intro r hr
      obtain ⟨s,hs,_,hedge⟩ := compileFrom_mem (i := 0) hr
      rw [hedge]
      exact (hEdge s hs).2
    · intro e he
      exact (hFbEdge e he).2
  exact ⟨⟨hRows,hIds,hDom,hEv,hArm⟩,hWrite⟩

theorem specsOf_send_admitted (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (dom : List ObjectRows.Key) (evidence : ObjectRows.Key → Bool)
    (hDom : ObjectRows.DomainSound t.widths dom)
    (hEv : ObjectRows.EvidenceSound t.widths evidence) :
    ObjectRows.SendAdmitted t.widths
      (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback dom L.arm evidence := by
  apply compiled_send_admitted_fb
  · exact hDom
  · exact hEv
  · exact specsOf_edgeOK a site n keys xs t ht L
  · intro e he
    cases hs : L.fallbackSource with
    | none =>
        have hb : L.fallback = none := by
          simpa [hs] using L.fallbackBuild.symm
        rw [hb] at he
        contradiction
    | some r =>
        have hb : some (⟨t.ordered.length,L.owner r,L.frame r,L.edge r,
            L.accepts r⟩ : ObjectRows.Entry X) = L.fallback := by
          simpa [hs] using L.fallbackBuild
        have he' : (⟨t.ordered.length,L.owner r,L.frame r,L.edge r,
            L.accepts r⟩ : ObjectRows.Entry X) = e := Option.some.inj (hb.trans he)
        rw [← he',specsOf_length]
  · intro e he
    cases hs : L.fallbackSource with
    | none =>
        have hb : L.fallback = none := by
          simpa [hs] using L.fallbackBuild.symm
        rw [hb] at he
        contradiction
    | some r =>
        have hb : some (⟨t.ordered.length,L.owner r,L.frame r,L.edge r,
            L.accepts r⟩ : ObjectRows.Entry X) = L.fallback := by
          simpa [hs] using L.fallbackBuild
        have he' : (⟨t.ordered.length,L.owner r,L.frame r,L.edge r,
            L.accepts r⟩ : ObjectRows.Entry X) = e := Option.some.inj (hb.trans he)
        rw [← he']
        exact L.fallbackOK r hs

theorem specsOf_evaluation_contract (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (dom : List ObjectRows.Key) (evidence : ObjectRows.Key → Bool)
    (hDom : ObjectRows.DomainSound t.widths dom)
    (hEv : ObjectRows.EvidenceSound t.widths evidence)
    (child : ObjectRows.Entry X → X → Bool) (s : BoundRows.Instance X)
    (body : ∀ e x, child e x = true ↔ e.accepts x)
    (supplied : BoundRows.Supplied dom evidence s) :
    BoundRows.evaluate t.widths
        (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback child s = true ↔
      s.bodies s.whereAt = none ∨
      ∃ k x e, s.bodies s.whereAt = some x ∧ s.keys s.whereAt = some k ∧
        ObjectRows.within t.widths k = true ∧
        ObjectRows.lookup t.widths
          (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
            .chosen e ∧ ObjectRows.Payload x e := by
  exact (BoundRows.admitted_execution_contract t.widths
    (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback
    dom L.arm evidence (specsOf_send_admitted a site n keys xs t ht L dom evidence hDom hEv)
    child s body supplied).2.2.1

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

noncomputable def selector (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) : OneChoice.SiteTable X :=
  ⟨columns,compile (specsOf (X := X) a site n keys xs t ht L),L.fallback,
    staticOK,alias,inverse,forward,entry⟩

theorem selector_certified (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (x : Supply.Shape) (k : ObjectRows.Key) (e : ObjectRows.Entry X) :
    (Located.trace (OneChoice.request (selector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) x)).2 = .ok ⟨k,e⟩ ↔
      (∀ col ∈ columns, Supply.Ready col) ∧
      ∃ q, Supply.Requested columns x q ∧
        OneChoice.resolved (selector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry) q = some k ∧
        ObjectRows.EffectiveRow
          (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback k e :=
  OneChoice.certified _ x k e

theorem selector_paid (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (x : Supply.Shape) (lim : Budget.Vector) (b c : Budget.Book)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X) :
    let r := selector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry
    let fees := (r.columns.flatMap Supply.costs).map Located.Tick.cost ++
      (OneChoice.inverse r).cost ::
        (Decision.visits k (r.rows.map ObjectRows.compile)).map Dispatch.cost
    Located.run lim b (OneChoice.request r x) = (c,.done (.ok ⟨k,e⟩)) ↔
      (∀ col ∈ r.columns, Supply.Ready col) ∧
      (∃ q, Supply.Requested r.columns x q ∧ OneChoice.resolved r q = some k ∧
        ObjectRows.EffectiveRow r.rows r.complement k e) ∧
      (∀ d, Prefixes.required b fees d ≤ lim d) ∧ Prefixes.finish b fees = c :=
  OneChoice.paid _ x lim b c k e

/- Source first matching row versus the compiled lookup. -/

theorem first_cons (r : ObjectRows.Rule X) (rs : List (ObjectRows.Rule X))
    (k : ObjectRows.Key) :
    ObjectRows.first k (r :: rs) =
      if ObjectRows.tuple r.tests k then some r.entry else ObjectRows.first k rs := by
  unfold ObjectRows.first ObjectRows.compile
  rw [List.map_cons]
  simp only [Decision.select]
  split <;> rfl

theorem first_compileFrom (i : Nat) (specs : List (RowSpec ws X))
    (k : ObjectRows.Key) :
    ObjectRows.first k (compileFrom i specs) =
      match specs with
      | [] => none
      | s :: ss =>
        if ObjectRows.tuple s.tests k then
          some ⟨i,s.owner,s.frame,s.edge,s.accepts⟩
        else ObjectRows.first k (compileFrom (i+1) ss) := by
  induction specs generalizing i with
  | nil => rfl
  | cons s ss ih =>
    simp only [compileFrom,first_cons]

theorem find_split {α : Type} (p : α → Bool) (xs : List α) (x : α)
    (h : xs.find? p = some x) :
    ∃ pre post, xs = pre ++ x :: post ∧ ∀ a ∈ pre, p a = false := by
  induction xs with
  | nil => simp at h
  | cons a as ih =>
    by_cases hp : p a = true
    · have hx : a = x := by
        simp [List.find?,hp] at h
        exact h
      subst hx
      exact ⟨[],as,rfl,by simp⟩
    · have hfalse : p a = false := by
        cases hb : p a <;> simp [hb] at hp ⊢
      have htail : as.find? p = some x := by
        simpa [List.find?,hfalse] using h
      obtain ⟨pre,post,eq,no⟩ := ih htail
      refine ⟨a :: pre,post,by simp [eq],?_⟩
      intro b hb
      rcases List.mem_cons.mp hb with rfl | hb'
      · exact hfalse
      · exact no b hb'

theorem first_compileFrom_exact (i : Nat) (specs : List (RowSpec ws X))
    (k : ObjectRows.Key) (e : ObjectRows.Entry X) :
    ObjectRows.first k (compileFrom i specs) = some e ↔
      ∃ pre s post, specs = pre ++ s :: post ∧
        (∀ a ∈ pre, ¬ ObjectRows.matchesKey a.tests k) ∧
        ObjectRows.matchesKey s.tests k ∧
        e = ⟨i + pre.length,s.owner,s.frame,s.edge,s.accepts⟩ := by
  induction specs generalizing i with
  | nil =>
    simp [compileFrom,ObjectRows.first,Decision.select]
  | cons s ss ih =>
    by_cases ht : ObjectRows.matchesKey s.tests k
    · have hb : ObjectRows.tuple s.tests k = true :=
        (ObjectRows.tuple_exact _ _).mpr ht
      have hfirst : ObjectRows.first k (compileFrom i (s :: ss)) =
          some ⟨i,s.owner,s.frame,s.edge,s.accepts⟩ := by
        rw [first_compileFrom]
        simp [hb]
      rw [hfirst]
      simp only [Option.some.injEq]
      constructor
      · intro he
        refine ⟨[],s,ss,rfl,by simp,ht,he.symm⟩
      · rintro ⟨pre,r,post,eq,no,hm,he⟩
        cases pre with
        | nil =>
          simp only [List.nil_append,List.cons.injEq] at eq
          obtain ⟨rfl,rfl⟩ := eq
          exact he.symm
        | cons a pre =>
          simp only [List.cons_append,List.cons.injEq] at eq
          obtain ⟨rfl,eq⟩ := eq
          have hno := (List.forall_mem_cons.mp no).1
          exact (hno ht).elim
    · have hb : ObjectRows.tuple s.tests k = false := by
        cases h : ObjectRows.tuple s.tests k
        · rfl
        · exact (ht ((ObjectRows.tuple_exact _ _).mp h)).elim
      have hfirst : ObjectRows.first k (compileFrom i (s :: ss)) =
          ObjectRows.first k (compileFrom (i+1) ss) := by
        rw [first_compileFrom]
        simp [hb]
      rw [hfirst,ih]
      constructor
      · rintro ⟨pre,r,post,eq,no,hm,he⟩
        refine ⟨s :: pre,r,post,by simp [eq],?_ ,hm,?_⟩
        · intro a ha
          rcases List.mem_cons.mp ha with rfl | ha'
          · exact ht
          · exact no a ha'
        · have hlen : i + (pre.length + 1) = i + 1 + pre.length := by omega
          simpa [List.length_cons,hlen] using he
      · rintro ⟨pre,r,post,eq,no,hm,he⟩
        cases pre with
        | nil =>
          simp only [List.nil_append,List.cons.injEq] at eq
          obtain ⟨rfl,rfl⟩ := eq
          exact (ht hm).elim
        | cons a pre =>
          simp only [List.cons_append,List.cons.injEq] at eq
          obtain ⟨rfl,eq⟩ := eq
          refine ⟨pre,r,post,eq,?_ ,hm,?_⟩
          · intro b hb'
            exact no b (by simp [hb'])
          · have hlen : i + (pre.length + 1) = i + 1 + pre.length := by omega
            simpa only [List.length_cons,hlen] using he

theorem source_hits_spec (specs : List (RowSpec ws X))
    (k : ObjectRows.Key) :
    (specs.map RowSpec.row).find? (CallPaths.hitsKey ws k) =
      (specs.find? (fun s => ObjectRows.tuple s.tests k)).map RowSpec.row := by
  induction specs with
  | nil => rfl
  | cons s ss ih =>
    have hh : CallPaths.hitsKey ws k s.row = ObjectRows.tuple s.tests k := by
      simp [CallPaths.hitsKey,s.testExact]
    by_cases h : ObjectRows.tuple s.tests k = true
    · simp only [List.map_cons,List.find?,hh,h]
      rfl
    · have hf : ObjectRows.tuple s.tests k = false := by
        cases hb : ObjectRows.tuple s.tests k <;> simp_all
      simp only [List.map_cons,List.find?,hh,hf]
      exact ih

theorem compiled_first_exact (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X) :
    let specs := specsOf (X := X) a site n keys xs t ht L
    ObjectRows.first k (compile specs) = some e ↔
      ∃ pre s post, specs = pre ++ s :: post ∧
        (∀ a ∈ pre, ¬ ObjectRows.matchesKey a.tests k) ∧
        ObjectRows.matchesKey s.tests k ∧
        e = ⟨pre.length,L.owner s.row,L.frame s.row,L.edge s.row,L.accepts s.row⟩ := by
  intro specs
  rw [compile,first_compileFrom_exact]
  constructor
  · rintro ⟨pre,s,post,eq,no,hm,he⟩
    have hsmem : s ∈ specs := by
      rw [eq]
      exact List.mem_append_right _ (by simp)
    have hfld := specsOf_fields a site n keys xs t ht L s hsmem
    refine ⟨pre,s,post,eq,no,hm,?_⟩
    rw [he]
    simp only [Nat.zero_add]
    rw [hfld.1,hfld.2.1,hfld.2.2.1]
    congr 1
    funext x
    exact propext (hfld.2.2.2 x)
  · rintro ⟨pre,s,post,eq,no,hm,he⟩
    refine ⟨pre,s,post,eq,no,hm,?_⟩
    have hsmem : s ∈ specs := by
      rw [eq]
      exact List.mem_append_right _ (by simp)
    have hfld := specsOf_fields a site n keys xs t ht L s hsmem
    rw [he]
    simp only [Nat.zero_add]
    rw [← hfld.1,← hfld.2.1,← hfld.2.2.1]
    congr 1
    funext x
    exact propext (hfld.2.2.2 x).symm

theorem compiled_first_source (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (k : ObjectRows.Key) (r : RowOptions.Row)
    (hfind : t.ordered.find? (CallPaths.hitsKey t.widths k) = some r) :
    let specs := specsOf (X := X) a site n keys xs t ht L
    ∃ e, ObjectRows.first k (compile specs) = some e ∧
      e.owner = L.owner r ∧ e.frame = L.frame r ∧ e.edge = L.edge r ∧
      (∀ x, e.accepts x ↔ L.accepts r x) := by
  intro specs
  have hrows := specsOf_rows (X := X) a site n keys xs t ht L
  have hmapfind : (specs.map RowSpec.row).find?
      (CallPaths.hitsKey t.widths k) = some r := by
    rw [hrows]
    exact hfind
  have hspecfind : (specs.find?
      (fun s => ObjectRows.tuple s.tests k)).map RowSpec.row = some r := by
    rw [← source_hits_spec (X := X) (ws := t.widths) specs k]
    exact hmapfind
  cases hspec : specs.find? (fun s => ObjectRows.tuple s.tests k) with
  | none => simp [hspec] at hspecfind
  | some s =>
    have hsr : s.row = r := by simpa [hspec] using hspecfind
    obtain ⟨pre,post,eq,no⟩ := find_split _ specs s hspec
    have hhm : ObjectRows.matchesKey s.tests k :=
      (ObjectRows.tuple_exact _ _).mp
        (List.find?_some (p := fun x : RowSpec t.widths X => ObjectRows.tuple x.tests k) hspec)
    have hfirst : ObjectRows.first k (compile specs) =
        some ⟨pre.length,s.owner,s.frame,s.edge,s.accepts⟩ := by
      rw [compile,first_compileFrom_exact]
      refine ⟨pre,s,post,eq,?_ ,hhm,?_⟩
      · intro q hq
        have hfalse := no q hq
        intro hk
        have htup : ObjectRows.tuple q.tests k = true :=
          (ObjectRows.tuple_exact _ _).mpr hk
        simp [htup] at hfalse
      · simp
    refine ⟨⟨pre.length,s.owner,s.frame,s.edge,s.accepts⟩,hfirst,?_⟩
    have hsmem : s ∈ specs := by
      rw [eq]
      exact List.mem_append_right _ (by simp)
    have hfld := specsOf_fields a site n keys xs t ht L s hsmem
    rw [hsr] at hfld
    exact ⟨hfld.1,hfld.2.1,hfld.2.2.1,hfld.2.2.2⟩

theorem compiled_first_none (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (k : ObjectRows.Key)
    (hord : t.ordered.find? (CallPaths.hitsKey t.widths k) = none) :
    let specs := specsOf (X := X) a site n keys xs t ht L
    ObjectRows.first k (compile specs) = none := by
  intro specs
  have hrows := specsOf_rows (X := X) a site n keys xs t ht L
  have hmapfind : (specs.map RowSpec.row).find?
      (CallPaths.hitsKey t.widths k) = none := by
    rw [hrows]
    exact hord
  have hspecmap : (specs.find?
      (fun s => ObjectRows.tuple s.tests k)).map RowSpec.row = none := by
    rw [← source_hits_spec (X := X) (ws := t.widths) specs k]
    exact hmapfind
  have hspecnone : specs.find? (fun s => ObjectRows.tuple s.tests k) = none := by
    cases hspec : specs.find? (fun s => ObjectRows.tuple s.tests k) with
    | none => rfl
    | some s => simp [hspec] at hspecmap
  rw [ObjectRows.missing]
  intro r hr
  obtain ⟨s,hs,htests,_⟩ := compileFrom_mem (i := 0) (by simpa [compile] using hr)
  intro hm
  have htrue : ObjectRows.tuple s.tests k = true := by
    rw [← htests]
    exact (ObjectRows.tuple_exact _ _).mpr hm
  exact (List.find?_eq_none.mp hspecnone s hs) htrue

theorem compiled_lookup_source_ordered (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (k : ObjectRows.Key) (r : RowOptions.Row)
    (hwithin : ObjectRows.within t.widths k = true)
    (hord : t.ordered.find? (CallPaths.hitsKey t.widths k) = some r) :
    let specs := specsOf (X := X) a site n keys xs t ht L
    ∃ e, ObjectRows.lookup t.widths (compile specs) L.fallback (some k) = .chosen e ∧
      e.owner = L.owner r ∧ e.frame = L.frame r ∧ e.edge = L.edge r ∧
      (∀ x, e.accepts x ↔ L.accepts r x) := by
  intro specs
  obtain ⟨e,hfirst,ho,hf,he,hacc⟩ :=
    compiled_first_source a site n keys xs t ht L k r hord
  refine ⟨e,?_ ,ho,hf,he,hacc⟩
  simp only [ObjectRows.lookup]
  rw [hwithin]
  simp only [if_true]
  rw [hfirst]
  simp

theorem compiled_lookup_source_none (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (k : ObjectRows.Key)
    (hwithin : ObjectRows.within t.widths k = true)
    (hord : t.ordered.find? (CallPaths.hitsKey t.widths k) = none)
    (hfb : t.otherwiseRows.head? = none) :
    let specs := specsOf (X := X) a site n keys xs t ht L
    ObjectRows.lookup t.widths (compile specs) L.fallback (some k) = .miss := by
  intro specs
  have hfirst := compiled_first_none a site n keys xs t ht L k hord
  change ObjectRows.first k (compile specs) = none at hfirst
  have hfallback : L.fallback = none := by
    rw [← L.fallbackBuild,L.fallbackSourceEq]
    simp [hfb]
  simp only [ObjectRows.lookup]
  rw [hwithin]
  simp only [if_true]
  rw [hfirst,hfallback]
  simp

theorem compiled_lookup_source_fallback (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (k : ObjectRows.Key) (r : RowOptions.Row)
    (hwithin : ObjectRows.within t.widths k = true)
    (hord : t.ordered.find? (CallPaths.hitsKey t.widths k) = none)
    (hfb : t.otherwiseRows.head? = some r) :
    let specs := specsOf (X := X) a site n keys xs t ht L
    ∃ e, ObjectRows.lookup t.widths (compile specs) L.fallback (some k) = .chosen e ∧
      e = ⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩ := by
  intro specs
  have hfirst := compiled_first_none a site n keys xs t ht L k hord
  change ObjectRows.first k (compile specs) = none at hfirst
  have hfsrc : L.fallbackSource = some r := by
    rw [L.fallbackSourceEq]
    exact hfb
  have hfbEq : L.fallback =
      some ⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩ := by
    have hb := L.fallbackBuild
    rw [hfsrc] at hb
    simpa using hb.symm
  refine ⟨⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩,?_ ,rfl⟩
  simp only [ObjectRows.lookup]
  rw [hwithin]
  simp only [if_true]
  rw [hfirst,hfbEq]
  simp

theorem entry_selected {i : ClosureProgram.Input} {p : ClosureProgram.Program}
    {t : ObjectSets.Table} {k : ObjectRows.Key} {out : CallPaths.Entry}
    (h : CallPaths.entry i p t k = some out) :
    ∃ r, (t.ordered.find? (CallPaths.hitsKey t.widths k) <|>
        t.otherwiseRows.head?) = some r ∧
      out.dispatch = some (r.id,k) := by
  unfold CallPaths.entry at h
  dsimp only at h
  cases hs : (t.ordered.find? (CallPaths.hitsKey t.widths k) <|>
      t.otherwiseRows.head?) with
  | none => simp [hs] at h
  | some r =>
    rw [hs] at h
    simp only [Option.bind_some] at h
    cases ht : r.target with
    | none => rw [ht] at h; simp at h
    | some x =>
      cases x with
      | member n => rw [ht] at h; simp at h
      | entry s =>
        rw [ht] at h
        dsimp only at h
        cases htl : TextLookup.typeName i.source.graph
            (ImportRanks.rank i.source.graph) p.entry.file
            (i.source.messages.map SchemaOwners.declaration) s.toList with
        | none => rw [htl] at h; simp at h
        | some d =>
          rw [htl] at h
          simp only [Option.map_some,Option.some.injEq] at h
          exact Exists.intro r (And.intro rfl (by rw [← h]))

theorem compiled_lookup_of_entry (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (i : ClosureProgram.Input) (p : ClosureProgram.Program) (k : ObjectRows.Key)
    (hwithin : ObjectRows.within t.widths k = true) {out : CallPaths.Entry}
    (hentry : CallPaths.entry i p t k = some out) :
    let specs := specsOf (X := X) a site n keys xs t ht L
    ∃ r e, out.dispatch = some (r.id,k) ∧
      ObjectRows.lookup t.widths (compile specs) L.fallback (some k) = .chosen e ∧
      e.owner = L.owner r ∧ e.frame = L.frame r ∧ e.edge = L.edge r ∧
      (∀ x, e.accepts x ↔ L.accepts r x) := by
  intro specs
  obtain ⟨r,hs,hout⟩ := entry_selected hentry
  cases hord : t.ordered.find? (CallPaths.hitsKey t.widths k) with
  | some q =>
    have hqr : q = r := by simpa [hord] using hs
    subst hqr
    obtain ⟨e,hlookup,ho,hf,he,hacc⟩ :=
      compiled_lookup_source_ordered a site n keys xs t ht L k q hwithin hord
    exact ⟨q,e,hout,hlookup,ho,hf,he,hacc⟩
  | none =>
    have hfb : t.otherwiseRows.head? = some r := by simpa [hord] using hs
    obtain ⟨e,hlookup,heq⟩ :=
      compiled_lookup_source_fallback a site n keys xs t ht L k r hwithin hord hfb
    subst heq
    exact ⟨r,⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩,
      hout,hlookup,rfl,rfl,rfl,fun _ => Iff.rfl⟩

theorem compiled_chosen_value (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X)
    (h : ObjectRows.lookup t.widths
      (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e) :
    e.edge.action = .value L.arm := by
  obtain ⟨_,heff⟩ := (ObjectRows.lookup_exact t.widths
    (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback k e).mp h
  have permit := specsOf_send_admitted a site n keys xs t ht L [] (fun _ => false)
    (by intro q hq; simp at hq)
    (by intro q hq; simp at hq)
  obtain ⟨_,_,_,_,hbound⟩ := permit.1
  rcases heff with ⟨pre,r,post,eq,no,yes,entryEq⟩ | ⟨noneRows,fbEq⟩
  · have hm : r ∈ compile (specsOf (X := X) a site n keys xs t ht L) := by
      rw [eq]
      simp
    have ha := hbound.1 r hm
    rw [entryEq] at ha
    exact ha
  · exact hbound.2 e fbEq

theorem selector_evaluate (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (x : Supply.Shape) (lim : Budget.Vector) (b c : Budget.Book)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X)
    (hwidth : Supply.widths columns = t.widths)
    (hpaid : Located.run lim b
      (OneChoice.request (selector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) x) = (c,.done (.ok ⟨k,e⟩)))
    (child : ObjectRows.Entry X → X → Bool)
    (s : BoundRows.Instance X) (xv : X)
    (hkey : s.keys s.whereAt = some k) (hbody : s.bodies s.whereAt = some xv) :
    BoundRows.evaluate t.widths
        (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback child s = true ↔
      child e xv = true := by
  have hsp := (selector_paid a site n keys xs t ht L columns staticOK
    alias inverse forward entry x lim b c k e).mp hpaid
  obtain ⟨ready,hq,fees⟩ := hsp
  obtain ⟨q,hreq,hres,heff⟩ := hq
  have hw := OneChoice.writable
    (selector (X := X) a site n keys xs t ht L columns staticOK
      alias inverse forward entry) q k hres
  have hwithin : ObjectRows.within t.widths k = true := by
    have h := hw.1
    change ObjectRows.within (Supply.widths columns) k = true at h
    rw [hwidth] at h
    exact h
  change ObjectRows.EffectiveRow
    (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback k e at heff
  have hlookup : ObjectRows.lookup t.widths
      (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e :=
    (ObjectRows.lookup_exact t.widths
      (compile (specsOf (X := X) a site n keys xs t ht L)) L.fallback k e).mpr
        ⟨hwithin,heff⟩
  have hact := compiled_chosen_value a site n keys xs t ht L k e hlookup
  simp [BoundRows.evaluate,hkey,hbody,hlookup,hact]

theorem root_lookup (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : Lowering t.widths X t)
    (i : ClosureProgram.Input) (p : ClosureProgram.Program) (mode : ChoiceSources.KindOf)
    (k : ObjectRows.Key) (hwithin : ObjectRows.within t.widths k = true)
    (hdispatch : p.entry.selected = .dispatch mode t) {out : CallPaths.Entry}
    (hentry : CallPaths.entry i p t k = some out) :
    let specs := specsOf (X := X) a site n keys xs t ht L
    out ∈ CallPaths.roots i p ∧
      ∃ r e, out.dispatch = some (r.id,k) ∧
        ObjectRows.lookup t.widths (compile specs) L.fallback (some k) = .chosen e ∧
        e.owner = L.owner r ∧ e.frame = L.frame r ∧ e.edge = L.edge r ∧
        (∀ x, e.accepts x ↔ L.accepts r x) := by
  intro specs
  have root := CallPaths.dispatched hdispatch hwithin hentry
  obtain ⟨r,e,hout,hlookup,ho,hf,he,hacc⟩ :=
    compiled_lookup_of_entry a site n keys xs t ht L i p k hwithin hentry
  exact ⟨root,⟨r,e,hout,hlookup,ho,hf,he,hacc⟩⟩

def mixedAuthority : Authority := ⟨.group [1,2] false,false,true⟩

def mixedTableRows : List Expressions.Child :=
  [(1,.atom (.name "Table")),
   (2,.atom (.unsigned 3)),
   (3,.node [(1,.atom (.name "x")),(2,.atom (.unsigned 0)),
     (4,.atom (.unsigned 1)),(13,.atom (.unsigned 8))]),
   (3,.node [(1,.atom (.name "y")),(2,.atom (.unsigned 1)),
     (4,.atom (.unsigned 2)),(13,.atom (.unsigned 3))]),
   (3,.node [(1,.atom (.name "z")),(2,.atom (.unsigned 0)),
     (7,.atom (.code 1)),(13,.atom (.unsigned 1))])]

theorem mixed_table_shape :
    ∃ t : ObjectSets.Table,
      ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedTableRows = some t ∧
      t.ordered.map RowOptions.Row.id = ["z","y","x"] ∧
      t.ordered.map (fun r => decide (RowOptions.action r = .empty)) =
        [true,false,false] := by
  have h : (ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedTableRows).map
      (fun t => (t.ordered.map RowOptions.Row.id,
        t.ordered.map (fun r => decide (RowOptions.action r = .empty)))) =
      some (["z","y","x"],[true,false,false]) := by decide
  cases ht : ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedTableRows with
  | none => simp [ht] at h
  | some t =>
    simp [ht] at h
    exact ⟨t,rfl,h.1,h.2⟩

theorem mixed_table_obstruction :
    ∃ t : ObjectSets.Table,
      ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedTableRows = some t ∧
      ∀ (L : Lowering t.widths Unit t),
        ¬ ∃ S : SourceView Unit,
          LoweringExact L S ∧
          (∀ r, r.id = "z" → (S.edge r).action = .empty 0) := by
  obtain ⟨t,ht,hids,_⟩ := mixed_table_shape
  refine ⟨t,ht,?_⟩
  intro L h
  obtain ⟨S,hExact,hzEdge⟩ := h
  have hm : "z" ∈ t.ordered.map RowOptions.Row.id := by
    rw [hids]
    simp
  obtain ⟨z,hzmem,hzid⟩ := List.mem_map.mp hm
  have hzok := L.edgeOK z hzmem
  have heq := lowering_exact_edge L S hExact z
  have hact := hzEdge z hzid
  rw [heq,hact] at hzok
  cases hzok.1

def actionCode : RowOptions.Action → Nat
  | .value => 0
  | .empty => 1
  | .skip => 2
  | .deny => 3
  | .unsupported => 4

theorem mixed_table_full :
    ∃ t : ObjectSets.Table,
      ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedTableRows = some t ∧
      t.ordered.map (fun r => (r.id, actionCode (RowOptions.action r))) =
        [("z",1),("y",0),("x",0)] ∧
      t.otherwiseRows = [] := by
  have h : (ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedTableRows).map
      (fun t => (t.ordered.map (fun r => (r.id, actionCode (RowOptions.action r))),
        t.otherwiseRows.length)) = some ([("z",1),("y",0),("x",0)],0) := by decide
  cases ht : ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedTableRows with
  | none => simp [ht] at h
  | some t =>
    simp [ht] at h
    exact ⟨t,rfl,h.1,h.2⟩

theorem mixed_ordered_action {rs : List RowOptions.Row}
    (h : rs.map (fun r => (r.id, actionCode (RowOptions.action r))) =
      [("z",1),("y",0),("x",0)])
    (r : RowOptions.Row) (hr : r ∈ rs) :
    (r.id = "z" ∧ RowOptions.action r = .empty) ∨
    (r.id ≠ "z" ∧ RowOptions.action r = .value) := by
  have hmem : (r.id, actionCode (RowOptions.action r)) ∈
      [("z",1),("y",0),("x",0)] := by
    rw [← h]
    exact List.mem_map.mpr ⟨r,hr,rfl⟩
  simp only [List.mem_cons,List.not_mem_nil,or_false] at hmem
  rcases hmem with hz | hy | hx
  · have hid : r.id = "z" := (Prod.mk.inj hz).1
    have hc : actionCode (RowOptions.action r) = 1 := (Prod.mk.inj hz).2
    left
    refine ⟨hid,?_⟩
    cases ha : RowOptions.action r <;> simp [actionCode,ha] at hc ⊢
  · have hid : r.id = "y" := (Prod.mk.inj hy).1
    have hc : actionCode (RowOptions.action r) = 0 := (Prod.mk.inj hy).2
    right
    refine ⟨by rw [hid]; decide,?_⟩
    cases ha : RowOptions.action r <;> simp [actionCode,ha] at hc ⊢
  · have hid : r.id = "x" := (Prod.mk.inj hx).1
    have hc : actionCode (RowOptions.action r) = 0 := (Prod.mk.inj hx).2
    right
    refine ⟨by rw [hid]; decide,?_⟩
    cases ha : RowOptions.action r <;> simp [actionCode,ha] at hc ⊢

def ActionMatches (row : RowOptions.Row) (e : Inverse.Edge) : Prop :=
  match RowOptions.action row, e.action with
  | .value, .value _ => True
  | .empty, .empty _ => True
  | .skip, .nonvalue _ => True
  | .deny, .nonvalue _ => True
  | .unsupported, .nonvalue _ => True
  | _,_ => False

structure GeneralLowering (ws : List Nat) (X : Type) (t : ObjectSets.Table) where
  arm : RowOptions.Row → Inverse.Arm
  owner : RowOptions.Row → List Nat
  frame : RowOptions.Row → Option Nat
  edge : RowOptions.Row → Inverse.Edge
  accepts : RowOptions.Row → X → Prop
  edgeOK : ∀ r ∈ t.ordered, ActionMatches r (edge r)
  armOK : ∀ r ∈ t.ordered, match (edge r).action with
    | .value a => a = arm r
    | _ => True
  writable : ∀ r ∈ t.ordered, (edge r).writable = true
  fallbackSource : Option RowOptions.Row
  fallbackSourceEq : fallbackSource = t.otherwiseRows.head?
  fallback : Option (ObjectRows.Entry X)
  fallbackBuild : fallbackSource.bind
      (fun r => some ⟨t.ordered.length,owner r,frame r,edge r,accepts r⟩) = fallback
  fallbackOK : ∀ r, fallbackSource = some r →
    ActionMatches r (edge r) ∧ (edge r).writable = true ∧
      (match (edge r).action with
       | .value a => a = arm r
       | _ => True)

def GeneralLoweringExact {ws : List Nat} {X : Type} {t : ObjectSets.Table}
    (L : GeneralLowering ws X t) (S : SourceView X) : Prop :=
  (∀ r ∈ t.ordered, L.arm r = S.arm) ∧
  (∀ r, L.fallbackSource = some r → L.arm r = S.arm) ∧
  (∀ r, L.owner r = S.owner r ∧ L.frame r = S.frame r ∧
    L.edge r = S.edge r ∧ ∀ x, L.accepts r x ↔ S.accepts r x) ∧
  L.fallbackSource = S.fallback ∧
  (∀ r, L.fallbackSource = some r →
    L.fallback = some ⟨t.ordered.length,S.owner r,S.frame r,S.edge r,S.accepts r⟩)

theorem mixed_table_general_lowering :
    ∃ t : ObjectSets.Table,
      ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedTableRows = some t ∧
      ∃ (S : SourceView Unit) (L : GeneralLowering t.widths Unit t),
        GeneralLoweringExact L S ∧
        (∀ r ∈ t.ordered, r.id = "z" → (L.edge r).action = .empty 0) := by
  obtain ⟨t,ht,hzip,hfb⟩ := mixed_table_full
  let edgeFn : RowOptions.Row → Inverse.Edge := fun r =>
    if r.id = "z" then ⟨.empty 0,true,0⟩ else ⟨.value (.member 1 0),true,0⟩
  let ownerFn : RowOptions.Row → List Nat := fun _ => []
  let frameFn : RowOptions.Row → Option Nat := fun _ => none
  let acceptFn : RowOptions.Row → Unit → Prop := fun _ _ => True
  have hedge : ∀ r ∈ t.ordered, ActionMatches r (edgeFn r) := by
    intro r hr
    rcases mixed_ordered_action hzip r hr with ⟨hid,hact⟩ | ⟨hne,hact⟩
    · simp [edgeFn,hid,hact,ActionMatches]
    · have hz : (r.id = "z") = False := by simp [hne]
      simp [edgeFn,hz,hact,ActionMatches]
  have hhead : t.otherwiseRows.head? = none := by rw [hfb]; rfl
  let L : GeneralLowering t.widths Unit t :=
    { arm := fun _ => .member 1 0
      owner := ownerFn
      frame := frameFn
      edge := edgeFn
      accepts := acceptFn
      edgeOK := hedge
      armOK := by
        intro r hr
        rcases mixed_ordered_action hzip r hr with ⟨hid,_⟩ | ⟨hne,_⟩
        · simp [edgeFn,hid]
        · have hz : (r.id = "z") = False := by simp [hne]
          simp [edgeFn,hz]
      writable := by
        intro r hr
        by_cases hz : r.id = "z" <;> simp [edgeFn,hz]
      fallbackSource := t.otherwiseRows.head?
      fallbackSourceEq := rfl
      fallback := none
      fallbackBuild := by rw [hhead]; rfl
      fallbackOK := by
        intro r hr
        simp [hhead] at hr }
  let S : SourceView Unit :=
    { arm := .member 1 0
      owner := ownerFn
      frame := frameFn
      edge := edgeFn
      accepts := acceptFn
      fallback := none }
  have hExact : GeneralLoweringExact L S := by
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro r hr
      rfl
    · intro r hr
      simp [L,hhead] at hr
    · intro r
      exact ⟨rfl,rfl,rfl,fun _ => Iff.rfl⟩
    · simp [L,S,hhead]
    · intro r hr
      simp [L,hhead] at hr
  refine ⟨t,ht,S,L,hExact,?_⟩
  intro r hr hz
  simp [L,edgeFn,hz]

def fallbackTableRows : List Expressions.Child :=
  [(1,.atom (.name "Table")),
   (2,.atom (.unsigned 3)),
   (3,.node [(1,.atom (.name "x")),(2,.atom (.unsigned 0)),
     (4,.atom (.unsigned 1)),(13,.atom (.unsigned 8))]),
   (3,.node [(1,.atom (.name "y")),(2,.atom (.unsigned 1)),
     (4,.atom (.unsigned 2)),(13,.atom (.unsigned 3))]),
   (3,.node [(1,.atom (.name "f")),(3,.atom (.boolean true)),
     (4,.atom (.unsigned 1))])]

theorem fallback_table_full :
    ∃ t : ObjectSets.Table,
      ObjectSets.table mixedAuthority Operands.demo 3 [[0]] fallbackTableRows = some t ∧
      t.ordered.map (fun r => (r.id, actionCode (RowOptions.action r))) =
        [("y",0),("x",0)] ∧
      ∃ a : RowOptions.Row, t.otherwiseRows = [a] ∧ a.id = "f" ∧
        actionCode (RowOptions.action a) = 0 := by
  have h : (ObjectSets.table mixedAuthority Operands.demo 3 [[0]] fallbackTableRows).map
      (fun t => (t.ordered.map (fun r => (r.id, actionCode (RowOptions.action r))),
        t.otherwiseRows.map (fun r => (r.id, actionCode (RowOptions.action r))))) =
      some ([("y",0),("x",0)],[("f",0)]) := by decide
  cases ht : ObjectSets.table mixedAuthority Operands.demo 3 [[0]] fallbackTableRows with
  | none => simp [ht] at h
  | some t =>
    simp [ht] at h
    exact ⟨t,rfl,h.1,h.2⟩

theorem fallback_ordered_value {rs : List RowOptions.Row}
    (h : rs.map (fun r => (r.id, actionCode (RowOptions.action r))) =
      [("y",0),("x",0)])
    (r : RowOptions.Row) (hr : r ∈ rs) :
    RowOptions.action r = .value ∧ r.id ≠ "z" := by
  have hmem : (r.id, actionCode (RowOptions.action r)) ∈
      [("y",0),("x",0)] := by
    rw [← h]
    exact List.mem_map.mpr ⟨r,hr,rfl⟩
  simp only [List.mem_cons,List.not_mem_nil,or_false] at hmem
  rcases hmem with hy | hx
  · have hid : r.id = "y" := (Prod.mk.inj hy).1
    have hc : actionCode (RowOptions.action r) = 0 := (Prod.mk.inj hy).2
    refine ⟨?_,by rw [hid]; decide⟩
    cases ha : RowOptions.action r <;> simp [actionCode,ha] at hc ⊢
  · have hid : r.id = "x" := (Prod.mk.inj hx).1
    have hc : actionCode (RowOptions.action r) = 0 := (Prod.mk.inj hx).2
    refine ⟨?_,by rw [hid]; decide⟩
    cases ha : RowOptions.action r <;> simp [actionCode,ha] at hc ⊢

theorem fallback_other_value {rs : List RowOptions.Row}
    (h : ∃ a : RowOptions.Row, rs = [a] ∧ a.id = "f" ∧
      actionCode (RowOptions.action a) = 0)
    (r : RowOptions.Row) (hr : r ∈ rs) :
    r.id = "f" ∧ RowOptions.action r = .value := by
  obtain ⟨a,rfl,hid,hc⟩ := h
  simp only [List.mem_singleton] at hr
  subst hr
  refine ⟨hid,?_⟩
  cases ha : RowOptions.action r <;> simp [actionCode,ha] at hc ⊢

theorem fallback_table_general_lowering :
    ∃ t : ObjectSets.Table,
      ObjectSets.table mixedAuthority Operands.demo 3 [[0]] fallbackTableRows = some t ∧
      ∃ (S : SourceView Unit) (L : GeneralLowering t.widths Unit t),
        GeneralLoweringExact L S ∧
        (∃ r, L.fallbackSource = some r ∧
          (L.edge r).action = .value (.member 1 0)) := by
  obtain ⟨t,ht,hord,hfbEx⟩ := fallback_table_full
  obtain ⟨a,hfbList,haid,hac⟩ := hfbEx
  have hfbEx' : ∃ x : RowOptions.Row, t.otherwiseRows = [x] ∧ x.id = "f" ∧
      actionCode (RowOptions.action x) = 0 := ⟨a,hfbList,haid,hac⟩
  let edgeFn : RowOptions.Row → Inverse.Edge := fun r =>
    if r.id = "z" then ⟨.empty 0,true,0⟩ else ⟨.value (.member 1 0),true,0⟩
  let ownerFn : RowOptions.Row → List Nat := fun _ => []
  let frameFn : RowOptions.Row → Option Nat := fun _ => none
  let acceptFn : RowOptions.Row → Unit → Prop := fun _ _ => True
  have hordEdge : ∀ r ∈ t.ordered, ActionMatches r (edgeFn r) := by
    intro r hr
    obtain ⟨hact,hne⟩ := fallback_ordered_value hord r hr
    have hz : (r.id = "z") = False := by simp [hne]
    simp [edgeFn,hz,hact,ActionMatches]
  have hhead : t.otherwiseRows.head? = some a := by rw [hfbList]; rfl
  have hfallbackEdge : ActionMatches a (edgeFn a) := by
    have hz : (a.id = "z") = False := by rw [haid]; decide
    have hact : RowOptions.action a = .value := by
      cases ha : RowOptions.action a <;> simp [actionCode,ha] at hac ⊢
    simp [edgeFn,hz,hact,ActionMatches]
  let L : GeneralLowering t.widths Unit t :=
    { arm := fun _ => .member 1 0
      owner := ownerFn
      frame := frameFn
      edge := edgeFn
      accepts := acceptFn
      edgeOK := hordEdge
      armOK := by
        intro r hr
        obtain ⟨_,hne⟩ := fallback_ordered_value hord r hr
        have hz : (r.id = "z") = False := by simp [hne]
        simp [edgeFn,hz]
      writable := by
        intro r hr
        by_cases hz : r.id = "z" <;> simp [edgeFn,hz]
      fallbackSource := t.otherwiseRows.head?
      fallbackSourceEq := rfl
      fallback := (t.otherwiseRows.head?).bind
        (fun r => some ⟨t.ordered.length,ownerFn r,frameFn r,edgeFn r,acceptFn r⟩)
      fallbackBuild := rfl
      fallbackOK := by
        intro r hr
        have hra : r = a := by
          rw [hfbList] at hr
          exact (Option.some.inj hr).symm
        subst r
        have hz : (a.id = "z") = False := by rw [haid]; decide
        have hact : RowOptions.action a = .value := by
          cases ha : RowOptions.action a <;> simp [actionCode,ha] at hac ⊢
        simp [edgeFn,hz,hact,ActionMatches] }
  let S : SourceView Unit :=
    { arm := .member 1 0
      owner := ownerFn
      frame := frameFn
      edge := edgeFn
      accepts := acceptFn
      fallback := t.otherwiseRows.head? }
  have hExact : GeneralLoweringExact L S := by
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro r hr
      rfl
    · intro r hr
      rfl
    · intro r
      exact ⟨rfl,rfl,rfl,fun _ => Iff.rfl⟩
    · rfl
    · intro r hr
      dsimp only [L,S] at hr ⊢
      rw [hr]
      simp
  refine ⟨t,ht,S,L,hExact,?_⟩
  refine ⟨a,?_ ,?_⟩
  · simp [L,hfbList]
  · have hz : (a.id = "z") = False := by rw [haid]; decide
    simp [L,edgeFn,hz]

def mixedFallbackTableRows : List Expressions.Child :=
  [(1,.atom (.name "Table")),
   (2,.atom (.unsigned 3)),
   (3,.node [(1,.atom (.name "x")),(2,.atom (.unsigned 0)),
     (4,.atom (.unsigned 1)),(13,.atom (.unsigned 8))]),
   (3,.node [(1,.atom (.name "y")),(2,.atom (.unsigned 1)),
     (4,.atom (.unsigned 2)),(13,.atom (.unsigned 3))]),
   (3,.node [(1,.atom (.name "z")),(2,.atom (.unsigned 0)),
     (7,.atom (.code 1)),(13,.atom (.unsigned 1))]),
   (3,.node [(1,.atom (.name "f")),(3,.atom (.boolean true)),
     (4,.atom (.unsigned 1))])]

theorem mixed_fallback_table_full :
    ∃ t : ObjectSets.Table,
      ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedFallbackTableRows = some t ∧
      t.ordered.map (fun r => (r.id, actionCode (RowOptions.action r))) =
        [("z",1),("y",0),("x",0)] ∧
      ∃ a : RowOptions.Row, t.otherwiseRows = [a] ∧ a.id = "f" ∧
        actionCode (RowOptions.action a) = 0 := by
  have h : (ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedFallbackTableRows).map
      (fun t => (t.ordered.map (fun r => (r.id, actionCode (RowOptions.action r))),
        t.otherwiseRows.map (fun r => (r.id, actionCode (RowOptions.action r))))) =
      some ([("z",1),("y",0),("x",0)],[("f",0)]) := by decide
  cases ht : ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedFallbackTableRows with
  | none => simp [ht] at h
  | some t =>
    simp [ht] at h
    exact ⟨t,rfl,h.1,h.2⟩

theorem mixed_fallback_table_general_lowering :
    ∃ t : ObjectSets.Table,
      ObjectSets.table mixedAuthority Operands.demo 3 [[0]] mixedFallbackTableRows = some t ∧
      ∃ (S : SourceView Unit) (L : GeneralLowering t.widths Unit t),
        GeneralLoweringExact L S ∧
        (∀ r ∈ t.ordered, r.id = "z" → (L.edge r).action = .empty 0) ∧
        (∃ r, L.fallbackSource = some r ∧
          (L.edge r).action = .value (.member 1 0)) := by
  obtain ⟨t,ht,hord,hfbEx⟩ := mixed_fallback_table_full
  obtain ⟨a,hfbList,haid,hac⟩ := hfbEx
  have hfbEx' : ∃ x : RowOptions.Row, t.otherwiseRows = [x] ∧ x.id = "f" ∧
      actionCode (RowOptions.action x) = 0 := ⟨a,hfbList,haid,hac⟩
  let edgeFn : RowOptions.Row → Inverse.Edge := fun r =>
    if r.id = "z" then ⟨.empty 0,true,0⟩ else ⟨.value (.member 1 0),true,0⟩
  let ownerFn : RowOptions.Row → List Nat := fun _ => []
  let frameFn : RowOptions.Row → Option Nat := fun _ => none
  let acceptFn : RowOptions.Row → Unit → Prop := fun _ _ => True
  have hhead : t.otherwiseRows.head? = some a := by rw [hfbList]; rfl
  have hfbEdge : ActionMatches a (edgeFn a) := by
    obtain ⟨hid,hact⟩ := fallback_other_value hfbEx' a (by rw [hfbList]; simp)
    have hz : (a.id = "z") = False := by rw [hid]; decide
    simp [edgeFn,hz,hact,ActionMatches]
  let L : GeneralLowering t.widths Unit t :=
    { arm := fun _ => .member 1 0
      owner := ownerFn
      frame := frameFn
      edge := edgeFn
      accepts := acceptFn
      edgeOK := by
        intro r hr
        rcases mixed_ordered_action hord r hr with ⟨hid,hact⟩ | ⟨hne,hact⟩
        · simp [edgeFn,hid,hact,ActionMatches]
        · have hz : (r.id = "z") = False := by simp [hne]
          simp [edgeFn,hz,hact,ActionMatches]
      armOK := by
        intro r hr
        rcases mixed_ordered_action hord r hr with ⟨hid,_⟩ | ⟨hne,_⟩
        · simp [edgeFn,hid]
        · have hz : (r.id = "z") = False := by simp [hne]
          simp [edgeFn,hz]
      writable := by
        intro r hr
        by_cases hz : r.id = "z" <;> simp [edgeFn,hz]
      fallbackSource := t.otherwiseRows.head?
      fallbackSourceEq := rfl
      fallback := (t.otherwiseRows.head?).bind
        (fun r => some ⟨t.ordered.length,ownerFn r,frameFn r,edgeFn r,acceptFn r⟩)
      fallbackBuild := rfl
      fallbackOK := by
        intro r hr
        have hra : r = a := by
          rw [hfbList] at hr
          exact (Option.some.inj hr).symm
        subst r
        obtain ⟨hid,hact⟩ := fallback_other_value hfbEx' a (by rw [hfbList]; simp)
        have hz : (a.id = "z") = False := by rw [hid]; decide
        simp [edgeFn,hz,hact,ActionMatches] }
  let S : SourceView Unit :=
    { arm := .member 1 0
      owner := ownerFn
      frame := frameFn
      edge := edgeFn
      accepts := acceptFn
      fallback := t.otherwiseRows.head? }
  have hExact : GeneralLoweringExact L S := by
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro r hr
      rfl
    · intro r hr
      rfl
    · intro r
      exact ⟨rfl,rfl,rfl,fun _ => Iff.rfl⟩
    · rfl
    · intro r hr
      dsimp only [L,S] at hr ⊢
      rw [hr]
      simp
  refine ⟨t,ht,S,L,hExact,?_ ,?_⟩
  · intro r hr hz
    simp [L,edgeFn,hz]
  · refine ⟨a,?_ ,?_⟩
    · simp [L,hfbList]
    · have hz : (a.id = "z") = False := by rw [haid]; decide
      simp [L,edgeFn,hz]

noncomputable def gspecOf (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t)
    (L : GeneralLowering t.widths X t) (r : RowOptions.Row) (hr : r ∈ t.ordered) :
    RowSpec t.widths X :=
  let h := ordered_test_some a site n keys xs t ht r hr
  let ts := Classical.choose (Option.isSome_iff_exists.mp h)
  { row := r
    tests := ts
    testExact := Classical.choose_spec (Option.isSome_iff_exists.mp h)
    owner := L.owner r
    frame := L.frame r
    edge := L.edge r
    accepts := L.accepts r }

noncomputable def gspecsOf (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t) :
    List (RowSpec t.widths X) :=
  t.ordered.attach.map fun r => gspecOf a site n keys xs t ht L r.1 r.2

theorem gspecsOf_rows (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t) :
    (gspecsOf (X := X) a site n keys xs t ht L).map RowSpec.row = t.ordered := by
  simp [gspecsOf,gspecOf]

theorem gspecsOf_fields (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (s : RowSpec t.widths X)
    (hs : s ∈ gspecsOf (X := X) a site n keys xs t ht L) :
    s.owner = L.owner s.row ∧ s.frame = L.frame s.row ∧
      s.edge = L.edge s.row ∧ ∀ x, s.accepts x ↔ L.accepts s.row x := by
  simp only [gspecsOf,List.mem_map] at hs
  obtain ⟨p,hp,rfl⟩ := hs
  simp [gspecOf]

theorem gcompiled_first_source (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (k : ObjectRows.Key) (r : RowOptions.Row)
    (hfind : t.ordered.find? (CallPaths.hitsKey t.widths k) = some r) :
    let specs := gspecsOf (X := X) a site n keys xs t ht L
    ∃ e, ObjectRows.first k (compile specs) = some e ∧
      e.owner = L.owner r ∧ e.frame = L.frame r ∧ e.edge = L.edge r ∧
      (∀ x, e.accepts x ↔ L.accepts r x) := by
  intro specs
  have hrows := gspecsOf_rows (X := X) a site n keys xs t ht L
  have hmapfind : (specs.map RowSpec.row).find?
      (CallPaths.hitsKey t.widths k) = some r := by
    rw [hrows]
    exact hfind
  have hspecfind : (specs.find?
      (fun s => ObjectRows.tuple s.tests k)).map RowSpec.row = some r := by
    rw [← source_hits_spec (X := X) (ws := t.widths) specs k]
    exact hmapfind
  cases hspec : specs.find? (fun s => ObjectRows.tuple s.tests k) with
  | none => simp [hspec] at hspecfind
  | some s =>
    have hsr : s.row = r := by simpa [hspec] using hspecfind
    obtain ⟨pre,post,eq,no⟩ := find_split _ specs s hspec
    have hhm : ObjectRows.matchesKey s.tests k :=
      (ObjectRows.tuple_exact _ _).mp
        (List.find?_some (p := fun x : RowSpec t.widths X => ObjectRows.tuple x.tests k) hspec)
    have hfirst : ObjectRows.first k (compile specs) =
        some ⟨pre.length,s.owner,s.frame,s.edge,s.accepts⟩ := by
      rw [compile,first_compileFrom_exact]
      refine ⟨pre,s,post,eq,?_ ,hhm,?_⟩
      · intro q hq
        have hfalse := no q hq
        intro hk
        have htup : ObjectRows.tuple q.tests k = true :=
          (ObjectRows.tuple_exact _ _).mpr hk
        simp [htup] at hfalse
      · simp
    refine ⟨⟨pre.length,s.owner,s.frame,s.edge,s.accepts⟩,hfirst,?_⟩
    have hsmem : s ∈ specs := by
      rw [eq]
      exact List.mem_append_right _ (by simp)
    have hfld := gspecsOf_fields a site n keys xs t ht L s hsmem
    rw [hsr] at hfld
    exact ⟨hfld.1,hfld.2.1,hfld.2.2.1,hfld.2.2.2⟩

theorem gcompiled_first_none (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (k : ObjectRows.Key)
    (hord : t.ordered.find? (CallPaths.hitsKey t.widths k) = none) :
    let specs := gspecsOf (X := X) a site n keys xs t ht L
    ObjectRows.first k (compile specs) = none := by
  intro specs
  have hrows := gspecsOf_rows (X := X) a site n keys xs t ht L
  have hmapfind : (specs.map RowSpec.row).find?
      (CallPaths.hitsKey t.widths k) = none := by
    rw [hrows]
    exact hord
  have hspecmap : (specs.find?
      (fun s => ObjectRows.tuple s.tests k)).map RowSpec.row = none := by
    rw [← source_hits_spec (X := X) (ws := t.widths) specs k]
    exact hmapfind
  have hspecnone : specs.find? (fun s => ObjectRows.tuple s.tests k) = none := by
    cases hspec : specs.find? (fun s => ObjectRows.tuple s.tests k) with
    | none => rfl
    | some s => simp [hspec] at hspecmap
  rw [ObjectRows.missing]
  intro r hr
  obtain ⟨s,hs,htests,_⟩ := compileFrom_mem (i := 0) (by simpa [compile] using hr)
  intro hm
  have htrue : ObjectRows.tuple s.tests k = true := by
    rw [← htests]
    exact (ObjectRows.tuple_exact _ _).mpr hm
  exact (List.find?_eq_none.mp hspecnone s hs) htrue

theorem gcompiled_lookup_source_ordered (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (k : ObjectRows.Key) (r : RowOptions.Row)
    (hwithin : ObjectRows.within t.widths k = true)
    (hord : t.ordered.find? (CallPaths.hitsKey t.widths k) = some r) :
    let specs := gspecsOf (X := X) a site n keys xs t ht L
    ∃ e, ObjectRows.lookup t.widths (compile specs) L.fallback (some k) = .chosen e ∧
      e.owner = L.owner r ∧ e.frame = L.frame r ∧ e.edge = L.edge r ∧
      (∀ x, e.accepts x ↔ L.accepts r x) := by
  intro specs
  obtain ⟨e,hfirst,ho,hf,he,hacc⟩ :=
    gcompiled_first_source a site n keys xs t ht L k r hord
  refine ⟨e,?_ ,ho,hf,he,hacc⟩
  simp only [ObjectRows.lookup]
  rw [hwithin]
  simp only [if_true]
  rw [hfirst]
  simp

theorem gcompiled_lookup_source_none (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (k : ObjectRows.Key)
    (hwithin : ObjectRows.within t.widths k = true)
    (hord : t.ordered.find? (CallPaths.hitsKey t.widths k) = none)
    (hfb : t.otherwiseRows.head? = none) :
    let specs := gspecsOf (X := X) a site n keys xs t ht L
    ObjectRows.lookup t.widths (compile specs) L.fallback (some k) = .miss := by
  intro specs
  have hfirst := gcompiled_first_none a site n keys xs t ht L k hord
  change ObjectRows.first k (compile specs) = none at hfirst
  have hfallback : L.fallback = none := by
    rw [← L.fallbackBuild,L.fallbackSourceEq]
    simp [hfb]
  simp only [ObjectRows.lookup]
  rw [hwithin]
  simp only [if_true]
  rw [hfirst,hfallback]
  simp

theorem gcompiled_lookup_source_fallback (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (k : ObjectRows.Key) (r : RowOptions.Row)
    (hwithin : ObjectRows.within t.widths k = true)
    (hord : t.ordered.find? (CallPaths.hitsKey t.widths k) = none)
    (hfb : t.otherwiseRows.head? = some r) :
    let specs := gspecsOf (X := X) a site n keys xs t ht L
    ∃ e, ObjectRows.lookup t.widths (compile specs) L.fallback (some k) = .chosen e ∧
      e = ⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩ := by
  intro specs
  have hfirst := gcompiled_first_none a site n keys xs t ht L k hord
  change ObjectRows.first k (compile specs) = none at hfirst
  have hfsrc : L.fallbackSource = some r := by
    rw [L.fallbackSourceEq]
    exact hfb
  have hfbEq : L.fallback =
      some ⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩ := by
    have hb := L.fallbackBuild
    rw [hfsrc] at hb
    simpa using hb.symm
  refine ⟨⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩,?_ ,rfl⟩
  simp only [ObjectRows.lookup]
  rw [hwithin]
  simp only [if_true]
  rw [hfirst,hfbEq]
  simp

noncomputable def gselector (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) : OneChoice.SiteTable X :=
  ⟨columns,compile (gspecsOf (X := X) a site n keys xs t ht L),L.fallback,
    staticOK,alias,inverse,forward,entry⟩

theorem gselector_certified (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (x : Supply.Shape) (k : ObjectRows.Key) (e : ObjectRows.Entry X) :
    (Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) x)).2 = .ok ⟨k,e⟩ ↔
      (∀ col ∈ columns, Supply.Ready col) ∧
      ∃ q, Supply.Requested columns x q ∧
        OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry) q = some k ∧
        ObjectRows.EffectiveRow
          (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e :=
  OneChoice.certified _ x k e

theorem gselector_paid (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (x : Supply.Shape) (lim : Budget.Vector) (b c : Budget.Book)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X) :
    let r := gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry
    let fees := (r.columns.flatMap Supply.costs).map Located.Tick.cost ++
      (OneChoice.inverse r).cost ::
        (Decision.visits k (r.rows.map ObjectRows.compile)).map Dispatch.cost
    Located.run lim b (OneChoice.request r x) = (c,.done (.ok ⟨k,e⟩)) ↔
      (∀ col ∈ r.columns, Supply.Ready col) ∧
      (∃ q, Supply.Requested r.columns x q ∧ OneChoice.resolved r q = some k ∧
        ObjectRows.EffectiveRow r.rows r.complement k e) ∧
      (∀ d, Prefixes.required b fees d ≤ lim d) ∧ Prefixes.finish b fees = c :=
  OneChoice.paid _ x lim b c k e

theorem permits_data_value {K : Type} [DecidableEq K] {arm : Inverse.Arm} {k : K}
    {e : Inverse.Edge} (h : Inverse.permits (.data arm) k e = true) :
    e.action = .value arm := by
  cases ha : e.action with
  | value b =>
    simp [Inverse.permits,ha] at h
    simp [h]
  | empty caseId => simp [Inverse.permits,ha] at h
  | nonvalue disposition => simp [Inverse.permits,ha] at h

theorem gselector_evaluate_value (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm) (lim : Budget.Vector) (b c : Budget.Book)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X)
    (hwidth : Supply.widths columns = t.widths)
    (hpaid : Located.run lim b
      (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
        (c,.done (.ok ⟨k,e⟩)))
    (child : ObjectRows.Entry X → X → Bool)
    (s : BoundRows.Instance X) (xv : X)
    (hkey : s.keys s.whereAt = some k) (hbody : s.bodies s.whereAt = some xv) :
    BoundRows.evaluate t.widths
        (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback child s = true ↔
      child e xv = true := by
  have hsp := (gselector_paid a site n keys xs t ht L columns staticOK
    alias inverse forward entry (.value arm) lim b c k e).mp hpaid
  obtain ⟨ready,hq,fees⟩ := hsp
  obtain ⟨q,hreq,hres,heff⟩ := hq
  have hqeq : q = .data arm := by simpa [Supply.Requested] using hreq
  have hw := OneChoice.writable
    (gselector (X := X) a site n keys xs t ht L columns staticOK
      alias inverse forward entry) q k hres
  have hwithin : ObjectRows.within t.widths k = true := by
    have h := hw.1
    change ObjectRows.within (Supply.widths columns) k = true at h
    rw [hwidth] at h
    exact h
  obtain ⟨e0,heff0,hperm⟩ := hw.2.2.2
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e at heff
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0 at heff0
  have hlookup : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e).mpr
        ⟨hwithin,heff⟩
  have hlookup0 : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e0 :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0).mpr
        ⟨hwithin,heff0⟩
  have heq : e0 = e := ObjectRows.lookup_chosen_unique _ _ _ _ _ _ hlookup0 hlookup
  subst e0
  have hperm' : Inverse.permits (.data arm) k e.edge = true := by
    simpa [hqeq] using hperm
  have hact := permits_data_value hperm'
  simp [BoundRows.evaluate,hkey,hbody,hlookup,hact]

theorem gcompiled_chosen_admitted (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X)
    (h : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e) :
    (∃ r ∈ t.ordered, ActionMatches r e.edge ∧ e.edge.writable = true ∧
      (∀ v, e.edge.action = .value v → v = L.arm r)) ∨
    (∃ r, L.fallbackSource = some r ∧ ActionMatches r e.edge ∧
      e.edge.writable = true ∧
      (∀ v, e.edge.action = .value v → v = L.arm r)) := by
  obtain ⟨_,heff⟩ := (ObjectRows.lookup_exact t.widths
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e).mp h
  rcases heff with ⟨pre,r,post,eq,no,yes,entryEq⟩ | ⟨noRows,fbEq⟩
  · left
    have hrmem : r ∈ compile (gspecsOf (X := X) a site n keys xs t ht L) := by
      rw [eq]
      simp
    obtain ⟨s,hs,htests,hedge⟩ := compileFrom_mem (i := 0) (by simpa [compile] using hrmem)
    have hsrow : s.row ∈ t.ordered := by
      have hm : s.row ∈ (gspecsOf (X := X) a site n keys xs t ht L).map RowSpec.row :=
        List.mem_map.mpr ⟨s,hs,rfl⟩
      rwa [gspecsOf_rows (X := X) a site n keys xs t ht L] at hm
    have hfld := gspecsOf_fields a site n keys xs t ht L s hs
    have hedgeEq : e.edge = L.edge s.row := by
      rw [← entryEq, hedge]
      exact hfld.2.2.1
    have hmatch := L.edgeOK s.row hsrow
    have hw := L.writable s.row hsrow
    have harm := L.armOK s.row hsrow
    refine ⟨s.row,hsrow,?_⟩
    refine ⟨by simpa [hedgeEq] using hmatch,by simpa [hedgeEq] using hw,?_⟩
    intro v hv
    have hv' : (L.edge s.row).action = .value v := by rwa [← hedgeEq]
    simpa [hv'] using harm
  · right
    cases hs : L.fallbackSource with
    | none =>
      have hb : L.fallback = none := by
        have hb := L.fallbackBuild
        rw [hs] at hb
        exact hb.symm
      rw [hb] at fbEq
      contradiction
    | some r =>
      have hb : L.fallback =
          some ⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩ := by
        have hb := L.fallbackBuild
        rw [hs] at hb
        exact hb.symm
      have he : e = ⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩ :=
        Option.some.inj (fbEq.symm.trans hb)
      have hok := L.fallbackOK r hs
      subst e
      refine ⟨r,rfl,?_,?_,?_⟩
      · simpa using hok.1
      · simpa using hok.2.1
      · intro v hv
        have hokarm := hok.2.2
        rw [hv] at hokarm
        simpa using hokarm

theorem gcompiled_lookup_of_entry (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (i : ClosureProgram.Input) (p : ClosureProgram.Program) (k : ObjectRows.Key)
    (hwithin : ObjectRows.within t.widths k = true) {out : CallPaths.Entry}
    (hentry : CallPaths.entry i p t k = some out) :
    let specs := gspecsOf (X := X) a site n keys xs t ht L
    ∃ r e, out.dispatch = some (r.id,k) ∧
      ObjectRows.lookup t.widths (compile specs) L.fallback (some k) = .chosen e ∧
      e.owner = L.owner r ∧ e.frame = L.frame r ∧ e.edge = L.edge r ∧
      (∀ x, e.accepts x ↔ L.accepts r x) := by
  intro specs
  obtain ⟨r,hs,hout⟩ := entry_selected hentry
  cases hord : t.ordered.find? (CallPaths.hitsKey t.widths k) with
  | some q =>
    have hqr : q = r := by simpa [hord] using hs
    subst hqr
    obtain ⟨e,hlookup,ho,hf,he,hacc⟩ :=
      gcompiled_lookup_source_ordered a site n keys xs t ht L k q hwithin hord
    exact ⟨q,e,hout,hlookup,ho,hf,he,hacc⟩
  | none =>
    have hfb : t.otherwiseRows.head? = some r := by simpa [hord] using hs
    obtain ⟨e,hlookup,heq⟩ :=
      gcompiled_lookup_source_fallback a site n keys xs t ht L k r hwithin hord hfb
    subst heq
    exact ⟨r,⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩,
      hout,hlookup,rfl,rfl,rfl,fun _ => Iff.rfl⟩

theorem groot_lookup (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (i : ClosureProgram.Input) (p : ClosureProgram.Program) (mode : ChoiceSources.KindOf)
    (k : ObjectRows.Key) (hwithin : ObjectRows.within t.widths k = true)
    (hdispatch : p.entry.selected = .dispatch mode t) {out : CallPaths.Entry}
    (hentry : CallPaths.entry i p t k = some out) :
    let specs := gspecsOf (X := X) a site n keys xs t ht L
    out ∈ CallPaths.roots i p ∧
      ∃ r e, out.dispatch = some (r.id,k) ∧
        ObjectRows.lookup t.widths (compile specs) L.fallback (some k) = .chosen e ∧
        e.owner = L.owner r ∧ e.frame = L.frame r ∧ e.edge = L.edge r ∧
        (∀ x, e.accepts x ↔ L.accepts r x) := by
  intro specs
  have root := CallPaths.dispatched hdispatch hwithin hentry
  obtain ⟨r,e,hout,hlookup,ho,hf,he,hacc⟩ :=
    gcompiled_lookup_of_entry a site n keys xs t ht L i p k hwithin hentry
  exact ⟨root,⟨r,e,hout,hlookup,ho,hf,he,hacc⟩⟩

theorem permits_unit_empty {K : Type} [DecidableEq K] {i : Nat} {retained k : K}
    {e : Inverse.Edge} (h : Inverse.permits (.unit i retained) k e = true) :
    e.action = .empty i := by
  cases ha : e.action with
  | value b => simp [Inverse.permits,ha] at h
  | empty caseId =>
    simp [Inverse.permits,ha] at h
    have hcase : i = caseId := by simpa using h.2.1
    simp [hcase]
  | nonvalue disposition => simp [Inverse.permits,ha] at h

theorem gselector_evaluate_empty (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (caseId : Nat) (lim : Budget.Vector) (b c : Budget.Book)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X)
    (hwidth : Supply.widths columns = t.widths)
    (hpaid : Located.run lim b
      (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty caseId)) =
        (c,.done (.ok ⟨k,e⟩)))
    (child : ObjectRows.Entry X → X → Bool)
    (s : BoundRows.Instance X) (xv : X)
    (hkey : s.keys s.whereAt = some k) (hbody : s.bodies s.whereAt = some xv) :
    BoundRows.evaluate t.widths
        (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback child s = false := by
  have hsp := (gselector_paid a site n keys xs t ht L columns staticOK
    alias inverse forward entry (.empty caseId) lim b c k e).mp hpaid
  obtain ⟨ready,hq,fees⟩ := hsp
  obtain ⟨q,hreq,hres,heff⟩ := hq
  obtain ⟨retained,hretained,hqeq⟩ := by simpa [Supply.Requested] using hreq
  have hw := OneChoice.writable
    (gselector (X := X) a site n keys xs t ht L columns staticOK
      alias inverse forward entry) q k hres
  have hwithin : ObjectRows.within t.widths k = true := by
    have h := hw.1
    change ObjectRows.within (Supply.widths columns) k = true at h
    rw [hwidth] at h
    exact h
  obtain ⟨e0,heff0,hperm⟩ := hw.2.2.2
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e at heff
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0 at heff0
  have hlookup : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e).mpr
        ⟨hwithin,heff⟩
  have hlookup0 : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e0 :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0).mpr
        ⟨hwithin,heff0⟩
  have heq : e0 = e := ObjectRows.lookup_chosen_unique _ _ _ _ _ _ hlookup0 hlookup
  subst e0
  have hperm' : Inverse.permits (.unit caseId retained) k e.edge = true := by
    simpa [hqeq] using hperm
  have hact := permits_unit_empty hperm'
  simp [BoundRows.evaluate,hkey,hbody,hlookup,hact]

theorem gcompiled_first_exact (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X) :
    let specs := gspecsOf (X := X) a site n keys xs t ht L
    ObjectRows.first k (compile specs) = some e ↔
      ∃ pre s post, specs = pre ++ s :: post ∧
        (∀ a ∈ pre, ¬ ObjectRows.matchesKey a.tests k) ∧
        ObjectRows.matchesKey s.tests k ∧
        e = ⟨pre.length,L.owner s.row,L.frame s.row,L.edge s.row,L.accepts s.row⟩ := by
  intro specs
  rw [compile,first_compileFrom_exact]
  constructor
  · rintro ⟨pre,s,post,eq,no,hm,he⟩
    have hsmem : s ∈ specs := by
      rw [eq]
      exact List.mem_append_right _ (by simp)
    have hfld := gspecsOf_fields a site n keys xs t ht L s hsmem
    refine ⟨pre,s,post,eq,no,hm,?_⟩
    rw [he]
    simp only [Nat.zero_add]
    rw [hfld.1,hfld.2.1,hfld.2.2.1]
    congr 1
    funext x
    exact propext (hfld.2.2.2 x)
  · rintro ⟨pre,s,post,eq,no,hm,he⟩
    refine ⟨pre,s,post,eq,no,hm,?_⟩
    have hsmem : s ∈ specs := by
      rw [eq]
      exact List.mem_append_right _ (by simp)
    have hfld := gspecsOf_fields a site n keys xs t ht L s hsmem
    rw [he]
    simp only [Nat.zero_add]
    rw [← hfld.1,← hfld.2.1,← hfld.2.2.1]
    congr 1
    funext x
    exact propext (hfld.2.2.2 x).symm

theorem gselector_evaluate_value_admitted (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm) (lim : Budget.Vector) (b c : Budget.Book)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X)
    (hwidth : Supply.widths columns = t.widths)
    (hpaid : Located.run lim b
      (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
        (c,.done (.ok ⟨k,e⟩)))
    (child : ObjectRows.Entry X → X → Bool)
    (s : BoundRows.Instance X) (xv : X)
    (hkey : s.keys s.whereAt = some k) (hbody : s.bodies s.whereAt = some xv) :
    ∃ r, (r ∈ t.ordered ∨ L.fallbackSource = some r) ∧ arm = L.arm r ∧
      ActionMatches r e.edge ∧ e.edge.writable = true ∧
      (BoundRows.evaluate t.widths
        (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback child s = true ↔
        child e xv = true) := by
  have heval := gselector_evaluate_value a site n keys xs t ht L columns staticOK
    alias inverse forward entry arm lim b c k e hwidth hpaid child s xv hkey hbody
  have hsp := (gselector_paid a site n keys xs t ht L columns staticOK
    alias inverse forward entry (.value arm) lim b c k e).mp hpaid
  obtain ⟨ready,hq,fees⟩ := hsp
  obtain ⟨q,hreq,hres,heff⟩ := hq
  have hqeq : q = .data arm := by simpa [Supply.Requested] using hreq
  have hw := OneChoice.writable
    (gselector (X := X) a site n keys xs t ht L columns staticOK
      alias inverse forward entry) q k hres
  have hwithin : ObjectRows.within t.widths k = true := by
    have h := hw.1
    change ObjectRows.within (Supply.widths columns) k = true at h
    rw [hwidth] at h
    exact h
  obtain ⟨e0,heff0,hperm⟩ := hw.2.2.2
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e at heff
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0 at heff0
  have hlookup : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e).mpr
        ⟨hwithin,heff⟩
  have hlookup0 : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e0 :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0).mpr
        ⟨hwithin,heff0⟩
  have heq : e0 = e := ObjectRows.lookup_chosen_unique _ _ _ _ _ _ hlookup0 hlookup
  subst e0
  have hperm' : Inverse.permits (.data arm) k e.edge = true := by
    simpa [hqeq] using hperm
  have hact : e.edge.action = .value arm := permits_data_value hperm'
  rcases gcompiled_chosen_admitted a site n keys xs t ht L k e hlookup with
    ⟨r,hr,hmatch,hwrit,hval⟩ | ⟨r,hr,hmatch,hwrit,hval⟩
  · exact ⟨r,Or.inl hr,hval arm hact,hmatch,hwrit,heval⟩
  · exact ⟨r,Or.inr hr,hval arm hact,hmatch,hwrit,heval⟩

theorem gselector_evaluate_empty_admitted (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (caseId : Nat) (lim : Budget.Vector) (b c : Budget.Book)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X)
    (hwidth : Supply.widths columns = t.widths)
    (hpaid : Located.run lim b
      (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty caseId)) =
        (c,.done (.ok ⟨k,e⟩)))
    (child : ObjectRows.Entry X → X → Bool)
    (s : BoundRows.Instance X) (xv : X)
    (hkey : s.keys s.whereAt = some k) (hbody : s.bodies s.whereAt = some xv) :
    ∃ r, (r ∈ t.ordered ∨ L.fallbackSource = some r) ∧
      e.edge.action = .empty caseId ∧ ActionMatches r e.edge ∧
      e.edge.writable = true ∧
      BoundRows.evaluate t.widths
        (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback child s = false := by
  have heval := gselector_evaluate_empty a site n keys xs t ht L columns staticOK
    alias inverse forward entry caseId lim b c k e hwidth hpaid child s xv hkey hbody
  have hsp := (gselector_paid a site n keys xs t ht L columns staticOK
    alias inverse forward entry (.empty caseId) lim b c k e).mp hpaid
  obtain ⟨ready,hq,fees⟩ := hsp
  obtain ⟨q,hreq,hres,heff⟩ := hq
  obtain ⟨retained,hretained,hqeq⟩ := by simpa [Supply.Requested] using hreq
  have hw := OneChoice.writable
    (gselector (X := X) a site n keys xs t ht L columns staticOK
      alias inverse forward entry) q k hres
  have hwithin : ObjectRows.within t.widths k = true := by
    have h := hw.1
    change ObjectRows.within (Supply.widths columns) k = true at h
    rw [hwidth] at h
    exact h
  obtain ⟨e0,heff0,hperm⟩ := hw.2.2.2
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e at heff
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0 at heff0
  have hlookup : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e).mpr
        ⟨hwithin,heff⟩
  have hlookup0 : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e0 :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0).mpr
        ⟨hwithin,heff0⟩
  have heq : e0 = e := ObjectRows.lookup_chosen_unique _ _ _ _ _ _ hlookup0 hlookup
  subst e0
  have hperm' : Inverse.permits (.unit caseId retained) k e.edge = true := by
    simpa [hqeq] using hperm
  have hact : e.edge.action = .empty caseId := permits_unit_empty hperm'
  rcases gcompiled_chosen_admitted a site n keys xs t ht L k e hlookup with
    ⟨r,hr,hmatch,hwrit,_⟩ | ⟨r,hr,hmatch,hwrit,_⟩
  · exact ⟨r,Or.inl hr,hact,hmatch,hwrit,heval⟩
  · exact ⟨r,Or.inr hr,hact,hmatch,hwrit,heval⟩

def GCompiledAdmitted (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (dom : List ObjectRows.Key) (evidence : ObjectRows.Key → Bool) : Prop :=
  ObjectRows.RowsFits t.widths (compile (gspecsOf (X := X) a site n keys xs t ht L)) ∧
  ObjectRows.IdsDistinct (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback ∧
  ObjectRows.DomainSound t.widths dom ∧ ObjectRows.EvidenceSound t.widths evidence ∧
  (∀ r ∈ compile (gspecsOf (X := X) a site n keys xs t ht L),
    ∃ s ∈ gspecsOf (X := X) a site n keys xs t ht L,
      r.entry.edge = L.edge s.row ∧ ActionMatches s.row r.entry.edge ∧
      r.entry.edge.writable = true ∧
      (∀ v, r.entry.edge.action = .value v → v = L.arm s.row)) ∧
  (∀ e, L.fallback = some e →
    ∃ r, L.fallbackSource = some r ∧ e.edge = L.edge r ∧
      ActionMatches r e.edge ∧ e.edge.writable = true ∧
      (∀ v, e.edge.action = .value v → v = L.arm r))

theorem gcompiled_admitted (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (dom : List ObjectRows.Key) (evidence : ObjectRows.Key → Bool)
    (hDom : ObjectRows.DomainSound t.widths dom)
    (hEv : ObjectRows.EvidenceSound t.widths evidence) :
    GCompiledAdmitted (X := X) a site n keys xs t ht L dom evidence := by
  let specs := gspecsOf (X := X) a site n keys xs t ht L
  have hlen : specs.length = t.ordered.length := by simp [specs,gspecsOf]
  have hrows : ObjectRows.RowsFits t.widths (compile specs) := by
    intro r hr
    obtain ⟨s,hs,htests,_⟩ := compileFrom_mem (i := 0) (by simpa [compile] using hr)
    rw [htests]
    exact mask_fits_ordinary s.testExact
  have hfbId : ∀ e, L.fallback = some e → e.id = specs.length := by
    intro e he
    cases hs : L.fallbackSource with
    | none =>
      have hb : L.fallback = none := by
        have hb := L.fallbackBuild
        rw [hs] at hb
        exact hb.symm
      rw [hb] at he
      contradiction
    | some r =>
      have hb : L.fallback =
          some ⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩ := by
        have hb := L.fallbackBuild
        rw [hs] at hb
        exact hb.symm
      have heq : e = ⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩ :=
        Option.some.inj (he.symm.trans hb)
      rw [heq,← hlen]
  have hids : ObjectRows.IdsDistinct (compile specs) L.fallback := by
    refine ⟨compile_ids_nodup specs,?_⟩
    intro r hr e he
    have hlt : r.entry.id < specs.length := by
      have hmem : r.entry.id ∈ (compile specs).map (fun r => r.entry.id) :=
        List.mem_map.mpr ⟨r,hr,rfl⟩
      have h := compileFrom_ids_lt (specs := specs) (i := 0)
        (by simpa [compile] using hmem)
      simpa using h
    have hid := hfbId e he
    omega
  have hord : ∀ r ∈ compile specs,
      ∃ s ∈ specs, r.entry.edge = L.edge s.row ∧
        ActionMatches s.row r.entry.edge ∧ r.entry.edge.writable = true ∧
        (∀ v, r.entry.edge.action = .value v → v = L.arm s.row) := by
    intro r hr
    obtain ⟨s,hs,htests,hedge⟩ := compileFrom_mem (i := 0) (by simpa [compile] using hr)
    have hsrow : s.row ∈ t.ordered := by
      have hm : s.row ∈ specs.map RowSpec.row := List.mem_map.mpr ⟨s,hs,rfl⟩
      rwa [gspecsOf_rows (X := X) a site n keys xs t ht L] at hm
    have hfld := gspecsOf_fields a site n keys xs t ht L s hs
    have hedgeEq : r.entry.edge = L.edge s.row := by
      rw [hedge,hfld.2.2.1]
    refine ⟨s,hs,hedgeEq,?_,?_,?_⟩
    · simpa [hedgeEq] using L.edgeOK s.row hsrow
    · simpa [hedgeEq] using L.writable s.row hsrow
    · intro v hv
      have hv' : (L.edge s.row).action = .value v := by rwa [← hedgeEq]
      simpa [hv'] using L.armOK s.row hsrow
  have hfb : ∀ e, L.fallback = some e →
      ∃ r, L.fallbackSource = some r ∧ e.edge = L.edge r ∧
        ActionMatches r e.edge ∧ e.edge.writable = true ∧
        (∀ v, e.edge.action = .value v → v = L.arm r) := by
    intro e he
    cases hs : L.fallbackSource with
    | none =>
      have hb : L.fallback = none := by
        have hb := L.fallbackBuild
        rw [hs] at hb
        exact hb.symm
      rw [hb] at he
      contradiction
    | some r =>
      have hb : L.fallback =
          some ⟨t.ordered.length,L.owner r,L.frame r,L.edge r,L.accepts r⟩ := by
        have hb := L.fallbackBuild
        rw [hs] at hb
        exact hb.symm
      have heq : e = ⟨t.ordered.length,L.owner r,L.frame r, L.edge r,L.accepts r⟩ :=
        Option.some.inj (he.symm.trans hb)
      have hok := L.fallbackOK r hs
      subst e
      refine ⟨r,rfl,rfl,?_,?_,?_⟩
      · simpa using hok.1
      · simpa using hok.2.1
      · intro v hv
        have hokarm := hok.2.2
        rw [hv] at hokarm
        simpa using hokarm
  exact ⟨hrows,hids,hDom,hEv,hord,hfb⟩

theorem gselector_unready_rejected (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (x : Supply.Shape)
    (hready : ¬ ∀ col ∈ columns, Supply.Ready col)
    (p : OneChoice.Pick X) :
    (Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) x)).2 ≠ .ok p := by
  intro h
  cases p with
  | mk k e =>
    exact hready ((gselector_certified a site n keys xs t ht L columns staticOK
      alias inverse forward entry x k e).mp h).1

theorem gselector_malformed_rejected (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (p : OneChoice.Pick X) :
    (Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) .malformed)).2 ≠ .ok p := by
  intro h
  cases p with
  | mk k e =>
    obtain ⟨_,q,hreq,_,_⟩ := (gselector_certified a site n keys xs t ht L columns
      staticOK alias inverse forward entry .malformed k e).mp h
    simp [Supply.Requested] at hreq

theorem gselector_unresolved_rejected (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (x : Supply.Shape)
    (hno : ∀ q, Supply.Requested columns x q →
      OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) q = none)
    (p : OneChoice.Pick X) :
    (Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) x)).2 ≠ .ok p := by
  intro h
  cases p with
  | mk k e =>
    obtain ⟨_,q,hreq,hres,_⟩ := (gselector_certified a site n keys xs t ht L columns
      staticOK alias inverse forward entry x k e).mp h
    rw [hno q hreq] at hres
    contradiction

theorem gselector_malformed_trace (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) :
    (Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) .malformed)).2 =
        .error .outOfDomain := rfl

theorem gselector_malformed_run (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (lim : Budget.Vector) (b : Budget.Book) :
    Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) .malformed) =
        (b,.done (.error .outOfDomain)) := rfl

theorem gselector_prepare_error (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (x : Supply.Shape) (d : Dispatch.Stop)
    (h : (Located.trace (Supply.prepare columns x)).2 = .error d) :
    (Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) x)).2 = .error d := by
  have hseq := (OneChoice.sequence (Supply.prepare columns x)
    (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry))).2
  change (Located.trace (OneChoice.bind (Supply.prepare columns x)
    (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry)))).2 = .error d
  rw [hseq,h]

theorem gather_trace_error_of_unready {V : Type} (last : Unit → Supply.Program V)
    (cs : List Supply.Column)
    (hnot : ¬ ∀ c ∈ cs, Supply.Ready c) :
    ∃ d, (Located.trace (Supply.gather last cs)).2 = .error d := by
  induction cs with
  | nil => exact (hnot (by intro c hc; simp at hc)).elim
  | cons c cs ih =>
    cases hc : c.source with
    | derive =>
      have htail : ¬ ∀ d ∈ cs, Supply.Ready d := by
        intro hall
        apply hnot
        intro d hd
        rcases List.mem_cons.mp hd with rfl | hd'
        · simp [Supply.Ready,hc]
        · exact hall d hd'
      simpa [Supply.gather,hc] using ih htail
    | require i value fee =>
      cases value with
      | none =>
        refine ⟨.unavailable,?_⟩
        simp [Supply.gather,hc,Located.trace]
      | some n =>
        by_cases hlt : n < 2 ^ c.width
        · have htail : ¬ ∀ d ∈ cs, Supply.Ready d := by
            intro hall
            apply hnot
            intro d hd
            rcases List.mem_cons.mp hd with hdc | hd'
            · rw [hdc]
              simpa [Supply.Ready,hc] using
                (show ∃ j, some n = some j ∧ j < 2 ^ c.width from ⟨n,rfl,hlt⟩)
            · exact hall d hd'
          simpa [Supply.gather,hc,hlt] using ih htail
        · refine ⟨.outOfDomain,?_⟩
          simp [Supply.gather,hc,hlt,Located.trace]

theorem prepare_trace_error_of_unready (cs : List Supply.Column) (x : Supply.Shape)
    (hnot : ¬ ∀ c ∈ cs, Supply.Ready c) :
    ∃ d, (Located.trace (Supply.prepare cs x)).2 = .error d := by
  cases x with
  | malformed => exact ⟨.outOfDomain,rfl⟩
  | value a =>
    simpa [Supply.prepare] using
      gather_trace_error_of_unready (fun _ => Supply.shape cs (.value a)) cs hnot
  | empty i =>
    simpa [Supply.prepare] using
      gather_trace_error_of_unready (fun _ => Supply.shape cs (.empty i)) cs hnot

def prepareFirstError : List Supply.Column → Option Dispatch.Stop
  | [] => none
  | c :: cs =>
    match c.source with
    | .derive => prepareFirstError cs
    | .require _ none _ => some .unavailable
    | .require _ (some n) _ =>
      if n < 2 ^ c.width then prepareFirstError cs else some .outOfDomain

theorem gather_trace_error_first {V : Type} (last : Unit → Supply.Program V)
    (cs : List Supply.Column)
    (hnot : ¬ ∀ c ∈ cs, Supply.Ready c) :
    ∃ d, prepareFirstError cs = some d ∧
      (Located.trace (Supply.gather last cs)).2 = .error d := by
  induction cs with
  | nil => exact (hnot (by intro c hc; simp at hc)).elim
  | cons c cs ih =>
    cases hc : c.source with
    | derive =>
      have htail : ¬ ∀ d ∈ cs, Supply.Ready d := by
        intro hall
        apply hnot
        intro d hd
        rcases List.mem_cons.mp hd with hdc | hd'
        · rw [hdc]; simp [Supply.Ready,hc]
        · exact hall d hd'
      obtain ⟨d,hd,h⟩ := ih htail
      refine ⟨d,?_ ,?_⟩
      · simp [prepareFirstError,hc,hd]
      · simpa [Supply.gather,hc] using h
    | require i value fee =>
      cases value with
      | none =>
        refine ⟨.unavailable,by simp [prepareFirstError,hc],?_⟩
        simp [Supply.gather,hc,Located.trace]
      | some n =>
        by_cases hlt : n < 2 ^ c.width
        · have htail : ¬ ∀ d ∈ cs, Supply.Ready d := by
            intro hall
            apply hnot
            intro d hd
            rcases List.mem_cons.mp hd with hdc | hd'
            · rw [hdc]
              simpa [Supply.Ready,hc] using
                (show ∃ j, some n = some j ∧ j < 2 ^ c.width from ⟨n,rfl,hlt⟩)
            · exact hall d hd'
          obtain ⟨d,hd,h⟩ := ih htail
          refine ⟨d,?_ ,?_⟩
          · simp [prepareFirstError,hc,hlt,hd]
          · simpa [Supply.gather,hc,hlt] using h
        · refine ⟨.outOfDomain,by simp [prepareFirstError,hc,hlt],?_⟩
          simp [Supply.gather,hc,hlt,Located.trace]

theorem prepare_trace_error_first_value (cs : List Supply.Column) (a : Inverse.Arm)
    (hnot : ¬ ∀ c ∈ cs, Supply.Ready c) :
    ∃ d, prepareFirstError cs = some d ∧
      (Located.trace (Supply.prepare cs (.value a))).2 = .error d := by
  simpa [Supply.prepare] using
    gather_trace_error_first (fun _ => Supply.shape cs (.value a)) cs hnot

theorem prepare_trace_error_first_empty (cs : List Supply.Column) (i : Nat)
    (hnot : ¬ ∀ c ∈ cs, Supply.Ready c) :
    ∃ d, prepareFirstError cs = some d ∧
      (Located.trace (Supply.prepare cs (.empty i))).2 = .error d := by
  simpa [Supply.prepare] using
    gather_trace_error_first (fun _ => Supply.shape cs (.empty i)) cs hnot

theorem located_run_not_ok_of_trace_not_ok {V D : Type} (p : Located.Plan V D)
    (h : ∀ v, (Located.trace p).2 ≠ .ok v) (lim : Budget.Vector) (b t : Budget.Book)
    (v : V) :
    Located.run lim b p ≠ (t,.done (.ok v)) := by
  intro hr
  have hf := (Located.full lim b t p (.ok v)).mp hr
  exact h v hf.2.2

theorem gselector_unready_run_not_ok (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (x : Supply.Shape)
    (hready : ¬ ∀ col ∈ columns, Supply.Ready col)
    (lim : Budget.Vector) (b tbook : Budget.Book) (v : OneChoice.Pick X) :
    Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) x) ≠ (tbook,.done (.ok v)) :=
  located_run_not_ok_of_trace_not_ok _ (fun p =>
    gselector_unready_rejected a site n keys xs t ht L columns staticOK
      alias inverse forward entry x hready p) lim b tbook v

theorem gselector_malformed_run_not_ok (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (lim : Budget.Vector) (b tbook : Budget.Book) (v : OneChoice.Pick X) :
    Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) .malformed) ≠ (tbook,.done (.ok v)) :=
  located_run_not_ok_of_trace_not_ok _ (fun p =>
    gselector_malformed_rejected a site n keys xs t ht L columns staticOK
      alias inverse forward entry p) lim b tbook v

theorem gselector_unresolved_run_not_ok (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (x : Supply.Shape)
    (hno : ∀ q, Supply.Requested columns x q →
      OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) q = none)
    (lim : Budget.Vector) (b tbook : Budget.Book) (v : OneChoice.Pick X) :
    Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) x) ≠ (tbook,.done (.ok v)) :=
  located_run_not_ok_of_trace_not_ok _ (fun p =>
    gselector_unresolved_rejected a site n keys xs t ht L columns staticOK
      alias inverse forward entry x hno p) lim b tbook v

theorem gather_run_classified {V : Type} (last : Unit → Supply.Program V)
    (cs : List Supply.Column) (hnot : ¬ ∀ c ∈ cs, Supply.Ready c)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (t : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (Supply.gather last cs) = (t, .refused i d)) ∨
    (∃ (t : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError cs = some d ∧
      Located.run lim b (Supply.gather last cs) = (t, .done (.error d))) := by
  induction cs generalizing lim b with
  | nil => exact (hnot (by intro c hc; simp at hc)).elim
  | cons c cs ih =>
    cases hc : c.source with
    | derive =>
      have htail : ¬ ∀ d ∈ cs, Supply.Ready d := by
        intro hall
        apply hnot
        intro d hd
        rcases List.mem_cons.mp hd with hdc | hd'
        · rw [hdc]; simp [Supply.Ready,hc]
        · exact hall d hd'
      have hres := ih htail lim b
      simpa [Supply.gather,hc,prepareFirstError] using hres
    | require i value fee =>
      let tick : Located.Tick :=
        ⟨i,⟨i.pos.getD 0,Budget.zero,Budget.zero,fee⟩⟩
      cases value with
      | none =>
        cases hscan : Budget.scan lim (Prefixes.release b tick.cost)
            tick.cost.demand Budget.order with
        | some d =>
          left
          refine ⟨Prefixes.release b tick.cost, i, d, ?_⟩
          simp [Supply.gather,hc,tick,Located.run,hscan]
        | none =>
          right
          refine ⟨Prefixes.next b tick.cost, .unavailable, by simp [prepareFirstError,hc], ?_⟩
          simp [Supply.gather,hc,tick,Located.run,hscan]
      | some n =>
        by_cases hlt : n < 2 ^ c.width
        · have hready : Supply.Ready c := by
            simpa [Supply.Ready,hc] using
              (show ∃ j, some n = some j ∧ j < 2 ^ c.width from ⟨n,rfl,hlt⟩)
          have htail : ¬ ∀ d ∈ cs, Supply.Ready d := by
            intro hall
            apply hnot
            intro d hd
            rcases List.mem_cons.mp hd with hdc | hd'
            · rw [hdc]; exact hready
            · exact hall d hd'
          cases hscan : Budget.scan lim (Prefixes.release b tick.cost)
              tick.cost.demand Budget.order with
          | some d =>
            left
            refine ⟨Prefixes.release b tick.cost, i, d, ?_⟩
            simp [Supply.gather,hc,hlt,tick,Located.run,hscan]
          | none =>
            have hres := ih htail lim (Prefixes.next b tick.cost)
            rcases hres with ⟨t,i,d,hr⟩ | ⟨t,d,hpe,hr⟩
            · left
              refine ⟨t,i,d,?_⟩
              rw [show Located.run lim b (Supply.gather last (c :: cs)) =
                  Located.run lim (Prefixes.next b tick.cost)
                    (Supply.gather last cs) by
                simp [Supply.gather,hc,hlt,tick,Located.run,hscan]]
              exact hr
            · right
              refine ⟨t,d,?_ ,?_⟩
              · simpa [prepareFirstError,hc,hlt] using hpe
              · rw [show Located.run lim b (Supply.gather last (c :: cs)) =
                    Located.run lim (Prefixes.next b tick.cost)
                      (Supply.gather last cs) by
                  simp [Supply.gather,hc,hlt,tick,Located.run,hscan]]
                exact hr
        · cases hscan : Budget.scan lim (Prefixes.release b tick.cost)
              tick.cost.demand Budget.order with
          | some d =>
            left
            refine ⟨Prefixes.release b tick.cost, i, d, ?_⟩
            simp [Supply.gather,hc,hlt,tick,Located.run,hscan]
          | none =>
            right
            refine ⟨Prefixes.next b tick.cost, .outOfDomain, by simp [prepareFirstError,hc,hlt], ?_⟩
            simp [Supply.gather,hc,hlt,tick,Located.run,hscan]

theorem prepare_run_classified_value (cs : List Supply.Column) (a : Inverse.Arm)
    (hnot : ¬ ∀ c ∈ cs, Supply.Ready c)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (t : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (Supply.prepare cs (.value a)) = (t, .refused i d)) ∨
    (∃ (t : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError cs = some d ∧
      Located.run lim b (Supply.prepare cs (.value a)) = (t, .done (.error d))) := by
  simpa [Supply.prepare] using
    gather_run_classified (fun _ => Supply.shape cs (.value a)) cs hnot lim b

theorem prepare_run_classified_empty (cs : List Supply.Column) (slot : Nat)
    (hnot : ¬ ∀ c ∈ cs, Supply.Ready c)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (t : Budget.Book) (i' : Located.Site) (d : Budget.Dim),
      Located.run lim b (Supply.prepare cs (.empty slot)) = (t, .refused i' d)) ∨
    (∃ (t : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError cs = some d ∧
      Located.run lim b (Supply.prepare cs (.empty slot)) = (t, .done (.error d))) := by
  simpa [Supply.prepare] using
    gather_run_classified (fun _ => Supply.shape cs (.empty slot)) cs hnot lim b

theorem bind_run_done_error {A B : Type} (p : Supply.Program A)
    (k : A → Supply.Program B) (lim : Budget.Vector) (b c : Budget.Book)
    (d : Dispatch.Stop)
    (h : Located.run lim b p = (c, .done (.error d))) :
    Located.run lim b (OneChoice.bind p k) = (c, .done (.error d)) := by
  induction p generalizing b with
  | done r =>
    cases r with
    | ok x => simp [Located.run] at h
    | error e =>
      simpa [OneChoice.bind,Located.run] using h
  | action e f ih =>
    rw [Located.run] at h
    cases hs : Budget.scan lim (Prefixes.release b e.cost) e.cost.demand Budget.order with
    | some d0 =>
      rw [hs] at h
      simp at h
    | none =>
      rw [hs] at h
      rw [OneChoice.bind,Located.run,hs]
      exact ih () (Prefixes.next b e.cost) h

theorem gselector_unready_run_classified_value
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm)
    (hready : ¬ ∀ col ∈ columns, Supply.Ready col)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (tbook : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .refused i d)) ∨
    (∃ (tbook : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.error d))) := by
  have hp := prepare_run_classified_value columns arm hready lim b
  rcases hp with ⟨tb,i,d,hr⟩ | ⟨tb,d,hcode,hr⟩
  · left
    refine ⟨tb,i,d,?_⟩
    simpa [OneChoice.request] using
      OneChoice.denied (Supply.prepare columns (.value arm))
        (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry)) lim b tb i d hr
  · right
    refine ⟨tb,d,hcode,?_⟩
    simpa [OneChoice.request] using
      bind_run_done_error (Supply.prepare columns (.value arm))
        (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry)) lim b tb d hr

theorem gselector_unready_run_classified_empty
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (slot : Nat)
    (hready : ¬ ∀ col ∈ columns, Supply.Ready col)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (tbook : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .refused i d)) ∨
    (∃ (tbook : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error d))) := by
  have hp := prepare_run_classified_empty columns slot hready lim b
  rcases hp with ⟨tb,i,d,hr⟩ | ⟨tb,d,hcode,hr⟩
  · left
    refine ⟨tb,i,d,?_⟩
    simpa [OneChoice.request] using
      OneChoice.denied (Supply.prepare columns (.empty slot))
        (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry)) lim b tb i d hr
  · right
    refine ⟨tb,d,hcode,?_⟩
    simpa [OneChoice.request] using
      bind_run_done_error (Supply.prepare columns (.empty slot))
        (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry)) lim b tb d hr

theorem choose_unresolved_run_classified (r : OneChoice.SiteTable X)
    (q : Supply.Request) (hno : OneChoice.resolved r q = none)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ d : Budget.Dim,
      Located.run lim b (OneChoice.choose r q) =
        (Prefixes.release b (OneChoice.inverse r).cost,
          .refused (OneChoice.inverse r).whereAt d)) ∨
    Located.run lim b (OneChoice.choose r q) =
      (Prefixes.next b (OneChoice.inverse r).cost, .done (.error .inverse)) := by
  cases hs : Budget.scan lim (Prefixes.release b (OneChoice.inverse r).cost)
      (OneChoice.inverse r).cost.demand Budget.order with
  | some d =>
    left
    refine ⟨d,?_⟩
    simp [OneChoice.choose,hno,Located.run,hs]
  | none =>
    right
    simp [OneChoice.choose,hno,Located.run,hs]

theorem bind_run_done_ok {A B : Type} (p : Supply.Program A)
    (k : A → Supply.Program B) (lim : Budget.Vector) (b c : Budget.Book)
    (x : A) (h : Located.run lim b p = (c, .done (.ok x))) :
    Located.run lim b (OneChoice.bind p k) = Located.run lim c (k x) := by
  induction p generalizing b with
  | done r =>
    cases r with
    | error e => simp [Located.run] at h
    | ok y =>
      simp only [Located.run] at h
      cases h
      simp [OneChoice.bind]
  | action e f ih =>
    rw [Located.run] at h
    cases hs : Budget.scan lim (Prefixes.release b e.cost) e.cost.demand Budget.order with
    | some d0 =>
      rw [hs] at h
      simp at h
    | none =>
      rw [hs] at h
      rw [OneChoice.bind,Located.run,hs]
      exact ih () (Prefixes.next b e.cost) h

theorem run_classified_of_trace_ok {V : Type} (p : Supply.Program V) (v : V)
    (h : (Located.trace p).2 = .ok v) (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (t : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b p = (t, .refused i d)) ∨
    (∃ t : Budget.Book, Located.run lim b p = (t, .done (.ok v))) := by
  induction p generalizing b with
  | done r =>
    cases r with
    | error d => simp [Located.trace] at h
    | ok y =>
      simp only [Located.trace] at h
      obtain rfl := Except.ok.inj h
      exact Or.inr ⟨b,rfl⟩
  | action e k ih =>
    simp only [Located.trace] at h
    rw [Located.run]
    cases hs : Budget.scan lim (Prefixes.release b e.cost) e.cost.demand Budget.order with
    | some d0 => exact Or.inl ⟨_,_,_,rfl⟩
    | none =>
      dsimp only
      exact ih () h (Prefixes.next b e.cost)

theorem prepare_trace_ok_value_of_ready (cs : List Supply.Column)
    (hready : ∀ c ∈ cs, Supply.Ready c) (arm : Inverse.Arm) :
    ∃ xs, (Located.trace (Supply.prepare cs (.value arm))).1 = xs ∧
      (Located.trace (Supply.prepare cs (.value arm))).2 = .ok (.data arm) := by
  have hg : Located.trace
      (Supply.gather (fun _ => Supply.shape cs (.value arm)) cs) =
      (cs.flatMap Supply.costs, .ok (.data arm)) :=
    (Supply.gathered (fun _ => Supply.shape cs (.value arm)) cs
      (.data arm) (cs.flatMap Supply.costs)).mpr
      ⟨hready, [], by simp [Supply.shape,Located.trace], by simp⟩
  have hg' : Located.trace (Supply.prepare cs (.value arm)) =
      (cs.flatMap Supply.costs, .ok (.data arm)) := by
    simpa [Supply.prepare] using hg
  exact ⟨cs.flatMap Supply.costs, by rw [hg'], by rw [hg']⟩

theorem request_unresolved_run_classified_value (r : OneChoice.SiteTable X)
    (arm : Inverse.Arm)
    (hready : ∀ c ∈ r.columns, Supply.Ready c)
    (hno : OneChoice.resolved r (.data arm) = none)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (t : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request r (.value arm)) = (t, .refused i d)) ∨
    (∃ t : Budget.Book,
      Located.run lim b (OneChoice.request r (.value arm)) =
        (t, .done (.error .inverse))) := by
  obtain ⟨xs,hxs1,hxs2⟩ := prepare_trace_ok_value_of_ready r.columns hready arm
  rcases run_classified_of_trace_ok (Supply.prepare r.columns (.value arm))
      (.data arm) hxs2 lim b with ⟨t,i,d,hr⟩ | ⟨t,hr⟩
  · left
    refine ⟨t,i,d,?_⟩
    simpa [OneChoice.request] using
      OneChoice.denied (Supply.prepare r.columns (.value arm))
        (OneChoice.choose r) lim b t i d hr
  · have hbind : Located.run lim b (OneChoice.request r (.value arm)) =
        Located.run lim t (OneChoice.choose r (.data arm)) := by
      simpa [OneChoice.request] using
        bind_run_done_ok (Supply.prepare r.columns (.value arm))
          (OneChoice.choose r) lim b t (.data arm) hr
    rcases choose_unresolved_run_classified r (.data arm) hno lim t with ⟨d,hc⟩ | hc
    · left
      refine ⟨Prefixes.release t (OneChoice.inverse r).cost,
        (OneChoice.inverse r).whereAt, d, ?_⟩
      rw [hbind]
      exact hc
    · right
      refine ⟨Prefixes.next t (OneChoice.inverse r).cost, ?_⟩
      rw [hbind]
      exact hc

theorem gselector_unresolved_run_classified_value
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm)
    (hready : ∀ c ∈ columns, Supply.Ready c)
    (hno : OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) (.data arm) = none)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (tbook : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .refused i d)) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.error .inverse))) :=
  request_unresolved_run_classified_value
    (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) arm hready hno lim b

theorem run_classified_of_trace {V : Type} (p : Supply.Program V)
    (r : Except Dispatch.Stop V) (h : (Located.trace p).2 = r)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (t : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b p = (t, .refused i d)) ∨
    (∃ t : Budget.Book, Located.run lim b p = (t, .done r)) := by
  induction p generalizing b with
  | done e =>
    simp only [Located.trace] at h
    subst h
    exact Or.inr ⟨b,rfl⟩
  | action e k ih =>
    simp only [Located.trace] at h
    rw [Located.run]
    cases hs : Budget.scan lim (Prefixes.release b e.cost) e.cost.demand Budget.order with
    | some d0 => exact Or.inl ⟨_,_,_,rfl⟩
    | none =>
      dsimp only
      exact ih () h (Prefixes.next b e.cost)

theorem gather_trace_of_ready {V : Type} (last : Unit → Supply.Program V)
    (cs : List Supply.Column) (hready : ∀ c ∈ cs, Supply.Ready c) :
    (Located.trace (Supply.gather last cs)).2 =
      (Located.trace (last ())).2 := by
  induction cs with
  | nil => rfl
  | cons c cs ih =>
    have htail : ∀ d ∈ cs, Supply.Ready d := by
      intro d hd; exact hready d (List.mem_cons_of_mem c hd)
    cases hc : c.source with
    | derive => simpa [Supply.gather,hc] using ih htail
    | require i value fee =>
      cases value with
      | none =>
        have hr := hready c (by simp)
        simp [Supply.Ready,hc] at hr
      | some n =>
        by_cases hlt : n < 2 ^ c.width
        · simpa [Supply.gather,hc,hlt,Located.trace] using ih htail
        · have hr := hready c (by simp)
          unfold Supply.Ready at hr
          rw [hc] at hr
          obtain ⟨j,hj,hjlt⟩ := hr
          injection hj with hnj
          rw [← hnj] at hjlt
          exact (hlt hjlt).elim

theorem prepare_trace_empty_of_ready (cs : List Supply.Column) (slot : Nat)
    (hready : ∀ c ∈ cs, Supply.Ready c) :
    (Supply.retained cs = none ∧
      (Located.trace (Supply.prepare cs (.empty slot))).2 = .error .unavailable) ∨
    (∃ k, Supply.retained cs = some k ∧
      (Located.trace (Supply.prepare cs (.empty slot))).2 = .ok (.unit slot k)) := by
  cases hret : Supply.retained cs with
  | none =>
    left
    refine ⟨rfl,?_⟩
    unfold Supply.prepare
    rw [gather_trace_of_ready _ _ hready]
    simp [Supply.shape,hret,Located.trace]
  | some k =>
    right
    refine ⟨k,rfl,?_⟩
    unfold Supply.prepare
    rw [gather_trace_of_ready _ _ hready]
    simp [Supply.shape,hret,Located.trace]

theorem request_unresolved_run_classified_of_trace_ok (r : OneChoice.SiteTable X)
    (shape : Supply.Shape) (q : Supply.Request)
    (htrace : (Located.trace (Supply.prepare r.columns shape)).2 = .ok q)
    (hno : OneChoice.resolved r q = none)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (t : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request r shape) = (t, .refused i d)) ∨
    (∃ t : Budget.Book,
      Located.run lim b (OneChoice.request r shape) =
        (t, .done (.error .inverse))) := by
  rcases run_classified_of_trace_ok (Supply.prepare r.columns shape)
      q htrace lim b with ⟨t,i,d,hr⟩ | ⟨t,hr⟩
  · left
    refine ⟨t,i,d,?_⟩
    simpa [OneChoice.request] using
      OneChoice.denied (Supply.prepare r.columns shape)
        (OneChoice.choose r) lim b t i d hr
  · have hbind : Located.run lim b (OneChoice.request r shape) =
        Located.run lim t (OneChoice.choose r q) := by
      simpa [OneChoice.request] using
        bind_run_done_ok (Supply.prepare r.columns shape)
          (OneChoice.choose r) lim b t q hr
    rcases choose_unresolved_run_classified r q hno lim t with ⟨d,hc⟩ | hc
    · left
      refine ⟨Prefixes.release t (OneChoice.inverse r).cost,
        (OneChoice.inverse r).whereAt, d, ?_⟩
      rw [hbind]
      exact hc
    · right
      refine ⟨Prefixes.next t (OneChoice.inverse r).cost, ?_⟩
      rw [hbind]
      exact hc

theorem gselector_unresolved_run_classified_empty
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (slot : Nat)
    (hready : ∀ c ∈ columns, Supply.Ready c)
    (hno : ∀ k, OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) (.unit slot k) = none)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (tbook : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .refused i d)) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error .unavailable))) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error .inverse))) := by
  rcases prepare_trace_empty_of_ready columns slot hready with ⟨hret,herr⟩ | ⟨k,hret,hok⟩
  · rcases run_classified_of_trace (Supply.prepare columns (.empty slot))
        (.error .unavailable) herr lim b with ⟨tb,i,d,hr⟩ | ⟨tb,hr⟩
    · left
      refine ⟨tb,i,d,?_⟩
      simpa [OneChoice.request] using
        OneChoice.denied (Supply.prepare columns (.empty slot))
          (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry)) lim b tb i d hr
    · right; left
      refine ⟨tb,?_⟩
      simpa [OneChoice.request] using
        bind_run_done_error (Supply.prepare columns (.empty slot))
          (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry)) lim b tb .unavailable hr
  · rcases request_unresolved_run_classified_of_trace_ok
        (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry) (.empty slot) (.unit slot k) hok
        (hno k) lim b with ⟨tb,i,d,hr⟩ | ⟨tb,hr⟩
    · left
      exact ⟨tb,i,d,hr⟩
    · right; right
      exact ⟨tb,hr⟩

theorem gather_run_error_of_budget {V : Type} (last : Unit → Supply.Program V)
    (cs : List Supply.Column) (hnot : ¬ ∀ c ∈ cs, Supply.Ready c)
    (lim : Budget.Vector) (b : Budget.Book)
    (hbudget : ∀ k, Prefixes.required b
      ((Located.trace (Supply.gather last cs)).1.map Located.Tick.cost) k ≤ lim k) :
    ∃ d : Dispatch.Stop, prepareFirstError cs = some d ∧
      Located.run lim b (Supply.gather last cs) =
        (Prefixes.finish b
          ((Located.trace (Supply.gather last cs)).1.map Located.Tick.cost),
          .done (.error d)) := by
  obtain ⟨d,hcode,htrace⟩ := gather_trace_error_first last cs hnot
  refine ⟨d,hcode,?_⟩
  exact (Located.full lim b _ _ (.error d)).mpr ⟨hbudget,rfl,htrace⟩

theorem prepare_run_error_of_budget_value (cs : List Supply.Column)
    (arm : Inverse.Arm) (hnot : ¬ ∀ c ∈ cs, Supply.Ready c)
    (lim : Budget.Vector) (b : Budget.Book)
    (hbudget : ∀ k, Prefixes.required b
      ((Located.trace (Supply.prepare cs (.value arm))).1.map Located.Tick.cost)
        k ≤ lim k) :
    ∃ d : Dispatch.Stop, prepareFirstError cs = some d ∧
      Located.run lim b (Supply.prepare cs (.value arm)) =
        (Prefixes.finish b
          ((Located.trace (Supply.prepare cs (.value arm))).1.map Located.Tick.cost),
          .done (.error d)) := by
  simpa [Supply.prepare] using
    gather_run_error_of_budget (fun _ => Supply.shape cs (.value arm))
      cs hnot lim b hbudget

theorem prepare_run_error_of_budget_empty (cs : List Supply.Column)
    (slot : Nat) (hnot : ¬ ∀ c ∈ cs, Supply.Ready c)
    (lim : Budget.Vector) (b : Budget.Book)
    (hbudget : ∀ k, Prefixes.required b
      ((Located.trace (Supply.prepare cs (.empty slot))).1.map Located.Tick.cost)
        k ≤ lim k) :
    ∃ d : Dispatch.Stop, prepareFirstError cs = some d ∧
      Located.run lim b (Supply.prepare cs (.empty slot)) =
        (Prefixes.finish b
          ((Located.trace (Supply.prepare cs (.empty slot))).1.map Located.Tick.cost),
          .done (.error d)) := by
  simpa [Supply.prepare] using
    gather_run_error_of_budget (fun _ => Supply.shape cs (.empty slot))
      cs hnot lim b hbudget

theorem gselector_unready_run_error_of_budget_value
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm)
    (hready : ¬ ∀ col ∈ columns, Supply.Ready col)
    (lim : Budget.Vector) (b : Budget.Book)
    (hbudget : ∀ k, Prefixes.required b
      ((Located.trace (Supply.prepare columns (.value arm))).1.map Located.Tick.cost)
        k ≤ lim k) :
    ∃ d : Dispatch.Stop, prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
        (Prefixes.finish b
          ((Located.trace (Supply.prepare columns (.value arm))).1.map Located.Tick.cost),
          .done (.error d)) := by
  obtain ⟨d,hcode,hr⟩ := prepare_run_error_of_budget_value columns arm hready lim b hbudget
  refine ⟨d,hcode,?_⟩
  simpa [OneChoice.request] using
    bind_run_done_error (Supply.prepare columns (.value arm))
      (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry)) lim b
      (Prefixes.finish b
        ((Located.trace (Supply.prepare columns (.value arm))).1.map Located.Tick.cost))
      d hr

theorem gselector_unready_run_error_of_budget_empty
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (slot : Nat)
    (hready : ¬ ∀ col ∈ columns, Supply.Ready col)
    (lim : Budget.Vector) (b : Budget.Book)
    (hbudget : ∀ k, Prefixes.required b
      ((Located.trace (Supply.prepare columns (.empty slot))).1.map Located.Tick.cost)
        k ≤ lim k) :
    ∃ d : Dispatch.Stop, prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
        (Prefixes.finish b
          ((Located.trace (Supply.prepare columns (.empty slot))).1.map Located.Tick.cost),
          .done (.error d)) := by
  obtain ⟨d,hcode,hr⟩ := prepare_run_error_of_budget_empty columns slot hready lim b hbudget
  refine ⟨d,hcode,?_⟩
  simpa [OneChoice.request] using
    bind_run_done_error (Supply.prepare columns (.empty slot))
      (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry)) lim b
      (Prefixes.finish b
        ((Located.trace (Supply.prepare columns (.empty slot))).1.map Located.Tick.cost))
      d hr

theorem run_error_of_trace_of_budget {V : Type} (p : Supply.Program V)
    (d : Dispatch.Stop) (htrace : (Located.trace p).2 = .error d)
    (lim : Budget.Vector) (b : Budget.Book)
    (hbudget : ∀ k, Prefixes.required b
      ((Located.trace p).1.map Located.Tick.cost) k ≤ lim k) :
    Located.run lim b p =
      (Prefixes.finish b ((Located.trace p).1.map Located.Tick.cost),
        .done (.error d)) :=
  (Located.full lim b _ _ (.error d)).mpr ⟨hbudget,rfl,htrace⟩

theorem request_unresolved_trace_value (r : OneChoice.SiteTable X)
    (arm : Inverse.Arm)
    (htrace : (Located.trace (Supply.prepare r.columns (.value arm))).2 =
      .ok (.data arm))
    (hno : OneChoice.resolved r (.data arm) = none) :
    (Located.trace (OneChoice.request r (.value arm))).2 = .error .inverse := by
  unfold OneChoice.request
  have hseq := (OneChoice.sequence (Supply.prepare r.columns (.value arm))
    (OneChoice.choose r)).2
  rw [hseq,htrace]
  simp [OneChoice.empty_inverse r (.data arm) hno]

theorem gselector_unresolved_budget_value
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm)
    (hready : ∀ c ∈ columns, Supply.Ready c)
    (hno : OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) (.data arm) = none)
    (lim : Budget.Vector) (b : Budget.Book)
    (hbudget : ∀ k, Prefixes.required b
      ((Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm))).1.map
          Located.Tick.cost) k ≤ lim k) :
    Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) (.value arm)) =
      (Prefixes.finish b
        ((Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry) (.value arm))).1.map
            Located.Tick.cost),
        .done (.error .inverse)) := by
  obtain ⟨xs',hxs1,hxs2⟩ := prepare_trace_ok_value_of_ready columns hready arm
  exact run_error_of_trace_of_budget _
    .inverse
    (request_unresolved_trace_value
      (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) arm hxs2 hno)
    lim b hbudget

theorem request_empty_trace_unavailable (r : OneChoice.SiteTable X)
    (slot : Nat)
    (hready : ∀ c ∈ r.columns, Supply.Ready c)
    (hret : Supply.retained r.columns = none) :
    (Located.trace (OneChoice.request r (.empty slot))).2 =
      .error .unavailable := by
  rcases prepare_trace_empty_of_ready r.columns slot hready with
    ⟨_,herr⟩ | ⟨k,hk,_⟩
  · unfold OneChoice.request
    rw [(OneChoice.sequence (Supply.prepare r.columns (.empty slot))
      (OneChoice.choose r)).2]
    rw [herr]
  · simp [hret] at hk

theorem request_empty_trace_inverse (r : OneChoice.SiteTable X)
    (slot : Nat) (k : Key)
    (hready : ∀ c ∈ r.columns, Supply.Ready c)
    (hret : Supply.retained r.columns = some k)
    (hno : OneChoice.resolved r (.unit slot k) = none) :
    (Located.trace (OneChoice.request r (.empty slot))).2 =
      .error .inverse := by
  rcases prepare_trace_empty_of_ready r.columns slot hready with
    ⟨hnone,_⟩ | ⟨k',hk',hok⟩
  · simp [hret] at hnone
  · have hk : k' = k := by
      rw [hret] at hk'
      exact (Option.some.inj hk').symm
    subst k'
    unfold OneChoice.request
    rw [(OneChoice.sequence (Supply.prepare r.columns (.empty slot))
      (OneChoice.choose r)).2]
    rw [hok]
    simp [OneChoice.empty_inverse r (.unit slot k) hno]

theorem gselector_unresolved_budget_empty
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (slot : Nat)
    (hready : ∀ c ∈ columns, Supply.Ready c)
    (hno : ∀ k, OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) (.unit slot k) = none)
    (lim : Budget.Vector) (b : Budget.Book)
    (hbudget : ∀ kdim, Prefixes.required b
      ((Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot))).1.map
          Located.Tick.cost) kdim ≤ lim kdim) :
    (Supply.retained columns = none ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
        (Prefixes.finish b
          ((Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry) (.empty slot))).1.map
              Located.Tick.cost),
          .done (.error .unavailable))) ∨
    (∃ k, Supply.retained columns = some k ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
        (Prefixes.finish b
          ((Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry) (.empty slot))).1.map
              Located.Tick.cost),
          .done (.error .inverse))) := by
  cases hret : Supply.retained columns with
  | none =>
    left
    refine ⟨rfl,?_⟩
    exact run_error_of_trace_of_budget _
      .unavailable
      (request_empty_trace_unavailable
        (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry) slot hready hret)
      lim b hbudget
  | some k =>
    right
    refine ⟨k,rfl,?_⟩
    exact run_error_of_trace_of_budget _
      .inverse
      (request_empty_trace_inverse
        (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry) slot k hready hret (hno k))
      lim b hbudget

theorem gather_run_error_iff_budget {V : Type} (last : Unit → Supply.Program V)
    (cs : List Supply.Column) (hnot : ¬ ∀ c ∈ cs, Supply.Ready c)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ d : Dispatch.Stop, prepareFirstError cs = some d ∧
      Located.run lim b (Supply.gather last cs) =
        (Prefixes.finish b
          ((Located.trace (Supply.gather last cs)).1.map Located.Tick.cost),
          .done (.error d))) ↔
    (∀ k, Prefixes.required b
      ((Located.trace (Supply.gather last cs)).1.map Located.Tick.cost) k ≤ lim k) := by
  constructor
  · rintro ⟨d,hcode,hr⟩
    exact ((Located.full lim b _ _ (.error d)).mp hr).1
  · intro hbudget
    exact gather_run_error_of_budget last cs hnot lim b hbudget

theorem prepare_run_error_iff_budget_value (cs : List Supply.Column)
    (arm : Inverse.Arm) (hnot : ¬ ∀ c ∈ cs, Supply.Ready c)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ d : Dispatch.Stop, prepareFirstError cs = some d ∧
      Located.run lim b (Supply.prepare cs (.value arm)) =
        (Prefixes.finish b
          ((Located.trace (Supply.prepare cs (.value arm))).1.map Located.Tick.cost),
          .done (.error d))) ↔
    (∀ k, Prefixes.required b
      ((Located.trace (Supply.prepare cs (.value arm))).1.map Located.Tick.cost)
        k ≤ lim k) := by
  simpa [Supply.prepare] using
    gather_run_error_iff_budget (fun _ => Supply.shape cs (.value arm))
      cs hnot lim b

theorem prepare_run_error_iff_budget_empty (cs : List Supply.Column)
    (slot : Nat) (hnot : ¬ ∀ c ∈ cs, Supply.Ready c)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ d : Dispatch.Stop, prepareFirstError cs = some d ∧
      Located.run lim b (Supply.prepare cs (.empty slot)) =
        (Prefixes.finish b
          ((Located.trace (Supply.prepare cs (.empty slot))).1.map Located.Tick.cost),
          .done (.error d))) ↔
    (∀ k, Prefixes.required b
      ((Located.trace (Supply.prepare cs (.empty slot))).1.map Located.Tick.cost)
        k ≤ lim k) := by
  simpa [Supply.prepare] using
    gather_run_error_iff_budget (fun _ => Supply.shape cs (.empty slot))
      cs hnot lim b

theorem trace_bind_of_error_first {A B : Type} (p : Supply.Program A)
    (k : A → Supply.Program B) (d : Dispatch.Stop)
    (h : (Located.trace p).2 = .error d) :
    (Located.trace (OneChoice.bind p k)).1 = (Located.trace p).1 := by
  have hseq := OneChoice.sequence p k
  rw [hseq.1,h]
  simp

theorem trace_bind_of_error_second {A B : Type} (p : Supply.Program A)
    (k : A → Supply.Program B) (d : Dispatch.Stop)
    (h : (Located.trace p).2 = .error d) :
    (Located.trace (OneChoice.bind p k)).2 = .error d := by
  have hseq := OneChoice.sequence p k
  rw [hseq.2,h]

theorem gselector_unready_budget_iff_value
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm)
    (hready : ¬ ∀ col ∈ columns, Supply.Ready col)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ d : Dispatch.Stop, prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
        (Prefixes.finish b
          ((Located.trace (Supply.prepare columns (.value arm))).1.map Located.Tick.cost),
          .done (.error d))) ↔
    (∀ k, Prefixes.required b
      ((Located.trace (Supply.prepare columns (.value arm))).1.map Located.Tick.cost)
        k ≤ lim k) := by
  constructor
  · rintro ⟨d,hcode,hr⟩
    obtain ⟨d0,hcode0,htraceg⟩ := gather_trace_error_first
      (fun _ => Supply.shape columns (.value arm)) columns hready
    have hprep : (Located.trace (Supply.prepare columns (.value arm))).2 =
        .error d0 := by
      simpa [Supply.prepare] using htraceg
    have hd0 : d0 = d := by
      rw [hcode0] at hcode
      exact Option.some.inj hcode
    subst d0
    have hfirst : (Located.trace (OneChoice.request (gselector (X := X) a site n
        keys xs t ht L columns staticOK alias inverse forward entry)
          (.value arm))).1 =
        (Located.trace (Supply.prepare columns (.value arm))).1 := by
      unfold OneChoice.request
      exact trace_bind_of_error_first _ _ d hprep
    rw [← hfirst] at hr
    have hfull := (Located.full lim b _ _ (.error d)).mp hr
    simpa [hfirst] using hfull.1
  · intro hb
    exact gselector_unready_run_error_of_budget_value a site n keys xs t ht L
      columns staticOK alias inverse forward entry arm hready lim b hb

theorem gselector_unready_budget_iff_empty
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (slot : Nat)
    (hready : ¬ ∀ col ∈ columns, Supply.Ready col)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ d : Dispatch.Stop, prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
        (Prefixes.finish b
          ((Located.trace (Supply.prepare columns (.empty slot))).1.map Located.Tick.cost),
          .done (.error d))) ↔
    (∀ k, Prefixes.required b
      ((Located.trace (Supply.prepare columns (.empty slot))).1.map Located.Tick.cost)
        k ≤ lim k) := by
  constructor
  · rintro ⟨d,hcode,hr⟩
    obtain ⟨d0,hcode0,htraceg⟩ := gather_trace_error_first
      (fun _ => Supply.shape columns (.empty slot)) columns hready
    have hprep : (Located.trace (Supply.prepare columns (.empty slot))).2 =
        .error d0 := by
      simpa [Supply.prepare] using htraceg
    have hd0 : d0 = d := by
      rw [hcode0] at hcode
      exact Option.some.inj hcode
    subst d0
    have hfirst : (Located.trace (OneChoice.request (gselector (X := X) a site n
        keys xs t ht L columns staticOK alias inverse forward entry)
          (.empty slot))).1 =
        (Located.trace (Supply.prepare columns (.empty slot))).1 := by
      unfold OneChoice.request
      exact trace_bind_of_error_first _ _ d hprep
    rw [← hfirst] at hr
    have hfull := (Located.full lim b _ _ (.error d)).mp hr
    simpa [hfirst] using hfull.1
  · intro hb
    exact gselector_unready_run_error_of_budget_empty a site n keys xs t ht L
      columns staticOK alias inverse forward entry slot hready lim b hb

theorem run_error_of_trace_iff_budget {V : Type} (p : Supply.Program V)
    (d : Dispatch.Stop) (htrace : (Located.trace p).2 = .error d)
    (lim : Budget.Vector) (b : Budget.Book) :
    (Located.run lim b p =
      (Prefixes.finish b ((Located.trace p).1.map Located.Tick.cost),
        .done (.error d))) ↔
    (∀ k, Prefixes.required b
      ((Located.trace p).1.map Located.Tick.cost) k ≤ lim k) := by
  constructor
  · intro hr
    exact ((Located.full lim b _ _ (.error d)).mp hr).1
  · intro hbudget
    exact run_error_of_trace_of_budget p d htrace lim b hbudget

theorem gselector_unresolved_budget_iff_value
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm)
    (hready : ∀ c ∈ columns, Supply.Ready c)
    (hno : OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) (.data arm) = none)
    (lim : Budget.Vector) (b : Budget.Book) :
    (Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) (.value arm)) =
      (Prefixes.finish b
        ((Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry) (.value arm))).1.map
            Located.Tick.cost),
        .done (.error .inverse))) ↔
    (∀ k, Prefixes.required b
      ((Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm))).1.map
          Located.Tick.cost) k ≤ lim k) := by
  obtain ⟨xs',hxs1,hxs2⟩ := prepare_trace_ok_value_of_ready columns hready arm
  exact run_error_of_trace_iff_budget _
    .inverse
    (request_unresolved_trace_value
      (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) arm hxs2 hno)
    lim b

theorem gselector_unresolved_budget_iff_empty
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (slot : Nat)
    (hready : ∀ c ∈ columns, Supply.Ready c)
    (hno : ∀ k, OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) (.unit slot k) = none)
    (lim : Budget.Vector) (b : Budget.Book) :
    ((Supply.retained columns = none ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
        (Prefixes.finish b
          ((Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry) (.empty slot))).1.map
              Located.Tick.cost),
          .done (.error .unavailable))) ∨
      (∃ k, Supply.retained columns = some k ∧
        Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry) (.empty slot)) =
          (Prefixes.finish b
            ((Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
              columns staticOK alias inverse forward entry) (.empty slot))).1.map
                Located.Tick.cost),
            .done (.error .inverse)))) ↔
    (∀ kdim, Prefixes.required b
      ((Located.trace (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot))).1.map
          Located.Tick.cost) kdim ≤ lim kdim) := by
  constructor
  · rintro (⟨hret,hr⟩ | ⟨k,hret,hr⟩)
    · exact ((Located.full lim b _ _ (.error .unavailable)).mp hr).1
    · exact ((Located.full lim b _ _ (.error .inverse)).mp hr).1
  · intro hb
    cases hret : Supply.retained columns with
    | none =>
      left
      refine ⟨rfl,?_⟩
      exact run_error_of_trace_of_budget _
        .unavailable
        (request_empty_trace_unavailable
          (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry) slot hready hret)
        lim b hb
    | some k =>
      right
      refine ⟨k,rfl,?_⟩
      exact run_error_of_trace_of_budget _
        .inverse
        (request_empty_trace_inverse
          (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry) slot k hready hret (hno k))
        lim b hb

theorem gcompiled_admitted_full (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t) :
    GCompiledAdmitted (X := X) a site n keys xs t ht L
      (KeySpace.domain t.widths) (ObjectRows.within t.widths) := by
  apply gcompiled_admitted a site n keys xs t ht L
  · intro k hk
    exact (KeySpace.covers t.widths k).mp hk
  · intro k hk
    exact hk

theorem gselector_value_outcomes
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (tbook : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .refused i d)) ∨
    (∃ (tbook : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.error d))) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.error .inverse))) ∨
    (∃ (tbook : Budget.Book) (k : ObjectRows.Key) (e : ObjectRows.Entry X),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.ok ⟨k,e⟩)) ∧ e.edge.action = .value arm) := by
  by_cases hready : ∀ c ∈ columns, Supply.Ready c
  · obtain ⟨xs',hxs1,hxs2⟩ := prepare_trace_ok_value_of_ready columns hready arm
    cases hres : OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
      columns staticOK alias inverse forward entry) (.data arm) with
    | none =>
      rcases gselector_unresolved_run_classified_value a site n keys xs t ht L
          columns staticOK alias inverse forward entry arm hready hres lim b with
        ⟨tb,i,d,hr⟩ | ⟨tb,hr⟩
      · left; exact ⟨tb,i,d,hr⟩
      · right; right; left; exact ⟨tb,hr⟩
    | some k =>
      obtain ⟨hwithin,hstatic,hagree,e,heff,hperm⟩ := OneChoice.writable
        (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry) (.data arm) k hres
      have hpick : (Located.trace (OneChoice.choose (gselector (X := X) a site n
          keys xs t ht L columns staticOK alias inverse forward entry)
            (.data arm))).2 = .ok ⟨k,e⟩ :=
        (OneChoice.picked _ (.data arm) k e).mpr ⟨hres,heff⟩
      have hreq : (Located.trace (OneChoice.request (gselector (X := X) a site n
          keys xs t ht L columns staticOK alias inverse forward entry)
            (.value arm))).2 = .ok ⟨k,e⟩ := by
        change (Located.trace (OneChoice.bind (Supply.prepare columns (.value arm))
          (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry)))).2 = .ok ⟨k,e⟩
        rw [(OneChoice.sequence (Supply.prepare columns (.value arm))
          (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry))).2]
        rw [hxs2]
        simpa using hpick
      rcases run_classified_of_trace_ok
          (OneChoice.request (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry) (.value arm))
          ⟨k,e⟩ hreq lim b with ⟨tb,i,d,hr⟩ | ⟨tb,hr⟩
      · left; exact ⟨tb,i,d,hr⟩
      · right; right; right
        have hperm' : Inverse.permits (.data arm) k e.edge = true := by
          simpa [OneChoice.writable] using hperm
        refine ⟨tb,k,e,hr,?_⟩
        exact permits_data_value hperm'
  · rcases gselector_unready_run_classified_value a site n keys xs t ht L
      columns staticOK alias inverse forward entry arm hready lim b with
    ⟨tb,i,d,hr⟩ | ⟨tb,d,hcode,hr⟩
    · left; exact ⟨tb,i,d,hr⟩
    · right; left; exact ⟨tb,d,hcode,hr⟩

theorem gselector_empty_outcomes
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (slot : Nat)
    (lim : Budget.Vector) (b : Budget.Book) :
    (∃ (tbook : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .refused i d)) ∨
    (∃ (tbook : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error d))) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error .unavailable))) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error .inverse))) ∨
    (∃ (tbook : Budget.Book) (k : ObjectRows.Key) (e : ObjectRows.Entry X),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.ok ⟨k,e⟩)) ∧ e.edge.action = .empty slot) := by
  by_cases hready : ∀ c ∈ columns, Supply.Ready c
  · rcases prepare_trace_empty_of_ready columns slot hready with
      ⟨hret,herr⟩ | ⟨k,hret,hok⟩
    · have htr := request_empty_trace_unavailable
        (gselector (X := X) a site n keys xs t ht L
          columns staticOK alias inverse forward entry) slot hready hret
      rcases run_classified_of_trace
          (OneChoice.request (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry) (.empty slot))
          (.error .unavailable) htr lim b with ⟨tb,i,d,hr⟩ | ⟨tb,hr⟩
      · left; exact ⟨tb,i,d,hr⟩
      · right; right; left; exact ⟨tb,hr⟩
    · cases hres : OneChoice.resolved (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.unit slot k) with
      | none =>
        have htr := request_empty_trace_inverse
          (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry) slot k hready hret hres
        rcases run_classified_of_trace
            (OneChoice.request (gselector (X := X) a site n keys xs t ht L
              columns staticOK alias inverse forward entry) (.empty slot))
            (.error .inverse) htr lim b with ⟨tb,i,d,hr⟩ | ⟨tb,hr⟩
        · left; exact ⟨tb,i,d,hr⟩
        · right; right; right; left; exact ⟨tb,hr⟩
      | some key =>
        obtain ⟨hwithin,hstatic,hagree,e,heff,hperm⟩ := OneChoice.writable
          (gselector (X := X) a site n keys xs t ht L
            columns staticOK alias inverse forward entry) (.unit slot k) key hres
        have hpick : (Located.trace (OneChoice.choose (gselector (X := X) a site n
            keys xs t ht L columns staticOK alias inverse forward entry)
              (.unit slot k))).2 = .ok ⟨key,e⟩ :=
          (OneChoice.picked _ (.unit slot k) key e).mpr ⟨hres,heff⟩
        have hreq : (Located.trace (OneChoice.request (gselector (X := X) a site n
            keys xs t ht L columns staticOK alias inverse forward entry)
              (.empty slot))).2 = .ok ⟨key,e⟩ := by
          change (Located.trace (OneChoice.bind (Supply.prepare columns (.empty slot))
            (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
              columns staticOK alias inverse forward entry)))).2 = .ok ⟨key,e⟩
          rw [(OneChoice.sequence (Supply.prepare columns (.empty slot))
            (OneChoice.choose (gselector (X := X) a site n keys xs t ht L
              columns staticOK alias inverse forward entry))).2]
          rw [hok]
          simpa using hpick
        rcases run_classified_of_trace_ok
            (OneChoice.request (gselector (X := X) a site n keys xs t ht L
              columns staticOK alias inverse forward entry) (.empty slot))
            ⟨key,e⟩ hreq lim b with ⟨tb,i,d,hr⟩ | ⟨tb,hr⟩
        · left; exact ⟨tb,i,d,hr⟩
        · right; right; right; right
          refine ⟨tb,key,e,hr,?_⟩
          exact permits_unit_empty hperm
  · rcases gselector_unready_run_classified_empty a site n keys xs t ht L
      columns staticOK alias inverse forward entry slot hready lim b with
      ⟨tb,i,d,hr⟩ | ⟨tb,d,hcode,hr⟩
    · left; exact ⟨tb,i,d,hr⟩
    · right; left; exact ⟨tb,d,hcode,hr⟩

theorem gselector_value_contract
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm)
    (lim : Budget.Vector) (b : Budget.Book)
    (hwidth : Supply.widths columns = t.widths)
    (child : ObjectRows.Entry X → X → Bool)
    (s : BoundRows.Instance X) (xv : X) :
    (∃ (tbook : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .refused i d)) ∨
    (∃ (tbook : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.error d))) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.error .inverse))) ∨
    (∃ (tbook : Budget.Book) (k : ObjectRows.Key) (e : ObjectRows.Entry X),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.ok ⟨k,e⟩)) ∧ e.edge.action = .value arm ∧
      (s.keys s.whereAt = some k → s.bodies s.whereAt = some xv →
        (BoundRows.evaluate t.widths
          (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback child s = true ↔
          child e xv = true))) := by
  rcases gselector_value_outcomes a site n keys xs t ht L columns staticOK
      alias inverse forward entry arm lim b with
    ⟨tb,i,d,hr⟩ | ⟨tb,d,hcode,hr⟩ | ⟨tb,hr⟩ | ⟨tb,k,e,hr,hact⟩
  · left; exact ⟨tb,i,d,hr⟩
  · right; left; exact ⟨tb,d,hcode,hr⟩
  · right; right; left; exact ⟨tb,hr⟩
  · right; right; right
    refine ⟨tb,k,e,hr,hact,?_⟩
    exact fun hkey hbody =>
      (gselector_evaluate_value_admitted
        a site n keys xs t ht L columns staticOK alias inverse forward entry
        arm lim b tb k e hwidth hr child s xv hkey hbody).choose_spec.2.2.2.2

theorem gselector_empty_contract
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (slot : Nat)
    (lim : Budget.Vector) (b : Budget.Book)
    (hwidth : Supply.widths columns = t.widths)
    (child : ObjectRows.Entry X → X → Bool)
    (s : BoundRows.Instance X) (xv : X) :
    (∃ (tbook : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .refused i d)) ∨
    (∃ (tbook : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error d))) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error .unavailable))) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error .inverse))) ∨
    (∃ (tbook : Budget.Book) (k : ObjectRows.Key) (e : ObjectRows.Entry X),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.ok ⟨k,e⟩)) ∧ e.edge.action = .empty slot ∧
      (s.keys s.whereAt = some k → s.bodies s.whereAt = some xv →
        BoundRows.evaluate t.widths
          (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback child s = false)) := by
  rcases gselector_empty_outcomes a site n keys xs t ht L columns staticOK
      alias inverse forward entry slot lim b with
    ⟨tb,i,d,hr⟩ | ⟨tb,d,hcode,hr⟩ | ⟨tb,hr⟩ | ⟨tb,hr⟩ | ⟨tb,k,e,hr,hact⟩
  · left; exact ⟨tb,i,d,hr⟩
  · right; left; exact ⟨tb,d,hcode,hr⟩
  · right; right; left; exact ⟨tb,hr⟩
  · right; right; right; left; exact ⟨tb,hr⟩
  · right; right; right; right
    refine ⟨tb,k,e,hr,hact,?_⟩
    exact fun hkey hbody =>
      (gselector_evaluate_empty_admitted
        a site n keys xs t ht L columns staticOK alias inverse forward entry
        slot lim b tb k e hwidth hr child s xv hkey hbody).choose_spec.2.2.2.2

theorem gselector_chosen_admitted_value
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm) (lim : Budget.Vector) (b c : Budget.Book)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X)
    (hwidth : Supply.widths columns = t.widths)
    (hpaid : Located.run lim b
      (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
        (c,.done (.ok ⟨k,e⟩))) :
    ∃ r, (r ∈ t.ordered ∨ L.fallbackSource = some r) ∧ arm = L.arm r ∧
      ActionMatches r e.edge ∧ e.edge.writable = true := by
  have hsp := (gselector_paid a site n keys xs t ht L columns staticOK
    alias inverse forward entry (.value arm) lim b c k e).mp hpaid
  obtain ⟨ready,hq,fees⟩ := hsp
  obtain ⟨q,hreq,hres,heff⟩ := hq
  have hqeq : q = .data arm := by simpa [Supply.Requested] using hreq
  have hw := OneChoice.writable
    (gselector (X := X) a site n keys xs t ht L columns staticOK
      alias inverse forward entry) q k hres
  have hwithin : ObjectRows.within t.widths k = true := by
    have h := hw.1
    change ObjectRows.within (Supply.widths columns) k = true at h
    rw [hwidth] at h
    exact h
  obtain ⟨e0,heff0,hperm⟩ := hw.2.2.2
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e at heff
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0 at heff0
  have hlookup : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e).mpr
        ⟨hwithin,heff⟩
  have hlookup0 : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e0 :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0).mpr
        ⟨hwithin,heff0⟩
  have heq : e0 = e := ObjectRows.lookup_chosen_unique _ _ _ _ _ _ hlookup0 hlookup
  subst e0
  have hperm' : Inverse.permits (.data arm) k e.edge = true := by
    simpa [hqeq] using hperm
  have hact : e.edge.action = .value arm := permits_data_value hperm'
  rcases gcompiled_chosen_admitted a site n keys xs t ht L k e hlookup with
    ⟨r,hr,hmatch,hwrit,hval⟩ | ⟨r,hr,hmatch,hwrit,hval⟩
  · exact ⟨r,Or.inl hr,hval arm hact,hmatch,hwrit⟩
  · exact ⟨r,Or.inr hr,hval arm hact,hmatch,hwrit⟩

theorem gselector_chosen_admitted_empty
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (slot : Nat) (lim : Budget.Vector) (b c : Budget.Book)
    (k : ObjectRows.Key) (e : ObjectRows.Entry X)
    (hwidth : Supply.widths columns = t.widths)
    (hpaid : Located.run lim b
      (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
        (c,.done (.ok ⟨k,e⟩))) :
    ∃ r, (r ∈ t.ordered ∨ L.fallbackSource = some r) ∧
      e.edge.action = .empty slot ∧ ActionMatches r e.edge ∧
      e.edge.writable = true := by
  have hsp := (gselector_paid a site n keys xs t ht L columns staticOK
    alias inverse forward entry (.empty slot) lim b c k e).mp hpaid
  obtain ⟨ready,hq,fees⟩ := hsp
  obtain ⟨q,hreq,hres,heff⟩ := hq
  obtain ⟨retained,hretained,hqeq⟩ := by simpa [Supply.Requested] using hreq
  have hw := OneChoice.writable
    (gselector (X := X) a site n keys xs t ht L columns staticOK
      alias inverse forward entry) q k hres
  have hwithin : ObjectRows.within t.widths k = true := by
    have h := hw.1
    change ObjectRows.within (Supply.widths columns) k = true at h
    rw [hwidth] at h
    exact h
  obtain ⟨e0,heff0,hperm⟩ := hw.2.2.2
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e at heff
  change ObjectRows.EffectiveRow
    (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0 at heff0
  have hlookup : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e).mpr
        ⟨hwithin,heff⟩
  have hlookup0 : ObjectRows.lookup t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback (some k) =
        .chosen e0 :=
    (ObjectRows.lookup_exact t.widths
      (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback k e0).mpr
        ⟨hwithin,heff0⟩
  have heq : e0 = e := ObjectRows.lookup_chosen_unique _ _ _ _ _ _ hlookup0 hlookup
  subst e0
  have hperm' : Inverse.permits (.unit slot retained) k e.edge = true := by
    simpa [hqeq] using hperm
  have hact : e.edge.action = .empty slot := permits_unit_empty hperm'
  rcases gcompiled_chosen_admitted a site n keys xs t ht L k e hlookup with
    ⟨r,hr,hmatch,hwrit,_⟩ | ⟨r,hr,hmatch,hwrit,_⟩
  · exact ⟨r,Or.inl hr,hact,hmatch,hwrit⟩
  · exact ⟨r,Or.inr hr,hact,hmatch,hwrit⟩

theorem gselector_value_contract_admitted
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (arm : Inverse.Arm)
    (lim : Budget.Vector) (b : Budget.Book)
    (hwidth : Supply.widths columns = t.widths)
    (child : ObjectRows.Entry X → X → Bool)
    (s : BoundRows.Instance X) (xv : X) :
    (∃ (tbook : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .refused i d)) ∨
    (∃ (tbook : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.error d))) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.error .inverse))) ∨
    (∃ (tbook : Budget.Book) (k : ObjectRows.Key) (e : ObjectRows.Entry X)
        (r : RowOptions.Row),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.value arm)) =
          (tbook, .done (.ok ⟨k,e⟩)) ∧ e.edge.action = .value arm ∧
      (r ∈ t.ordered ∨ L.fallbackSource = some r) ∧ arm = L.arm r ∧
      ActionMatches r e.edge ∧ e.edge.writable = true ∧
      (s.keys s.whereAt = some k → s.bodies s.whereAt = some xv →
        (BoundRows.evaluate t.widths
          (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback child s = true ↔
          child e xv = true))) := by
  rcases gselector_value_contract a site n keys xs t ht L columns staticOK
      alias inverse forward entry arm lim b hwidth child s xv with
    ⟨tb,i,d,hr⟩ | ⟨tb,d,hcode,hr⟩ | ⟨tb,hr⟩ | ⟨tb,k,e,hr,hact,hiff⟩
  · left; exact ⟨tb,i,d,hr⟩
  · right; left; exact ⟨tb,d,hcode,hr⟩
  · right; right; left; exact ⟨tb,hr⟩
  · obtain ⟨r,hr',harm,hmatch,hwrit⟩ := gselector_chosen_admitted_value
      a site n keys xs t ht L columns staticOK alias inverse forward entry
      arm lim b tb k e hwidth hr
    right; right; right
    exact ⟨tb,k,e,r,hr,hact,hr',harm,hmatch,hwrit,hiff⟩

theorem gselector_empty_contract_admitted
    (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Expressions.Child) (t : ObjectSets.Table)
    (ht : ObjectSets.table a site n keys xs = some t) (L : GeneralLowering t.widths X t)
    (columns : List Supply.Column) (staticOK : ObjectRows.Key → Bool)
    (alias : Aliases.Policy ObjectRows.Key) (inverse forward : Located.Site)
    (entry : Nat) (slot : Nat)
    (lim : Budget.Vector) (b : Budget.Book)
    (hwidth : Supply.widths columns = t.widths)
    (child : ObjectRows.Entry X → X → Bool)
    (s : BoundRows.Instance X) (xv : X) :
    (∃ (tbook : Budget.Book) (i : Located.Site) (d : Budget.Dim),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .refused i d)) ∨
    (∃ (tbook : Budget.Book) (d : Dispatch.Stop),
      prepareFirstError columns = some d ∧
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error d))) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error .unavailable))) ∨
    (∃ tbook : Budget.Book,
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.error .inverse))) ∨
    (∃ (tbook : Budget.Book) (k : ObjectRows.Key) (e : ObjectRows.Entry X)
        (r : RowOptions.Row),
      Located.run lim b (OneChoice.request (gselector (X := X) a site n keys xs t ht L
        columns staticOK alias inverse forward entry) (.empty slot)) =
          (tbook, .done (.ok ⟨k,e⟩)) ∧ e.edge.action = .empty slot ∧
      (r ∈ t.ordered ∨ L.fallbackSource = some r) ∧
      ActionMatches r e.edge ∧ e.edge.writable = true ∧
      (s.keys s.whereAt = some k → s.bodies s.whereAt = some xv →
        BoundRows.evaluate t.widths
          (compile (gspecsOf (X := X) a site n keys xs t ht L)) L.fallback child s = false)) := by
  rcases gselector_empty_contract a site n keys xs t ht L columns staticOK
      alias inverse forward entry slot lim b hwidth child s xv with
    ⟨tb,i,d,hr⟩ | ⟨tb,d,hcode,hr⟩ | ⟨tb,hr⟩ | ⟨tb,hr⟩ | ⟨tb,k,e,hr,hact,hfalse⟩
  · left; exact ⟨tb,i,d,hr⟩
  · right; left; exact ⟨tb,d,hcode,hr⟩
  · right; right; left; exact ⟨tb,hr⟩
  · right; right; right; left; exact ⟨tb,hr⟩
  · obtain ⟨r,hr',harm,hmatch,hwrit⟩ := gselector_chosen_admitted_empty
      a site n keys xs t ht L columns staticOK alias inverse forward entry
      slot lim b tb k e hwidth hr
    right; right; right; right
    exact ⟨tb,k,e,r,hr,hact,hr',hmatch,hwrit,hfalse⟩

theorem boundrows_evaluate_absent (ws : List Nat) (rs : List (ObjectRows.Rule X))
    (fb : Option (ObjectRows.Entry X)) (child : ObjectRows.Entry X → X → Bool)
    (s : BoundRows.Instance X) (h : s.bodies s.whereAt = none) :
    BoundRows.evaluate ws rs fb child s = true := by
  simp [BoundRows.evaluate,h]

end ObjectAdmission
