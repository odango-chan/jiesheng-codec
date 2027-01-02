import BitSlice

namespace ScalarOrder
open PlacementProof Primitive BitSlice Octets

/- A3-COMMON-002. Semantic Contracts §§1.1, 3.3 and 4.2.
   Encoding Rules fixes the two transformations on field-relative chunks.
   The absolute bit coordinate and surrounding octets never change order.
   The extra iteration handles a short final chunk, possibly empty. -/
def chunks : Nat → List Bool → List Bool
  | 0, xs => xs
  | k+1, xs => (xs.take 8).reverse ++ chunks k (xs.drop 8)

theorem size (k : Nat) (xs : List Bool) : (chunks k xs).length = xs.length := by
  induction k generalizing xs with
  | zero => rfl
  | succ k ih =>
    rw [chunks,List.length_append,List.length_reverse,ih,List.length_take,List.length_drop]
    omega

theorem empty (k : Nat) : chunks k [] = [] := by
  have h := size k []
  simpa using h

theorem short (k : Nat) (xs : List Bool) (h : xs.length ≤ 8) :
    chunks (k+1) xs = xs.reverse := by
  rw [chunks,List.take_of_length_le h,List.drop_eq_nil_of_le h,empty,List.append_nil]

theorem block (k : Nat) (front rest : List Bool) (h : front.length = 8) :
    chunks (k+1) (front ++ rest) = front.reverse ++ chunks k rest := by
  rw [chunks,← h]
  simp

theorem twice (k : Nat) (xs : List Bool) : chunks k (chunks k xs) = xs := by
  induction k generalizing xs with
  | zero => rfl
  | succ k ih =>
    by_cases h : xs.length ≤ 8
    · rw [short _ _ h, short _ _ (by rw [List.length_reverse]; exact h),List.reverse_reverse]
    · have len : (xs.take 8).reverse.length = 8 := by
        rw [List.length_reverse,List.length_take]
        omega
      rw [show chunks (k+1) xs = (xs.take 8).reverse ++ chunks k (xs.drop 8) from rfl,
        block _ _ _ len,List.reverse_reverse,ih,List.take_append_drop]

def flipChunks (xs : List Bool) := chunks (xs.length/8+1) xs

theorem flip_size (xs : List Bool) : (flipChunks xs).length = xs.length := size _ _

theorem flip_inverse (xs : List Bool) : flipChunks (flipChunks xs) = xs := by
  unfold flipChunks
  rw [size,twice]

theorem flip_front (front rest : List Bool) (h : front.length = 8) :
    flipChunks (front ++ rest) = front.reverse ++ flipChunks rest := by
  unfold flipChunks
  rw [List.length_append,h,show (8+rest.length)/8 = rest.length/8+1 by omega]
  exact block _ _ _ h

/- Reversing the complete bit stream after per-chunk reversal moves the
   first full octet to the end unchanged. Its inverse undoes these steps
   in reverse order. Only whole-octet words can select this format. -/
def little (xs : List Bool) := (flipChunks xs).reverse
def unlittle (xs : List Bool) := flipChunks xs.reverse

theorem little_front (front rest : List Bool) (h : front.length = 8) :
    little (front ++ rest) = little rest ++ front := by
  unfold little
  rw [flip_front _ _ h,List.reverse_append,List.reverse_reverse]

theorem little_inverse (xs : List Bool) :
    unlittle (little xs) = xs ∧ little (unlittle xs) = xs := by
  unfold little unlittle
  rw [List.reverse_reverse,flip_inverse,flip_inverse,List.reverse_reverse]
  exact ⟨rfl,rfl⟩

structure Order where
  littleEndian : Bool
  lsbFirst : Bool

def allowed (o : Order) (w : Nat) : Bool :=
  !o.littleEndian || decide (w % 8 = 0)

def transmit (o : Order) (xs : List Bool) :=
  let word := if o.littleEndian then little xs else xs
  if o.lsbFirst then flipChunks word else word

def receive (o : Order) (xs : List Bool) :=
  let word := if o.lsbFirst then flipChunks xs else xs
  if o.littleEndian then unlittle word else word

