import Prebind
import SchemaEvents
import ReadOrder
import IndexedRefs

namespace Rebound
open ClosureProgram SchemaReads Prebind OptionTrees

/- A2-COMMON-001/003. Bind every ordinary expression environment
   from one closure. The schedule fixes actual uses, lexical call paths,
   guard facts, ranks and direction. The provisional tables only use
   payload types. Replacing them by the final types is proved below. -/
structure Seed where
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

def exits (i : Input) (ys : List Item) (a : Seed) (id : Nat)
    (send : Bool) (old : CheckPlans.Context) : CheckPlans.Context :=
  let here := context i ys a.events (a.exitSite send id)
  let optional := fun n => !(EnumSources.atOwner ys n .whenGuard).isEmpty
  ⟨⟨⟨here.src,here.dict,child i ys,optional⟩,id,here,i.depth⟩,old.columns⟩

def revise (i : Input) (ys : List Item) (a : Seed) (m : SchemaOwners.Message) :=
  {m with schema := {m.schema with
    send := exits i ys a m.schema.id true m.schema.send
    receive := exits i ys a m.schema.id false m.schema.receive}}

def update (i : Input) (ys : List Item) (a : Seed) : Input :=
  let useAt := context i ys a.events
  {i with
    source := {i.source with messages := i.source.messages.map (revise i ys a)}
    entry := useAt a.entry
    site := fun id => {i.site id with
      here := useAt (a.value id)
      guards := ⟨useAt (a.guard true id),useAt (a.guard false id)⟩}}

def keys (i : Input) (ys : List Item) (a : Seed) (ev : ChoiceUse.Evidence) :=
  {ev with operands := fun id => context i ys a.events (a.key id)}

theorem keep {α : Type} (i : Input) (ys : List Item) (a : Seed)
    (f : SchemaOwners.Message → List α) (eq : ∀ m, f (revise i ys a m) = f m)
    (xs : List SchemaOwners.Message) :
    (xs.map (revise i ys a)).flatMap f = xs.flatMap f := by
  induction xs with
  | nil => rfl
  | cons x xs ih => rw [List.map_cons,List.flatMap_cons,List.flatMap_cons,eq,ih]

theorem same_fields (i : Input) (ys : List Item) (a : Seed) :
    fields (update i ys a).source = fields i.source := by
  exact keep i ys a (fun m => m.schema.fields) (fun _ => rfl) i.source.messages

theorem same_members (i : Input) (ys : List Item) (a : Seed) :
    members (update i ys a).source = members i.source := by
  funext f
  exact keep i ys a (fun m => if m.schema.id = f.index then
    m.schema.fields.map fun x => SourceDecl.FieldId.mk x.id else []) (fun _ => rfl) i.source.messages

theorem same_context (i : Input) (ys : List Item) (a : Seed) (u : UseSite) (e : Events) :
    context (update i ys a) ys e u = context i ys e u := by
  have same : predict (update i ys a) ys = predict i ys := rfl
  have f : fieldOf (update i ys a) ys e = fieldOf i ys e := by
    funext id
    simp only [fieldOf,same_fields,same]
  have t : elementOf (update i ys a) ys = elementOf i ys := by
    funext id
    simp only [elementOf,same_fields,same]
  rw [context,context,same_members,f,t]

/- A provisional environment is enough to recover the type graph.
   It never decides universal admissibility. Each route and direction
   supplies distinct event tables and consumers. No consumer supplies
   a root or a call path; both are recovered from the closure. -/
structure LocalUse where
  events : Events
  value : Nat → SourceDecl.Use
  guard : Nat → SourceDecl.Use
  exitSite : SourceDecl.Use
  key : Nat → SourceDecl.Use
  produced : Nat → DeriveRules.Request → Nat → Nat

structure Schedule extends Seed where
  uses : CallPaths.Route → Bool → LocalUse

def fixed (r : CallPaths.Route) (u : SourceDecl.Use) : UseSite :=
  ⟨r.root,r.calls,u⟩

def atUse (i : Input) (p : Program) (a : Schedule) (r : CallPaths.Route)
    (send : Bool) (u : SourceDecl.Use) :=
  context i p.items (a.uses r send).events (fixed r u)

def directed (i : Input) (p : Program) (a : Schedule) (r : CallPaths.Route)
    (send : Bool) : Input :=
  let localUse := a.uses r send
  let guardAt := fun dir id => atUse i p a r dir ((a.uses r dir).guard id)
  {i with site := fun id => {i.site id with
    here := atUse i p a r send (localUse.value id)
    produced := localUse.produced id
    guards := ⟨guardAt true id,guardAt false id⟩}}

