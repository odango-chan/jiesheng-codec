import OptionGroups

namespace Types

/- A2-COMMON-001/002. Local typed field forms after import and option
   grouping. Keep the original parameter alternatives. A single-value
   rule and a range with equal endpoints can denote the same value set.
   A reference to a message carries its interned identity (ordered product
   or choice wrapper). Its definition is checked at its own declaration. -/
inductive BoundRule where
  | fixed (n : Int)
  | range (lo hi : Option Int)
  deriving DecidableEq

def limits (lo hi : Int) : BoundRule → Int × Int
  | .fixed n => (n,n)
  | .range a b => (a.getD lo,b.getD hi)

def inDomain (lo hi : Int) (rule : BoundRule) : Bool :=
  let (a,b) := limits lo hi rule
  decide (rule ≠ .range none none ∧ lo ≤ a ∧ a ≤ b ∧ b ≤ hi)

theorem range_exact (lo hi : Int) (rule : BoundRule) :
    inDomain lo hi rule = true ↔
      rule ≠ .range none none ∧
      lo ≤ (limits lo hi rule).1 ∧
      (∃ n, (limits lo hi rule).1 ≤ n ∧ n ≤ (limits lo hi rule).2) ∧
      (limits lo hi rule).2 ≤ hi := by
  simp only [inDomain, decide_eq_true_eq]
  constructor
  · rintro ⟨h,hlo,hab,hhi⟩
    exact ⟨h,hlo,⟨_,Int.le_refl _,hab⟩,hhi⟩
  · rintro ⟨h,hlo,⟨n,ha,hb⟩,hhi⟩
    exact ⟨h,hlo,Int.le_trans ha hb,hhi⟩

structure EnumTable where
  identity : Nat
  rejectUnknown : Bool
  rows : List (Int × Nat)
  deriving DecidableEq

def codesFit (w : Nat) (t : EnumTable) : Bool :=
  t.rejectUnknown && decide (t.rows ≠ [] ∧ (t.rows.map Prod.fst).Nodup ∧
    (t.rows.map Prod.snd).Nodup) &&
  t.rows.all (fun p => decide (-(2^31 : Int) ≤ p.1 ∧ p.1 < 2^31 ∧ p.2 < 2^w))

inductive Carrier where
  | boolean
  | unsigned (capacity : Nat)
  | signed (capacity : Nat) (sint : Bool)
  | enumeration (t : EnumTable)
  | octets
  | bitValue
  | message (typeId : Nat)
  deriving DecidableEq

inductive IntegerRule where
  | unsigned (rule : BoundRule)
  | signed (rule : BoundRule)
  deriving DecidableEq

structure FieldOptions where
  carrier : Carrier
  bits : Option Nat := none
  boolean : Option (Option Bool) := none
  integer : Option IntegerRule := none
  bitString : Option (Option BoundRule) := none
  octetString : Option (Option BoundRule) := none
  deriving DecidableEq

inductive Element where
  | boolean (rule : Option (Option Bool))
  | unsigned (capacity width : Nat) (rule : Option BoundRule)
  | signed (capacity width : Nat) (sint : Bool) (rule : BoundRule)
  | enumeration (t : EnumTable) (width : Nat)
  | fixedBits (n : Int)
  | bitValue (size : Option BoundRule)
  | octets (size : Option BoundRule)
  | message (typeId : Nat)
  deriving DecidableEq

def widthOK (capacity width : Nat) : Bool :=
  decide ((capacity = 32 ∨ capacity = 64) ∧ 1 ≤ width ∧ width ≤ capacity)

def sizeOK : Option BoundRule → Bool
  | none => true
  | some rule => inDomain 0 (2^64 - 1) rule

def legal : Element → Bool
  | .boolean _ | .message _ => true
  | .unsigned c w rule =>
    widthOK c w && match rule with
      | none => true
      | some b => inDomain 0 (2^w - 1) b
  | .signed c w _ rule => widthOK c w && inDomain (-(2^(w-1))) (2^(w-1)-1) rule
  | .enumeration t w => decide (1 ≤ w ∧ w ≤ 64) && codesFit w t
  | .fixedBits n => sizeOK (some (.fixed n))
  | .bitValue rule | .octets rule => sizeOK rule

