import Prebind
import SchemaEvents
import LinkedSchema

namespace Rebound
open ClosureProgram SchemaReads Prebind OptionTrees

/- A2-COMMON-001/003. Bind every ordinary expression environment
   from one closure. The schedule fixes actual uses, lexical call paths,
   guard facts, ranks and direction. The provisional tables only use
   payload types. Replacing them by the final types is proved below. -/
structure Schedule where
  events : Events
  entry : UseSite
  value : Nat → UseSite
  guard : Bool → Nat → UseSite
  exitSite : Bool → Nat → UseSite
  key : Nat → UseSite

def child (i : Input) (ys : List Item) (id : Nat) :=
  match elementOf i ys id with
  | some (.message t) => some t
  | _ => none

def exits (i : Input) (ys : List Item) (a : Schedule) (id : Nat)
    (send : Bool) (old : CheckPlans.Context) : CheckPlans.Context :=
  let here := context i ys a.events (a.exitSite send id)
  let optional := fun n => !(EnumSources.atOwner ys n .whenGuard).isEmpty
  ⟨⟨⟨here.src,here.dict,child i ys,optional⟩,id,here,i.depth⟩,old.columns⟩

def revise (i : Input) (ys : List Item) (a : Schedule) (m : SchemaOwners.Message) :=
  {m with schema := {m.schema with
    send := exits i ys a m.schema.id true m.schema.send
    receive := exits i ys a m.schema.id false m.schema.receive}}

def update (i : Input) (ys : List Item) (a : Schedule) : Input :=
  let useAt := context i ys a.events
  {i with
    source := {i.source with messages := i.source.messages.map (revise i ys a)}
    entry := useAt a.entry
    site := fun id => {i.site id with
      here := useAt (a.value id)
      guards := ⟨useAt (a.guard true id),useAt (a.guard false id)⟩}}

def keys (i : Input) (ys : List Item) (a : Schedule) (ev : ChoiceUse.Evidence) :=
  {ev with operands := fun id => context i ys a.events (a.key id)}

theorem keep {α : Type} (i : Input) (ys : List Item) (a : Schedule)
    (f : SchemaOwners.Message → List α) (eq : ∀ m, f (revise i ys a m) = f m)
    (xs : List SchemaOwners.Message) :
    (xs.map (revise i ys a)).flatMap f = xs.flatMap f := by
  induction xs with
  | nil => rfl
  | cons x xs ih => rw [List.map_cons,List.flatMap_cons,List.flatMap_cons,eq,ih]

theorem same_fields (i : Input) (ys : List Item) (a : Schedule) :
    fields (update i ys a).source = fields i.source := by
  exact keep i ys a (fun m => m.schema.fields) (fun _ => rfl) i.source.messages

theorem same_members (i : Input) (ys : List Item) (a : Schedule) :
    members (update i ys a).source = members i.source := by
  funext f
  exact keep i ys a (fun m => if m.schema.id = f.index then
    m.schema.fields.map fun x => SourceDecl.FieldId.mk x.id else []) (fun _ => rfl) i.source.messages

theorem same_context (i : Input) (ys : List Item) (a : Schedule) (u : UseSite) :
    context (update i ys a) ys a.events u = context i ys a.events u := by
  have same : predict (update i ys a) ys = predict i ys := rfl
  have f : fieldOf (update i ys a) ys a.events = fieldOf i ys a.events := by
    funext id
    simp only [fieldOf,same_fields,same]
  have t : elementOf (update i ys a) ys = elementOf i ys := by
    funext id
    simp only [elementOf,same_fields,same]
  rw [context,context,same_members,f,t]

def checked (i : Input) (a : Schedule) (ev : ChoiceUse.Evidence) :=
  (certify i.source.graph (ImportRanks.rank i.source.graph) i.source.root i.depth i.requests).bind
    fun ys =>
      (LinkedSchema.interpret (update i ys a) (keys i ys a ev)).bind fun s =>
        if covers s.program a.events then some s else none

def Accepts (i : Input) (a : Schedule) (ev : ChoiceUse.Evidence) (s : LinkedSchema.Schema) :=
  let ys := s.program.items
  LinkedSchema.Admitted (update i ys a) (keys i ys a ev) s ∧ covers s.program a.events = true

theorem result (i : Input) (a : Schedule) (ev : ChoiceUse.Evidence) (s : LinkedSchema.Schema) :
    checked i a ev = some s ↔ Accepts i a ev s := by
  unfold checked
  constructor
  · intro h
    obtain ⟨ys,hv,h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨p,hp,h⟩ := Option.bind_eq_some_iff.mp h
    split at h
    · rename_i ok
      have eq := Option.some.inj h
      subst p
      have valid := (LinkedSchema.acceptance _ _ _).mp hp
      obtain ⟨r,hr⟩ := valid.1.1
      have items : ys = s.program.items := OptionTrees.unique ((certified _ _ _ _ _ _).mp hv) hr
      subst ys
      exact ⟨valid,ok⟩
    · contradiction
  · rintro ⟨valid,ok⟩
    obtain ⟨r,hr⟩ := valid.1.1
    have canonical : certify i.source.graph (ImportRanks.rank i.source.graph)
        i.source.root i.depth i.requests = some s.program.items := ImportRanks.canonical hr
    simp [canonical,(LinkedSchema.acceptance _ _ _).mpr valid,ok]

theorem final_environment {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) (u : UseSite) :
    context i s.program.items a.events u =
      site (update i s.program.items a) s.program a.events u.root u.calls u.atUse := by
  rw [← same_context i s.program.items a u]
  exact contexts ok.1.1 ok.2 u

theorem origin {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) (u : UseSite)
    (t : Vocabulary.Tree) (r : Expressions.Result)
    (h : Expressions.analyze (context i s.program.items a.events u) i.depth t = some r)
    (b : Operands.Binding) (hb : Expressions.Need.field b ∈ r.needs) :
    a.events.rank b.event < a.events.rank u.atUse.event ∧
    ∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = b.occurrence := by
  rw [final_environment ok u] at h
  obtain ⟨_,earlier,⟨m,hm,decl⟩,_⟩ := SchemaEvents.dependency ok.1.1 ok.2 h b hb
  obtain ⟨old,mem,rfl⟩ := List.mem_map.mp hm
  exact ⟨earlier,old,mem,decl⟩

end Rebound
