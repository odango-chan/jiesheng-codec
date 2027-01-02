import Primitive

namespace Octets
open PlacementProof Wire Primitive

/- A3-COMMON-002 / 003. Retain the mathematical byte operations from
   odango-chan/nas-codec formal/lean at e87ce8adf53550152b2f3858e69aecd599a373fd.
   Restrict the extraction to the bounded octet view. Consolidate imports,
   remove redundant simplifications and use the common environment audit.
   No Go caller, shift-width convention or source-level behavior is assumed. -/

-- GoByteIndexProof.lean (Git blob 36b60073bae9719250347e3513dc18288988b37b)
/--
The exact byte and intra-byte coordinates used by the Go loop:
  octetIndex = i / 8
  bitFromMSB = i % 8
-/
def goOctetIndex (i : Nat) : Nat := i / 8
def goBitFromMSB (i : Nat) : Nat := i % 8

/-- Quotient/remainder reconstruct the original stream bit index. -/
theorem go_byte_coordinate_reconstruct (i : Nat) :
    i = 8 * goOctetIndex i + goBitFromMSB i := by
  simp [goOctetIndex, goBitFromMSB]
  omega

/-- The intra-octet coordinate is always a valid MSB-relative byte index. -/
theorem go_byte_coordinate_in_range (i : Nat) :
    goBitFromMSB i < 8 := by
  simp [goBitFromMSB]
  omega

/-- The selected octet exists whenever the stream bit lies inside the byte array. -/
theorem go_byte_coordinate_octet_in_range
    (i octetCount : Nat) (hfit : i < octetCount * 8) :
    goOctetIndex i < octetCount := by
  simp [goOctetIndex]
  omega

