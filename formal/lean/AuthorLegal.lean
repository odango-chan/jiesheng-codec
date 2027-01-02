import Names
import Imports
import Declarations
import OptionTrees
import LinkedSchema
import ClosureExamples

namespace AuthorLegal
open OptionGroups OptionTrees Imports ClosureProgram

/- A2-COMMON-001. An independent abstract author declaration.

   `Author` contains only the raw pinned input and use-site evidence.
   `Legal` is defined below without mentioning `ClosureProgram.load`,
   `Interprets`, `LinkedSchema.interpret`, or `LinkedSchema.Admitted`.
   Its `match` expressions inspect deterministic outputs of existing
   functions; no program or schema existence is assumed. It requires:
     * successful import-aware option certification (`OptionTrees`), which
       reuses resolved visible names (`Imports`), grouping (`OptionGroups`),
       typed trees and singleton multiplicity;
     * successful construction of the remaining program stages through
       `assemble`, which reuses profile selection, enumeration/message/field
       annotations and native field admission;
     * the graph, dispatch, ordered-group and real-choice checks.

   Existence of a complete admitted interpretation is established below,
   not assumed as a premise of legality. Qualified source names remain the existing
   `SchemaOwners.Message.qualified : Names.Parts`; `Names` syntax checking
   belongs to the source-spelling layer, not to this abstract declaration. -/

structure Author where
  input : Input
  evidence : ChoiceUse.Evidence

/-- The remaining deterministic program stages after option certification.
    This is split out only to keep the author predicate independent of
    `ClosureProgram.load`. -/
def assemble (i : Input) (items : List OptionTrees.Item) : Option Program :=
  (ProfileOptions.select (profile i) i.depth items).bind fun entry =>
  (CheckPlans.annotate (enumerationUse items) i.source.enums).bind fun enums =>
  (CheckPlans.annotate (message items) i.source.messages).bind fun messages =>
  (CheckPlans.annotate (field i items) (fields i.source)).map fun slots =>
    ⟨items, entry, enums, messages, slots⟩

theorem assemble_exact (i : Input) (items : List OptionTrees.Item) (p : Program) :
    assemble i items = some p ↔
      ProfileOptions.select (profile i) i.depth items = some p.entry ∧
      CheckPlans.annotate (enumerationUse items) i.source.enums = some p.enums ∧
      CheckPlans.annotate (message items) i.source.messages = some p.messages ∧
      CheckPlans.annotate (field i items) (fields i.source) = some p.slots ∧
      p.items = items := by
  unfold assemble
  constructor
  · intro h
    obtain ⟨entry, he, h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨enums, hen, h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨messages, hme, h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨slots, hsl, eq⟩ := (Codebooks.mapped _ _ _).mp h
    subst p
    exact ⟨he,hen,hme,hsl,rfl⟩
  · rintro ⟨he,hen,hme,hsl,hit⟩
    cases p with
    | mk pItems pEntry pEnums pMessages pSlots =>
      simp only at he hen hme hsl hit
      subst pItems
      simp [he,hen,hme,hsl]

/-- Ordered bounds for the real CHOICE groups. -/
def groupBounds (i : Input) (p : Program) (e : ChoiceUse.Evidence) :
    List ChoiceUse.Group → Option (List (ChoiceUse.Group × ChoiceUse.Bound))
  | [] => some []
  | g :: gs =>
      (ChoiceUse.check i p e g).bind fun b =>
        (groupBounds i p e gs).map fun rest => (g,b) :: rest

theorem groupBounds_exact (i : Input) (p : Program) (e : ChoiceUse.Evidence)
    (gs : List ChoiceUse.Group) (bounds : List (ChoiceUse.Group × ChoiceUse.Bound)) :
    groupBounds i p e gs = some bounds ↔
      bounds.map Prod.fst = gs ∧
      ∀ x ∈ bounds, ChoiceUse.check i p e x.1 = some x.2 := by
  induction gs generalizing bounds with
  | nil =>
    unfold groupBounds
    constructor
    · intro h
      have eq : bounds = [] := Option.some.inj h.symm
      subst bounds
      simp
    · rintro ⟨hmap, _⟩
      cases bounds with
      | nil => rfl
      | cons x xs =>
        have : (x :: xs).length = 0 := by simpa using congrArg List.length hmap
        simp at this
  | cons g gs ih =>
    unfold groupBounds
    constructor
    · intro h
      obtain ⟨b, hb, htail⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨rest, hrest, rfl⟩ := (Codebooks.mapped _ _ _).mp htail
      obtain ⟨hmap, hall⟩ := (ih rest).mp hrest
      refine ⟨by simp [hmap], ?_⟩
      intro x hx
      rcases List.mem_cons.mp hx with rfl | hx'
      · exact hb
      · exact hall x hx'
    · rintro ⟨hmap, hall⟩
      cases bounds with
      | nil => simp at hmap
      | cons x xs =>
        cases x with
        | mk gx bx =>
          simp only [List.map_cons, List.cons.injEq] at hmap
          obtain ⟨hfirst, hrestmap⟩ := hmap
          subst gx
          have hx : ChoiceUse.check i p e g = some bx := by
            exact hall (g,bx) (by simp)
          have hxs : groupBounds i p e gs = some xs :=
            (ih xs).mpr ⟨by simpa using hrestmap, fun y hy => hall y (by simp [hy])⟩
          simp [hx,hxs]

