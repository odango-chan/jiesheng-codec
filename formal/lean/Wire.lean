import NasReuse

namespace Wire
open PlacementProof

/- A3-COMMON-002. The caller supplies a representable cap and an active
   cursor. Use subtraction before addition. All coordinates count bits. -/
def advance (p w cap : Nat) : Option Nat :=
  if p ≤ cap ∧ w ≤ cap - p then some (p + w) else none

theorem advance_exact (p w cap q : Nat) :
    advance p w cap = some q ↔ p + w ≤ cap ∧ q = p + w := by
  unfold advance
  split <;> simp <;> omega

theorem advance_fails (p w cap : Nat) :
    advance p w cap = none ↔ cap < p + w := by
  unfold advance
  split <;> simp <;> omega

def emit (bits : List Bool) (p w cap v : Nat) : Option (List Bool × Nat) := do
  let q ← advance p w (min cap bits.length)
  let x ← encodeFieldChecked w v
  return (writeBitsLoop bits p w x.val, q)

def takeField (bits : List Bool) (p w cap : Nat) : Option (List Bool × Nat) := do
  let q ← advance p w (min cap bits.length)
  return (readBitsLoop bits p w, q)

theorem emit_exact (bits : List Bool) (p w cap v : Nat) (out : List Bool) (q : Nat) :
    emit bits p w cap v = some (out,q) ↔
      p + w ≤ cap ∧ p + w ≤ bits.length ∧ v < 2^w ∧
      out = writeBitsLoop bits p w v ∧ q = p + w := by
  by_cases h : p + w ≤ min cap bits.length
  · have e := (advance_exact p w _ (p+w)).mpr ⟨h,rfl⟩
    have hc : p + w ≤ cap := by omega
    have hb : p + w ≤ bits.length := by omega
    by_cases hv : v < 2^w
    · simp [emit, e, checked_field_encode_accepts_valid w v hv, hv, hc, hb, eq_comm]
    · simp [emit, e, checked_field_encode_rejects_invalid w v hv, hv]
  · have e := (advance_fails p w (min cap bits.length)).mpr (by omega)
    simp [emit, e]
    omega

theorem take_exact (bits : List Bool) (p w cap : Nat) (out : List Bool) (q : Nat) :
    takeField bits p w cap = some (out,q) ↔
      p + w ≤ cap ∧ p + w ≤ bits.length ∧ out = readBitsLoop bits p w ∧ q = p+w := by
  by_cases h : p + w ≤ min cap bits.length
  · have e := (advance_exact p w _ (p+w)).mpr ⟨h,rfl⟩
    have hc : p + w ≤ cap := by omega
    have hb : p + w ≤ bits.length := by omega
    simp [takeField, e, hc, hb, eq_comm]
  · have e := (advance_fails p w (min cap bits.length)).mpr (by omega)
    simp [takeField, e]
    omega

theorem write_length (bits : List Bool) (p w v : Nat) :
    (writeBitsLoop bits p w v).length = bits.length := by
  induction w generalizing bits p with
  | zero => rfl
  | succ w ih => simp only [writeBitsLoop, ih, set_stream_bit_preserves_length]

theorem read_written {bits out : List Bool} {p w cap v q : Nat}
    (h : emit bits p w cap v = some (out,q)) :
    takeField out p w cap = some (valueBitsMSB w v, q) := by
  obtain ⟨hc,hb,_,rfl,rfl⟩ := (emit_exact _ _ _ _ _ _ _).mp h
  apply (take_exact _ _ _ _ _ _).mpr
  exact ⟨hc, by rw [write_length]; exact hb, (read_after_write_bits_loop _ _ _ _ hb).symm, rfl⟩

/- A3-COMMON-003. Range identity is valid only after rejecting duplicate
   ranges. A disjoint write cannot affect an unowned bit in another frame. -/
theorem outside_frame {bits out : List Bool} {p w cap v q i : Nat}
    (h : emit bits p w cap v = some (out,q)) (other : i < p ∨ q ≤ i) :
    getStreamBit out i = getStreamBit bits i := by
  obtain ⟨_,_,_,rfl,rfl⟩ := (emit_exact _ _ _ _ _ _ _).mp h
  exact write_bits_loop_preserves_outside _ _ _ _ _ other

theorem octet_owner (fs : List FieldRange) (cover : Covers fs 8)
    (disjoint : PairwiseDisjoint fs) (i j : Fin 8) (diff : i ≠ j)
    (b : BitVec 8) (x : Bool) :
    (∃ f, f ∈ fs ∧ owns f i.val ∧ ∀ g, g ∈ fs → owns g i.val → g = f) ∧
    (goByteWriteBit b i x).getLsbD (7-i.val) = x ∧
    (goByteWriteBit b i x).getLsbD (7-j.val) = b.getLsbD (7-j.val) :=
  ⟨segment_has_unique_owner fs 8 cover disjoint i.val i.isLt,
   go_byte_mask_sets_selected_bit b i x, go_byte_mask_preserves_other_bits b i j x diff⟩

/- C1 adjacent 3 + 5 bits. Check the actual wire in both directions. -/
theorem shared_octet_controls :
    let blank := List.replicate 8 false
    let packed := [true,false,true,false,false,false,true,true]
    (do
      let (after, p) ← emit blank 0 3 8 5
      emit after p 5 8 3) = some (packed,8) ∧
    takeField packed 0 3 8 = some ([true,false,true],3) ∧
    takeField packed 3 5 8 = some ([false,false,false,true,true],8) ∧
    emit blank 0 3 8 8 = none ∧ takeField packed 3 5 7 = none := by decide

end Wire