def atExit (i : Input) (p : Program) (a : Schedule) (r : CallPaths.Route)
    (send : Bool) (m : SchemaOwners.Message) :=
  let v := a.uses r send
  let seed := {a.toSeed with events := v.events, exitSite := fun _ _ => fixed r v.exitSite}
  exits i p.items seed m.schema.id send (if send then m.schema.send else m.schema.receive)

def atGroup (i : Input) (p : Program) (a : Schedule) (ev : ChoiceUse.Evidence)
    (r : CallPaths.Route) (send : Bool) :=
  {ev with operands := fun id => atUse i p a r send ((a.uses r send).key id)}

def atMessage (i : Input) (p : Program) (a : Schedule) (ev : ChoiceUse.Evidence)
    (r : CallPaths.Route) (send : Bool) (m : SchemaOwners.Message) :=
  let d := directed i p a r send
  ReadOrder.message i.source r send d p (atGroup i p a ev r send) m (atExit i p a r send m) &&
  (CheckPlans.build (atExit i p a r send m) send (MessageRules.checks m.schema p.items)).isSome &&
  m.schema.fields.all (fun f => (field d p.items f).isSome) &&
  (ChoiceUse.groups m).all fun g => (ChoiceUse.check d p (atGroup i p a ev r send) g).isSome

def atRoute (i : Input) (p : Program) (a : Schedule) (ev : ChoiceUse.Evidence)
    (r : CallPaths.Route) (send : Bool) :=
  covers p (a.uses r send).events &&
  i.source.messages.all fun m => decide (m.schema.id ≠ r.frame) || atMessage i p a ev r send m

def verify (i : Input) (p : Program) (a : Schedule) (ev : ChoiceUse.Evidence) :=
  let rs := CallPaths.enumerate i p
  covers p a.events && CallPaths.closed i p rs &&
  rs.all fun r => atRoute i p a ev r true && atRoute i p a ev r false

def validate (i : Input) (a : Schedule) (ev : ChoiceUse.Evidence) :=
  (certify i.source.graph (ImportRanks.rank i.source.graph) i.source.root i.depth i.requests).bind
    fun ys =>
      (LinkedSchema.interpret (update i ys a.toSeed) (keys i ys a.toSeed ev)).bind fun s =>
        if verify i s.program a ev then some s else none

def Accepts (i : Input) (a : Schedule) (ev : ChoiceUse.Evidence) (s : LinkedSchema.Schema) :=
  let ys := s.program.items
  LinkedSchema.Admitted (update i ys a.toSeed) (keys i ys a.toSeed ev) s ∧ verify i s.program a ev = true

theorem result (i : Input) (a : Schedule) (ev : ChoiceUse.Evidence) (s : LinkedSchema.Schema) :
    validate i a ev = some s ↔ Accepts i a ev s := by
  unfold validate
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

theorem all_uses {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) {r : CallPaths.Route}
    (hr : CallPaths.Required i s.program r) (send : Bool) :
    atRoute i s.program a ev r send = true := by
  have h := ok.2
  simp only [verify,Bool.and_eq_true,List.all_eq_true] at h
  have each := h.2 r (CallPaths.complete h.1.2 hr)
  cases send
  · exact each.2
  · exact each.1

theorem admitted_use {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) {r : CallPaths.Route}
    (hr : CallPaths.Required i s.program r) (send : Bool) (m : SchemaOwners.Message)
    (hm : m ∈ i.source.messages) (frame : m.schema.id = r.frame) :
    (CheckPlans.build (atExit i s.program a r send m) send
      (MessageRules.checks m.schema s.program.items)).isSome = true ∧
    (∀ f ∈ m.schema.fields, (field (directed i s.program a r send) s.program.items f).isSome = true) ∧
    (∀ g ∈ ChoiceUse.groups m, (ChoiceUse.check (directed i s.program a r send) s.program
      (atGroup i s.program a ev r send) g).isSome = true) := by
  have h := all_uses ok hr send
  simp only [atRoute,Bool.and_eq_true] at h
  have hm' := List.all_eq_true.mp h.2 m hm
  have valid : atMessage i s.program a ev r send m = true := by simpa [frame] using hm'
  simp only [atMessage,Bool.and_eq_true,List.all_eq_true] at valid
  exact ⟨valid.1.1.2,valid.1.2,valid.2⟩

theorem source_order {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) {r : CallPaths.Route}
    (hr : CallPaths.Required i s.program r) (send : Bool) (m : SchemaOwners.Message)
    (hm : m ∈ i.source.messages) (frame : m.schema.id = r.frame) :
    ReadOrder.message i.source r send (directed i s.program a r send) s.program
      (atGroup i s.program a ev r send) m (atExit i s.program a r send m) = true := by
  have h := all_uses ok hr send
  simp only [atRoute,Bool.and_eq_true] at h
  have valid : atMessage i s.program a ev r send m = true := by
    simpa [frame] using List.all_eq_true.mp h.2 m hm
  simp only [atMessage,Bool.and_eq_true] at valid
  exact valid.1.1.1

