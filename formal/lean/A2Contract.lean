import AuthorLegal
import ProgramSpelling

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

end A2Contract
