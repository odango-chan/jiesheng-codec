import Rebound
import ReadingRank

namespace BoundaryOrder
open ClosureProgram Rebound

/- A2-COMMON-003. On the field plan actually returned by Load,
   a local FRAME.LENGTH REF induces a strict dependency in the
   structural order, regardless of the event ranks supplied. -/
def gate (i : Input) (p : Program) (r : CallPaths.Route) (send : Bool)
    (m : SchemaOwners.Message) (f : MessageSlots.Field) : BranchFacts.Permit :=
  fun under b =>
    ReadOrder.ordered i.source r m.schema (some (ReadOrder.owner f)) b.spelling &&
    GuardOrigins.safe i.source p send i.depth r m.schema under b

theorem authorized {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence} {z : Resolution}
    (ok : checked i a ev = some z) {r : CallPaths.Route}
    (hr : CallPaths.Required i z.schema.program r) (send : Bool) (m : SchemaOwners.Message)
    (hm : m ∈ i.source.messages) (frame : m.schema.id = r.frame)
    (f : MessageSlots.Field) (hf : f ∈ m.schema.fields) (body : NativeFields.Field)
    (slot : z.member r send f = some (.localBody body))
    (window : FrameRules.Parameters) (hw : body.boundary = some window)
    (t : Vocabulary.Tree) (ht : window.source = .length t) :
    let p := z.schema.program
    let conditions := GuardOrigins.guards p send f.id
    let here := ((directed i p a r send).site f.id).here
    ReadOrder.formula (BranchFacts.grant (gate i p r send m f) conditions) here i.depth t = true := by
  have good := ((resolution _ _ _ _).mp ok).1
  have plan := source_order good hr send m hm frame
  obtain ⟨b,chosen,actual⟩ := (plans ok hr send m hm frame).2.2.1 f hf
  have eq := Option.some.inj (chosen.symm.trans slot)
  subst b
  simp only [ReadOrder.message,Bool.and_eq_true,List.all_eq_true] at plan
  have fieldOK := plan.1.1 f hf
  unfold ReadOrder.fieldsOK at fieldOK
  dsimp only at fieldOK
  rw [actual] at fieldOK
  simp only [Option.any,Bool.and_eq_true] at fieldOK
  have boundary := fieldOK.1.1.1
  rw [hw] at boundary
  have ready := List.all_eq_true.mp boundary window (by simp)
  rw [ReadOrder.boundary,ht] at ready
  exact ready

theorem literal (guard : BranchFacts.Permit) (site : Operands.Site) (n : Nat) (word : String)
    (h : ReadOrder.formula guard site n (.node [(1,.atom (.name word))]) = true) :
    ∃ b, Operands.bind site word.toList false = some b ∧ guard [] b = true := by
  simp only [ReadOrder.formula,Bool.and_eq_true] at h
  have parsed := h.2
  cases n with
  | zero => contradiction
  | succ n =>
    change (Operands.bind site word.toList false).any (guard []) = true at parsed
    cases he : Operands.bind site word.toList false with
    | none => rw [he] at parsed; contradiction
    | some b =>
      rw [he] at parsed
      exact ⟨b,rfl,parsed⟩

theorem local_edge {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence} {z : Resolution}
    (ok : checked i a ev = some z) {r : CallPaths.Route}
    (hr : CallPaths.Required i z.schema.program r) (send : Bool) (m : SchemaOwners.Message)
    (hm : m ∈ i.source.messages) (frame : m.schema.id = r.frame)
    (f : MessageSlots.Field) (hf : f ∈ m.schema.fields) (body : NativeFields.Field)
    (slot : z.member r send f = some (.localBody body))
    (window : FrameRules.Parameters) (hw : body.boundary = some window)
    (word : String) (ht : window.source = .length (.node [(1,.atom (.name word))]))
    (name : Names.Path) (parsed : Names.parse word.toList = some name) (here : name.up = 0)
    (pre left right : List Nat) :
    ∃ source x y, Codebooks.findBy MessageSlots.Field.name m.schema.fields name.names.1 =
      some source ∧ ReadOrder.index m.schema (ReadOrder.owner source) = some x ∧
      ReadOrder.index m.schema (ReadOrder.owner f) = some y ∧
      ReadingRank.Dependency (pre ++ x :: left) (pre ++ y :: right) := by
  have okRead := authorized ok hr send m hm frame f hf body slot window hw _ ht
  obtain ⟨b,bound,permit⟩ := literal _ _ _ word okRead
  have spelling := Operands.spelling _ _ _ _ bound
  simp only [BranchFacts.grant,gate,Bool.and_eq_true] at permit
  have previous := permit.1
  simp only [ReadOrder.ordered,spelling,parsed,here] at previous
  exact ReadingRank.direct _ _ _ previous _ _ _

end BoundaryOrder