/--
The stream view of a byte slice. Each stream position selects byte i/8 and
the MSB-relative bit 7-(i%8), exactly as the Go read/write loops do.
The list model is bounded by the slice's actual octet count.
-/
def goByteArrayBits (octets : List (BitVec 8)) : List Bool :=
  (List.range (octets.length * 8)).map fun i =>
    (octets.getD (i / 8) 0#8).getLsbD (7 - i % 8)

/-- A bit lookup before the end of a list is unaffected by appending a suffix. -/
theorem get_stream_bit_append_left
    (xs ys : List Bool) (index : Nat) (hfit : index < xs.length) :
    getStreamBit (xs ++ ys) index = getStreamBit xs index := by
  induction xs generalizing index with
  | nil => simp at hfit
  | cons head tail ih =>
      cases index with
      | zero => rfl
      | succ index =>
          simp only [List.length_cons] at hfit
          simp only [getStreamBit, List.cons_append]
          exact ih index (by omega)

/-- The appended final element is found at the original list length. -/
theorem get_stream_bit_append_singleton
    (xs : List Bool) (value : Bool) :
    getStreamBit (xs ++ [value]) xs.length = value := by
  induction xs with
  | nil => rfl
  | cons head tail ih =>
      exact ih

/-- Indexing a mapped finite range returns the mapped value at that index. -/
theorem get_stream_bit_map_range
    (f : Nat → Bool) (count index : Nat) (hfit : index < count) :
    getStreamBit ((List.range count).map f) index = f index := by
  induction count generalizing index with
  | zero => omega
  | succ count ih =>
      rw [List.range_succ, List.map_append]
      have hlen : ((List.range count).map f).length = count := by simp
      by_cases hlt : index < count
      · rw [get_stream_bit_append_left _ _ _ (by omega)]
        exact ih index hlt
      · have heq : index = count := by omega
        subst index
        simpa [hlen] using
          get_stream_bit_append_singleton ((List.range count).map f) (f count)

/--
For every in-range stream bit, the byte-list stream view selects the exact
byte and MSB-relative bit given by Go's quotient/remainder coordinates.
-/
theorem go_byte_array_stream_bit
    (octets : List (BitVec 8)) (index : Nat)
    (hfit : index < octets.length * 8) :
    getStreamBit (goByteArrayBits octets) index =
      (octets.getD (goOctetIndex index) 0#8).getLsbD
        (7 - goBitFromMSB index) := by
  unfold goByteArrayBits
  have hmap := get_stream_bit_map_range
    (fun i => (octets.getD (i / 8) 0#8).getLsbD (7 - i % 8))
    (octets.length * 8) index hfit
  simpa [goOctetIndex, goBitFromMSB] using hmap

-- GoByteUpdateProof.lean (Git blob b7aab0fb313594488d77feb521a003a0358eac7c)
def goUpdateOctet (bs : List (BitVec 8)) (index : Nat)
    (pos : Fin 8) (value : Bool) : List (BitVec 8) :=
  match bs, index with
  | [], _ => []
  | b :: rest, 0 => goByteWriteBit b pos value :: rest
  | b :: rest, i + 1 => b :: goUpdateOctet rest i pos value

theorem go_update_octet_length (bs : List (BitVec 8)) (index : Nat)
    (pos : Fin 8) (value : Bool) :
    (goUpdateOctet bs index pos value).length = bs.length := by
  induction bs generalizing index with
  | nil => rfl
  | cons b rest ih =>
    cases index <;> simp [goUpdateOctet, ih]

theorem go_update_octet_selected (bs : List (BitVec 8)) (index : Nat)
    (pos : Fin 8) (value : Bool) (h : index < bs.length) :
    (goUpdateOctet bs index pos value).getD index 0#8 =
      goByteWriteBit (bs.getD index 0#8) pos value := by
  induction bs generalizing index with
  | nil => simp at h
  | cons b rest ih =>
    cases index with
    | zero => rfl
    | succ i =>
      exact ih i (by simp at h; omega)

theorem go_update_octet_other (bs : List (BitVec 8)) (index read : Nat)
    (pos : Fin 8) (value : Bool) (hne : index ≠ read) :
    (goUpdateOctet bs index pos value).getD read 0#8 =
      bs.getD read 0#8 := by
  induction bs generalizing index read with
  | nil => rfl
  | cons b rest ih =>
    cases index <;> cases read
    · exact False.elim (hne rfl)
    · rfl
    · rfl
    · exact ih _ _ (by omega)

theorem go_update_octet_selected_bit (bs : List (BitVec 8)) (index : Nat)
    (pos : Fin 8) (value : Bool) (h : index < bs.length) :
    ((goUpdateOctet bs index pos value).getD index 0#8).getLsbD
      (7 - pos.val) = value := by
  rw [go_update_octet_selected bs index pos value h]
  exact go_byte_mask_sets_selected_bit _ _ _

theorem go_update_octet_other_bit (bs : List (BitVec 8)) (index : Nat)
    (pos other : Fin 8) (value : Bool) (h : index < bs.length)
    (hne : pos ≠ other) :
    ((goUpdateOctet bs index pos value).getD index 0#8).getLsbD
      (7 - other.val) = (bs.getD index 0#8).getLsbD (7 - other.val) := by
  rw [go_update_octet_selected bs index pos value h]
  exact go_byte_mask_preserves_other_bits _ _ _ _ hne

-- GoByteLoopProof.lean (Git blob 8a953c93a1bde88826e005e3c2762eb3b782e178)
theorem getStreamBit_eq_getD (bits : List Bool) (i : Nat) :
    getStreamBit bits i = bits.getD i false := by
  induction bits generalizing i with
  | nil => simp [getStreamBit]
  | cons head tail ih =>
      cases i with
      | zero => rfl
      | succ i => simp [getStreamBit, ih]

theorem getStreamBit_eq_getElem (bits : List Bool) (i : Nat)
    (h : i < bits.length) :
    getStreamBit bits i = bits[i] := by
  rw [getStreamBit_eq_getD]
  simp [List.getD, h]

theorem go_byte_array_bits_update_octet
    (bs : List (BitVec 8)) (index : Nat) (pos : Fin 8) (value : Bool)
    (hindex : index < bs.length) :
    goByteArrayBits (goUpdateOctet bs index pos value) =
      setStreamBit (goByteArrayBits bs) (8 * index + pos.val) value := by
  let target := 8 * index + pos.val
  have hlen : (goByteArrayBits (goUpdateOctet bs index pos value)).length =
      (setStreamBit (goByteArrayBits bs) target value).length := by
    simp [goByteArrayBits, go_update_octet_length, set_stream_bit_preserves_length]
  apply List.ext_getElem hlen
  intro i hiUpdated hiSet
  rw [← getStreamBit_eq_getElem _ i hiUpdated,
      ← getStreamBit_eq_getElem _ i hiSet]
  have hiBits : i < bs.length * 8 := by
    simpa [goByteArrayBits, go_update_octet_length] using hiUpdated
  have hupdated := go_byte_array_stream_bit
    (goUpdateOctet bs index pos value) i (by
      simpa [goByteArrayBits, go_update_octet_length] using hiUpdated)
  rw [hupdated]
  by_cases hit : i = target
  · subst i
    have htarget : target < (goByteArrayBits bs).length := by
      simp [goByteArrayBits, target]
      omega
    rw [get_stream_bit_after_set_same _ _ _ htarget]
    have hidx : goOctetIndex target = index := by
      simp [goOctetIndex, target]
      omega
    have hbit : goBitFromMSB target = pos.val := by
      simp [goBitFromMSB, target]
    rw [hidx, hbit]
    have hsel := go_update_octet_selected_bit bs index pos value hindex
    exact hsel
  · rw [get_stream_bit_after_set_other _ _ _ _ (by omega)]
    rw [go_byte_array_stream_bit bs i hiBits]
    by_cases hsame : goOctetIndex i = index
    · let other : Fin 8 := ⟨goBitFromMSB i, go_byte_coordinate_in_range i⟩
      have hne : pos ≠ other := by
        intro heq
        have hpos : pos.val = goBitFromMSB i := by simpa [other] using congrArg Fin.val heq
        have htargetEq : target = i := by
          change 8 * index + pos.val = i
          rw [← hsame, hpos]
          exact (go_byte_coordinate_reconstruct i).symm
        exact hit htargetEq.symm
      have hother := go_update_octet_other_bit bs index pos other value hindex hne
      rw [hsame]
      exact hother
    · have hother := go_update_octet_other bs index (goOctetIndex i) pos value
        (by omega : index ≠ goOctetIndex i)
      rw [hother]

/-- The valid MSB-relative intra-octet position at a stream bit index. -/
def goBitPosition (i : Nat) : Fin 8 :=
  ⟨goBitFromMSB i, go_byte_coordinate_in_range i⟩

/-- The Go writeBitsAt loop over a list of octets, mirroring its index
arithmetic and byte-mask update. -/
def goWriteBitsOctets
    (octets : List (BitVec 8)) (start width value : Nat) : List (BitVec 8) :=
  match width with
  | 0 => octets
  | width + 1 =>
      goWriteBitsOctets
        (goUpdateOctet octets (goOctetIndex start) (goBitPosition start)
          ((value / 2 ^ width) % 2 == 1))
        (start + 1) width value

theorem go_write_bits_octets_length
    (octets : List (BitVec 8)) (start width value : Nat) :
    (goWriteBitsOctets octets start width value).length = octets.length := by
  induction width generalizing octets start with
  | zero => rfl
  | succ width ih =>
      simp [goWriteBitsOctets, go_update_octet_length, ih]

theorem go_write_bits_octets_stream
    (octets : List (BitVec 8)) (start width value : Nat)
    (hfit : start + width ≤ octets.length * 8) :
    goByteArrayBits (goWriteBitsOctets octets start width value) =
      writeBitsLoop (goByteArrayBits octets) start width value := by
  induction width generalizing octets start with
  | zero => simp [goWriteBitsOctets, writeBitsLoop]
  | succ width ih =>
      simp only [goWriteBitsOctets, writeBitsLoop]
      have hstart : start < octets.length * 8 := by omega
      have hidx : goOctetIndex start < octets.length :=
        go_byte_coordinate_octet_in_range start octets.length hstart
      have hupdBits :
          goByteArrayBits
            (goUpdateOctet octets (goOctetIndex start) (goBitPosition start)
              ((value / 2 ^ width) % 2 == 1)) =
          setStreamBit (goByteArrayBits octets) start
            ((value / 2 ^ width) % 2 == 1) := by
        rw [go_byte_array_bits_update_octet octets (goOctetIndex start)
          (goBitPosition start) ((value / 2 ^ width) % 2 == 1) hidx]
        have htarget : 8 * goOctetIndex start + (goBitPosition start).val = start := by
          simpa [goBitPosition] using (go_byte_coordinate_reconstruct start).symm
        rw [htarget]
      have hlenUpdated :
          (goUpdateOctet octets (goOctetIndex start) (goBitPosition start)
            ((value / 2 ^ width) % 2 == 1)).length =
            octets.length := go_update_octet_length _ _ _ _
      have hfitTail : start + 1 + width ≤
          (goUpdateOctet octets (goOctetIndex start) (goBitPosition start)
            ((value / 2 ^ width) % 2 == 1)).length * 8 := by
        rw [hlenUpdated]
        omega
      rw [ih (goUpdateOctet octets (goOctetIndex start) (goBitPosition start)
        ((value / 2 ^ width) % 2 == 1))
        (start + 1) hfitTail]
      rw [hupdBits]

theorem go_read_after_write_bits_octets_stream
    (octets : List (BitVec 8)) (start width value : Nat)
    (hfit : start + width ≤ octets.length * 8) :
    readBitsLoop
        (goByteArrayBits (goWriteBitsOctets octets start width value)) start width =
      valueBitsMSB width value := by
  rw [go_write_bits_octets_stream octets start width value hfit]
  have hfitBits : start + width ≤ (goByteArrayBits octets).length := by
    simpa [goByteArrayBits] using hfit
  exact read_after_write_bits_loop (goByteArrayBits octets) start width value hfitBits

theorem go_write_bits_octets_preserves_outside
    (octets : List (BitVec 8)) (start width value index : Nat)
    (hfit : start + width ≤ octets.length * 8)
    (houtside : index < start ∨ start + width ≤ index) :
    getStreamBit
        (goByteArrayBits (goWriteBitsOctets octets start width value)) index =
      getStreamBit (goByteArrayBits octets) index := by
  rw [go_write_bits_octets_stream octets start width value hfit]
  exact write_bits_loop_preserves_outside
    (goByteArrayBits octets) start width value index houtside

/-- One direct byte-indexed read, using the same quotient/remainder coordinates
as Go readBitsAt. -/
def goReadBitAtOctets (octets : List (BitVec 8)) (i : Nat) : Bool :=
  (octets.getD (goOctetIndex i) 0#8).getLsbD (7 - goBitFromMSB i)

/-- The direct byte-indexed read loop over width bits. -/
def goReadBitsOctets
    (octets : List (BitVec 8)) (start width : Nat) : List Bool :=
  match width with
  | 0 => []
  | width + 1 =>
      goReadBitAtOctets octets start ::
        goReadBitsOctets octets (start + 1) width

theorem go_read_bit_at_octets_eq_stream
    (octets : List (BitVec 8)) (i : Nat)
    (hfit : i < octets.length * 8) :
    goReadBitAtOctets octets i = getStreamBit (goByteArrayBits octets) i := by
  exact (go_byte_array_stream_bit octets i hfit).symm

theorem go_read_bits_octets_eq_readBitsLoop
    (octets : List (BitVec 8)) (start width : Nat)
    (hfit : start + width ≤ octets.length * 8) :
    goReadBitsOctets octets start width =
      readBitsLoop (goByteArrayBits octets) start width := by
  induction width generalizing start with
  | zero => rfl
  | succ width ih =>
      simp only [goReadBitsOctets, readBitsLoop]
      have hstart : start < octets.length * 8 := by omega
      rw [go_read_bit_at_octets_eq_stream octets start hstart]
      rw [ih (start + 1) (by omega)]

theorem go_read_after_write_bits_octets
    (octets : List (BitVec 8)) (start width value : Nat)
    (hfit : start + width ≤ octets.length * 8) :
    goReadBitsOctets (goWriteBitsOctets octets start width value) start width =
      valueBitsMSB width value := by
  have hlen := go_write_bits_octets_length octets start width value
  have hfitUpdated : start + width ≤
      (goWriteBitsOctets octets start width value).length * 8 := by
    rw [hlen]
    exact hfit
  rw [go_read_bits_octets_eq_readBitsLoop _ _ _ hfitUpdated]
  exact go_read_after_write_bits_octets_stream octets start width value hfit

theorem go_read_bit_at_octets_outside_after_write
    (octets : List (BitVec 8)) (start width value index : Nat)
    (hfit : start + width ≤ octets.length * 8)
    (hindex : index < octets.length * 8)
    (houtside : index < start ∨ start + width ≤ index) :
    goReadBitAtOctets (goWriteBitsOctets octets start width value) index =
      goReadBitAtOctets octets index := by
  have hlen := go_write_bits_octets_length octets start width value
  have hindexUpdated : index <
      (goWriteBitsOctets octets start width value).length * 8 := by
    rw [hlen]
    exact hindex
  rw [go_read_bit_at_octets_eq_stream _ _ hindexUpdated]
  rw [go_write_bits_octets_preserves_outside octets start width value index hfit houtside]
  rw [← go_read_bit_at_octets_eq_stream octets index hindex]

/- Semantic Contracts §§1.1 and 4.2. The bit view loses no information,
   even at an unaligned field crossing an octet boundary. -/
abbrev Bytes := List (BitVec 8)

theorem view_size (bs : Bytes) : (goByteArrayBits bs).length = bs.length * 8 := by
  simp [goByteArrayBits]

theorem view_injective {xs ys : Bytes} (h : goByteArrayBits xs = goByteArrayBits ys) :
    xs = ys := by
  have len := congrArg List.length h
  rw [view_size, view_size] at len
  apply List.ext_getElem (by omega : xs.length = ys.length)
  intro i hi hj
  apply BitVec.eq_of_getLsbD_eq_iff.mpr
  intro j hbit
  let p := 8*i + (7-j)
  have bit := congrArg (fun bits => getStreamBit bits p) h
  change getStreamBit (goByteArrayBits xs) p = getStreamBit (goByteArrayBits ys) p at bit
  rw [go_byte_array_stream_bit xs p (by omega), go_byte_array_stream_bit ys p (by omega)] at bit
  have idx : goOctetIndex p = i := by unfold goOctetIndex; omega
  have off : 7 - goBitFromMSB p = j := by unfold goBitFromMSB; omega
  rw [idx, off] at bit
  simpa [List.getD, hi, hj] using bit

def put (bs : Bytes) (p w cap n : Nat) : Option (Bytes × Nat) :=
  if p ≤ cap ∧ w ≤ cap-p ∧ p ≤ bs.length*8 ∧ w ≤ bs.length*8-p ∧ n < 2^w
    then some (goWriteBitsOctets bs p w n,p+w) else none

def get (bs : Bytes) (p w cap : Nat) : Option (Nat × Nat) :=
  if p ≤ cap ∧ w ≤ cap-p ∧ p ≤ bs.length*8 ∧ w ≤ bs.length*8-p
    then some (be (goReadBitsOctets bs p w),p+w) else none

theorem put_agrees (bs out : Bytes) (p w cap n q : Nat) :
    put bs p w cap n = some (out,q) ↔
      emit (goByteArrayBits bs) p w cap n = some (goByteArrayBits out,q) := by
  rw [emit_exact, view_size]
  unfold put
  split
  · rename_i h
    have hc : p+w ≤ cap := by omega
    have hb : p+w ≤ bs.length*8 := by omega
    have hn : n < 2^w := h.2.2.2.2
    rw [← go_write_bits_octets_stream _ _ _ _ hb]
    simp only [Option.some.injEq, Prod.mk.injEq]
    constructor
    · rintro ⟨rfl,rfl⟩
      exact ⟨hc,hb,hn,rfl,rfl⟩
    · rintro ⟨_,_,_,view,rfl⟩
      exact ⟨view_injective view.symm,rfl⟩
  · simp
    omega

theorem get_agrees (bs : Bytes) (p w cap n q : Nat) :
    get bs p w cap = some (n,q) ↔
      readUInt (goByteArrayBits bs) p w cap = some (n,q) := by
  rw [read_spec, view_size]
  unfold get
  split
  · have hc : p+w ≤ cap := by omega
    have hb : p+w ≤ bs.length*8 := by omega
    rw [go_read_bits_octets_eq_readBitsLoop _ _ _ hb]
    simp [hc,hb,eq_comm]
  · simp
    omega

theorem get_put {bs out : Bytes} {p w cap n q : Nat}
    (h : put bs p w cap n = some (out,q)) : get out p w cap = some (n,q) :=
  (get_agrees _ _ _ _ _ _).mpr (read_after_write ((put_agrees _ _ _ _ _ _ _).mp h))

theorem put_get {bs : Bytes} {p w cap n q : Nat}
    (h : get bs p w cap = some (n,q)) : put bs p w cap n = some (bs,q) :=
  (put_agrees _ _ _ _ _ _ _).mpr (write_after_read ((get_agrees _ _ _ _ _ _).mp h))

theorem unaligned_controls :
    put [0#8,0#8] 6 5 16 27 = some ([3#8,96#8],11) ∧
    get [3#8,96#8] 6 5 16 = some (27,11) ∧
    get [3#8,96#8] 6 5 10 = none ∧
    put [0#8] 6 5 16 27 = none := by decide

end Octets
