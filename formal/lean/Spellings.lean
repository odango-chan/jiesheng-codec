import Types
import Imports

namespace Spellings
open Types OptionGroups Declarations

/- A2-COMMON-001/002. The explicit field-level option fragment.
   Each entry is a whole extension assignment, after typing its payload.
   IDs below intern the qualified extension names of the fixed fixture.
   Preserve source identity and discriminate optional nested parameters. -/
inductive Atom (π : Type) where
  | bits (width : Nat)
  | boolean (value : Option Bool)
  | integer (rule : IntegerRule)
  | bitString (size : Option BoundRule)
  | octetString (size : Option BoundRule)
  | sequenceOf (policy : π)
  | caseCode (n : Nat)

variable {π : Type}

def label : Atom π → Extension
  | .bits _ => .bits
  | .boolean _ => .boolean
  | .integer _ => .integer
  | .bitString _ => .bitString
  | .octetString _ => .octetString
  | .sequenceOf _ => .sequenceOf
  | .caseCode _ => .caseCode

def token : Atom π → Nat
  | .bits _ => 51002
  | .octetString _ => 51003
  | .boolean _ => 51004
  | .integer _ => 51005
  | .bitString _ => 51006
  | .sequenceOf _ => 51007
  | .caseCode _ => 51008

structure Place where
  file : Nat
  owner : Nat
  position : Nat → Nat

def write (p : Place) (a : Atom π) : Raw (Atom π) :=
  ⟨p.file,p.position (token a),p.owner,.field,token a,[],a⟩

def extract (p : Place) : List (Bound (Atom π)) → Option (List (Atom π))
  | [] => some []
  | b :: bs =>
    if b.file = p.file ∧ b.key = ⟨p.owner,label b.value,[]⟩ then
      (extract p bs).map (List.cons b.value)
    else none

def resolves {π : Type} (s : Symbols) (file : Nat) : Prop :=
  ∀ a : Atom π, s file (token a) = [label a]

theorem resolves_of_unique_visible
    {g : Imports.Graph} {r : Nat → Nat} (hv : Imports.verified g r = true)
    {f : Nat} (hf : f ∈ g.files) (hd : g.declarations.Nodup) :
    (∀ a : Atom π,
      (∃ d, Imports.VisibleToken g f (token a) d ∧ d.extensionId = label a) ∧
      (∀ d d', Imports.VisibleToken g f (token a) d →
        Imports.VisibleToken g f (token a) d' → d = d')) →
    resolves (π := π) (Imports.symbols g r) f := by
  intro h a
  exact (Imports.symbols_eq_singleton_iff_unique_visible hv hf hd).mpr (h a)

theorem explicit_binding (s : Symbols) (p : Place) (xs : List (Atom π))
    (h : resolves (π := π) s p.file) :
    (bindAll s (xs.map (write p))).bind (extract p) = some xs := by
  induction xs with
  | nil => rfl
  | cons a xs ih =>
    have hh : host (label a) = .field := by cases a <;> rfl
    have hb : bindOne s (write p a) = some (assign (write p a) (label a)) := by
      simp [bindOne,write,h a,hh]
    cases ht : bindAll s (xs.map (write p)) with
    | none => simp [ht] at ih
    | some ys =>
      have hy : extract p ys = some xs := by simpa [ht] using ih
      simp only [List.map_cons,bindAll,hb,ht]
      change extract p (assign (write p a) (label a) :: ys) = some (a :: xs)
      simp [extract,assign,write,hy]

structure Groups (π : Type) where
  bits : List Nat := []
  boolean : List (Option Bool) := []
  integer : List IntegerRule := []
  bitString : List (Option BoundRule) := []
  octetString : List (Option BoundRule) := []
  sequenceOf : List π := []
  caseCode : List Nat := []