theorem use_coverage {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) {r : CallPaths.Route}
    (hr : CallPaths.Required i s.program r) (send : Bool) :
    covers s.program (a.uses r send).events = true := by
  have h := all_uses ok hr send
  simp only [atRoute,Bool.and_eq_true] at h
  exact h.1

theorem coverage {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) : covers s.program a.events = true := by
  have h := ok.2
  simp only [verify,Bool.and_eq_true] at h
  exact h.1.1

theorem use_origin {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) {r : CallPaths.Route}
    (hr : CallPaths.Required i s.program r) (send : Bool) (u : SourceDecl.Use)
    (t : Vocabulary.Tree) (q : Expressions.Result)
    (h : Expressions.analyze (atUse i s.program a r send u) i.depth t = some q)
    (b : Operands.Binding) (hb : Expressions.Need.field b ∈ q.needs) :
    let e := (a.uses r send).events
    e.rank b.event < e.rank u.event ∧
    ∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = b.occurrence := by
  have cv := use_coverage ok hr send
  unfold atUse at h
  rw [← same_context i s.program.items a.toSeed (fixed r u) (a.uses r send).events,
      contexts ok.1.1 cv] at h
  obtain ⟨_,earlier,⟨m,hm,decl⟩,_⟩ := SchemaEvents.dependency ok.1.1 cv h b hb
  obtain ⟨old,mem,rfl⟩ := List.mem_map.mp hm
  exact ⟨earlier,old,mem,decl⟩

theorem indexed_activation {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) {r : CallPaths.Route}
    (hr : CallPaths.Required i s.program r) (send : Bool) (u : SourceDecl.Use)
    (counts : IndexedSites.Counts) (calls : InstanceReads.Path)
    (fs : List InstanceReads.Cursor) (word : Names.Word) (id : Nat)
    (same : r.calls = calls.map Prod.fst)
    (h : let c := atUse i s.program a r send u
         InstanceReads.Active (IndexedSites.physical c counts) (Operands.present c)
           ⟨r.root,[]⟩ calls fs)
    (found : Operands.activationPath (atUse i s.program a r send u) word = some id) :
    let c := atUse i s.program a r send u
    ∃ t, InstanceReads.read (IndexedSites.physical c counts) (Operands.present c)
      r.root calls c.dict word = some t ∧ t.field = id ∧
      ∃ p : Names.Path, Names.render p = word ∧ ∃ pre post suffix : InstanceReads.Path,
        calls = pre ++ post ∧ post.length = p.up ∧ t.owner = pre ++ suffix ∧
        ∀ q ∈ suffix, q.2 = 0 := by
  have cv := use_coverage ok hr send
  simp only [covers,Bool.and_eq_true,decide_eq_true_eq] at cv
  exact IndexedSites.anchored (a := atUse i s.program a r send u) (counts := counts)
    (calls := calls) (fs := fs) cv.1.2.1 h same found

theorem final_environment {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) (u : UseSite) :
    context i s.program.items a.events u =
      site (update i s.program.items a.toSeed) s.program a.events u.root u.calls u.atUse := by
  rw [← same_context i s.program.items a.toSeed u a.events]
  exact contexts ok.1.1 (coverage ok) u

theorem origin {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence}
    {s : LinkedSchema.Schema} (ok : Accepts i a ev s) (u : UseSite)
    (t : Vocabulary.Tree) (r : Expressions.Result)
    (h : Expressions.analyze (context i s.program.items a.events u) i.depth t = some r)
    (b : Operands.Binding) (hb : Expressions.Need.field b ∈ r.needs) :
    a.events.rank b.event < a.events.rank u.atUse.event ∧
    ∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = b.occurrence := by
  rw [final_environment ok u] at h
  obtain ⟨_,earlier,⟨m,hm,decl⟩,_⟩ := SchemaEvents.dependency ok.1.1 (coverage ok) h b hb
  obtain ⟨old,mem,rfl⟩ := List.mem_map.mp hm
  exact ⟨earlier,old,mem,decl⟩

/- The seed represents only the shared declaration graph. The result
   additionally supplies the complete field, group and exit plans at
   every route and direction. Nothing needs the seed binding at run time. -/
structure Resolution where
  schema : LinkedSchema.Schema
  routes : List CallPaths.Route
  member : CallPaths.Route → Bool → MessageSlots.Field → Option ClosureProgram.Binding
  group : CallPaths.Route → Bool → ChoiceUse.Group → Option ChoiceUse.Bound
  closing : CallPaths.Route → Bool → SchemaOwners.Message → Option CheckPlans.Plan

