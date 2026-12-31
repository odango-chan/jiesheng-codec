import GuardRules
import DeriveRules
import LayoutRules
import TreeFields
import ImportRanks

namespace NativeFields
open Types Vocabulary OptionGroups OptionTrees

/- A2-COMMON-001/003. Compose the native common field checks after
   whole-option grouping and symbol resolution. Field-level carriers
   and positions come from the pinned descriptor. One invocation fixes
   both WHEN environments and the direction for all other parameters.
   Delegate and library fields have different body authorities. -/
structure SiteInfo where
  owner : Nat
  carrier : Carrier
  site : Site
  explicitPresence : Bool
  guards : GuardRules.Context
  here : Operands.Site
  produced : DeriveRules.Request → Nat → Nat
  minimum : Nat

def host (d : SiteInfo) : GuardRules.Host :=
  match d.site with
  | .repeated => .repeated
  | .realInline _ | .realTable => .realArm
  | .singular =>
    match d.carrier with
    | .message _ | .bitValue => .explicitValue
    | _ => if d.explicitPresence then .explicitValue else .implicitScalar

def byOwner (d : SiteInfo) (ys : List Item) :=
  ys.filter fun x => decide (x.key.owner = d.owner)

def payload : Extension → Bool
  | .bits | .integer | .boolean | .bitString | .octetString | .sequenceOf | .caseCode => true
  | _ => false

def syntaxItems (xs : List Item) :=
  (xs.filter fun x => payload x.key.extensionId).map fun x => (x.key.extensionId,x.value.tree)

def group (e : Extension) (xs : List Item) :=
  (xs.filter fun x => decide (x.key.extensionId = e)).map fun x => x.value.tree

def bodyAuthority (xs : List Item) :=
  xs.all fun x => decide (OptionGroups.host x.key.extensionId = .field ∧
    x.key.extensionId ≠ .delegate)

def listRule (d : SiteInfo) (n : Nat) : Use Tree → Option (Option ListOptions.Policy)
  | .repeated (.node cs) => (ListOptions.loadList d.here n d.minimum cs).map some
  | .repeated _ => none
  | _ => some none

def record {α : Type} (f : List Expressions.Child → Option α) : Tree → Option α
  | .node cs => f cs
  | _ => none

def frame (d : SiteInfo) (n : Nat) (xs : List Item) :=
  FrameRules.optional (record (FrameRules.load d.here n)) (group .frame xs)

def guard (d : SiteInfo) (n : Nat) (xs : List Item) :=
  FrameRules.optional (record (GuardRules.prepare d.guards (host d) n)) (group .whenGuard xs)

def derived (d : SiteInfo) (n : Nat) (xs : List Item) (e : Element) :=
  let job : DeriveRules.Job := ⟨d.here,d.produced,d.explicitPresence⟩
  FrameRules.optional (record (DeriveRules.prepare job n e)) (group .deriveValue xs)

def layout (xs : List Item) :=
  FrameRules.optional (record LayoutRules.read) (group .layout xs)

structure Field where
  element : Element
  useSite : Use Tree
  repetition : Option ListOptions.Policy
  boundary : Option FrameRules.Parameters
  whenGuard : Option (Expressions.Result × Expressions.Result)
  deriveValue : Option DeriveRules.Policy
  position : Option LayoutRules.Options

def localOK (d : SiteInfo) (f : Field) : Bool :=
  (f.deriveValue.isNone || decide (d.site ≠ .repeated)) &&
  match f.position with
  | none => true
  | some o =>
    LayoutRules.allowed f.element o &&
      (o.group.isNone || (decide (d.site = .singular) &&
        f.whenGuard.isNone && f.boundary.isNone))

def resolved (d : SiteInfo) (n : Nat) (xs : List Item) : Option Field :=
  (Printable.checkedSlot n d.carrier d.site (syntaxItems xs)).bind fun p =>
  (listRule d n p.2).bind fun rep =>
  (frame d n xs).bind fun boundary =>
  (guard d n xs).bind fun conditions =>
  (derived d n xs p.1).bind fun derivation =>
  (layout xs).map fun pos => ⟨p.1,p.2,rep,boundary,conditions,derivation,pos⟩

def components (d : SiteInfo) (n : Nat) (xs : List Item) (f : Field) :=
  Printable.checkedSlot n d.carrier d.site (syntaxItems xs) = some (f.element,f.useSite) ∧
  listRule d n f.useSite = some f.repetition ∧
  frame d n xs = some f.boundary ∧ guard d n xs = some f.whenGuard ∧
  derived d n xs f.element = some f.deriveValue ∧ layout xs = some f.position

