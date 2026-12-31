import OptionGroups

namespace Vocabulary
open OptionGroups

/- A2-COMMON-001. Pinned codec package, RC1 common options.proto.
   The input is a source occurrence tree after combining dotted fragments
   of the same message. Children retain their declared order. A child
   number is a descriptor field number, never a wire offset. This stage
   checks descriptor types, not the later semantic requirements. -/
inductive Record where
  | sizeRange | sizeConstraint | octets | boolean | unsignedRange | signedRange
  | integer | bits | enumerated | count | sequenceOf | choice | marker | countRow
  | probe | expr | matchesAt | check | frame | guard | derivation | layout
  | decisionRow | objectSet | profile
  deriving DecidableEq

inductive Kind where
  | invalid | flag | u32 | u64 | s64 | text | codes (limit : Nat) | obj (r : Record)
  deriving DecidableEq

inductive Mode where
  | single | many | arm
  deriving DecidableEq

structure Spec where
  kind : Kind
  mode : Mode
  deriving DecidableEq

def one (k : Kind) := Spec.mk k .single
def many (k : Kind) := Spec.mk k .many
def arm (k : Kind) := Spec.mk k .arm

def extensionSpec : Extension → Nat × Spec
  | .sequence => (51001,one .flag)
  | .bits => (51002,one .u32)
  | .octetString => (51003,one (.obj .octets))
  | .boolean => (51004,one (.obj .boolean))
  | .integer => (51005,one (.obj .integer))
  | .bitString => (51006,one (.obj .bits))
  | .sequenceOf => (51007,one (.obj .sequenceOf))
  | .caseCode => (51008,one .u64)
  | .enumerated => (51009,one (.obj .enumerated))
  | .wireValue => (51010,one .u64)
  | .choice => (51011,one (.obj .choice))
  | .profile => (51012,one (.obj .profile))
  | .frame => (51013,one (.obj .frame))
  | .whenGuard => (51014,one (.obj .guard))
  | .deriveValue => (51015,one (.obj .derivation))
  | .layout => (51016,one (.obj .layout))
  | .delegate => (51017,one .text)
  | .check => (51018,many (.obj .check))

def extensions : List Extension :=
  [.sequence,.bits,.octetString,.boolean,.integer,.bitString,.sequenceOf,
   .caseCode,.enumerated,.wireValue,.choice,.profile,.frame,.whenGuard,
   .deriveValue,.layout,.delegate,.check]

theorem registry (e : Extension) :
    extensions[(extensionSpec e).1 - 51001]? = some e := by
  cases e <;> rfl

theorem extension_unique (a b : Extension) (h : (extensionSpec a).1 = (extensionSpec b).1) :
    a = b := by
  have ha := registry a
  rw [h,registry] at ha
  exact (Option.some.inj ha).symm

/- Every nested record uses contiguous positive tags, in tag order.
   Each of these particular records has at most one real oneof.
   BitValue is an ordinary payload type and has no option children. -/
def fields : Record → List Spec
  | .sizeRange | .unsignedRange => [one .u64,one .u64]
  | .signedRange => [one .s64,one .s64]
  | .sizeConstraint => [arm .u64,arm (.obj .sizeRange)]
  | .octets | .bits => [one (.obj .sizeConstraint)]
  | .boolean | .enumerated => [one .flag]
  | .integer => [arm .u64,arm .s64,arm (.obj .unsignedRange),arm (.obj .signedRange)]
  | .count => [arm .u32,arm .u64,arm .text]
  | .sequenceOf =>
    [one (.obj .sizeConstraint),arm (.obj .count),arm .flag,arm (.obj .marker),
     one .u64,one .u32,one .flag,many (.obj .countRow),one .text]
  | .choice => [one .u32,one .u32,one .text,many (.obj .expr),one .u32]
  | .marker => [one .u32,one .u64,one .flag]
  | .countRow => [one .u64,one .u64,one .u64]
  | .probe => [one .u32,one .u32]
  | .expr =>
    [arm .text,arm .text,arm .u64,arm .s64,arm .flag,arm (.codes 11),
     arm (.obj .probe),arm .flag,arm (.obj .matchesAt),many (.obj .expr)]
  | .matchesAt => [one .text,one (.obj .expr),one .u64,one .flag]
  | .check =>
    [one .text,one (.codes 3),one (.codes 4),one (.obj .expr),many .text,
     one .u64,one .u64,one .flag]
  | .frame =>
    [arm .u64,arm .u32,arm (.obj .expr),arm .flag,one (.codes 2),
     one .u64,one .u64,one .flag]
  | .guard => [one (.obj .expr),one (.obj .expr)]
  | .derivation => [arm .text,arm .text,arm .text,arm (.obj .expr),one .flag]
  | .layout => [one .flag,one .flag,one .u32,one .u64]
  | .decisionRow =>
    [one .text,many .u64,one .flag,arm .u32,arm .text,one (.obj .frame),
     one (.codes 5),one .flag,one .u64,one .flag,one .text,many .u64,
     one .u32,many .text]
  | .objectSet => [one .text,many .u32,many (.obj .decisionRow)]
  | .profile => [one .text,one .text,one (.obj .choice),many (.obj .objectSet),one .flag]

