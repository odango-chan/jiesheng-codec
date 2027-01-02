import ClosureProgram
import KeySpace

namespace ChoiceUse
open OptionTrees MessageSlots ChoiceSources

/- A2-COMMON-001/003. One real oneof at a particular use.
   First-carrier extent, independent key retention and the fact of
   being repeated are external use evidence. Case labels, field tags,
   table identity, quantification over keys and group membership are
   recovered here from the closure. -/
structure Evidence where
  operands : Nat → Operands.Site
  firstWidth : Nat → Nat
  repeated : Nat → Bool
  retainsKey : Nat → Bool

structure Group where
  choice : Choice
  pureWrapper : Bool

def groups (m : SchemaOwners.Message) : List Group :=
  let xs := collect m.schema.fields
  xs.flatMap fun x => match x with
    | .field _ => []
    | .choice c => [⟨c,decide (xs.length = 1)⟩]

def allGroups (s : SchemaOwners.Source) := s.messages.flatMap groups

def source (ys : List Item) (g : Group) :=
  match EnumSources.atOwner ys g.choice.group .choice with
  | [.node xs] => ChoiceSources.read xs
  | _ => none

def arm (a : Evidence) (ys : List Item) (f : Field) :=
  (FrameRules.optional FrameRules.uint (EnumSources.atOwner ys f.id .caseCode)).map
    fun code => Arm.mk f.tag code (a.firstWidth f.id)

def authority (p : ProfileOptions.Profile) (a : Evidence) (g : Group) (kind : KindOf) :
    RowOptions.Authority :=
  ⟨.group (g.choice.arms.map Field.tag) (g.pureWrapper && a.repeated g.choice.group),
    p.restricted.getD false,decide (kind = .externalKeys) && a.retainsKey g.choice.group⟩

theorem owned_not_empty (p : ProfileOptions.Profile) (a : Evidence) (g : Group) (w : Nat)
    (r : RowOptions.Row) (empty : RowOptions.action r = .empty) :
    RowOptions.valid (authority p a g (.owned w)) r = false := by
  simp [RowOptions.valid,empty,authority]

theorem only_member (p : ProfileOptions.Profile) (a : Evidence) (g : Group) (k : KindOf)
    (r : RowOptions.Row) (value : RowOptions.action r = .value)
    (ok : RowOptions.valid (authority p a g k) r = true) :
    ∃ f ∈ g.choice.arms, r.target = some (.member f.tag) := by
  rw [RowOptions.valid,value] at ok
  simp only [Bool.and_eq_true] at ok
  have h := ok.1
  cases t : r.target with
  | none => simp [authority,RowOptions.resolves,t] at h
  | some x =>
    cases x with
    | entry => simp [authority,RowOptions.resolves,t] at h
    | member i =>
      simp only [authority,RowOptions.resolves,t,decide_eq_true_eq,List.mem_map] at h
      obtain ⟨f,hf,he⟩ := h
      exact ⟨f,hf,by rw [he]⟩

inductive Mode where
  | direct (width : Nat)
  | named (decl : ProfileOptions.Table) (kind : KindOf) (body : ObjectSets.Table)

def choose (n : Nat) (p : ProfileOptions.Profile) (a : Evidence) (g : Group)
    (q : Params) (arms : List Arm) : Option Mode :=
  let site := a.operands g.choice.group
  match q.table with
  | none => (inlineWidth q arms).map .direct
  | some name =>
    (ProfileOptions.tableByName p.sets name).bind fun t =>
    (tableMode site n name t.widths q arms).bind fun k =>
      (ObjectSets.table (authority p a g k) site n (KeySpace.domain t.widths) t.source).map
        (.named t k)

