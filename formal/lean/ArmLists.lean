import FreshHosts
import ListAuthor

namespace ArmLists
open MessageSlots Types Vocabulary FreshHosts

/- A2-COMMON-002. A table-driven real CHOICE arm containing a list.
   The author supplies element semantics and repetition policy, not
   a wrapper declaration. Its MessageOptions carry SEQUENCE. No field
   tag or wrapper length is added to the language wire stream.
   Row selection and the surrounding table are enclosing obligations. -/
structure Intent where
  element : Element
  policy : ListOptions.Policy
  deriving DecidableEq

structure Term where
  carrier : Carrier
  site : Site
  options : List PrimitiveOptions.SyntaxItem

def emit (e : Element) (u : Use Tree) : Term :=
  let slot := author e u
  ⟨slot.options.carrier,slot.site,(Spellings.printSlot slot).map PrimitiveOptions.serialize⟩

def decode (n : Nat) (t : Term) := Printable.checkedSlot n t.carrier t.site t.options

def typed (depth : Nat) (e : Element) (u : Use Tree) :=
  ∀ x ∈ (emit e u).options, Printable.descriptor depth x = true

theorem slot_round (depth : Nat) (e : Element) (u : Use Tree)
    (he : legal e = true) (hu : useOK u = true) (ht : typed depth e u) :
    decode depth (emit e u) = some (e,u) := by
  apply (Printable.checked_exact _ _ _ _ _).mpr
  exact ⟨fun x hx => (typed_exact _ _ _).mp (ht x hx),
    PrimitiveOptions.tree_field _ _ he hu (Printable.support _ _ he)⟩

def repeatUse (ns : ListAuthor.Naming) (x : Intent) : Use Tree :=
  .repeated (.node (ListAuthor.render ns x.policy))

structure Valid (a : Operands.Site) (ns : ListAuthor.Naming) (depth minimum : Nat)
    (x : Intent) : Prop where
  element : legal x.element = true
  limits : typed depth x.element (repeatUse ns x)
  progress : ListOptions.legal minimum x.policy = true
  stop : ListAuthor.stopOK a ns x.policy.mode
  refs : ListAuthor.logicalOK a ns x.policy
  extent : Typed depth (.obj .sequenceOf) (.node (ListAuthor.render ns x.policy))

structure Wrapper where
  arm : Field
  group : Nat
  outer : Term
  child : Nat
  typeName : Names.Word
  marker : Option Bool
  item : Field
  inner : Term

def itemField (id : Nat) : Field := ⟨id,1,"items".toList,.plain⟩

def wrap (s : Scope) (g : Nat) (types : List Names.Word) (ns : ListAuthor.Naming)
    (f : Field) (x : Intent) : Wrapper :=
  let child := identity (f.id :: s.owners)
  ⟨f,g,emit (.message child) .tableArm,child,freshName types,some true,
    itemField (identity (child :: f.id :: s.owners)),emit x.element (repeatUse ns x)⟩

def construct (s : Scope) (g : Nat) (types : List Names.Word)
    (ns : ListAuthor.Naming) (x : Intent) :=
  (FreshHosts.insert s (.arm g)).map fun f => wrap s g types ns f x

def readListTerm (a : Operands.Site) (depth minimum : Nat) (t : Term) :=
  match decode depth t with
  | some (e,.repeated (.node cs)) =>
    (ListOptions.loadList a depth minimum cs).map (Intent.mk e)
  | _ => none

def messageArm : Option (Element × Use Tree) → Option Nat
  | some (.message id,.tableArm) => some id
  | _ => none

def readWrapper (a : Operands.Site) (depth minimum : Nat) (w : Wrapper) :=
  if w.arm.role = .arm w.group ∧
      messageArm (decode depth w.outer) = some w.child ∧
      (body [w.item] [] [] w.marker []).isSome = true then
    readListTerm a depth minimum w.inner
  else none

