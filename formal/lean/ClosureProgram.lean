import SchemaOwners
import ProfileOptions
import DelegateRules

namespace ClosureProgram
open SchemaOwners OptionTrees

/- A2-COMMON-001/003. One finite closure for the common descriptor
   vocabulary. The pinned input fixes use-site evidence, environments
   and budget contracts. This pass checks all declarations, including
   fields without options. The CHOICE arm and row pass augments it.
   PB extraction and external implementations are outside the pass. -/
structure Input where
  source : Source
  packages : Nat → List Nat
  entry : Operands.Site
  entryKeys : List ObjectRows.Key
  site : Nat → NativeFields.SiteInfo
  externalUse : Nat → Option DelegateRules.Use
  contracts : List DelegateRules.Contract
  depth : Nat
  requests : List Request

def profile (i : Input) : ProfileOptions.Context :=
  ⟨i.source.graph,i.packages,i.source.messages.map declaration,i.entry,i.entryKeys⟩

def fields (s : Source) := s.messages.flatMap fun m => m.schema.fields

def fits (f : MessageSlots.Field) (d : NativeFields.SiteInfo) :=
  decide (d.owner = f.id) &&
  match f.role,d.site with
  | .plain,.singular | .plain,.repeated => true
  | .optional _,.singular => d.explicitPresence
  | .arm _,.realInline _ | .arm _,.realTable => true
  | _,_ => false

def declared (s : Source) (ys : List Item) : Types.Element → Bool
  | .enumeration t w => s.enums.any fun e => decide (EnumSources.extract e.decl ys w = some t)
  | .message id => s.messages.any fun m => decide (m.schema.id = id)
  | _ => true

inductive Binding where
  | localBody (body : NativeFields.Field)
  | delegated (body : DelegateRules.Contract)

def field (i : Input) (ys : List Item) (f : MessageSlots.Field) :=
  let d := i.site f.id
  let xs := NativeFields.byOwner d ys
  if fits f d then
    match i.externalUse f.id with
    | none =>
      (NativeFields.accept d i.depth xs).bind fun b =>
        if declared i.source ys b.element then some (Binding.localBody b) else none
    | some u => (DelegateRules.link d i.depth xs i.contracts u).map Binding.delegated
  else none

theorem local_exact (i : Input) (ys : List Item) (f : MessageSlots.Field)
    (b : NativeFields.Field) :
    field i ys f = some (.localBody b) ↔
    let d := i.site f.id
    let xs := NativeFields.byOwner d ys
    fits f d = true ∧ i.externalUse f.id = none ∧
    NativeFields.bodyAuthority xs = true ∧ NativeFields.components d i.depth xs b ∧
    NativeFields.localOK d b = true ∧ declared i.source ys b.element = true := by
  simp only [field]
  constructor
  · intro h
    split at h
    · rename_i ok
      split at h
      · rename_i internal
        obtain ⟨x,hx,he⟩ := Option.bind_eq_some_iff.mp h
        split at he
        · rename_i bound
          have eq : x = b := by simpa using he
          subst x
          obtain ⟨a,c,o⟩ := (NativeFields.accepted _ _ _ _).mp hx
          exact ⟨ok,internal,a,c,o,bound⟩
        · contradiction
      · obtain ⟨_,_,bad⟩ := (Codebooks.mapped _ _ _).mp h
        contradiction
    · contradiction
  · rintro ⟨fit,he,a,c,o,bound⟩
    have accepted := (NativeFields.accepted (i.site f.id) i.depth (NativeFields.byOwner (i.site f.id) ys) b).mpr ⟨a,c,o⟩
    simp [fit,he,accepted,bound]

theorem separate (i : Input) (ys : List Item) (f : MessageSlots.Field)
    (c : DelegateRules.Contract) (h : field i ys f = some (.delegated c)) :
    let d := i.site f.id
    let xs := NativeFields.byOwner d ys
    fits f d = true ∧ (∃ u, i.externalUse f.id = some u ∧
      DelegateRules.link d i.depth xs i.contracts u = some c) ∧
      ∀ b, NativeFields.accept d i.depth xs ≠ some b := by
  simp only [field] at h
  split at h
  · rename_i ok
    split at h
    · obtain ⟨_,_,he⟩ := Option.bind_eq_some_iff.mp h
      split at he <;> contradiction
    · rename_i u hu
      obtain ⟨x,hx,eq⟩ := (Codebooks.mapped _ _ _).mp h
      have e : x = c := by injection eq
      subst x
      exact ⟨ok,⟨u,hu,hx⟩,DelegateRules.no_native hx⟩
  · contradiction

