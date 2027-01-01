import BranchProof

namespace BoundaryPaths
open CallPaths ClosureProgram Rebound BoundaryOrder

/- The base frame of a wire reference is the current frame or
   the owner of the exact intervening caller. References to ancestors
   must precede the enclosing call, regardless of descendant depth. -/
inductive Base (s : SchemaOwners.Source) (r : Route) (m : MessageRules.Schema)
    (f : MessageSlots.Field) : Nat → MessageRules.Schema → MessageSlots.Field → Prop where
  | current : Base s r m f 0 m f
  | outer {n id : Nat} {outer : SchemaOwners.Message} {caller : MessageSlots.Field} :
    r.calls.reverse[n]? = some id →
    outer ∈ s.messages → caller ∈ outer.schema.fields → caller.id = id →
    Base s r m f (n+1) outer.schema caller

theorem frame_of (s : SchemaOwners.Source) (r : Route) (m : MessageRules.Schema)
    (f : MessageSlots.Field) (word : Names.Word)
    (h : ReadOrder.ordered s r m (some (ReadOrder.owner f)) word = true) :
    ∃ q outer caller, Names.parse word = some q ∧ Base s r m f q.up outer caller ∧
      ReadOrder.entry outer (some (ReadOrder.owner caller)) q.names.1 = true := by
  cases parsed : Names.parse word with
  | none => simp [ReadOrder.ordered,parsed] at h
  | some q =>
    rw [ReadOrder.ordered,parsed] at h
    simp only at h
    cases up : q.up with
    | zero =>
      rw [up] at h
      exact ⟨q,m,f,rfl,by rw [up]; exact .current,h⟩
    | succ n =>
      rw [up] at h
      cases call : r.calls.reverse[n]? with
      | none => simp [call] at h
      | some id =>
        simp only [call,List.any_eq_true,Bool.and_eq_true,decide_eq_true_eq] at h
        obtain ⟨other,hm,field,hf,eq,earlier⟩ := h
        exact ⟨q,other.schema,field,rfl,by rw [up]; exact .outer call hm hf eq,earlier⟩

theorem ordered_read {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence} {z : Resolution}
    (ok : checked i a ev = some z) {r : Route}
    (hr : Required i z.schema.program r) (send : Bool) (m : SchemaOwners.Message)
    (hm : m ∈ i.source.messages) (frame : m.schema.id = r.frame)
    (f : MessageSlots.Field) (hf : f ∈ m.schema.fields) (body : NativeFields.Field)
    (slot : z.member r send f = some (.localBody body))
    (window : FrameRules.Parameters) (hw : body.boundary = some window)
    (t : Vocabulary.Tree) (ht : window.source = .length t)
    (q : Expressions.Result) (typed : Expressions.analyze
      ((directed i z.schema.program a r send).site f.id).here i.depth t = some q)
    (b : Operands.Binding) (mem : Expressions.Need.field b ∈ q.needs) :
    let p := z.schema.program
    (∃ facts, GuardOrigins.safe i.source p send i.depth r m.schema
      (facts ++ GuardOrigins.guards p send f.id) b = true) ∧
    ∃ path outer caller source x y, Names.parse b.spelling = some path ∧
      Base i.source r m.schema f path.up outer caller ∧
      Codebooks.findBy MessageSlots.Field.name outer.fields path.names.1 = some source ∧
      ReadOrder.index outer (ReadOrder.owner source) = some x ∧
      ReadOrder.index outer (ReadOrder.owner caller) = some y ∧
      ∀ pre left right : List Nat, ReadingRank.Dependency
        (pre ++ x :: left) (pre ++ y :: right) := by
  have h := authorized ok hr send m hm frame f hf body slot window hw t ht
  obtain ⟨facts,permit⟩ := BranchProof.formula _ _ _ _ _ typed h b mem
  simp only [BranchFacts.grant,gate,Bool.and_eq_true] at permit
  obtain ⟨path,outer,caller,parsed,base,entry⟩ :=
    frame_of i.source r m.schema f b.spelling permit.1
  obtain ⟨src,x,y,found,hx,hy,_⟩ := ReadingRank.direct _ _ _ entry [] [] []
  have before : ReadOrder.before outer (ReadOrder.owner src) (some (ReadOrder.owner caller)) =
      true := by
    rw [ReadOrder.entry,found] at entry
    exact entry
  exact ⟨⟨facts,permit.2⟩,path,outer,caller,src,x,y,parsed,base,found,hx,hy,
    fun _ _ _ => .read before hx hy⟩

end BoundaryPaths
