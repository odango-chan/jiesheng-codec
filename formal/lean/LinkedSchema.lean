import ChoiceUse
import OrderedGroups

namespace LinkedSchema
open ClosureProgram

/- A2-COMMON-001/003. The finite type graph is built from the same
   interpreted fields as the slot plan. It includes repeated elements
   and every arm. A delegated body is an interface boundary. -/
def child : Binding → List Imports.Edge
  | .delegated _ => []
  | .localBody b =>
    match b.element with
    | .message id => [⟨id,false⟩]
    | _ => []

def edges (m : SchemaOwners.Message) (p : Program) :=
  p.slots.flatMap fun x => if x.1 ∈ m.schema.fields then child x.2 else []

def graph (s : SchemaOwners.Source) (p : Program) : Imports.Graph :=
  ⟨s.messages.map (fun m => m.schema.id),fun id =>
    s.messages.flatMap fun m => if m.schema.id = id then edges m p else [],[]⟩

theorem connected (s : SchemaOwners.Source) (p : Program)
    (m : SchemaOwners.Message) (hm : m ∈ s.messages) (f : MessageSlots.Field)
    (hf : f ∈ m.schema.fields) (b : NativeFields.Field) (slot : (f,.localBody b) ∈ p.slots)
    (target : Nat) (ht : b.element = .message target) :
    (⟨target,false⟩ : Imports.Edge) ∈ (graph s p).imports m.schema.id := by
  apply List.mem_flatMap.mpr
  refine ⟨m,hm,?_⟩
  rw [if_pos rfl]
  apply List.mem_flatMap.mpr
  exact ⟨(f,.localBody b),slot,by simp [hf,child,ht]⟩

def dispatch (i : Input) (p : Program) :=
  match p.entry.selected with
  | .root _ => true
  | .dispatch _ t => decide (i.entryKeys = KeySpace.domain t.widths)

structure Schema where
  program : Program
  groups : List (ChoiceUse.Group × ChoiceUse.Bound)

def interpret (i : Input) (a : ChoiceUse.Evidence) :=
  (load i).bind fun p =>
    let g := graph i.source p
    if Imports.verified g (ImportRanks.rank g) && dispatch i p && OrderedGroups.verified i.source p then
      (CheckPlans.annotate (ChoiceUse.check i p a) (ChoiceUse.allGroups i.source)).map
        (Schema.mk p)
    else none

def Admitted (i : Input) (a : ChoiceUse.Evidence) (s : Schema) :=
  Interprets i s.program ∧ ImportRanks.ClosedDAG (graph i.source s.program) ∧
  dispatch i s.program = true ∧ OrderedGroups.verified i.source s.program = true ∧
  s.groups.map Prod.fst = ChoiceUse.allGroups i.source ∧
  ∀ x ∈ s.groups, ChoiceUse.check i s.program a x.1 = some x.2

theorem acceptance (i : Input) (a : ChoiceUse.Evidence) (s : Schema) :
    interpret i a = some s ↔ Admitted i a s := by
  unfold interpret
  constructor
  · intro h
    obtain ⟨p,hp,h⟩ := Option.bind_eq_some_iff.mp h
    dsimp only at h
    split at h
    · rename_i good
      simp only [Bool.and_eq_true,ImportRanks.rank_exact] at good
      obtain ⟨gs,hg,rfl⟩ := (Codebooks.mapped _ _ _).mp h
      exact ⟨(load_exact _ _).mp hp,good.1.1,good.1.2,good.2,(CheckPlans.aligned _ _ _).mp hg⟩
    · contradiction
  · rintro ⟨hp,hd,hk,ho,hg,ok⟩
    have groups := (CheckPlans.aligned (ChoiceUse.check i s.program a)
      (ChoiceUse.allGroups i.source) s.groups).mpr ⟨hg,ok⟩
    simp [(load_exact _ _).mpr hp,(ImportRanks.rank_exact _).mpr hd,hk,ho,groups]

theorem unique {i : Input} {a : ChoiceUse.Evidence} {s t : Schema}
    (hs : Admitted i a s) (ht : Admitted i a t) : s = t :=
  Option.some.inj (((acceptance _ _ _).mpr hs).symm.trans ((acceptance _ _ _).mpr ht))

theorem no_recursive_type {i : Input} {a : ChoiceUse.Evidence} {s : Schema}
    (h : Admitted i a s) (m : SchemaOwners.Message) (hm : m ∈ i.source.messages)
    (f : MessageSlots.Field) (hf : f ∈ m.schema.fields) (b : NativeFields.Field)
    (slot : (f,.localBody b) ∈ s.program.slots)
    (target : Nat) (ht : b.element = .message target) :
    target ∈ (graph i.source s.program).files ∧
    ¬ Imports.Route (graph i.source s.program) .closure target m.schema.id :=
  h.2.1 _ (List.mem_map.mpr ⟨m,hm,rfl⟩) _ (connected _ _ _ hm _ hf _ slot _ ht)

end LinkedSchema