def collect : List (Atom π) → Groups π
  | [] => {}
  | a :: xs =>
    let g := collect xs
    match a with
    | .bits w => {g with bits := w :: g.bits}
    | .boolean b => {g with boolean := b :: g.boolean}
    | .integer i => {g with integer := i :: g.integer}
    | .bitString b => {g with bitString := b :: g.bitString}
    | .octetString o => {g with octetString := o :: g.octetString}
    | .sequenceOf s => {g with sequenceOf := s :: g.sequenceOf}
    | .caseCode n => {g with caseCode := n :: g.caseCode}

def printSlot (x : Slot π) : List (Atom π) :=
  x.options.bits.toList.map Atom.bits ++
  (x.options.boolean.toList.map Atom.boolean ++
  (x.options.integer.toList.map Atom.integer ++
  (x.options.bitString.toList.map Atom.bitString ++
  (x.options.octetString.toList.map Atom.octetString ++
  (x.sequenceOf.toList.map Atom.sequenceOf ++
  (x.caseCode.toList.map Atom.caseCode ++ []))))))

theorem collect_bits (o : Option Nat) (xs : List (Atom π)) :
    collect (o.toList.map Atom.bits ++ xs) =
      {collect xs with bits := o.toList ++ (collect xs).bits} := by
  cases o <;> rfl

theorem collect_boolean (o : Option (Option Bool)) (xs : List (Atom π)) :
    collect (o.toList.map Atom.boolean ++ xs) =
      {collect xs with boolean := o.toList ++ (collect xs).boolean} := by
  cases o <;> rfl

theorem collect_integer (o : Option IntegerRule) (xs : List (Atom π)) :
    collect (o.toList.map Atom.integer ++ xs) =
      {collect xs with integer := o.toList ++ (collect xs).integer} := by
  cases o <;> rfl

theorem collect_bitString (o : Option (Option BoundRule)) (xs : List (Atom π)) :
    collect (o.toList.map Atom.bitString ++ xs) =
      {collect xs with bitString := o.toList ++ (collect xs).bitString} := by
  cases o <;> rfl

theorem collect_octetString (o : Option (Option BoundRule)) (xs : List (Atom π)) :
    collect (o.toList.map Atom.octetString ++ xs) =
      {collect xs with octetString := o.toList ++ (collect xs).octetString} := by
  cases o <;> rfl

theorem collect_sequenceOf (o : Option π) (xs : List (Atom π)) :
    collect (o.toList.map Atom.sequenceOf ++ xs) =
      {collect xs with sequenceOf := o.toList ++ (collect xs).sequenceOf} := by
  cases o <;> rfl

theorem collect_caseCode (o : Option Nat) (xs : List (Atom π)) :
    collect (o.toList.map Atom.caseCode ++ xs) =
      {collect xs with caseCode := o.toList ++ (collect xs).caseCode} := by
  cases o <;> rfl

def reconstruct (carrier : Carrier) (site : Site) (g : Groups π) : Option (Slot π) := do
  let w ← slot none g.bits
  let b ← slot none g.boolean
  let i ← slot none g.integer
  let s ← slot none g.bitString
  let o ← slot none g.octetString
  let p ← slot none g.sequenceOf
  let n ← slot none g.caseCode
  return ⟨⟨carrier,w,b,i,s,o⟩,site,p,n⟩

theorem optional_entry {α : Type} (o : Option α) : slot none o.toList = some o := by
  cases o <;> rfl

theorem reconstruct_slot (x : Slot π) :
    reconstruct x.options.carrier x.site (collect (printSlot x)) = some x := by
  unfold printSlot
  rw [collect_bits,collect_boolean,collect_integer,collect_bitString,
    collect_octetString,collect_sequenceOf,collect_caseCode]
  simp [reconstruct,collect,optional_entry]

def read (s : Symbols) (p : Place) (carrier : Carrier) (site : Site)
    (raw : List (Raw (Atom π))) : Option (Element × Use π) := do
  let bound ← bindAll s raw
  let atoms ← extract p bound
  let x ← reconstruct carrier site (collect atoms)
  readSlot x

