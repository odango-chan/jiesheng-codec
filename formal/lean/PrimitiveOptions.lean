import OptionTrees
import Spellings

namespace PrimitiveOptions
open Vocabulary OptionGroups Types Spellings

/- A2-COMMON-001/002. From Whole extension trees to ordinary
   field constraints. The caller checks extension identity and
   machine ranges with OptionTrees. This projection never changes the
   ordered SEQUENCE_OF payload or the CASE value. -/
abbrev Child := Nat × Tree
abbrev SyntaxItem := Extension × Tree

def literal (signedValue : Bool) (v : Int) : Tree :=
  if signedValue then .atom (.signed v) else .atom (.unsigned v.toNat)

def numeral : Bool → Tree → Option Int
  | true,.atom (.signed v) => some v
  | false,.atom (.unsigned v) => some v
  | _,_ => none

def representable (signedValue : Bool) (x : Int) := signedValue = true ∨ 0 ≤ x

theorem literal_round (s : Bool) (x : Int) (h : representable s x) :
    numeral s (literal s x) = some x := by
  cases s with
  | true => rfl
  | false =>
    have hx : 0 ≤ x := Or.resolve_left h (by decide)
    simp [literal,numeral,Int.toNat_of_nonneg hx]

def fieldsOf (s : Bool) (lo hi : Option Int) :=
  lo.toList.map (fun x => (1,literal s x)) ++ hi.toList.map (fun x => (2,literal s x))

def interval (s : Bool) : List Child → Option BoundRule
  | [] => some (.range none none)
  | [(1,x)] => (numeral s x).map fun n => .range (some n) none
  | [(2,y)] => (numeral s y).map fun n => .range none (some n)
  | [(1,x),(2,y)] | [(2,y),(1,x)] =>
    (numeral s x).bind fun a => (numeral s y).map fun b => .range (some a) (some b)
  | _ => none

def fitsEnd (s : Bool) (a : Option Int) := ∀ x, a = some x → representable s x

theorem interval_round (s : Bool) (lo hi : Option Int)
    (a : fitsEnd s lo) (b : fitsEnd s hi) :
    interval s (fieldsOf s lo hi) = some (.range lo hi) := by
  cases lo with
  | none =>
    cases hi with
    | none => rfl
    | some y => simp [interval,fieldsOf,literal_round _ _ (b y rfl)]
  | some x =>
    cases hi with
    | none => simp [interval,fieldsOf,literal_round _ _ (a x rfl)]
    | some y =>
      simp [interval,fieldsOf,literal_round _ _ (a x rfl),literal_round _ _ (b y rfl)]

def printable (s : Bool) : BoundRule → Prop
  | .fixed n => representable s n
  | .range lo hi => fitsEnd s lo ∧ fitsEnd s hi

def packSize : Option BoundRule → Tree
  | none => .node []
  | some (.fixed n) => .node [(1,.node [(1,literal false n)])]
  | some (.range a b) => .node [(1,.node [(2,.node (fieldsOf false a b))])]

def unpackSize : Tree → Option (Option BoundRule)
  | .node [] => some none
  | .node [(1,.node [(1,v)])] => (numeral false v).map fun x => some (.fixed x)
  | .node [(1,.node [(2,.node xs)])] => (interval false xs).map some
  | _ => none

theorem size_round (size : Option BoundRule) (h : ∀ b, size = some b → printable false b) :
    unpackSize (packSize size) = some size := by
  cases size with
  | none => rfl
  | some r =>
    have h₀ := h r rfl
    cases r with
    | fixed n => simp [packSize,unpackSize,literal_round false n h₀]
    | range a b => simp [packSize,unpackSize,interval_round false a b h₀.1 h₀.2]

def packInteger : IntegerRule → Tree
  | .unsigned (.fixed x) => .node [(1,literal false x)]
  | .signed (.fixed x) => .node [(2,literal true x)]
  | .unsigned (.range a b) => .node [(3,.node (fieldsOf false a b))]
  | .signed (.range a b) => .node [(4,.node (fieldsOf true a b))]

def unpackInteger : Tree → Option IntegerRule
  | .node [(1,x)] => (numeral false x).map fun n => .unsigned (.fixed n)
  | .node [(2,x)] => (numeral true x).map fun n => .signed (.fixed n)
  | .node [(3,.node xs)] => (interval false xs).map .unsigned
  | .node [(4,.node xs)] => (interval true xs).map .signed
  | _ => none

def printInteger : IntegerRule → Prop
  | .unsigned b => printable false b
  | .signed _ => True