def spell : Element → FieldOptions
  | .boolean rule => { carrier := .boolean, bits := some 1, boolean := rule }
  | .unsigned c w rule =>
      { carrier := .unsigned c, bits := some w, integer := rule.map IntegerRule.unsigned }
  | .signed c w s b =>
      { carrier := .signed c s, bits := some w, integer := some (.signed b) }
  | .enumeration t w => { carrier := .enumeration t, bits := some w }
  | .fixedBits n => { carrier := .octets, bitString := some (some (.fixed n)) }
  | .bitValue b => { carrier := .bitValue, bitString := some b }
  | .octets b => { carrier := .octets, octetString := some b }
  | .message i => { carrier := .message i }

/- First recover a candidate by the PB carrier. Then check the complete
   record to catch unused competing authorities (including both string
   options), omitted mandatory parameters and inapplicable constraints. -/
def project (x : FieldOptions) : Option Element :=
  match x.carrier with
  | .boolean => some (.boolean x.boolean)
  | .unsigned c =>
    let rule := match x.integer with
      | some (.unsigned b) => some b
      | _ => none
    x.bits.map fun w => .unsigned c w rule
  | .signed c s =>
    match x.integer with
    | some (.signed b) => x.bits.map fun w => .signed c w s b
    | _ => none
  | .enumeration t => x.bits.map (.enumeration t)
  | .octets =>
    match x.bitString with
    | some (some (.fixed n)) => some (.fixedBits n)
    | _ => x.octetString.map Element.octets
  | .bitValue => x.bitString.map Element.bitValue
  | .message i => some (.message i)

def interpret (x : FieldOptions) : Option Element :=
  (project x).bind fun e => if legal e = true ∧ spell e = x then some e else none

theorem project_spell (e : Element) : project (spell e) = some e := by
  cases e with
  | unsigned _ _ rule => cases rule <;> rfl
  | _ => rfl

theorem interpretation_exact (x : FieldOptions) (e : Element) :
    interpret x = some e ↔ legal e = true ∧ spell e = x := by
  constructor
  · intro h
    unfold interpret at h
    obtain ⟨a,_,ha⟩ := Option.bind_eq_some_iff.mp h
    split at ha
    · rename_i ok
      have eq : a = e := Option.some.inj ha
      subst e
      exact ok
    · contradiction
  · rintro ⟨h,rfl⟩
    simp [interpret,project_spell,h]

theorem spelling_unique {a b : Element} (h : spell a = spell b) : a = b := by
  have eq := congrArg project h
  rw [project_spell,project_spell] at eq
  exact Option.some.inj eq

theorem rejection_exact (x : FieldOptions) :
    interpret x = none ↔ ¬ ∃ e, legal e = true ∧ spell e = x := by
  simp only [← interpretation_exact]
  cases interpret x <;> simp

/- Cardinality is separate from per-element constraints. The parameter
   carries the complete ordered SEQUENCE_OF payload unchanged. The local
   check enforces its attachment, not stop-condition satisfiability. -/
inductive Site where
  | singular
  | repeated
  | realInline (width : Nat)
  | realTable
  deriving DecidableEq

inductive Use (π : Type) where
  | singular
  | repeated (policy : π)
  | inlineArm (width code : Nat)
  | tableArm
  deriving DecidableEq

structure Slot (π : Type) where
  options : FieldOptions
  site : Site
  sequenceOf : Option π
  caseCode : Option Nat

variable {π : Type}

def author (e : Element) : Use π → Slot π
  | .singular => ⟨spell e,.singular,none,none⟩
  | .repeated p => ⟨spell e,.repeated,some p,none⟩
  | .inlineArm w n => ⟨spell e,.realInline w,none,some n⟩
  | .tableArm => ⟨spell e,.realTable,none,none⟩

def useOK : Use π → Bool
  | .inlineArm w n => decide (1 ≤ w ∧ w ≤ 64 ∧ n < 2^w)
  | _ => true

