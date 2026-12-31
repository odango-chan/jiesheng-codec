import Lean.Elab.Tactic.Omega

/- Extracted from odango-chan/nas-codec, formal/lean at e87ce8adf53550152b2f3858e69aecd599a373fd.
   Declaration bodies retained. Imports and audit commands are consolidated.
   Scope lookup is intentionally confined to a single explicit frame. -/
namespace PlacementProof

-- PlacementProof.lean (Git blob f6892724925f829ef4613d0d367542d8f19fdb60)
/-- A field occupies a half-open interval of segment-relative bits. -/
structure FieldRange where
  start : Nat
  width : Nat
  deriving DecidableEq, Repr

def owns (field : FieldRange) (bit : Nat) : Prop :=
  field.start ≤ bit ∧ bit < field.start + field.width

/-- Every bit below the segment length is covered by some declared field. -/
def Covers (fields : List FieldRange) (length : Nat) : Prop :=
  ∀ bit, bit < length → ∃ field, field ∈ fields ∧ owns field bit

/-- Distinct declared fields may not claim the same bit. -/
def PairwiseDisjoint (fields : List FieldRange) : Prop :=
  ∀ left, left ∈ fields →
    ∀ right, right ∈ fields →
      left ≠ right →
        ∀ bit, owns left bit → owns right bit → False

/--
If the declared ranges cover the segment and are pairwise disjoint,
every in-range bit has exactly one owner.
-/
theorem segment_has_unique_owner
    (fields : List FieldRange) (length : Nat)
    (hcover : Covers fields length)
    (hdisjoint : PairwiseDisjoint fields) :
    ∀ bit, bit < length →
      ∃ field, field ∈ fields ∧ owns field bit ∧
        ∀ other, other ∈ fields → owns other bit → other = field := by
  intro bit hbit
  obtain ⟨field, hmem, howns⟩ := hcover bit hbit
  refine ⟨field, hmem, howns, ?_⟩
  intro other hotherMem hotherOwns
  by_cases hEq : other = field
  · exact hEq
  · have hNe : field ≠ other := fun h => hEq h.symm
    exact False.elim (hdisjoint field hmem other hotherMem hNe bit howns hotherOwns)

/-- Checked field encoding rejects values that do not fit the declared width. -/
def encodeFieldChecked (width value : Nat) : Option (Fin (2 ^ width)) :=
  if h : value < 2 ^ width then
    some ⟨value, h⟩
  else
    none

/-- Every in-range value is accepted by checked field encoding. -/
theorem checked_field_encode_accepts_valid
    (width value : Nat) (hvalue : value < 2 ^ width) :
    encodeFieldChecked width value = some ⟨value, hvalue⟩ := by
  simp [encodeFieldChecked, hvalue]

/-- Every out-of-range value is rejected rather than silently truncated. -/
theorem checked_field_encode_rejects_invalid
    (width value : Nat) (hvalue : ¬ value < 2 ^ width) :
    encodeFieldChecked width value = none := by
  simp [encodeFieldChecked, hvalue]

/-- Decoding an accepted checked field returns the original value. -/
theorem checked_field_round_trip
    (width value : Nat) (hvalue : value < 2 ^ width) :
    (encodeFieldChecked width value).map Fin.val = some value := by
  simp [encodeFieldChecked, hvalue]

-- ScopeResolutionProof.lean (Git blob d8e09af0792541ddbbc8a016f1dcf4d110174d66)
structure Binding where
  name : Nat
  value : Nat

abbrev Scope := List Binding
abbrev ScopeStack := List Scope

/-- Result of resolving a name: absent, a unique value, or an ambiguous
same-scope duplicate. -/
inductive Resolution where
  | missing
  | found (value : Nat)
  | ambiguous

/-- Bindings in one lexical scope whose name matches the lookup key. -/
def scopeMatches (name : Nat) (scope : Scope) : List Binding :=
  scope.filter (fun binding => binding.name == name)

/-- Resolve a name within a single lexical scope. Zero matches are missing,
one match is found, and two or more matches are ambiguous. -/
def lookupInScope (name : Nat) (scope : Scope) : Resolution :=
  match scopeMatches name scope with
  | [] => Resolution.missing
  | [binding] => Resolution.found binding.value
  | _ => Resolution.ambiguous

theorem lookup_scope_missing
    (name : Nat) (scope : Scope)
    (h : scopeMatches name scope = []) :
    lookupInScope name scope = Resolution.missing := by
  simp [lookupInScope, h]

theorem lookup_scope_unique
    (name : Nat) (scope : Scope) (binding : Binding)
    (h : scopeMatches name scope = [binding]) :
    lookupInScope name scope = Resolution.found binding.value := by
  simp [lookupInScope, h]

theorem lookup_scope_ambiguous
    (name : Nat) (scope : Scope)
    (first second : Binding) (rest : List Binding)
    (h : scopeMatches name scope = first :: second :: rest) :
    lookupInScope name scope = Resolution.ambiguous := by
  simp [lookupInScope, h]