theorem child_body (id : Nat) :
    body [itemField id] [] [] (some true) [] = some (.product [.field (itemField id)] []) := by
  rfl

theorem recover (s : Scope) (g : Nat) (types : List Names.Word)
    (a : Operands.Site) (ns : ListAuthor.Naming) (depth minimum : Nat)
    (x : Intent) (h : Valid a ns depth minimum x) (f : Field) (role : f.role = .arm g) :
    readWrapper a depth minimum (wrap s g types ns f x) = some x := by
  have arm (id : Nat) : decode depth (emit (.message id) .tableArm) =
      some (.message id,.tableArm) := by
    apply slot_round _ _ _ rfl rfl
    intro x hx
    change x ∈ ([] : List PrimitiveOptions.SyntaxItem) at hx
    contradiction
  have item := slot_round depth x.element (repeatUse ns x) h.element rfl h.limits
  have policy := ListAuthor.accepted a ns x.policy depth minimum h.progress h.stop h.refs h.extent
  unfold readWrapper
  have checkedArm (id : Nat) :
      messageArm (decode depth (emit (.message id) .tableArm)) = some id := by
    rw [arm] <;> rfl
  have checkedBody (id : Nat) :
      (body [itemField id] [] [] (some true) []).isSome = true := by
    rw [child_body] <;> rfl
  rw [if_pos ⟨role,checkedArm _,checkedBody _⟩]
  change readListTerm a depth minimum (emit x.element (repeatUse ns x)) = some x
  unfold readListTerm
  rw [item]
  change (ListOptions.loadList a depth minimum (ListAuthor.render ns x.policy)).map
    (Intent.mk x.element) = some x
  rw [policy] <;> rfl

theorem faithful (s : Scope) (g : Nat) (types : List Names.Word)
    (a : Operands.Site) (ns : ListAuthor.Naming) (depth minimum : Nat)
    (x : Intent) (h : Valid a ns depth minimum x) (room : ∃ n, available s n = true) :
    ∃ w, construct s g types ns x = some w ∧ Fits s w.arm ∧ w.arm.role = .arm g ∧
      Names.nameOK w.typeName = true ∧ w.typeName ∉ types ∧
      w.child ∉ w.arm.id :: s.owners ∧ w.item.id ∉ w.child :: w.arm.id :: s.owners ∧
      readWrapper a depth minimum w = some x := by
  obtain ⟨f,hf,role,fit⟩ := allocate s (.arm g) room
  refine ⟨wrap s g types ns f x,?_,fit,role,(fresh _).1,(fresh _).2,
    unused _,unused _,recover s g types _ _ _ _ x h f role⟩
  rw [construct,hf] <;> rfl

/- The projection here is of this one arm. Unselected means some
   other arm or a separately authorized EMPTY row was selected. -/
variable {α : Type}

def put (w : Wrapper) : Option (List α) → List (Nat × List (Nat × List α))
  | none => []
  | some xs => [(w.arm.tag,[(w.item.tag,xs)])]

def get (w : Wrapper) : List (Nat × List (Nat × List α)) → Option (Option (List α))
  | [] => some none
  | [(tag,[(memberKey,xs)])] =>
    if tag = w.arm.tag ∧ memberKey = w.item.tag then some (some xs) else none
  | _ => none

theorem active_empty (w : Wrapper) (xs : Option (List α)) :
    get w (put w xs) = some xs ∧ put w (some ([] : List α)) ≠ put w none := by
  cases xs <;> simp [put,get]

def bytes (send : List α → List Bool) (x : List (Nat × List (Nat × List α))) :=
  x.flatMap (fun v => v.2.flatMap (fun body => send body.2))

theorem no_wrapper_bits (w : Wrapper) (send : List α → List Bool) (xs : List α) :
    bytes send (put w (some xs)) = send xs ∧ bytes send (put w none) = [] := by
  simp [bytes,put]

end ArmLists