def readUse (x : Slot π) : Option (Use π) :=
  match x.site,x.sequenceOf,x.caseCode with
  | .singular,none,none => some .singular
  | .repeated,some p,none => some (.repeated p)
  | .realInline w,none,some n =>
    if 1 ≤ w ∧ w ≤ 64 ∧ n < 2^w then some (.inlineArm w n) else none
  | .realTable,none,none => some .tableArm
  | _,_,_ => none

def readSlot (x : Slot π) : Option (Element × Use π) := do
  let e ← interpret x.options
  let u ← readUse x
  return (e,u)

theorem faithful_slot (e : Element) (u : Use π) (he : legal e = true) (hu : useOK u = true) :
    readSlot (author e u) = some (e,u) := by
  have h := (interpretation_exact (spell e) e).mpr ⟨he,rfl⟩
  cases u with
  | inlineArm w n =>
    simp only [useOK,decide_eq_true_eq] at hu
    simp [readSlot,author,readUse,h,hu]
  | _ => simp [readSlot,author,readUse,h]

theorem use_sound {x : Slot π} {u : Use π} (h : readUse x = some u) :
    useOK u = true ∧ ∀ e, spell e = x.options → author e u = x := by
  rcases x with ⟨o,s,p,c⟩
  cases s <;> cases p <;> cases c <;> simp only [readUse] at h <;> try contradiction
  all_goals try split at h <;> try contradiction
  all_goals
    have eq := Option.some.inj h
    subst u
    constructor
    · simp [useOK] <;> assumption
    · intro e he
      change spell e = o at he
      subst o
      rfl

theorem slot_exact (x : Slot π) (e : Element) (u : Use π) :
    readSlot x = some (e,u) ↔ legal e = true ∧ useOK u = true ∧ author e u = x := by
  constructor
  · intro h
    cases he : interpret x.options with
    | none => simp [readSlot,he] at h
    | some a =>
      cases hu : readUse x with
      | none => simp [readSlot,he,hu] at h
      | some b =>
        obtain ⟨rfl,rfl⟩ : a = e ∧ b = u := by simpa [readSlot,he,hu] using h
        obtain ⟨hle,hs⟩ := (interpretation_exact _ _).mp he
        obtain ⟨hlu,ha⟩ := use_sound hu
        exact ⟨hle,hlu,ha _ hs⟩
  · rintro ⟨he,hu,rfl⟩
    exact faithful_slot _ _ he hu

def authorList (xs : List (Element × Use π)) := xs.map fun p => author p.1 p.2

def readList : List (Slot π) → Option (List (Element × Use π))
  | [] => some []
  | x :: xs => do
    let a ← readSlot x
    let rest ← readList xs
    return a :: rest

theorem faithful_list (xs : List (Element × Use π))
    (h : ∀ p ∈ xs, legal p.1 = true ∧ useOK p.2 = true) :
    readList (authorList xs) = some xs := by
  induction xs with
  | nil => rfl
  | cons a xs ih =>
    obtain ⟨he,hu⟩ := h a (by simp)
    have tail := ih (fun p hp => h p (List.mem_cons_of_mem _ hp))
    change readList (author a.1 a.2 :: authorList xs) = some (a :: xs)
    simp [readList,faithful_slot _ _ he hu,tail]

theorem slot_controls :
    interpret { carrier := .unsigned 32, bits := some 3, integer := some (.unsigned (.range none (some 8))) } = none ∧
    interpret { carrier := .signed 32 true, bits := some 4 } = none ∧
    interpret (spell (.signed 32 4 true (.fixed (-3)))) = some (.signed 32 4 true (.fixed (-3))) ∧
    interpret { carrier := .octets, bitString := some (some (.fixed 0)), octetString := some none } = none ∧
    interpret (spell (.octets (some (.fixed 0)))) = some (.octets (some (.fixed 0))) ∧
    interpret (spell (.boolean (some (some false)))) ≠ interpret (spell (.boolean none)) ∧
    readUse (π := Nat) ⟨spell (.message 1),.repeated,none,none⟩ = none ∧
    readUse (π := Nat) ⟨spell (.message 1),.realTable,none,some 0⟩ = none := by decide

end Types