theorem resolved_exact (d : SiteInfo) (n : Nat) (xs : List Item) (f : Field) :
    resolved d n xs = some f ↔ components d n xs f := by
  simp only [resolved,Option.bind_eq_some_iff,Codebooks.mapped,components]
  constructor
  · rintro ⟨⟨e,u⟩,h₁,_,h₂,_,h₃,_,h₄,_,h₅,_,h₆,rfl⟩
    exact ⟨h₁,h₂,h₃,h₄,h₅,h₆⟩
  · rintro ⟨h₁,h₂,h₃,h₄,h₅,h₆⟩
    exact ⟨(f.element,f.useSite),h₁,_,h₂,_,h₃,_,h₄,_,h₅,_,h₆,rfl⟩

def accept (d : SiteInfo) (n : Nat) (xs : List Item) :=
  if bodyAuthority xs then
    (resolved d n xs).bind fun f => if localOK d f then some f else none
  else none

theorem accepted (d : SiteInfo) (n : Nat) (xs : List Item) (f : Field) :
    accept d n xs = some f ↔
    bodyAuthority xs = true ∧ components d n xs f ∧ localOK d f = true := by
  unfold accept
  constructor
  · intro h
    split at h
    · rename_i owns
      obtain ⟨x,hx,he⟩ := Option.bind_eq_some_iff.mp h
      split at he
      · rename_i valid
        have eq := Option.some.inj he
        subst x
        exact ⟨owns,(resolved_exact _ _ _ _).mp hx,valid⟩
      · contradiction
    · contradiction
  · rintro ⟨owns,hc,ok⟩
    simp [owns,(resolved_exact _ _ _ _).mpr hc,ok]

def load (g : Imports.Graph) (root n : Nat) (xs : List Request) (d : SiteInfo) :=
  (certify g (ImportRanks.rank g) root n xs).bind fun ys =>
    accept d n (byOwner d ys)

theorem load_exact (g : Imports.Graph) (root n : Nat) (xs : List Request)
    (d : SiteInfo) (f : Field) :
    load g root n xs d = some f ↔
    ∃ ys, (∃ r, Valid g r root n xs ys) ∧
    bodyAuthority (byOwner d ys) = true ∧
    components d n (byOwner d ys) f ∧ localOK d f = true := by
  simp only [load,Option.bind_eq_some_iff,accepted]
  constructor
  · rintro ⟨ys,h,ok⟩
    exact ⟨ys,⟨_,(certified _ _ _ _ _ _).mp h⟩,ok⟩
  · rintro ⟨ys,⟨_,h⟩,ok⟩
    exact ⟨ys,ImportRanks.canonical h,ok⟩

theorem no_competitor {d : SiteInfo} {n : Nat} {xs : List Item} {f : Field}
    (h : accept d n xs = some f) (x : Item) (hx : x ∈ xs) :
    x.key.extensionId ≠ .delegate := by
  have owns := ((accepted _ _ _ _).mp h).1
  simp only [bodyAuthority,List.all_eq_true,decide_eq_true_eq] at owns
  exact (owns x hx).2

theorem repeated {d : SiteInfo} {n : Nat} {xs : List Item} {f : Field}
    (h : accept d n xs = some f) {t : Tree} (hu : f.useSite = .repeated t) :
    ∃ cs p, t = .node cs ∧ f.repetition = some p ∧
      ListOptions.loadList d.here n d.minimum cs = some p := by
  have rep := ((accepted _ _ _ _).mp h).2.1.2.1
  rw [hu] at rep
  cases t with
  | atom => simp [listRule] at rep
  | node cs =>
    rw [listRule] at rep
    obtain ⟨p,hp,eq⟩ := (Codebooks.mapped _ _ _).mp rep
    exact ⟨cs,p,rfl,eq.symm,hp⟩

def demo : SiteInfo :=
  ⟨7,.unsigned 32,.singular,true,⟨Operands.demo,Operands.demo⟩,Operands.demo,fun _ _ => 1,8⟩

theorem field_controls :
    let width : Request := ⟨4,1,7,.field,9,[],⟨51002,.atom (.unsigned 3)⟩⟩
    (load Imports.diamond 4 4 [width] demo).isSome = true ∧
    (load Imports.diamond 4 4 [width] {demo with carrier := .boolean}).isSome = false ∧
    (load Imports.diamond 4 4 [width] {demo with site := .repeated}).isSome = false ∧
    (load Imports.diamond 4 4 [width,{width with spelling := 10}] demo).isSome = false ∧
    (load Imports.diamond 4 4 [{width with value := ⟨51002,.atom (.unsigned 0)⟩}] demo).isSome = false := by
  decide

end NativeFields
