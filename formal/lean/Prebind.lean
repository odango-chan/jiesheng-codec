import SchemaReads

namespace Prebind
open SchemaReads ClosureProgram SourceDecl

/- A2-COMMON-003. Derive lexical inputs before checking dependency
   expressions. The first pass sees just field identity, site class,
   carrier and payload options. The second checks the complete field.
   Their member, child and promotion tables agree on every identifier,
   including an absent identifier. -/
abbrev Basic := Option (Types.Element × Types.Use Vocabulary.Tree)

def predict (i : Input) (ys : List OptionTrees.Item) (id : Nat) : Basic :=
  let d := i.site id
  if (i.externalUse id).isSome then none else
    Printable.checkedSlot i.depth d.carrier d.site
      (NativeFields.syntaxItems (NativeFields.byOwner d ys))

def erase : Binding → Basic
  | .delegated _ => none
  | .localBody b => some (b.element,b.useSite)

theorem faithful (i : Input) (p : Program) (h : Interprets i p) (x : Slot)
    (hx : x ∈ p.slots) : predict i p.items x.1.id = erase x.2 := by
  obtain ⟨_,_,_,_,_,_,_,_,all⟩ := h
  obtain ⟨f,b⟩ := x
  have hit : field i p.items f = some b := all _ hx
  cases b with
  | localBody b =>
    obtain ⟨_,he,_,parts,_,_⟩ := (local_exact _ _ _ _).mp hit
    simp [predict,he,parts.1,erase]
  | delegated c =>
    obtain ⟨_,⟨_,he,_⟩,_⟩ := separate _ _ _ _ hit
    simp [predict,he,erase]

theorem positions (xs : List Slot) (id : Nat) :
    Catalogue.position MessageSlots.Field.id id (xs.map Prod.fst) =
      Catalogue.position owner id xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    rw [List.map_cons,Catalogue.position,Catalogue.position,ih] <;> rfl

theorem search (i : Input) (p : Program) (h : Interprets i p) (id : Nat) :
    Codebooks.findBy MessageSlots.Field.id (fields i.source) id =
    (slot p id).map Prod.fst := by
  obtain ⟨_,_,_,_,_,_,_,eq,_⟩ := h
  rw [← eq,slot,Codebooks.findBy,Codebooks.findBy,Catalogue.number,
    Catalogue.number,positions]
  cases Catalogue.position owner id p.slots with
  | none => rfl
  | some n =>
    change (p.slots.map Prod.fst)[n]? = p.slots[n]?.map Prod.fst
    simp

def elementOf (i : Input) (ys : List OptionTrees.Item) (id : Nat) :=
  (Codebooks.findBy MessageSlots.Field.id (fields i.source) id).bind
    fun d => (predict i ys d.id).map Prod.fst

def kind (id : Nat) : Basic → Shape
  | some (_,.repeated _) => .repeated id
  | some (.message t,_) => .message ⟨t⟩
  | _ => .scalar id

theorem kind_erased (id : Nat) (b : Binding) : kind id (erase b) = shape id b := by
  cases b with
  | delegated => rfl
  | localBody x =>
    rw [erase,shape]
    cases x.useSite <;> cases x.element <;> rfl

def fieldOf (i : Input) (ys : List OptionTrees.Item) (e : Events) (id : FieldId) : Field :=
  let j := id.index
  match Codebooks.findBy MessageSlots.Field.id (fields i.source) j with
  | none => ⟨0,e.origin j,.scalar j,e.guards j,e.producer j⟩
  | some f => ⟨token e f.name,e.origin j,kind j (predict i ys f.id),e.guards j,e.producer j⟩

theorem retained {i : Input} {p : Program} {e : Events} (h : Interprets i p)
    (ok : covers p e = true) (id : Nat) :
    elementOf i p.items id = element p id ∧ fieldOf i p.items e ⟨id⟩ = node p e ⟨id⟩ := by
  simp only [covers,Bool.and_eq_true,decide_eq_true_eq] at ok
  simp only [elementOf,fieldOf,element,node,search i p h]
  cases hs : slot p id with
  | none => exact ⟨rfl,rfl⟩
  | some x =>
    have mem := ((Codebooks.search _ _ _ _ ok.1.1).mp hs).1
    have he := faithful _ _ h x mem
    obtain ⟨f,b⟩ := x
    change predict i p.items f.id = erase b at he
    constructor
    · change (predict i p.items f.id).map Prod.fst = _
      rw [he]
      cases b <;> rfl
    · simp [he,kind_erased]

structure UseSite where
  root : Nat
  calls : List Nat
  atUse : Use

def context (i : Input) (ys : List OptionTrees.Item) (e : Events) (u : UseSite) :
    Operands.Site :=
  ⟨e.dictionary,⟨members i.source,fieldOf i ys e⟩,u.root,u.calls,u.atUse,
    e.rank,e.activation,elementOf i ys⟩

theorem contexts {i : Input} {p : Program} {e : Events} (h : Interprets i p)
    (ok : covers p e = true) (u : UseSite) :
    context i p.items e u = site i p e u.root u.calls u.atUse := by
  have elements : elementOf i p.items = element p := funext fun id => (retained h ok id).1
  have nodes : fieldOf i p.items e = node p e := funext fun id => (retained h ok id.index).2
  rw [context,site,lexical,elements,nodes]

end Prebind
