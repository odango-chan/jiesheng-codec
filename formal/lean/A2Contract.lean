import AuthorLegal
import ProgramSpelling
import SchemaReads

namespace A2Contract

/- A2-COMMON-001/002 interface contract. An independently defined legal
   abstract author has a unique admitted interpretation, non-legal
   authors are rejected without publishing a schema, and every legal
   author also admits a faithful printed spelling under the same
   source and evidence (only the request list is reconstructed). -/
theorem legal_faithful_spelling (a : AuthorLegal.Author)
    (hl : AuthorLegal.Legal a) :
    ∃ (s : LinkedSchema.Schema) (xs : List OptionTrees.Request),
      LinkedSchema.interpret a.input a.evidence = some s ∧
      LinkedSchema.interpret {a.input with requests := xs} a.evidence = some s := by
  obtain ⟨s,hs⟩ := AuthorLegal.exists_admitted_of_legal a hl
  obtain ⟨xs,hxs⟩ := ProgramSpelling.reconstruct_admitted a.input a.evidence s hs
  exact ⟨s,xs,(LinkedSchema.acceptance a.input a.evidence s).mpr hs,hxs⟩

theorem legal_interpretation_exists (a : AuthorLegal.Author)
    (hl : AuthorLegal.Legal a) :
    ∃ s : LinkedSchema.Schema,
      LinkedSchema.interpret a.input a.evidence = some s :=
  AuthorLegal.exists_interpretation_of_legal a hl

theorem legal_interpretation_unique (a : AuthorLegal.Author)
    {s t : LinkedSchema.Schema}
    (hs : LinkedSchema.interpret a.input a.evidence = some s)
    (ht : LinkedSchema.interpret a.input a.evidence = some t) : s = t :=
  AuthorLegal.interpretation_unique a hs ht

theorem illegal_rejected (a : AuthorLegal.Author) (hn : ¬ AuthorLegal.Legal a) :
    LinkedSchema.interpret a.input a.evidence = none :=
  AuthorLegal.interpret_none_of_not_legal a hn

theorem author_contract (a : AuthorLegal.Author) :
    (AuthorLegal.Legal a ↔
      ∃ s : LinkedSchema.Schema,
        LinkedSchema.interpret a.input a.evidence = some s) ∧
    (∀ s t : LinkedSchema.Schema,
      LinkedSchema.interpret a.input a.evidence = some s →
      LinkedSchema.interpret a.input a.evidence = some t → s = t) ∧
    (¬ AuthorLegal.Legal a →
      LinkedSchema.interpret a.input a.evidence = none) ∧
    (AuthorLegal.Legal a →
      ∃ (s : LinkedSchema.Schema) (xs : List OptionTrees.Request),
        LinkedSchema.interpret a.input a.evidence = some s ∧
        LinkedSchema.interpret {a.input with requests := xs} a.evidence = some s) := by
  refine ⟨?_,?_,?_,?_⟩
  · constructor
    · exact legal_interpretation_exists a
    · intro h
      obtain ⟨s,hs⟩ := h
      exact (AuthorLegal.legal_iff_admitted a).mpr
        ⟨s,(LinkedSchema.acceptance a.input a.evidence s).mp hs⟩
  · intro s t hs ht
    exact legal_interpretation_unique a hs ht
  · exact illegal_rejected a
  · exact legal_faithful_spelling a

theorem operand_origin_contract (i : ClosureProgram.Input) (p : ClosureProgram.Program)
    (e : SchemaReads.Events) (root : Nat) (calls : List Nat)
    (u : SourceDecl.Use) (word : Names.Word) (v : Operands.Binding)
    (hp : ClosureProgram.Interprets i p)
    (ok : SchemaReads.covers p e = true) (act : Bool)
    (h : Operands.bind (SchemaReads.site i p e root calls u) word act = some v) :
    (act = false ∧ e.rank v.event < e.rank u.event ∧
      v.activation = false ∧ v.spelling = word ∧
      (∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = v.occurrence)) ∨
    (act = true ∧ e.rank v.event < e.rank u.event ∧
      v.activation = true ∧ v.spelling = word ∧
      (∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = v.occurrence)) := by
  cases act with
  | false =>
      obtain ⟨rank,activation,source,_⟩ := SchemaReads.ref_origin hp ok h
      left
      exact ⟨rfl,rank,activation,Operands.spelling _ _ _ _ h,source⟩
  | true =>
      obtain ⟨rank,activation,spelling,source⟩ := SchemaReads.present_origin ok h
      right
      exact ⟨rfl,rank,activation,spelling,source⟩

theorem legal_option_read_exact (a : AuthorLegal.Author) (hl : AuthorLegal.Legal a)
    (key : OptionGroups.Key) (d : Option OptionTrees.Value)
    (y : Option OptionTrees.Value) :
    OptionGroups.readOne
        (Imports.symbols a.input.source.graph
          (ImportRanks.rank a.input.source.graph)) a.input.requests key d = some y ↔
      ∃ items : List OptionTrees.Item,
        OptionTrees.Valid a.input.source.graph
          (ImportRanks.rank a.input.source.graph) a.input.source.root
          a.input.depth a.input.requests items ∧
        OptionGroups.Binds
          (Imports.symbols a.input.source.graph
            (ImportRanks.rank a.input.source.graph)) a.input.requests items ∧
        Declarations.Meaning d (OptionGroups.values key items) y := by
  obtain ⟨items,hv,hb⟩ := AuthorLegal.legal_import_bindings a hl
  rw [OptionGroups.meaning_exact]
  constructor
  · rintro ⟨ys,hys,hm⟩
    have hbAll := (OptionGroups.binding_exact
      (Imports.symbols a.input.source.graph (ImportRanks.rank a.input.source.graph))
      a.input.requests items).mp hb
    have hyAll := (OptionGroups.binding_exact
      (Imports.symbols a.input.source.graph (ImportRanks.rank a.input.source.graph))
      a.input.requests ys).mp hys
    have eq : ys = items := Option.some.inj (hyAll.symm.trans hbAll)
    have hm' : Declarations.Meaning d (OptionGroups.values key items) y := by
      rw [← eq]
      exact hm
    exact ⟨items,hv,hb,hm'⟩
  · rintro ⟨ys,hv',hb',hm⟩
    exact ⟨ys,hb',hm⟩

end A2Contract
