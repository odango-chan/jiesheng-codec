import Templates
import SizeUnits

namespace RolesV8
open Templates Expansion

/- A2-COMMON-004. Keep the unmerged classification occurrences.
   Each annotation retains its own Origin, including empty COMPONENT.
   The whole IEI and length geometry is derived from a format. -/
structure Mark where
  source : Origin
  payload : Payload
  deriving DecidableEq

def empty : Parameters := ⟨none,none,none,none⟩

def classify (table : Bool) : List Mark → Option Payload
  | [] => if table then none else some (.component empty)
  | [m] =>
    match m.payload with
    | .framed _ _ _ => some m.payload
    | .inner _ _ | .component _ => if table then none else some m.payload
    | .bare => none
  | _ => none

theorem competing (table : Bool) (m k : Mark) (xs : List Mark) :
    classify table (m :: k :: xs) = none := by rfl

theorem table_row {xs : List Mark} {p : Payload} (h : classify true xs = some p) :
    ∃ origin role form args, xs = [⟨origin,p⟩] ∧ p = .framed role form args := by
  cases xs with
  | nil => simp [classify] at h
  | cons x xs =>
    cases xs with
    | cons => simp [classify] at h
    | nil =>
      obtain ⟨o,d⟩ := x
      cases d with
      | framed r f ps =>
        have eq : Payload.framed r f ps = p := Option.some.inj h
        subst p
        exact ⟨o,r,f,ps,rfl,rfl⟩
      | _ => simp [classify] at h

structure Geometry where
  kind : Nat
  tagBits : Nat
  lengthBits : Nat
  deriving DecidableEq

def geometry (bits : Option Nat) : Form → Geometry
  | .v => if bits = some 4 then ⟨1,0,0⟩ else ⟨3,0,0⟩
  | .tv => if bits = some 4 then ⟨1,4,0⟩ else ⟨3,8,0⟩
  | .t => ⟨2,8,0⟩
  | .lv => ⟨4,0,8⟩
  | .tlv => ⟨4,8,8⟩
  | .lvE => ⟨6,0,16⟩
  | .tlvE => ⟨6,8,16⟩

structure Hints where
  valueBits : Option Nat
  kind : Option Nat
  tagBits : Option Nat
  lengthBits : Option Nat
  iei : Option Nat
  deriving DecidableEq

def agrees (x : Option Nat) (n : Nat) := decide (x = none ∨ x = some n)

def tagOK (iei : Option Nat) (w : Nat) :=
  match iei with
  | none => decide (w = 0)
  | some k => decide (0 < w ∧ k < 2^w)

def implied (bits : Option Nat) (f : Form) (h : Hints) :=
  if f = .v then h.valueBits <|> bits else h.valueBits

def derive (bits : Option Nat) (f : Form) (h : Hints) :=
  let width := implied bits f h
  let g := geometry width f
  if decide (f ≠ .v ∨ bits = none ∨ h.valueBits = none ∨ bits = h.valueBits) &&
      agrees h.kind g.kind && agrees h.tagBits g.tagBits &&
      agrees h.lengthBits g.lengthBits && tagOK h.iei g.tagBits then some g else none

theorem derived {bits : Option Nat} {f : Form} {h : Hints} {g : Geometry}
    (ok : derive bits f h = some g) :
    g = geometry (if f = .v then h.valueBits <|> bits else h.valueBits) f ∧
    (f ≠ .v ∨ bits = none ∨ h.valueBits = none ∨ bits = h.valueBits) ∧
    (h.kind = none ∨ h.kind = some g.kind) ∧ (h.tagBits = none ∨ h.tagBits = some g.tagBits) ∧
    (h.lengthBits = none ∨ h.lengthBits = some g.lengthBits) ∧ tagOK h.iei g.tagBits = true := by
  unfold derive at ok
  dsimp only at ok
  split at ok
  · rename_i passed
    cases ok
    simp only [Bool.and_eq_true,agrees,decide_eq_true_eq] at passed
    exact ⟨rfl,passed.1.1.1.1,passed.1.1.1.2,passed.1.1.2,passed.1.2,passed.2⟩
  · contradiction

structure Range where
  unit : Derivation.UnitOf
  lo : Nat
  hi : Nat
  deriving DecidableEq

def meet (whole : Range) (unit : Derivation.UnitOf) (args : Parameters) (cap : Nat) :=
  let lo := max whole.lo (args.lower.getD 0)
  let hi := min whole.hi (min (args.upper.getD cap) cap)
  if whole.unit = unit ∧ lo ≤ hi then some (Range.mk unit lo hi) else none

def contains (r : Range) (n : Nat) := r.lo ≤ n ∧ n ≤ r.hi

theorem exact_set (whole : Range) (unit : Derivation.UnitOf) (p : Parameters) (cap n : Nat) :
    (∃ r, meet whole unit p cap = some r ∧ contains r n) ↔
    whole.unit = unit ∧ contains whole n ∧
      p.lower.getD 0 ≤ n ∧ n ≤ p.upper.getD cap ∧ n ≤ cap := by
  unfold meet
  dsimp only
  split
  · rename_i ok
    constructor
    · rintro ⟨r,hr,hrn⟩
      cases hr
      simp only [contains] at hrn ⊢
      exact ⟨ok.1,by omega⟩
    · intro h
      refine ⟨_,rfl,?_⟩
      simp only [contains] at h ⊢
      omega
  · rename_i bad
    constructor
    · rintro ⟨_,h,_⟩
      contradiction
    · rintro ⟨eq,⟨_,_⟩,_,_,_⟩
      exact False.elim (bad ⟨eq,by omega⟩)

def capacity (g : Geometry) (limit : Nat) :=
  if g.lengthBits = 0 then limit else min limit (2^g.lengthBits - 1)

theorem controls :
    let h : Hints := ⟨none,none,none,none,none⟩
    let byte : Range := ⟨.octets,1,65535⟩
    let a := {empty with lower := some 0, upper := some 65536}
    let s : Origin := ⟨0,[1]⟩
    classify true [⟨s,.framed .mandatory .v a⟩,⟨s,.framed .optional .v a⟩] = none ∧
    classify false [] = some (.component empty) ∧ classify true [] = none ∧
    derive (some 4) .v h = some ⟨1,0,0⟩ ∧
    derive none .tv {h with valueBits := some 4, iei := some 0} = some ⟨1,4,0⟩ ∧
    derive none .tv {h with valueBits := some 4, iei := some 16} = none ∧
    derive none .tv h = none ∧ derive none .lv {h with iei := some 0} = none ∧
    derive none .lvE {h with lengthBits := some 8} = none ∧
    meet byte .octets a (capacity (geometry none .lv) 65535) = some ⟨.octets,1,255⟩ ∧
    meet byte .bits a 255 = none ∧ meet byte .octets {a with upper := some 0} 255 = none := by
  decide

end RolesV8