/-- Independent author legality. No interpretation is mentioned. -/
def Legal (a : Author) : Prop :=
  match OptionTrees.certify a.input.source.graph
      (ImportRanks.rank a.input.source.graph) a.input.source.root
      a.input.depth a.input.requests with
  | none => False
  | some items =>
    match assemble a.input items with
    | none => False
    | some p =>
      SchemaOwners.closed a.input.source items = true ∧
      ImportRanks.ClosedDAG (LinkedSchema.graph a.input.source p) ∧
      LinkedSchema.dispatch a.input p = true ∧
      OrderedGroups.verified a.input.source p = true ∧
      match groupBounds a.input p a.evidence
          (ChoiceUse.allGroups a.input.source) with
      | none => False
      | some _ => True

theorem groupBounds_ready_iff (i : Input) (p : Program) (e : ChoiceUse.Evidence)
    (gs : List ChoiceUse.Group) :
    (match groupBounds i p e gs with
      | none => False
      | some _ => True) ↔
    ∃ bounds, groupBounds i p e gs = some bounds := by
  cases groupBounds i p e gs <;> simp

/- Reuse the existing certification and load pipeline without assuming its
   success. The identity below is definitional for the shared stages. -/
theorem load_assemble (i : Input) :
    load i =
      (OptionTrees.certify i.source.graph (ImportRanks.rank i.source.graph)
        i.source.root i.depth i.requests).bind fun items =>
        if SchemaOwners.closed i.source items then assemble i items else none := by
  rfl

theorem load_of_ready (i : Input) (items : List OptionTrees.Item) (p : Program)
    (hc : OptionTrees.certify i.source.graph (ImportRanks.rank i.source.graph)
      i.source.root i.depth i.requests = some items)
    (hclosed : SchemaOwners.closed i.source items = true)
    (ha : assemble i items = some p) : load i = some p := by
  rw [load_assemble,hc]
  simp [hclosed,ha]

/- Legal authors yield admitted interpretations. Every stage witness is
   produced by the deterministic functions above. -/
theorem exists_admitted_of_legal (a : Author) (h : Legal a) :
    ∃ s : LinkedSchema.Schema, LinkedSchema.Admitted a.input a.evidence s := by
  unfold Legal at h
  split at h
  · contradiction
  · rename_i items hc
    split at h
    · contradiction
    · rename_i p ha
      obtain ⟨hclosed,hdag,hdisp,horder,hgroupsReady⟩ := h
      have hload := load_of_ready a.input items p hc hclosed ha
      have hInter : ClosureProgram.Interprets a.input p :=
        (ClosureProgram.load_exact a.input p).mp hload
      obtain ⟨bounds,hbounds⟩ :=
        (groupBounds_ready_iff a.input p a.evidence
          (ChoiceUse.allGroups a.input.source)).mp hgroupsReady
      obtain ⟨hmap,hchecks⟩ :=
        (groupBounds_exact a.input p a.evidence
          (ChoiceUse.allGroups a.input.source) bounds).mp hbounds
      have hgroups : CheckPlans.annotate (ChoiceUse.check a.input p a.evidence)
          (ChoiceUse.allGroups a.input.source) = some bounds :=
        (CheckPlans.aligned _ _ _).mpr ⟨hmap,hchecks⟩
      have hInterpret :
          LinkedSchema.interpret a.input a.evidence = some ⟨p,bounds⟩ := by
        unfold LinkedSchema.interpret
        rw [hload]
        dsimp only
        have hverified : Imports.verified (LinkedSchema.graph a.input.source p)
            (ImportRanks.rank (LinkedSchema.graph a.input.source p)) = true :=
          (ImportRanks.rank_exact _).mpr hdag
        simp [hverified,hdisp,horder,hgroups]
      exact ⟨⟨p,bounds⟩,
        (LinkedSchema.acceptance a.input a.evidence ⟨p,bounds⟩).mp hInterpret⟩

