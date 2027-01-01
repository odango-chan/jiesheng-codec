import ArmLists

namespace AuthorFields
open MessageSlots Types Vocabulary

/- A2-COMMON-002. Independent ordered member intents before PB
   carrier selection or extension tree construction. Fixed names,
   numbers and host roles are part of author intent. The enclosing
   binding supplies the operand namespace, reserved names and tags,
   the imported message/enum definitions and CHOICE definitions. -/
structure Environment where
  depth : Nat
  operands : Nat → Operands.Site
  names : Nat → ListAuthor.Naming
  minimum : Nat → Nat
  scope : FreshHosts.Scope

structure Intent where
  field : Field
  element : Element
  placement : Use ListOptions.Policy
  deriving DecidableEq

def compatible : Role → Site → Bool
  | .plain,.singular | .optional _,.singular | .plain,.repeated => true
  | .arm _,.realInline _ | .arm _,.realTable => true
  | _,_ => false

def spellUse (ns : ListAuthor.Naming) : Use ListOptions.Policy → Use Tree
  | .singular => .singular
  | .inlineArm w c => .inlineArm w c
  | .tableArm => .tableArm
  | .repeated p => .repeated (.node (ListAuthor.render ns p))

def readSurface (env : Environment) (id : Nat) : Use Tree → Option (Use ListOptions.Policy)
  | .singular => some .singular
  | .inlineArm w c => some (.inlineArm w c)
  | .tableArm => some .tableArm
  | .repeated (.node cs) =>
    (ListOptions.loadList (env.operands id) env.depth (env.minimum id) cs).map .repeated
  | .repeated _ => none

def PolicyOK (env : Environment) (id : Nat) : Use ListOptions.Policy → Prop
  | .repeated p =>
    ListOptions.legal (env.minimum id) p = true ∧
    ListAuthor.stopOK (env.operands id) (env.names id) p.mode ∧
    ListAuthor.logicalOK (env.operands id) (env.names id) p ∧
    Typed env.depth (.obj .sequenceOf) (.node (ListAuthor.render (env.names id) p))
  | _ => True

theorem use_round (env : Environment) (id : Nat) (u : Use ListOptions.Policy)
    (h : PolicyOK env id u) : readSurface env id (spellUse (env.names id) u) = some u := by
  cases u with
  | repeated p =>
    obtain ⟨ok,mode,refs,tree⟩ := h
    have hp := ListAuthor.accepted (env.operands id) (env.names id) p env.depth
      (env.minimum id) ok mode refs tree
    simp [spellUse,readSurface,hp]
  | _ => rfl

structure Member where
  field : Field
  term : ArmLists.Term

def term (env : Environment) (x : Intent) := spellUse (env.names x.field.id) x.placement

def write (env : Environment) (x : Intent) : Member :=
  ⟨x.field,ArmLists.emit x.element (term env x)⟩

def fresh (s : FreshHosts.Scope) (f : Field) :=
  FreshHosts.available s f.tag && Names.nameOK f.name &&
    decide (f.name ∉ s.names ∧ f.id ∉ s.owners)

def read (env : Environment) (m : Member) :=
  if fresh env.scope m.field && compatible m.field.role m.term.site then
    (ArmLists.decode env.depth m.term).bind fun p =>
    (readSurface env m.field.id p.2).map (Intent.mk m.field p.1)
  else none

def Legal (env : Environment) (x : Intent) :=
  FreshHosts.Fits env.scope x.field ∧
  compatible x.field.role (author x.element x.placement).site = true ∧
  legal x.element = true ∧ useOK x.placement = true ∧ PolicyOK env x.field.id x.placement ∧
  ArmLists.typed env.depth x.element (term env x)

theorem round (env : Environment) (x : Intent) (h : Legal env x) :
    read env (write env x) = some x := by
  obtain ⟨⟨tag,name,unused,owner⟩,host,element,shape,policy,typed⟩ := h
  have free : fresh env.scope x.field = true := by simp [fresh,tag,name,unused,owner]
  have role : (write env x).term.site = (author x.element x.placement).site := by
    unfold write ArmLists.emit term
    cases x.placement <;> rfl
  have sameUse (u : Use ListOptions.Policy) :
      useOK (spellUse (env.names x.field.id) u) = useOK u := by cases u <;> rfl
  have usage : useOK (term env x) = true := (sameUse _).trans shape
  have decoded : ArmLists.decode env.depth (write env x).term = some (x.element,term env x) :=
    ArmLists.slot_round _ _ _ element usage typed
  have printed : (write env x).field = x.field := rfl
  have back : readSurface env x.field.id (term env x) = some x.placement := use_round _ _ _ policy
  simp [read,printed,free,role,host,decoded,back]