theorem spelling_exact (s : Symbols) (p : Place) (x : Slot π)
    (h : resolves (π := π) s p.file) :
    read s p x.options.carrier x.site ((printSlot x).map (write p)) = readSlot x := by
  have hb := explicit_binding s p (printSlot x) h
  obtain ⟨ys,hy,ha⟩ := Option.bind_eq_some_iff.mp hb
  simp [read,hy,ha,reconstruct_slot]

theorem arbitrary_field (s : Symbols) (p : Place) (e : Element) (u : Use π)
    (h : resolves (π := π) s p.file) (he : legal e = true) (hu : useOK u = true) :
    ∃ raw : List (Raw (Atom π)),
      read s p (spell e).carrier (author e u).site raw = some (e,u) := by
  refine ⟨(printSlot (author e u)).map (write p),?_⟩
  have hc : (spell e).carrier = (author e u).options.carrier := by cases u <;> rfl
  rw [hc,spelling_exact _ _ _ h,faithful_slot _ _ he hu]

theorem visible_binding {g : Imports.Graph} {r : Nat → Nat}
    (hv : Imports.verified g r = true) (p : Place) (hp : p.file ∈ g.files)
    (hd : g.declarations.Nodup)
    (unique : ∀ a : Atom π,
      (∃ d, Imports.VisibleToken g p.file (token a) d ∧ d.extensionId = label a) ∧
      (∀ d d', Imports.VisibleToken g p.file (token a) d →
        Imports.VisibleToken g p.file (token a) d' → d = d'))
    (xs : List (Atom π)) :
    (bindAll (Imports.symbols g r) (xs.map (write p))).bind (extract p) = some xs :=
  explicit_binding _ _ _ (resolves_of_unique_visible hv hp hd unique)

theorem visible_field {g : Imports.Graph} {r : Nat → Nat}
    (hv : Imports.verified g r = true) (p : Place) (hp : p.file ∈ g.files)
    (hd : g.declarations.Nodup)
    (unique : ∀ a : Atom π,
      (∃ d, Imports.VisibleToken g p.file (token a) d ∧ d.extensionId = label a) ∧
      (∀ d d', Imports.VisibleToken g p.file (token a) d →
        Imports.VisibleToken g p.file (token a) d' → d = d'))
    (e : Element) (u : Use π) (he : legal e = true) (hu : useOK u = true) :
    ∃ raw : List (Raw (Atom π)),
      read (Imports.symbols g r) p (spell e).carrier (author e u).site raw = some (e,u) :=
  arbitrary_field _ _ e u (resolves_of_unique_visible hv hp hd unique) he hu

/- Concrete nonempty symbol environment using an ordinary direct import.
   This witness exercises all seven parameter families for arbitrary values.
   It only models the visible definitions needed by this fragment. -/
def fixture : Imports.Graph where
  files := [0,1]
  imports := fun f => if f = 1 then [⟨0,false⟩] else []
  declarations :=
    [⟨0,[51002],.bits⟩,⟨0,[51003],.octetString⟩,⟨0,[51004],.boolean⟩,
     ⟨0,[51005],.integer⟩,⟨0,[51006],.bitString⟩,⟨0,[51007],.sequenceOf⟩,
     ⟨0,[51008],.caseCode⟩]

theorem fixture_resolves : Imports.verified fixture id = true ∧
    resolves (π := π) (Imports.symbols fixture id) 1 := by
  constructor
  · decide
  · intro a
    cases a <;> rfl

theorem explicit_witness (e : Element) (u : Use π) (owner : Nat)
    (he : legal e = true) (hu : useOK u = true) :
    ∃ raw : List (Raw (Atom π)),
      read (Imports.symbols fixture id) ⟨1,owner,id⟩
        (spell e).carrier (author e u).site raw = some (e,u) :=
  arbitrary_field _ _ _ _ fixture_resolves.2 he hu

theorem duplicate_width (c : Carrier) (site : Site) (a b : Nat) (xs : List (Atom π)) :
    reconstruct c site (collect (.bits a :: .bits b :: xs)) = none := by
  simp [reconstruct,collect,slot]

end Spellings