/-- Any admitted interpretation makes the independent author predicate true. -/
theorem legal_of_admitted (a : Author) (s : LinkedSchema.Schema)
    (hs : LinkedSchema.Admitted a.input a.evidence s) : Legal a := by
  have hi : LinkedSchema.interpret a.input a.evidence = some s :=
    (LinkedSchema.acceptance a.input a.evidence s).mpr hs
  unfold LinkedSchema.interpret at hi
  obtain ⟨p,hpLoad,hrest⟩ := Option.bind_eq_some_iff.mp hi
  dsimp only at hrest
  split at hrest
  · rename_i active
    obtain ⟨groups,hgroups,heq⟩ := (Codebooks.mapped _ _ _).mp hrest
    subst s
    have hInter : ClosureProgram.Interprets a.input p :=
      (ClosureProgram.load_exact a.input p).mp hpLoad
    obtain ⟨⟨r,hr⟩,hclosed,hselect,henmap,henok,hmemap,
      hmeok,hslmap,hslok⟩ := hInter
    have hc : OptionTrees.certify a.input.source.graph
        (ImportRanks.rank a.input.source.graph) a.input.source.root
        a.input.depth a.input.requests = some p.items :=
      ImportRanks.canonical hr
    have hen : CheckPlans.annotate (enumerationUse p.items)
        a.input.source.enums = some p.enums :=
      (CheckPlans.aligned _ _ _).mpr ⟨henmap,henok⟩
    have hme : CheckPlans.annotate (message p.items)
        a.input.source.messages = some p.messages :=
      (CheckPlans.aligned _ _ _).mpr
        ⟨hmemap,fun m hm => (MessageRules.prepare_exact _ _ _).mpr (hmeok m hm)⟩
    have hsl : CheckPlans.annotate (field a.input p.items)
        (fields a.input.source) = some p.slots :=
      (CheckPlans.aligned _ _ _).mpr ⟨hslmap,hslok⟩
    have ha : assemble a.input p.items = some p :=
      (assemble_exact a.input p.items p).mpr ⟨hselect,hen,hme,hsl,rfl⟩
    obtain ⟨hdag,hdisp,horder,hmap,hcheck⟩ := hs.2
    let bounds := groups
    have hmap' : bounds.map Prod.fst = ChoiceUse.allGroups a.input.source := hmap
    have hcheck' : ∀ x ∈ bounds,
        ChoiceUse.check a.input p a.evidence x.1 = some x.2 := by
      intro x hx
      exact hcheck x hx
    have hbounds : groupBounds a.input p a.evidence
        (ChoiceUse.allGroups a.input.source) = some bounds :=
      (groupBounds_exact a.input p a.evidence
        (ChoiceUse.allGroups a.input.source) bounds).mpr ⟨hmap',hcheck'⟩
    unfold Legal
    rw [hc]
    dsimp only
    rw [ha]
    dsimp only
    refine ⟨hclosed,hdag,hdisp,horder,?_⟩
    rw [hbounds]
    trivial
  · contradiction

/-- Independent legality is exactly existence of an admitted interpretation. -/
theorem legal_iff_admitted (a : Author) :
    Legal a ↔ ∃ s : LinkedSchema.Schema,
      LinkedSchema.Admitted a.input a.evidence s :=
  ⟨exists_admitted_of_legal a, fun h => by
    obtain ⟨s,hs⟩ := h
    exact legal_of_admitted a s hs⟩

theorem exists_interpretation_of_legal (a : Author) (h : Legal a) :
    ∃ s : LinkedSchema.Schema,
      LinkedSchema.interpret a.input a.evidence = some s := by
  obtain ⟨s,hs⟩ := exists_admitted_of_legal a h
  exact ⟨s,(LinkedSchema.acceptance a.input a.evidence s).mpr hs⟩

theorem interpret_isSome_iff_legal (a : Author) :
    (LinkedSchema.interpret a.input a.evidence).isSome = true ↔ Legal a := by
  constructor
  · intro h
    obtain ⟨s,hs⟩ := Option.isSome_iff_exists.mp h
    exact (legal_iff_admitted a).mpr
      ⟨s,(LinkedSchema.acceptance a.input a.evidence s).mp hs⟩
  · intro h
    obtain ⟨s,hs⟩ := (legal_iff_admitted a).mp h
    exact Option.isSome_iff_exists.mpr
      ⟨s,(LinkedSchema.acceptance a.input a.evidence s).mpr hs⟩