def sequence (env : Environment) : List Member → Option (List Intent)
  | [] => some []
  | m :: ms => (read env m).bind fun x => (sequence env ms).map (List.cons x)

theorem ordered (env : Environment) (xs : List Intent) (h : ∀ x ∈ xs, Legal env x) :
    sequence env (xs.map (write env)) = some xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    have head := round env x (h x List.mem_cons_self)
    have tail := ih (fun y hy => h y (List.mem_cons_of_mem _ hy))
    simp [sequence,head,tail]

def product (env : Environment) (gs : List Nat) (members : List Member) :=
  let fs := members.map Member.field
  let chosen := groupIds (collect fs)
  if (body fs gs chosen (some true) []).isSome then sequence env members else none

theorem structural (env : Environment) (gs : List Nat) (xs : List Intent)
    (h : ∀ x ∈ xs, Legal env x) (host : ready (xs.map Intent.field) gs = true)
    (real : (groupIds (collect (xs.map Intent.field))).Nodup) :
    product env gs (xs.map (write env)) = some xs := by
  have same : (xs.map (write env)).map Member.field = xs.map Intent.field := by
    rw [List.map_map] <;> rfl
  let slots := collect (xs.map Intent.field)
  have pairs : paired (groupIds slots) (groupIds slots) = true :=
    (paired_exact _ _).mpr ⟨real,fun _ => Iff.rfl⟩
  have bodyOK := (body_exact (xs.map Intent.field) gs (groupIds slots) (some true) []
    (.product slots [])).mpr ⟨host,pairs,rfl⟩
  unfold product
  rw [same]
  dsimp only
  rw [bodyOK]
  exact ordered env xs h

theorem product_gate (fs : List Field) (gs : List Nat) :
    (body fs gs (groupIds (collect fs)) (some true) []).isSome = true ↔
      ready fs gs = true ∧ (groupIds (collect fs)).Nodup := by
  unfold body
  by_cases ok : ready fs gs = true ∧
      paired (groupIds (collect fs)) (groupIds (collect fs)) = true
  · rw [if_pos ok]
    have hp := (paired_exact _ _).mp ok.2
    simp only [Headers.read,Option.isSome_some,true_iff]
    exact ⟨ok.1,hp.1⟩
  · rw [if_neg ok]
    simp only [Option.isSome_none,Bool.false_eq_true,false_iff,not_and]
    intro host real
    exact ok ⟨host,(paired_exact _ _).mpr ⟨real,fun _ => Iff.rfl⟩⟩

theorem sequence_write_unique (env : Environment) (xs ys : List Intent)
    (h : ∀ x ∈ xs, Legal env x)
    (hs : sequence env (xs.map (write env)) = some ys) : ys = xs := by
  induction xs generalizing ys with
  | nil =>
    simp [sequence] at hs
    exact hs
  | cons x xs ih =>
    have head := round env x (h x (by simp))
    simp only [List.map_cons,sequence,head,Option.bind_some] at hs
    cases ht : sequence env (xs.map (write env)) with
    | none => simp [ht] at hs
    | some zs =>
      simp only [ht,Option.map_some,Option.some.injEq] at hs
      have tail := ih zs (fun y hy => h y (List.mem_cons_of_mem _ hy)) ht
      rw [← hs,tail]

theorem product_exact (env : Environment) (gs : List Nat) (xs ys : List Intent)
    (h : ∀ x ∈ xs, Legal env x) :
    product env gs (xs.map (write env)) = some ys ↔
      ys = xs ∧ ready (xs.map Intent.field) gs = true ∧
        (groupIds (collect (xs.map Intent.field))).Nodup := by
  have same : (xs.map (write env)).map Member.field = xs.map Intent.field := by
    rw [List.map_map]
    rfl
  constructor
  · intro hp
    unfold product at hp
    rw [same] at hp
    dsimp only at hp
    by_cases gate : (body (xs.map Intent.field) gs
        (groupIds (collect (xs.map Intent.field))) (some true) []).isSome = true
    · rw [if_pos gate] at hp
      have hg := (product_gate _ _).mp gate
      have hy := sequence_write_unique env xs ys h hp
      exact ⟨hy,hg.1,hg.2⟩
    · rw [if_neg gate] at hp
      contradiction
  · rintro ⟨hy,host,real⟩
    subst ys
    have gate := (product_gate _ _).mpr ⟨host,real⟩
    unfold product
    rw [same]
    dsimp only
    rw [if_pos gate]
    exact ordered env xs h

theorem no_direct_list_arm (env : Environment) (m : Member) (g : Nat)
    (group : m.field.role = .arm g) (rep : m.term.site = .repeated) : read env m = none := by
  simp [read,group,rep,compatible]

end AuthorFields
