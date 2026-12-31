import BitSlice

namespace ByteSpan
open BitSlice PlacementProof Wire Octets

/- A3-COMMON-002 and A3-COMMON-010. Copy-preserve at an independently
   established length, including unaligned placement. No exposure right
   or replay obligation is inferred for a discarded field. -/
theorem shift_read (b : Bool) (bs : List Bool) (p n : Nat) :
    readBitsLoop (b :: bs) (p+1) n = readBitsLoop bs p n := by
  induction n generalizing p with
  | zero => rfl
  | succ n ih => rw [readBitsLoop,readBitsLoop,getStreamBit,ih]

theorem full_read (bs : List Bool) :
    readBitsLoop bs 0 bs.length = bs := by
  induction bs with
  | nil => rfl
  | cons b bs ih =>
    rw [List.length_cons,readBitsLoop,shift_read,ih,getStreamBit]

theorem saved_slice (bs : Bytes) (p n : Nat) (fit : p+n ≤ bs.length*8) :
    slice bs p n = readBitsLoop (stream bs) p n := by
  let xs := stream bs
  have bound : p+n ≤ xs.length := by
    unfold xs stream
    rwa [view_size]
  have whole : takeField xs 0 xs.length xs.length = some (xs,xs.length) := by
    apply (take_exact _ _ _ _ _ _).mpr
    exact ⟨by omega,by omega,(full_read xs).symm,by omega⟩
  have bridge := Atomic.saved_exact whole p n
  rw [if_pos bound,Nat.zero_add] at bridge
  unfold Atomic.view at bridge
  rw [if_pos (by omega)] at bridge
  exact Option.some.inj bridge

theorem fits (bs : Bytes) (p k cap : Nat) :
    (p ≤ cap ∧ k ≤ (cap-p)/8 ∧ p ≤ bs.length*8 ∧ k ≤ (bs.length*8-p)/8) ↔
      p+8*k ≤ cap ∧ p+8*k ≤ bs.length*8 := by omega

theorem full_octets (k : Nat) (xs : Bytes) :
    Valid (8*k) ⟨8*k,xs⟩ ↔ xs.length = k := by
  have countEq : count (8*k) = k := by unfold count; split <;> omega
  constructor
  · intro h
    exact h.2.1.trans countEq
  · intro h
    refine ⟨rfl,h.trans countEq.symm,?_⟩
    have lowEq : low (8*k) = 0 := ((storage _).2.2).mpr (by omega)
    have len : (stream xs).length = 8*k := (view_size xs).trans (by omega)
    change (stream xs).drop (8*k) = _
    rw [lowEq,← len]
    simp

theorem full_payload (k : Nat) (xs : Bytes) (h : xs.length = k) :
    (stream xs).take (8*k) = stream xs := by
  have len : (stream xs).length = 8*k := (view_size xs).trans (by omega)
  rw [← len]
  simp

theorem preserved (bs xs : Bytes) (p k cap q : Nat) :
    decode bs p (8*k) cap = some (⟨8*k,xs⟩,q) ↔
      p+8*k ≤ cap ∧ p+8*k ≤ bs.length*8 ∧ q = p+8*k ∧
      xs.length = k ∧ stream xs = readBitsLoop (stream bs) p (8*k) := by
  rw [decoded,full_octets]
  constructor
  · rintro ⟨hc,hb,hq,len,h⟩
    exact ⟨hc,hb,hq,len,(full_payload _ _ len).symm.trans (h.trans (saved_slice _ _ _ hb))⟩
  · rintro ⟨hc,hb,hq,len,h⟩
    exact ⟨hc,hb,hq,len,(full_payload _ _ len).trans (h.trans (saved_slice _ _ _ hb).symm)⟩

theorem transmitted (bs out xs : Bytes) (p k cap q : Nat) :
    encode bs p (8*k) cap ⟨8*k,xs⟩ = some (out,q) ↔
      p+8*k ≤ cap ∧ p+8*k ≤ bs.length*8 ∧ q = p+8*k ∧ xs.length = k ∧
      stream out = (stream bs).take p ++ (stream xs ++ (stream bs).drop q) := by
  rw [encoded,full_octets]
  constructor
  · rintro ⟨hc,hb,hq,len,h⟩
    refine ⟨hc,hb,hq,len,?_⟩
    rw [← full_payload k xs len]
    exact h
  · rintro ⟨hc,hb,hq,len,h⟩
    refine ⟨hc,hb,hq,len,?_⟩
    change stream out = _ ++ ((stream xs).take (8*k) ++ _)
    rw [full_payload k xs len]
    exact h

theorem controls :
    decode [0#8,1#8,0#8] 1 16 17 = some (⟨16,[0#8,2#8]⟩,17) ∧
    encode [0#8,0#8,0#8] 1 16 17 ⟨16,[2#8]⟩ = none ∧
    encode [0#8] 3 0 8 ⟨0,[]⟩ = some ([0#8],3) := by decide

end ByteSpan
