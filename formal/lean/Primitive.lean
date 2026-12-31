import Wire

namespace Primitive
open PlacementProof Wire

/- A3-COMMON-002, Semantic Contracts 1.1 and 4.2. Absolute bit coordinates
   here are supplied by the parent. The recursive sum has no machine cap.
   A residue identity describes the raw digit selector only. -/
def be : List Bool → Nat
  | [] => 0
  | b :: bs => (if b then 2 ^ bs.length else 0) + be bs

theorem be_bound (xs : List Bool) : be xs < 2 ^ xs.length := by
  induction xs with
  | nil => decide
  | cons b bs ih =>
    rw [List.length_cons, Nat.pow_succ, be]
    split <;> omega

theorem be_injective {xs ys : List Bool} (size : xs.length = ys.length)
    (value : be xs = be ys) : xs = ys := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all
  | cons b bs ih =>
    cases ys with
    | nil => simp at size
    | cons c cs =>
      have eq : bs.length = cs.length := Nat.succ.inj size
      have hb := be_bound bs
      have hc := be_bound cs
      rw [eq] at hb
      rw [be, be, eq] at value
      have head : b = c := by
        cases b <;> cases c <;> simp at value ⊢ <;> omega
      subst c
      exact congrArg (List.cons b) (ih eq (Nat.add_left_cancel value))

theorem digits_size (w n : Nat) : (valueBitsMSB w n).length = w := by
  induction w with
  | zero => rfl
  | succ w ih => rw [valueBitsMSB, List.length_cons, ih]

theorem read_size (bits : List Bool) (p w : Nat) :
    (readBitsLoop bits p w).length = w := by
  induction w generalizing p with
  | zero => rfl
  | succ w ih => rw [readBitsLoop, List.length_cons, ih]

theorem split_residue (n m : Nat) :
    n % (m * 2) = m * (n / m % 2) + n % m := by
  have split := Nat.div_add_mod n m
  have high := Nat.div_add_mod (n / m) 2
  have full := Nat.div_add_mod n (m * 2)
  rw [← high, Nat.mul_add, ← Nat.mul_assoc, Nat.div_div_eq_div_mul] at split
  omega

theorem be_digits (w n : Nat) : be (valueBitsMSB w n) = n % (2 ^ w) := by
  induction w with
  | zero => exact (Nat.mod_one n).symm
  | succ w ih =>
    rw [valueBitsMSB, be, digits_size, ih, Nat.pow_succ, split_residue]
    have h := Nat.mod_lt (n / 2 ^ w) (by decide : 0 < 2)
    rcases (show n / 2 ^ w % 2 = 0 ∨ n / 2 ^ w % 2 = 1 by omega) with a | a <;>
      simp [a]

theorem digits_be (xs : List Bool) : valueBitsMSB xs.length (be xs) = xs :=
  be_injective (digits_size _ _) ((be_digits _ _).trans (Nat.mod_eq_of_lt (be_bound xs)))

theorem set_unchanged (bits : List Bool) (p : Nat) :
    setStreamBit bits p (getStreamBit bits p) = bits := by
  induction bits generalizing p with
  | nil => rfl
  | cons b bs ih =>
    cases p with
    | zero => rfl
    | succ p => exact congrArg (List.cons b) (ih p)

theorem same_slice (bits : List Bool) (p w n : Nat)
    (same : valueBitsMSB w n = readBitsLoop bits p w) :
    writeBitsLoop bits p w n = bits := by
  induction w generalizing p with
  | zero => rfl
  | succ w ih =>
    rw [valueBitsMSB, readBitsLoop] at same
    obtain ⟨head, tail⟩ := List.cons.inj same
    rw [writeBitsLoop, head, set_unchanged]
    exact ih (p+1) tail

def readUInt (bits : List Bool) (p w cap : Nat) : Option (Nat × Nat) :=
  (takeField bits p w cap).map fun pair => (be pair.1, pair.2)