/-- Interpretation is single-valued for every author, and legal authors agree
   with every admitted complete interpretation. -/
theorem interpretation_unique (a : Author) {s t : LinkedSchema.Schema}
    (hs : LinkedSchema.interpret a.input a.evidence = some s)
    (ht : LinkedSchema.interpret a.input a.evidence = some t) : s = t :=
  Option.some.inj (hs.symm.trans ht)

theorem admitted_unique (a : Author) {s t : LinkedSchema.Schema}
    (hs : LinkedSchema.Admitted a.input a.evidence s)
    (ht : LinkedSchema.Admitted a.input a.evidence t) : s = t :=
  LinkedSchema.unique hs ht

theorem legal_admitted_unique (a : Author) (_hl : Legal a) {s t : LinkedSchema.Schema}
    (hs : LinkedSchema.interpret a.input a.evidence = some s)
    (ht : LinkedSchema.Admitted a.input a.evidence t) : s = t :=
  Option.some.inj (hs.symm.trans
    ((LinkedSchema.acceptance a.input a.evidence t).mpr ht))

/-- Rejection is not an extra failure mode: non-legality and interpretation
   failure coincide. -/
theorem no_admitted_of_not_legal (a : Author) (hn : ¬ Legal a) :
    ¬ ∃ s : LinkedSchema.Schema, LinkedSchema.Admitted a.input a.evidence s := by
  rintro ⟨s,hs⟩
  exact hn ((legal_iff_admitted a).mpr ⟨s,hs⟩)

theorem interpret_none_of_not_legal (a : Author) (hn : ¬ Legal a) :
    LinkedSchema.interpret a.input a.evidence = none := by
  cases h : LinkedSchema.interpret a.input a.evidence with
  | none => rfl
  | some s =>
    have hadm := (LinkedSchema.acceptance a.input a.evidence s).mp h
    exact False.elim (hn ((legal_iff_admitted a).mpr ⟨s,hadm⟩))

theorem not_legal_of_interpret_none (a : Author)
    (h : LinkedSchema.interpret a.input a.evidence = none) : ¬ Legal a := by
  intro hl
  obtain ⟨s,hs⟩ := (legal_iff_admitted a).mp hl
  have hi := (LinkedSchema.acceptance a.input a.evidence s).mpr hs
  rw [h] at hi
  contradiction

theorem interpret_none_iff_not_legal (a : Author) :
    LinkedSchema.interpret a.input a.evidence = none ↔ ¬ Legal a :=
  ⟨not_legal_of_interpret_none a,interpret_none_of_not_legal a⟩

/- Reused option semantics: defaults, overrides and constraints are read from
   the same resolved bound items. -/
def optionRead {α : Type} (s : OptionGroups.Symbols) (xs : List (OptionGroups.Raw α))
    (key : OptionGroups.Key) (d : Option α) : Option (Option α) :=
  OptionGroups.readOne s xs key d

theorem optionRead_exact {α : Type} (s : OptionGroups.Symbols)
    (xs : List (OptionGroups.Raw α)) (key : OptionGroups.Key) (d y : Option α) :
    optionRead s xs key d = some y ↔
      ∃ ys, OptionGroups.Binds s xs ys ∧
      Declarations.Meaning d (OptionGroups.values key ys) y :=
  OptionGroups.meaning_exact s xs key d y

theorem optionRead_unique {α : Type} (s : OptionGroups.Symbols)
    (xs : List (OptionGroups.Raw α)) (key : OptionGroups.Key) (d : Option α)
    {x y : Option α}
    (hx : optionRead s xs key d = some x) (hy : optionRead s xs key d = some y) : x = y :=
  Option.some.inj (hx.symm.trans hy)