theorem integer_round (r : IntegerRule) (h : printInteger r) :
    unpackInteger (packInteger r) = some r := by
  cases r with
  | unsigned b =>
    cases b with
    | fixed n => simp [packInteger,unpackInteger,literal_round false n h]
    | range a c => simp [packInteger,unpackInteger,interval_round false a c h.1 h.2]
  | signed b =>
    cases b with
    | fixed => rfl
    | range a c =>
      have any : ∀ z, fitsEnd true z := fun _ _ _ => Or.inl rfl
      simp [packInteger,unpackInteger,interval_round true a c (any _) (any _)]

def payload : Atom Tree → Tree
  | .bits n | .caseCode n => .atom (.unsigned n)
  | .boolean none => .node []
  | .boolean (some b) => .node [(1,.atom (.boolean b))]
  | .integer r => packInteger r
  | .bitString b | .octetString b => packSize b
  | .sequenceOf p => p

def serialize (a : Atom Tree) : SyntaxItem := (label a,payload a)

def extractTree : SyntaxItem → Option (Atom Tree)
  | (.bits,.atom (.unsigned n)) => some (.bits n)
  | (.caseCode,.atom (.unsigned n)) => some (.caseCode n)
  | (.boolean,.node []) => some (.boolean none)
  | (.boolean,.node [(1,.atom (.boolean b))]) => some (.boolean (some b))
  | (.integer,t) => (unpackInteger t).map .integer
  | (.bitString,t) => (unpackSize t).map .bitString
  | (.octetString,t) => (unpackSize t).map .octetString
  | (.sequenceOf,p) => some (.sequenceOf p)
  | _ => none

def supported : Atom Tree → Prop
  | .integer r => printInteger r
  | .bitString b | .octetString b => ∀ x, b = some x → printable false x
  | _ => True

theorem tag (a : Atom Tree) : (extensionSpec (serialize a).1).1 = token a := by
  cases a <;> rfl

theorem atom_round (a : Atom Tree) (h : supported a) :
    extractTree (serialize a) = some a := by
  cases a with
  | integer r => simp [serialize,label,payload,extractTree,integer_round r h]
  | bitString b => simp [serialize,label,payload,extractTree,size_round b h]
  | octetString b => simp [serialize,label,payload,extractTree,size_round b h]
  | boolean b => cases b <;> rfl
  | _ => rfl

def parseAll : List SyntaxItem → Option (List (Atom Tree))
  | [] => some []
  | a :: xs => (extractTree a).bind fun y => (parseAll xs).map (List.cons y)

theorem ordered (xs : List (Atom Tree)) (h : ∀ a ∈ xs, supported a) :
    parseAll (xs.map serialize) = some xs := by
  induction xs with
  | nil => rfl
  | cons a xs ih =>
    have ht := ih (fun x hx => h x (List.mem_cons_of_mem _ hx))
    simp [parseAll,atom_round a (h _ List.mem_cons_self),ht]

def interpretSlot (carrier : Carrier) (site : Site) (xs : List SyntaxItem) :=
  (parseAll xs).bind fun atoms => (reconstruct carrier site (collect atoms)).bind readSlot

theorem tree_slot (x : Slot Tree) (h : ∀ a ∈ printSlot x, supported a) :
    interpretSlot x.options.carrier x.site ((printSlot x).map serialize) = readSlot x := by
  simp [interpretSlot,ordered _ h,reconstruct_slot]

theorem tree_field (e : Element) (u : Use Tree) (he : legal e = true)
    (hu : useOK u = true) (h : ∀ a ∈ printSlot (author e u), supported a) :
    let x := author e u
    interpretSlot x.options.carrier x.site ((printSlot x).map serialize) = some (e,u) := by
  exact (tree_slot (author e u) h).trans (faithful_slot e u he hu)

theorem malformed :
    (interpretSlot (.unsigned 32) .singular [(.bits,.atom (.unsigned 2)),
       (.integer,.node [(2,.atom (.signed 0))])]).isSome = false ∧
    (interpretSlot .boolean .singular [(.bits,.atom (.unsigned 1)),
       (.boolean,.node [(1,.atom (.boolean false))])]).isSome = true ∧
    (interpretSlot .octets .singular [(.bitString,.node []),(.octetString,.node [])]).isSome = false ∧
    (interpretSlot (.unsigned 32) .singular [(.bits,.atom (.unsigned 1)),
       (.integer,.node [(3,.node [])])]).isSome = false ∧
    interval false [(2,.atom (.unsigned 5)),(1,.atom (.unsigned 0))] =
      some (.range (some 0) (some 5)) := by decide

end PrimitiveOptions