theorem read_spec (bits : List Bool) (p w cap n q : Nat) :
    readUInt bits p w cap = some (n,q) ↔
      p+w ≤ cap ∧ p+w ≤ bits.length ∧ n = be (readBitsLoop bits p w) ∧ q = p+w := by
  cases ht : takeField bits p w cap with
  | none =>
    have bad : ¬(p+w ≤ cap ∧ p+w ≤ bits.length) := by
      rintro ⟨hc,hb⟩
      have good := (take_exact bits p w cap _ _).mpr ⟨hc,hb,rfl,rfl⟩
      rw [ht] at good
      contradiction
    simp [readUInt, ht]
    omega
  | some pair =>
    obtain ⟨xs,r⟩ := pair
    obtain ⟨hc,hb,rfl,rfl⟩ := (take_exact _ _ _ _ _ _).mp ht
    simp [readUInt, ht, hc, hb, eq_comm]

theorem write_spec {bits out : List Bool} {p w cap n q : Nat}
    (h : emit bits p w cap n = some (out,q)) :
    p+w ≤ cap ∧ p+w ≤ bits.length ∧ n < 2^w ∧ q = p+w ∧
    out.length = bits.length ∧ be (readBitsLoop out p w) = n ∧
    (∀ i, i < p ∨ q ≤ i → getStreamBit out i = getStreamBit bits i) := by
  have frame := fun i => outside_frame (i := i) h
  obtain ⟨hc,hb,hn,rfl,rfl⟩ := (emit_exact _ _ _ _ _ _ _).mp h
  refine ⟨hc,hb,hn,rfl,write_length _ _ _ _,?_,frame⟩
  rw [read_after_write_bits_loop _ _ _ _ hb, be_digits, Nat.mod_eq_of_lt hn]

theorem read_after_write {bits out : List Bool} {p w cap n q : Nat}
    (h : emit bits p w cap n = some (out,q)) :
    readUInt out p w cap = some (n,q) := by
  obtain ⟨hc,hb,_,hq,sz,hv,_⟩ := write_spec h
  exact (read_spec _ _ _ _ _ _).mpr ⟨hc,by rw [sz]; exact hb,hv.symm,hq⟩

theorem write_after_read {bits : List Bool} {p w cap n q : Nat}
    (h : readUInt bits p w cap = some (n,q)) :
    emit bits p w cap n = some (bits,q) := by
  obtain ⟨hc,hb,rfl,rfl⟩ := (read_spec _ _ _ _ _ _).mp h
  have fit := be_bound (readBitsLoop bits p w)
  have same := digits_be (readBitsLoop bits p w)
  rw [read_size] at fit same
  exact (emit_exact _ _ _ _ _ _ _).mpr ⟨hc,hb,fit,(same_slice _ _ _ _ same).symm,rfl⟩

/- The selected two's-complement format has w payload bits and a sign bit.
   No sign convention is derived from the host value type. -/
def asInt (w n : Nat) : Int :=
  if n < 2^w then (n : Int) else (n : Int) - 2 * (↑(2^w : Nat) : Int)

def asUInt (w : Nat) (x : Int) : Nat :=
  if x < 0 then (x + 2 * (↑(2^w : Nat) : Int)).toNat else x.toNat

def SignedRange (w : Nat) (x : Int) : Prop :=
  -(↑(2^w : Nat) : Int) ≤ x ∧ x < (↑(2^w : Nat) : Int)

theorem signed_decode (w n : Nat) (hn : n < 2^(w+1)) :
    SignedRange w (asInt w n) ∧ asUInt w (asInt w n) = n := by
  rw [Nat.pow_succ] at hn
  unfold SignedRange asUInt asInt
  by_cases h : n < 2 ^ w
  · simp only [if_pos h]
    split <;> omega
  · simp only [if_neg h]
    split <;> omega

theorem signed_encode (w : Nat) (x : Int) (hx : SignedRange w x) :
    asUInt w x < 2^(w+1) ∧ asInt w (asUInt w x) = x := by
  rw [Nat.pow_succ]
  unfold SignedRange at hx
  unfold asInt asUInt
  by_cases h : x < 0
  · simp only [if_pos h]
    split <;> omega
  · simp only [if_neg h]
    split <;> omega

theorem signed_controls :
    asInt 7 128 = -128 ∧ asUInt 7 (-1) = 255 ∧
    readUInt [true,false,true,true] 1 3 4 = some (3,4) ∧
    emit [false,false] 0 2 2 4 = none ∧
    readUInt [true,true] 0 3 4 = none := by decide

end Primitive