theorem optionRead_collision {α : Type} (s : OptionGroups.Symbols)
    (xs : List (OptionGroups.Raw α)) (key : OptionGroups.Key) (d : Option α)
    {b x : OptionGroups.Bound α}
    {before middle after : List (OptionGroups.Bound α)}
    (hb : OptionGroups.Binds s xs (before ++ b :: (middle ++ x :: after)))
    (hkey : b.key = key) (hkey' : x.key = key) :
    optionRead s xs key d = none :=
  OptionGroups.collision hb hkey hkey' d

theorem option_constraint_intersection (a b c d n : Nat) :
    (∃ lo hi, Declarations.narrow a b c d = some (lo,hi) ∧ lo ≤ n ∧ n ≤ hi) ↔
      (a ≤ n ∧ n ≤ b) ∧ (c ≤ n ∧ n ≤ d) :=
  Declarations.constraint_intersection a b c d n

/- A legal author's option items are unique and use the existing import/name
   resolution relation. -/
theorem legal_import_bindings (a : Author) (hl : Legal a) :
    ∃ items : List OptionTrees.Item,
      OptionTrees.Valid a.input.source.graph
        (ImportRanks.rank a.input.source.graph) a.input.source.root
        a.input.depth a.input.requests items ∧
      OptionGroups.Binds
        (Imports.symbols a.input.source.graph (ImportRanks.rank a.input.source.graph))
        a.input.requests items := by
  unfold Legal at hl
  split at hl
  · contradiction
  · rename_i items hc
    have hv := (OptionTrees.certified _ _ _ _ _ _).mp hc
    exact ⟨items,hv,hv.2.2.2.1⟩

theorem binding_unique (a : Author) {ys zs : List OptionTrees.Item}
    (hy : OptionGroups.Binds
      (Imports.symbols a.input.source.graph (ImportRanks.rank a.input.source.graph))
      a.input.requests ys)
    (hz : OptionGroups.Binds
      (Imports.symbols a.input.source.graph (ImportRanks.rank a.input.source.graph))
      a.input.requests zs) : ys = zs :=
  OptionGroups.binding_unique hy hz

/- Explicit non-vacuity witness: the already checked nonempty ClosureExamples
   arena is reinterpreted as an independent Author. -/
def witness : Author := ⟨ClosureExamples.single,ClosureExamples.evidence⟩

theorem witness_legal : Legal witness :=
  (interpret_isSome_iff_legal witness).mp (by
    simpa [witness] using ClosureExamples.positive)

theorem witness_exists :
    ∃ s : LinkedSchema.Schema,
      LinkedSchema.Admitted witness.input witness.evidence s :=
  (legal_iff_admitted witness).mp witness_legal

/- Explicit duplicate and conflicting author assignments are rejected. -/
def duplicateRequest (id : Nat) : OptionTrees.Request :=
  ClosureExamples.width id

def conflictRequest (id value : Nat) : OptionTrees.Request :=
  ⟨(ClosureExamples.width id).file,(ClosureExamples.width id).location + 1,
    (ClosureExamples.width id).owner,.field,(ClosureExamples.width id).spelling,[],
    ⟨51002,.atom (.unsigned value)⟩⟩

def duplicateAuthor : Author :=
  ⟨{ClosureExamples.single with
      requests := [ClosureExamples.root,ClosureExamples.sequence,
        duplicateRequest 7,duplicateRequest 7]},
    ClosureExamples.evidence⟩

def conflictAuthor : Author :=
  ⟨{ClosureExamples.single with
      requests := [ClosureExamples.root,ClosureExamples.sequence,
        duplicateRequest 7,conflictRequest 7 9]},
    ClosureExamples.evidence⟩

theorem interpret_none_of_isSome_false (a : Author)
    (h : (LinkedSchema.interpret a.input a.evidence).isSome = false) :
    LinkedSchema.interpret a.input a.evidence = none := by
  have hn : ¬ (LinkedSchema.interpret a.input a.evidence).isSome := by
    rw [h]
    decide
  exact Option.not_isSome_iff_eq_none.mp hn

theorem duplicate_rejected :
    ¬ Legal duplicateAuthor ∧
    LinkedSchema.interpret duplicateAuthor.input duplicateAuthor.evidence = none ∧
    ¬ ∃ s : LinkedSchema.Schema,
      LinkedSchema.Admitted duplicateAuthor.input duplicateAuthor.evidence s := by
  have h : (LinkedSchema.interpret duplicateAuthor.input
      duplicateAuthor.evidence).isSome = false := by decide
  have hn := interpret_none_of_isSome_false duplicateAuthor h
  have hnot := not_legal_of_interpret_none duplicateAuthor hn
  exact ⟨hnot,hn,no_admitted_of_not_legal duplicateAuthor hnot⟩

theorem conflict_rejected :
    ¬ Legal conflictAuthor ∧
    LinkedSchema.interpret conflictAuthor.input conflictAuthor.evidence = none ∧
    ¬ ∃ s : LinkedSchema.Schema,
      LinkedSchema.Admitted conflictAuthor.input conflictAuthor.evidence s := by
  have h : (LinkedSchema.interpret conflictAuthor.input
      conflictAuthor.evidence).isSome = false := by decide
  have hn := interpret_none_of_isSome_false conflictAuthor h
  have hnot := not_legal_of_interpret_none conflictAuthor hn
  exact ⟨hnot,hn,no_admitted_of_not_legal conflictAuthor hnot⟩

end AuthorLegal