def enumerationUse (ys : List Item) (e : Enumeration) := EnumSources.extract e.decl ys 64

def message (ys : List Item) (m : Message) := MessageRules.prepare m.schema ys

structure Program where
  items : List Item
  entry : ProfileOptions.Profile
  enums : List (Enumeration × Types.EnumTable)
  messages : List (Message × MessageRules.Plan)
  slots : List (MessageSlots.Field × Binding)

def load (i : Input) :=
  (certify i.source.graph (ImportRanks.rank i.source.graph) i.source.root i.depth i.requests).bind
    fun ys =>
    if closed i.source ys then
      (ProfileOptions.select (profile i) i.depth ys).bind fun p =>
      (CheckPlans.annotate (enumerationUse ys) i.source.enums).bind fun es =>
      (CheckPlans.annotate (message ys) i.source.messages).bind fun ms =>
      (CheckPlans.annotate (field i ys) (fields i.source)).map (Program.mk ys p es ms)
    else none

def Interprets (i : Input) (p : Program) :=
  (∃ rank, Valid i.source.graph rank i.source.root i.depth i.requests p.items) ∧
  closed i.source p.items = true ∧ ProfileOptions.select (profile i) i.depth p.items = some p.entry ∧
  p.enums.map Prod.fst = i.source.enums ∧
  (∀ e ∈ p.enums, enumerationUse p.items e.1 = some e.2) ∧
  p.messages.map Prod.fst = i.source.messages ∧
  (∀ m ∈ p.messages, MessageRules.Admitted m.1.schema p.items m.2) ∧
  p.slots.map Prod.fst = fields i.source ∧
  ∀ x ∈ p.slots, field i p.items x.1 = some x.2

theorem load_exact (i : Input) (p : Program) : load i = some p ↔ Interprets i p := by
  unfold load
  constructor
  · intro h
    obtain ⟨ys,hv,h⟩ := Option.bind_eq_some_iff.mp h
    split at h
    · rename_i ok
      obtain ⟨entry,he,h⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨es,he₁,h⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨ms,hm,h⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨fs,hf,rfl⟩ := (Codebooks.mapped _ _ _).mp h
      obtain ⟨a,b⟩ := (CheckPlans.aligned _ _ _).mp he₁
      obtain ⟨c,d⟩ := (CheckPlans.aligned _ _ _).mp hm
      exact ⟨⟨_,(certified _ _ _ _ _ _).mp hv⟩,ok,he,a,b,c,
        fun m hx => (MessageRules.prepare_exact _ _ _).mp (d m hx),
        (CheckPlans.aligned _ _ _).mp hf⟩
    · contradiction
  · rintro ⟨⟨_,hv⟩,ok,he,a,b,c,d,e,f⟩
    have enums := (CheckPlans.aligned (enumerationUse p.items) i.source.enums p.enums).mpr ⟨a,b⟩
    have messages := (CheckPlans.aligned (message p.items) i.source.messages p.messages).mpr
      ⟨c,fun m hx => (MessageRules.prepare_exact _ _ _).mpr (d m hx)⟩
    have slots := (CheckPlans.aligned (field i p.items) (fields i.source) p.slots).mpr ⟨e,f⟩
    simp [ImportRanks.canonical hv,ok,he,enums,messages,slots]

theorem unique {i : Input} {p q : Program} (hp : Interprets i p) (hq : Interprets i q) :
    p = q := Option.some.inj (((load_exact _ _).mpr hp).symm.trans ((load_exact _ _).mpr hq))

theorem no_orphan {i : Input} {p : Program} (h : Interprets i p)
    (y : Item) (hy : y ∈ p.items) (kind : OptionGroups.host y.key.extensionId = .field) :
    ∃ x ∈ p.slots, x.1.id = y.key.owner ∧ field i p.items x.1 = some x.2 := by
  obtain ⟨m,hm,_,f,hf,id⟩ := closed_field h.2.1 y hy kind
  have mem : f ∈ fields i.source := List.mem_flatMap.mpr ⟨m,hm,hf⟩
  obtain ⟨_,_,_,_,_,_,_,eq,all⟩ := h
  rw [← eq] at mem
  obtain ⟨x,hx,rfl⟩ := List.mem_map.mp mem
  exact ⟨x,hx,id,all x hx⟩

end ClosureProgram