-- GoBitLoopProof.lean (Git blob 49006ea62caf35a7f2b4a5bbfb1b12301bd728e9)
/--
A Boolean bit stream uses the same coordinate convention as Go's
readBitsAt/writeBitsAt: index zero is the most-significant bit of octet zero.
This is the loop-level state model; the byte-to-bit interpretation is made
explicit by bitAtByte below.
-/
def getStreamBit : List Bool → Nat → Bool
  | [], _ => false
  | bit :: _, 0 => bit
  | _ :: rest, index + 1 => getStreamBit rest index

/-- Replace one bit at a stream-relative index; out-of-range writes are no-ops. -/
def setStreamBit : List Bool → Nat → Bool → List Bool
  | [], _ , _ => []
  | _ :: rest, 0, bit => bit :: rest
  | current :: rest, index + 1, bit =>
      current :: setStreamBit rest index bit

theorem set_stream_bit_preserves_length
    (bits : List Bool) (index : Nat) (value : Bool) :
    (setStreamBit bits index value).length = bits.length := by
  induction bits generalizing index with
  | nil => simp [setStreamBit]
  | cons head tail ih =>
      cases index with
      | zero => simp [setStreamBit]
      | succ index => simp [setStreamBit, ih]

theorem get_stream_bit_after_set_same
    (bits : List Bool) (index : Nat) (value : Bool)
    (hfit : index < bits.length) :
    getStreamBit (setStreamBit bits index value) index = value := by
  induction bits generalizing index with
  | nil => simp at hfit
  | cons head tail ih =>
      cases index with
      | zero => simp [getStreamBit, setStreamBit]
      | succ index =>
          simp only [getStreamBit, setStreamBit]
          exact ih index (by simp at hfit; omega)

theorem get_stream_bit_after_set_other
    (bits : List Bool) (written read : Nat) (value : Bool)
    (hne : written ≠ read) :
    getStreamBit (setStreamBit bits written value) read =
      getStreamBit bits read := by
  induction bits generalizing written read with
  | nil => simp [getStreamBit, setStreamBit]
  | cons head tail ih =>
      cases written with
      | zero =>
          cases read with
          | zero => exact False.elim (hne rfl)
          | succ read => rfl
      | succ written =>
          cases read with
          | zero => rfl
          | succ read =>
              simp only [getStreamBit, setStreamBit]
              apply ih
              omega

/--
The writer loop visits bits from left to right. At each iteration it selects
the next most-significant source bit and updates exactly one destination bit.
This mirrors the control/data flow of Go writeBitsAt.
-/
def writeBitsLoop (bits : List Bool) (start width value : Nat) : List Bool :=
  match width with
  | 0 => bits
  | width + 1 =>
      let sourceBit := (value / 2 ^ width) % 2 == 1
      writeBitsLoop (setStreamBit bits start sourceBit)
        (start + 1) width value

/-- The bit sequence selected from a natural value, in MSB-first order. -/
def valueBitsMSB (width value : Nat) : List Bool :=
  match width with
  | 0 => []
  | width + 1 =>
      ((value / 2 ^ width) % 2 == 1) :: valueBitsMSB width value

/-- The reader loop visits the same destination coordinates in MSB-first order. -/
def readBitsLoop (bits : List Bool) (start width : Nat) : List Bool :=
  match width with
  | 0 => []
  | width + 1 =>
      getStreamBit bits start :: readBitsLoop bits (start + 1) width

/-- Later writer iterations cannot modify a bit strictly before their cursor. -/
theorem write_bits_loop_preserves_before
    (bits : List Bool) (start width value index : Nat)
    (hbefore : index < start) :
    getStreamBit (writeBitsLoop bits start width value) index =
      getStreamBit bits index := by
  induction width generalizing bits start with
  | zero => simp [writeBitsLoop]
  | succ width ih =>
      simp only [writeBitsLoop]
      rw [ih (setStreamBit bits start
        ((value / 2 ^ width) % 2 == 1)) (start + 1) (by omega)]
      exact get_stream_bit_after_set_other bits start index _ (by omega)

/-- A writer iteration preserves every bit at or after the end of its range. -/
theorem write_bits_loop_preserves_after
    (bits : List Bool) (start width value index : Nat)
    (hafter : start + width ≤ index) :
    getStreamBit (writeBitsLoop bits start width value) index =
      getStreamBit bits index := by
  induction width generalizing bits start with
  | zero => simp [writeBitsLoop]
  | succ width ih =>
      simp only [writeBitsLoop]
      rw [ih (setStreamBit bits start
        ((value / 2 ^ width) % 2 == 1)) (start + 1) (by omega)]
      exact get_stream_bit_after_set_other bits start index _ (by omega)