def resolve (i : Input) (a : Schedule) (ev : ChoiceUse.Evidence) (s : LinkedSchema.Schema) :
    Resolution :=
  let p := s.program
  ⟨s,CallPaths.enumerate i p,fun r send => field (directed i p a r send) p.items,
    fun r send => ChoiceUse.check (directed i p a r send) p (atGroup i p a ev r send),
    fun r send m => CheckPlans.build (atExit i p a r send m) send (MessageRules.checks m.schema p.items)⟩

def checked (i : Input) (a : Schedule) (ev : ChoiceUse.Evidence) :=
  (validate i a ev).map (resolve i a ev)

theorem resolution (i : Input) (a : Schedule) (ev : ChoiceUse.Evidence) (z : Resolution) :
    checked i a ev = some z ↔ Accepts i a ev z.schema ∧ resolve i a ev z.schema = z := by
  constructor
  · intro h
    obtain ⟨s,hs,rfl⟩ := (Codebooks.mapped _ _ _).mp h
    exact ⟨(result _ _ _ _).mp hs,rfl⟩
  · rintro ⟨h,eq⟩
    exact (Codebooks.mapped _ _ _).mpr ⟨_,(result _ _ _ _).mpr h,eq⟩

theorem plans {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence} {z : Resolution}
    (ok : checked i a ev = some z) {r : CallPaths.Route}
    (hr : CallPaths.Required i z.schema.program r) (send : Bool) (m : SchemaOwners.Message)
    (hm : m ∈ i.source.messages) (frame : m.schema.id = r.frame) :
    let p := z.schema.program
    r ∈ z.routes ∧
    (∃ c, z.closing r send m = some c ∧
      CheckPlans.build (atExit i p a r send m) send (MessageRules.checks m.schema p.items) = some c) ∧
    (∀ f ∈ m.schema.fields, ∃ x, z.member r send f = some x ∧
      field (directed i p a r send) p.items f = some x) ∧
    (∀ g ∈ ChoiceUse.groups m, ∃ x, z.group r send g = some x ∧
      ChoiceUse.check (directed i p a r send) p (atGroup i p a ev r send) g = some x) := by
  unfold checked at ok
  obtain ⟨s,hs,rfl⟩ := (Codebooks.mapped _ _ _).mp ok
  have good := (result _ _ _ _).mp hs
  obtain ⟨hc,hf,hg⟩ := admitted_use good hr send m hm frame
  have closed := good.2
  simp only [verify,Bool.and_eq_true] at closed
  have shared {α : Type} (x : Option α) (h : x.isSome = true) : ∃ y, x = some y ∧ x = some y := by
    cases x with
    | none => contradiction
    | some y => exact ⟨y,rfl,rfl⟩
  exact ⟨CallPaths.complete closed.1.2 hr,shared _ hc,fun f h => shared _ (hf f h),
    fun g h => shared _ (hg g h)⟩

theorem physical_ref {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence} {z : Resolution}
    (ok : checked i a ev = some z) {r : CallPaths.Route}
    (hr : CallPaths.Required i z.schema.program r) (send : Bool) (u : SourceDecl.Use)
    (counts : IndexedSites.Counts) (calls : InstanceReads.Path) (fs : List InstanceReads.Cursor)
    (same : r.calls = calls.map Prod.fst)
    (h : let c := atUse i z.schema.program a r send u
         InstanceReads.Active (IndexedSites.physical c counts) (Operands.present c)
           ⟨r.root,[]⟩ calls fs)
    (t : Vocabulary.Tree) (q : Expressions.Result)
    (typed : Expressions.analyze (atUse i z.schema.program a r send u) i.depth t = some q)
    (b : Operands.Binding) (mem : Expressions.Need.field b ∈ q.needs) (ref : b.activation = false) :
    let c := atUse i z.schema.program a r send u
    ∃ target, IndexedRefs.locate c counts calls b = some target ∧ target.field = b.occurrence ∧
      ∃ p : Names.Path, Names.render p = b.spelling ∧ ∃ pre post suffix : InstanceReads.Path,
        calls = pre ++ post ∧ post.length = p.up ∧ target.owner = pre ++ suffix ∧
        ∀ part ∈ suffix, part.2 = 0 := by
  have good := ((resolution _ _ _ _).mp ok).1
  have cv := use_coverage good hr send
  simp only [covers,Bool.and_eq_true,decide_eq_true_eq] at cv
  let c := atUse i z.schema.program a r send u
  have hd : (c.dict.map Prod.fst).Nodup := cv.1.2.1
  unfold Expressions.analyze at typed
  split at typed
  · obtain ⟨word,found⟩ := SchemaEvents.trace c _ _ _ hd typed b mem
    rw [ref] at found
    have eq := Operands.spelling c word b false found
    subst word
    exact IndexedRefs.anchored_ref (a := c) (counts := counts) (calls := calls) hd h same found
  · contradiction

end Rebound