theorem transmit_size (o : Order) (xs : List Bool) : (transmit o xs).length = xs.length := by
  unfold transmit
  dsimp only
  (repeat' split) <;> simp [little,flip_size]

theorem receive_size (o : Order) (xs : List Bool) : (receive o xs).length = xs.length := by
  unfold receive
  dsimp only
  (repeat' split) <;> simp [unlittle,flip_size]

theorem inverse (o : Order) (xs : List Bool) :
    receive o (transmit o xs) = xs ∧ transmit o (receive o xs) = xs := by
  obtain ⟨a,b⟩ := o
  cases a <;> cases b <;>
    simp [receive,transmit,little,unlittle,flip_inverse]

def digits (o : Order) (w n : Nat) := transmit o (valueBitsMSB w n)
def number (o : Order) (xs : List Bool) := be (receive o xs)

theorem digits_width (o : Order) (w n : Nat) : (digits o w n).length = w :=
  (transmit_size _ _).trans (digits_size _ _)

theorem number_bound (o : Order) (xs : List Bool) : number o xs < 2^xs.length := by
  have fit := be_bound (receive o xs)
  rw [receive_size] at fit
  exact fit

theorem number_digits (o : Order) (w n : Nat) (h : n < 2^w) :
    number o (digits o w n) = n := by
  unfold number digits
  rw [(inverse _ _).1,be_digits,Nat.mod_eq_of_lt h]

theorem digits_number (o : Order) (xs : List Bool) :
    digits o xs.length (number o xs) = xs := by
  have bits := digits_be (receive o xs)
  rw [receive_size] at bits
  unfold digits number
  rw [bits,(inverse _ _).2]

def putWord (o : Order) (bs : Bytes) (p w cap n : Nat) : Option (Bytes × Nat) :=
  if allowed o w ∧ n < 2^w ∧ p ≤ cap ∧ w ≤ cap-p ∧ p ≤ bs.length*8 ∧ w ≤ bs.length*8-p
    then some (copy bs p (digits o w n),p+w)
    else none

def getWord (o : Order) (bs : Bytes) (p w cap : Nat) : Option (Nat × Nat) :=
  if allowed o w ∧ p ≤ cap ∧ w ≤ cap-p ∧ p ≤ bs.length*8 ∧ w ≤ bs.length*8-p
    then some (number o (slice bs p w),p+w)
    else none

theorem put_spec (o : Order) (bs out : Bytes) (p w cap n q : Nat) :
    putWord o bs p w cap n = some (out,q) ↔
      allowed o w = true ∧ n < 2^w ∧ p+w ≤ cap ∧ p+w ≤ bs.length*8 ∧ q = p+w ∧
        stream out = (stream bs).take p ++ (digits o w n ++ (stream bs).drop q) := by
  unfold putWord
  split
  · rename_i h
    have fit : p+w ≤ bs.length*8 := by omega
    have frame := copy_frame bs p (digits o w n) (by rw [digits_width]; exact fit)
    rw [digits_width] at frame
    constructor
    · intro ok
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj (Option.some.inj ok)
      exact ⟨h.1,h.2.1,by omega,fit,rfl,frame⟩
    · rintro ⟨_,_,_,_,rfl,e⟩
      rw [view_injective (frame.trans e.symm)]
  · rename_i no
    exact iff_of_false (by simp) (fun h => no ⟨h.1,h.2.1,by omega,by omega,by omega,by omega⟩)

theorem get_spec (o : Order) (bs : Bytes) (p w cap n q : Nat) :
    getWord o bs p w cap = some (n,q) ↔
      allowed o w = true ∧ p+w ≤ cap ∧ p+w ≤ bs.length*8 ∧ q = p+w ∧
        n = number o (slice bs p w) := by
  unfold getWord
  split
  · rename_i h
    constructor
    · intro ok
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj (Option.some.inj ok)
      exact ⟨h.1,by omega,by omega,rfl,rfl⟩
    · rintro ⟨_,_,_,rfl,rfl⟩
      rfl
  · rename_i no
    exact iff_of_false (by simp) (fun h => no ⟨h.1,by omega,by omega,by omega,by omega⟩)

theorem get_put {o : Order} {bs out : Bytes} {p w cap n q : Nat}
    (ok : putWord o bs p w cap n = some (out,q)) :
    getWord o out p w cap = some (n,q) := by
  obtain ⟨a,b,hc,hb,rfl,e⟩ := (put_spec _ _ _ _ _ _ _ _).mp ok
  have pre : ((stream bs).take p).length = p := by
    unfold stream
    rw [List.length_take,view_size]
    omega
  have eq := congrArg List.length e
  rw [view_size,List.length_append,List.length_append,pre,digits_width] at eq
  refine (get_spec _ _ _ _ _ _ _).mpr ⟨a,hc,by omega,rfl,?_⟩
  have drop : ∀ (xs ys : List Bool) (k : Nat), xs.length = k → (xs ++ ys).drop k = ys := by
    rintro xs ys _ rfl
    simp
  have take : ∀ (xs ys : List Bool) (k : Nat), xs.length = k → (xs ++ ys).take k = xs := by
    rintro xs ys _ rfl
    simp
  unfold slice
  rw [e,drop _ _ _ pre,take _ _ _ (digits_width _ _ _),number_digits _ _ _ b]

theorem put_get {o : Order} {bs : Bytes} {p w cap n q : Nat}
    (ok : getWord o bs p w cap = some (n,q)) :
    putWord o bs p w cap n = some (bs,q) := by
  obtain ⟨a,hc,hb,rfl,rfl⟩ := (get_spec _ _ _ _ _ _ _).mp ok
  have fit := number_bound o (slice bs p w)
  have eq := digits_number o (slice bs p w)
  rw [slice_size _ _ _ hb] at fit eq
  exact (put_spec _ _ _ _ _ _ _ _).mpr
    ⟨a,fit,hc,hb,rfl,by rw [eq]; exact split_span _ _ _⟩

theorem controls :
    putWord ⟨true,false⟩ [0#8,0#8] 0 16 16 0x1234 = some ([0x34#8,0x12#8],16) ∧
    getWord ⟨true,true⟩ [0x2c#8,0x48#8] 0 16 16 = some (0x1234,16) ∧
    getWord ⟨true,false⟩ [0#8,0#8] 0 11 16 = none ∧
    getWord ⟨false,true⟩ [0x80#8,0xC0#8] 0 11 16 = some (11,11) := by decide

end ScalarOrder
