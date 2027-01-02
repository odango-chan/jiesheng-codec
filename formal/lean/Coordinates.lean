import Wire

namespace Coordinates
open Wire

/- A3-COMMON-002. At a fixed source revision the caller supplies the
   resolved region and field identities. Offsets from distinct frames
   cannot be added or consumed as one another without conversion. -/
inductive FrameId (Region Field : Type) where
  | absolute
  | parent (id : Region)
  | localField (id : Field)

variable {Region Field : Type}

structure Frame (Region Field : Type) where
  id : FrameId Region Field
  origin : Nat
  extent : Nat
  live : Bool
  rooted : id = .absolute → origin = 0

structure Offset (f : Frame Region Field) where
  bits : Nat

def toAbs (f : Frame Region Field) (d : Offset f) : Option Nat :=
  if f.live ∧ d.bits ≤ f.extent then some (f.origin + d.bits) else none

def fromAbs (f : Frame Region Field) (p : Nat) : Option (Offset f) :=
  if f.live ∧ f.origin ≤ p ∧ p-f.origin ≤ f.extent then some ⟨p-f.origin⟩ else none

theorem to_spec (f : Frame Region Field) (d : Offset f) (p : Nat) :
    toAbs f d = some p ↔ f.live = true ∧ d.bits ≤ f.extent ∧ p = f.origin + d.bits := by
  unfold toAbs
  split
  · rename_i h
    simp [h.1,h.2,eq_comm]
  · rename_i h
    exact iff_of_false (by simp) (fun hs => h ⟨hs.1,hs.2.1⟩)

theorem from_spec (f : Frame Region Field) (d : Offset f) (p : Nat) :
    fromAbs f p = some d ↔
      f.live = true ∧ f.origin ≤ p ∧ p ≤ f.origin + f.extent ∧ d.bits = p - f.origin := by
  cases d
  unfold fromAbs
  split
  · rename_i h
    simp [h.1,h.2.1,show p ≤ f.origin + f.extent by omega,eq_comm]
  · rename_i h
    exact iff_of_false (by simp) (fun hs => h ⟨hs.1,hs.2.1,by omega⟩)

theorem inverse (f : Frame Region Field) (d : Offset f) (p : Nat) :
    toAbs f d = some p ↔ fromAbs f p = some d := by
  rw [to_spec, from_spec]
  constructor <;> intro h <;> exact ⟨h.1, by omega⟩

def shift (f : Frame Region Field) (d : Offset f) (w : Nat) : Option (Offset f) :=
  if f.live then (advance d.bits w f.extent).map Offset.mk else none

theorem shift_spec (f : Frame Region Field) (d e : Offset f) (w : Nat) :
    shift f d w = some e ↔
      f.live = true ∧ d.bits+w ≤ f.extent ∧ e.bits = d.bits+w := by
  cases e with
  | mk q =>
    cases hl : f.live
    · simp [shift, hl]
    · have aux : (advance d.bits w f.extent).map (@Offset.mk _ _ f) = some ⟨q⟩ ↔
          advance d.bits w f.extent = some q := by
        cases advance d.bits w f.extent <;> simp
      simpa [shift,hl] using aux.trans (advance_exact _ _ _ _)

theorem shift_preserves {f : Frame Region Field} {d e : Offset f} {w p : Nat}
    (start : toAbs f d = some p) (step : shift f d w = some e) :
    toAbs f e = some (p+w) ∧ f.origin ≤ p ∧ p+w ≤ f.origin + f.extent := by
  rw [to_spec] at start ⊢
  rw [shift_spec] at step
  exact ⟨⟨start.1, by omega, by omega⟩,by omega,by omega⟩

inductive UnitTag where
  | bit
  | octet

def convert (maxBits : Nat) (u : UnitTag) (n : Nat) : Option Nat :=
  match u with
  | .bit => if n ≤ maxBits then some n else none
  | .octet => if n ≤ maxBits / 8 then some (8*n) else none

theorem convert_octets (maxBits n p : Nat) :
    convert maxBits .octet n = some p ↔
      p = 8*n ∧ p ≤ maxBits ∧ p % 8 = 0 ∧ p / 8 = n := by
  simp only [convert]
  split <;> simp <;> omega

theorem aligned_iff (maxBits p : Nat) :
    (∃ n, convert maxBits .octet n = some p) ↔ p ≤ maxBits ∧ p % 8 = 0 := by
  constructor
  · rintro ⟨n,h⟩
    rw [convert_octets] at h
    exact ⟨h.2.1,h.2.2.1⟩
  · intro h
    exact ⟨p/8,(convert_octets _ _ _).mpr ⟨by omega,h.1,h.2,rfl⟩⟩

end Coordinates