def member (r : Record) : Nat → Spec
  | 0 => one .invalid
  | i+1 => ((fields r)[i]?).getD (one .invalid)

inductive Scalar where
  | boolean (b : Bool)
  | unsigned (n : Nat)
  | signed (n : Int)
  | name (s : String)
  | code (n : Nat)
  deriving DecidableEq

def fits : Kind → Scalar → Bool
  | .flag,.boolean _ | .text,.name _ => true
  | .u32,.unsigned n => decide (n < 2^32)
  | .u64,.unsigned n => decide (n < 2^64)
  | .s64,.signed n => decide (-(2^63 : Int) ≤ n ∧ n < 2^63)
  | .codes limit,.code n => decide (n < limit)
  | _,_ => false

inductive Tree where
  | atom (x : Scalar)
  | node (children : List (Nat × Tree))

def singular (r : Record) (xs : List (Nat × Tree)) :=
  (xs.map Prod.fst).filter fun i => decide ((member r i).mode ≠ .many)

def arms (r : Record) (xs : List (Nat × Tree)) :=
  (xs.map Prod.fst).filter fun i => decide ((member r i).mode = .arm)

def check : Nat → Kind → Tree → Bool
  | 0,_,_ => false
  | _+1,k,.atom v => fits k v
  | n+1,.obj r,.node xs =>
    decide (singular r xs).Nodup && decide ((arms r xs).length ≤ 1) &&
      xs.all fun p => check n (member r p.1).kind p.2
  | _+1,_,.node _ => false

inductive Typed : Nat → Kind → Tree → Prop
  | leaf {n k x} : fits k x = true → Typed (n+1) k (.atom x)
  | record {n r xs} : (singular r xs).Nodup → (arms r xs).length ≤ 1 →
      (∀ p ∈ xs, Typed n (member r p.1).kind p.2) → Typed (n+1) (.obj r) (.node xs)

theorem typed_exact (n : Nat) (k : Kind) (t : Tree) :
    check n k t = true ↔ Typed n k t := by
  induction n generalizing k t with
  | zero =>
    constructor
    · simp [check]
    · intro h; cases h
  | succ n ih =>
    constructor
    · intro h
      cases t with
      | atom => exact .leaf (by simpa only [check] using h)
      | node xs =>
        cases k with
        | obj r =>
          simp only [check,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true] at h
          exact .record h.1.1 h.1.2 (fun p hp => (ih _ _).mp (h.2 p hp))
        | _ => simp [check] at h
    · intro h
      cases h with
      | leaf hf => simpa only [check] using hf
      | record hd ha ht =>
        simp only [check,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true]
        exact ⟨⟨hd,ha⟩,fun p hp => (ih _ _).mpr (ht p hp)⟩

theorem reject_unknown (n : Nat) (t : Tree) : check n .invalid t = false := by
  cases n with
  | zero => rfl
  | succ =>
    cases t with
    | node => rfl
    | atom v => cases v <;> rfl

theorem children_known (n : Nat) (r : Record) (xs : List (Nat × Tree)) (p : Nat × Tree)
    (h : check (n+1) (.obj r) (.node xs) = true) (hp : p ∈ xs) :
    (member r p.1).kind ≠ .invalid := by
  simp only [check,Bool.and_eq_true,List.all_eq_true] at h
  have ok := h.2 p hp
  intro bad
  rw [bad,reject_unknown] at ok
  contradiction

theorem tree_controls :
    let z : Tree := .atom (.unsigned 0)
    let f : Tree := .atom (.boolean false)
    let e : Tree := .node [(5,f)]
    check 3 (.obj .expr) (.node [(6,.atom (.code 2)),(10,e),(10,e)]) = true ∧
    check 3 (.obj .expr) (.node [(5,f),(3,z)]) = false ∧
    check 3 (.obj .expr) (.node [(5,f),(5,f)]) = false ∧
    check 3 (.obj .guard) (.node [(2,.node [(11,z)])]) = false ∧
    check 3 (.obj .expr) (.node [(6,.atom (.code 11))]) = false ∧
    check 3 (.obj .integer) (.node [(2,z)]) = false ∧
    check 3 (.obj .integer) (.node [(2,.atom (.signed (-1)))]) = true ∧
    check 1 .u32 (.atom (.unsigned (2^32))) = false := by decide

end Vocabulary