/--
Algorithm-level refinement theorem: reading the exact bit range after the
imperative-style writer loop returns the MSB-first source bit sequence.
The theorem holds for arbitrary stream length, start offset, width and value.
-/
theorem read_after_write_bits_loop
    (bits : List Bool) (start width value : Nat)
    (hfit : start + width ≤ bits.length) :
    readBitsLoop (writeBitsLoop bits start width value) start width =
      valueBitsMSB width value := by
  induction width generalizing bits start with
  | zero => simp [readBitsLoop, valueBitsMSB]
  | succ width ih =>
      simp only [readBitsLoop, writeBitsLoop, valueBitsMSB]
      have htailFit : start + 1 + width ≤ bits.length := by omega
      have hfirst :
          getStreamBit
            (writeBitsLoop
              (setStreamBit bits start ((value / 2 ^ width) % 2 == 1))
              (start + 1) width value) start =
            ((value / 2 ^ width) % 2 == 1) := by
        rw [write_bits_loop_preserves_before
          (setStreamBit bits start ((value / 2 ^ width) % 2 == 1))
          (start + 1) width value start (by omega)]
        exact get_stream_bit_after_set_same bits start _ (by omega)
      rw [hfirst]
      have htailFit' :
          start + 1 + width ≤
            (setStreamBit bits start ((value / 2 ^ width) % 2 == 1)).length := by
        rw [set_stream_bit_preserves_length]
        exact htailFit
      rw [ih (setStreamBit bits start
        ((value / 2 ^ width) % 2 == 1)) (start + 1) htailFit']

/--
The writer leaves all bits outside its half-open destination interval unchanged.
This is the formal neighboring-field preservation property needed by shared
Placement buffers.
-/
theorem write_bits_loop_preserves_outside
    (bits : List Bool) (start width value index : Nat)
    (houtside : index < start ∨ start + width ≤ index) :
    getStreamBit (writeBitsLoop bits start width value) index =
      getStreamBit bits index := by
  cases houtside with
  | inl hbefore =>
      exact write_bits_loop_preserves_before bits start width value index hbefore
  | inr hafter =>
      exact write_bits_loop_preserves_after bits start width value index hafter

-- GoByteMaskProof.lean (Git blob 88ca5a964dbc62ff280ac1a688cf4da3a0c1672c)
/--
The mask used by Go writeBitsAt for a position counted from the most
significant bit of an octet: 1 << (7 - bitFromMSB).
The finite index makes the valid byte-position precondition explicit.
-/
def goByteMask (bitFromMSB : Fin 8) : BitVec 8 :=
  BitVec.ofNat 8 (2 ^ (7 - bitFromMSB.val))

/--
BitVec model of the exact Go byte update:
  if source bit is one: octet |= mask
  otherwise:            octet &^= mask
The Go mask's shift is represented by goByteMask.
-/
def goByteWriteBit
    (octet : BitVec 8) (bitFromMSB : Fin 8) (value : Bool) : BitVec 8 :=
  let mask := goByteMask bitFromMSB
  if value then octet ||| mask else octet &&& ~~~mask

/-- The Go byte mask update sets the selected MSB-relative bit to the source bit. -/
theorem go_byte_mask_sets_selected_bit
    (octet : BitVec 8) (bitFromMSB : Fin 8) (value : Bool) :
    (goByteWriteBit octet bitFromMSB value).getLsbD
        (7 - bitFromMSB.val) = value := by
  have hpos : 7 - bitFromMSB.val < 8 := by omega
  cases value <;>
    simp [goByteWriteBit, goByteMask, BitVec.getLsbD_ofNat,
      Nat.testBit_two_pow, hpos]

/--
The Go byte mask update preserves every non-selected bit in the same octet.
This is the single-octet counterpart of the stream-level neighboring-bit
invariant from Phase 2-A.
-/
theorem go_byte_mask_preserves_other_bits
    (octet : BitVec 8) (bitFromMSB otherFromMSB : Fin 8)
    (value : Bool) (hne : bitFromMSB ≠ otherFromMSB) :
    (goByteWriteBit octet bitFromMSB value).getLsbD
        (7 - otherFromMSB.val) =
      octet.getLsbD (7 - otherFromMSB.val) := by
  have hpos : 7 - otherFromMSB.val < 8 := by omega
  have hne' : 7 - bitFromMSB.val ≠ 7 - otherFromMSB.val := by omega
  have hmaskLsb :
      (goByteMask bitFromMSB).getLsbD (7 - otherFromMSB.val) = false := by
    change (BitVec.ofNat 8 (2 ^ (7 - bitFromMSB.val))).getLsbD
      (7 - otherFromMSB.val) = false
    rw [BitVec.getLsbD_ofNat]
    simp [Nat.testBit_two_pow, hpos, hne']
  have hmask :
      (goByteMask bitFromMSB)[7 - otherFromMSB.val] = false := by
    rw [← BitVec.getLsbD_eq_getElem hpos]
    exact hmaskLsb
  cases value <;> simp [goByteWriteBit, hmask, hpos]

end PlacementProof