theorem direct (n : Nat) (p : ProfileOptions.Profile) (a : Evidence) (g : Group)
    (q : Params) (arms : List Arm) (w : Nat) :
    choose n p a g q arms = some (.direct w) ↔ inlineOK q arms w := by
  constructor
  · intro h
    simp only [choose] at h
    split at h
    · obtain ⟨v,hv,he⟩ := (Codebooks.mapped _ _ _).mp h
      have eq : v = w := by injection he
      subst v
      exact (inline_exact _ _ _).mp hv
    · obtain ⟨_,_,h⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨_,_,h⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨_,_,bad⟩ := (Codebooks.mapped _ _ _).mp h
      contradiction
  · intro h
    simp [choose,h.2.1,(inline_exact _ _ _).mpr h]

theorem named (n : Nat) (p : ProfileOptions.Profile) (a : Evidence) (g : Group)
    (q : Params) (arms : List Arm) (t : ProfileOptions.Table) (k : KindOf)
    (r : ObjectSets.Table) (h : choose n p a g q arms = some (.named t k r)) :
    let site := a.operands g.choice.group
    q.table = some t.name ∧ t ∈ p.sets ∧ (p.sets.map ProfileOptions.Table.name).Nodup ∧
    tableMode site n t.name t.widths q arms = some k ∧
    ObjectSets.table (authority p a g k) site n (KeySpace.domain t.widths) t.source = some r ∧
    ∀ row ∈ r.source, RowOptions.action row = .value →
      ∃ f ∈ g.choice.arms, row.target = some (.member f.tag) := by
  simp only [choose] at h
  split at h
  · obtain ⟨_,_,bad⟩ := (Codebooks.mapped _ _ _).mp h
    contradiction
  · rename_i name he
    obtain ⟨decl,hd,h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨kind,hk,h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨body,hb,eq⟩ := (Codebooks.mapped _ _ _).mp h
    obtain ⟨rfl,rfl,rfl⟩ := Mode.named.inj eq
    obtain ⟨nd,mem,rfl⟩ := (ProfileOptions.table_exact _ _ _).mp hd
    have valid := (ObjectSets.table_admission _ _ _ _ _ _ hb).2.2.2.2
    exact ⟨he,mem,nd,hk,hb,fun row hm hv => only_member _ _ _ _ _ hv (valid row hm).1⟩

def siteFor : Mode → Types.Site
  | .direct w => .realInline w
  | .named _ _ _ => .realTable

structure Bound where
  params : Params
  labels : List (Field × Arm)
  mode : Mode

def check (i : ClosureProgram.Input) (p : ClosureProgram.Program) (a : Evidence) (g : Group) :=
  (source p.items g).bind fun q =>
  (CheckPlans.annotate (arm a p.items) g.choice.arms).bind fun labels =>
  (choose i.depth p.entry a g q (labels.map Prod.snd)).bind fun mode =>
  if g.choice.arms.all (fun f => decide ((i.site f.id).site = siteFor mode)) then
    some (Bound.mk q labels mode)
  else none

theorem check_exact (i : ClosureProgram.Input) (p : ClosureProgram.Program) (a : Evidence)
    (g : Group) (b : Bound) :
    check i p a g = some b ↔ source p.items g = some b.params ∧
    b.labels.map Prod.fst = g.choice.arms ∧
    (∀ x ∈ b.labels, arm a p.items x.1 = some x.2) ∧
    choose i.depth p.entry a g b.params (b.labels.map Prod.snd) = some b.mode ∧
    ∀ f ∈ g.choice.arms, (i.site f.id).site = siteFor b.mode := by
  unfold check
  constructor
  · intro h
    obtain ⟨q,hq,h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨labels,hl,h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨mode,hm,h⟩ := Option.bind_eq_some_iff.mp h
    split at h
    · rename_i every
      have eq := Option.some.inj h
      subst b
      simp only [List.all_eq_true,decide_eq_true_eq] at every
      obtain ⟨xs,ok⟩ := (CheckPlans.aligned _ _ _).mp hl
      exact ⟨hq,xs,ok,hm,every⟩
    · contradiction
  · rintro ⟨hq,xs,ok,hm,every⟩
    have hl := (CheckPlans.aligned (arm a p.items) g.choice.arms b.labels).mpr ⟨xs,ok⟩
    simp [hq,hl,hm]
    exact every

end ChoiceUse
