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

inductive Reads (env : Environment) : List Member → List Intent → Prop
  | nil : Reads env [] []
  | cons {m x ms xs} : read env m = some x → Reads env ms xs →
      Reads env (m :: ms) (x :: xs)

theorem sequence_exact (env : Environment) (ms : List Member) (ys : List Intent) :
    sequence env ms = some ys ↔
      Reads env ms ys := by
  induction ms generalizing ys with
  | nil =>
    simp only [sequence]
    constructor
    · intro h
      have eq := Option.some.inj h
      subst ys
      exact .nil
    · intro h
      cases h
      rfl
  | cons m ms ih =>
    simp only [sequence,Option.bind_eq_some_iff,Option.map_eq_some_iff]
    constructor
    · rintro ⟨x,hx,rest,hr,rfl⟩
      exact .cons hx ((ih rest).mp hr)
    · intro h
      cases h with
      | cons hx hr => exact ⟨_,hx,_,(ih _).mpr hr,rfl⟩

theorem product_read_exact (env : Environment) (gs : List Nat)
    (members : List Member) (ys : List Intent) :
    product env gs members = some ys ↔
      Reads env members ys ∧
      ready (members.map Member.field) gs = true ∧
      (groupIds (collect (members.map Member.field))).Nodup := by
  unfold product
  dsimp only
  by_cases gate : ready (members.map Member.field) gs = true ∧
      (groupIds (collect (members.map Member.field))).Nodup
  · have bodyGate : (body (members.map Member.field) gs
        (groupIds (collect (members.map Member.field))) (some true) []).isSome = true :=
      (product_gate _ _).mpr gate
    rw [if_pos bodyGate]
    constructor
    · intro h
      exact ⟨(sequence_exact _ _ _).mp h,gate.1,gate.2⟩
    · rintro ⟨h,_,_⟩
      exact (sequence_exact _ _ _).mpr h
  · have bodyGate : (body (members.map Member.field) gs
        (groupIds (collect (members.map Member.field))) (some true) []).isSome = false := by
      cases h : (body (members.map Member.field) gs
          (groupIds (collect (members.map Member.field))) (some true) []).isSome with
      | false => rfl
      | true => exact False.elim (gate ((product_gate _ _).mp h))
    rw [if_neg (by simp [bodyGate])]
    constructor
    · intro h; contradiction
    · rintro ⟨_,host,real⟩
      exact False.elim (gate ⟨host,real⟩)

theorem sequence_readable (env : Environment) (ms : List Member)
    (h : ∀ m ∈ ms, ∃ x, read env m = some x) : ∃ ys, sequence env ms = some ys := by
  induction ms with
  | nil => exact ⟨[],rfl⟩
  | cons m ms ih =>
    obtain ⟨x,hx⟩ := h m (by simp)
    obtain ⟨ys,hy⟩ := ih (fun a ha => h a (List.mem_cons_of_mem _ ha))
    exact ⟨x :: ys,by simp [sequence,hx,hy]⟩

theorem product_readable (env : Environment) (gs : List Nat) (members : List Member)
    (readable : ∀ m ∈ members, ∃ x, read env m = some x)
    (host : ready (members.map Member.field) gs = true)
    (real : (groupIds (collect (members.map Member.field))).Nodup) :
    ∃ ys, product env gs members = some ys := by
  obtain ⟨ys,hy⟩ := sequence_readable env members readable
  exact ⟨ys,(product_read_exact _ _ _ _).mpr ⟨(sequence_exact _ _ _).mp hy,host,real⟩⟩

theorem sequence_none_iff (env : Environment) (ms : List Member) :
    sequence env ms = none ↔ ∃ m ∈ ms, read env m = none := by
  induction ms with
  | nil => simp [sequence]
  | cons m ms ih =>
    constructor
    · intro hn
      cases hr : read env m with
      | none => exact ⟨m,by simp,hr⟩
      | some x =>
        cases hs : sequence env ms with
        | none =>
          obtain ⟨a,ha,hn'⟩ := ih.mp hs
          exact ⟨a,List.mem_cons_of_mem _ ha,hn'⟩
        | some ys => simp [sequence,hr,hs] at hn
    · rintro ⟨a,ha,hnone⟩
      rcases List.mem_cons.mp ha with rfl | htail
      · simp [sequence,hnone]
      · cases hr : read env m with
        | none => simp [sequence,hr]
        | some x =>
          have hz : sequence env ms = none := ih.mpr ⟨a,htail,hnone⟩
          simp [sequence,hr,hz]

theorem product_reject_iff (env : Environment) (gs : List Nat) (members : List Member) :
    product env gs members = none ↔
      ready (members.map Member.field) gs = false ∨
      ¬ (groupIds (collect (members.map Member.field))).Nodup ∨
      ∃ m ∈ members, read env m = none := by
  by_cases gate : ready (members.map Member.field) gs = true ∧
      (groupIds (collect (members.map Member.field))).Nodup
  · have bodyGate : (body (members.map Member.field) gs
        (groupIds (collect (members.map Member.field))) (some true) []).isSome = true :=
      (product_gate _ _).mpr gate
    have hprod : product env gs members = sequence env members := by
      unfold product
      dsimp only
      rw [if_pos bodyGate]
    rw [hprod,sequence_none_iff]
    simp [gate.1,gate.2]
  · have notGate : ¬(ready (members.map Member.field) gs = true ∧
        (groupIds (collect (members.map Member.field))).Nodup) := gate
    have bodyFalse : (body (members.map Member.field) gs
        (groupIds (collect (members.map Member.field))) (some true) []).isSome = false := by
      cases h : (body (members.map Member.field) gs
          (groupIds (collect (members.map Member.field))) (some true) []).isSome with
      | false => rfl
      | true => exact False.elim (notGate ((product_gate _ _).mp h))
    have hprod : product env gs members = none := by
      unfold product
      dsimp only
      rw [if_neg (by simp [bodyFalse])]
    rw [hprod]
    simp only [true_iff]
    by_cases hr : ready (members.map Member.field) gs = true
    · right
      left
      intro hreal
      exact notGate ⟨hr,hreal⟩
    · left
      cases h : ready (members.map Member.field) gs <;> simp_all

theorem no_direct_list_arm (env : Environment) (m : Member) (g : Nat)
    (group : m.field.role = .arm g) (rep : m.term.site = .repeated) : read env m = none := by
  simp [read,group,rep,compatible]

end AuthorFields
