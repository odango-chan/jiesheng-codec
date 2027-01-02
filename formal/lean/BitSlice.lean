import Octets
import Atomic

namespace BitSlice
open PlacementProof Octets

/- A3-COMMON-002. Semantic Contracts §§4.2.1 and 4.10.
   The parent supplies a checked absolute start, exclusive limit and an
   exact logical extent. These are pure content operations after admission.
   No conversion of the logical value to a scalar is involved. -/
abbrev stream := goByteArrayBits

def count (n : Nat) : Nat := n / 8 + (if n % 8 = 0 then 0 else 1)
def low (n : Nat) := count n * 8 - n

theorem storage (n : Nat) :
    n + low n = count n * 8 ∧ low n < 8 ∧ (low n = 0 ↔ n % 8 = 0) := by
  unfold low count
  split <;> omega

def copy (dst : Bytes) (p : Nat) : List Bool → Bytes
  | [] => dst
  | b :: bs =>
    copy (goUpdateOctet dst (goOctetIndex p) (goBitPosition p) b) (p+1) bs

theorem copy_size (dst : Bytes) (p : Nat) (xs : List Bool) :
    (copy dst p xs).length = dst.length := by
  induction xs generalizing dst p with
  | nil => rfl
  | cons b bs ih => rw [copy,ih,go_update_octet_length]

theorem set_at (pre post : List Bool) (b c : Bool) :
    setStreamBit (pre ++ c :: post) pre.length b = pre ++ b :: post := by
  induction pre with
  | nil => rfl
  | cons a rest ih => exact congrArg (List.cons a) ih

theorem replace_span (xs pre old post : List Bool) (dst : Bytes)
    (buf : stream dst = pre ++ (old ++ post)) (size : old.length = xs.length) :
    stream (copy dst pre.length xs) = pre ++ (xs ++ post) := by
  induction xs generalizing dst pre old with
  | nil =>
    have empty : old = [] := by simpa using size
    subst old
    exact buf
  | cons b bs ih =>
    cases old with
    | nil => contradiction
    | cons c cs =>
      let dst' := goUpdateOctet dst (goOctetIndex pre.length) (goBitPosition pre.length) b
      have len := congrArg List.length buf
      rw [view_size, List.length_append, List.length_append, List.length_cons] at len
      have idx := go_byte_coordinate_octet_in_range pre.length dst.length (by omega)
      have next : stream dst' = (pre ++ [b]) ++ (cs ++ post) := by
        have pos : 8 * goOctetIndex pre.length + (goBitPosition pre.length).val =
            pre.length := (go_byte_coordinate_reconstruct _).symm
        unfold stream at buf
        unfold stream dst'
        rw [go_byte_array_bits_update_octet _ _ _ _ idx,pos,buf,List.cons_append,set_at]
        simp
      have recStep := ih (pre ++ [b]) cs dst' next (Nat.succ.inj size)
      rw [copy]
      simpa [dst'] using recStep

def slice (bs : Bytes) (p n : Nat) := ((stream bs).drop p).take n

theorem slice_size (bs : Bytes) (p n : Nat) (fit : p+n ≤ bs.length*8) :
    (slice bs p n).length = n := by
  unfold slice stream
  rw [List.length_take,List.length_drop,view_size]
  omega

theorem split_span (bs : Bytes) (p n : Nat) :
    stream bs = (stream bs).take p ++ (slice bs p n ++ (stream bs).drop (p+n)) := by
  unfold slice
  rw [← List.drop_drop,List.take_append_drop,List.take_append_drop]

theorem copy_frame (bs : Bytes) (p : Nat) (xs : List Bool)
    (fit : p + xs.length ≤ bs.length*8) :
    stream (copy bs p xs) =
      (stream bs).take p ++ (xs ++ (stream bs).drop (p + xs.length)) := by
  have r := replace_span xs _ _ _ bs (split_span bs p xs.length) (slice_size _ _ _ fit)
  have size : ((stream bs).take p).length = p := by
    unfold stream
    rw [List.length_take,view_size]
    omega
  rw [size] at r
  exact r

theorem blank_view (k : Nat) :
    stream (List.replicate k 0#8) = List.replicate (k*8) false := by
  unfold stream
  apply List.ext_getElem (by rw [view_size,List.length_replicate,List.length_replicate])
  intro i hi hj
  rw [← getStreamBit_eq_getElem _ i hi]
  rw [view_size,List.length_replicate] at hi
  have idx := go_byte_coordinate_octet_in_range i k hi
  rw [go_byte_array_stream_bit _ _ (by simpa using hi)]
  simp [List.getD,idx]

structure Bits where
  logical : Nat
  data : Bytes
  deriving DecidableEq

def pack (xs : List Bool) : Bits :=
  ⟨xs.length, copy (List.replicate (count xs.length) 0#8) 0 xs⟩

theorem packed (xs : List Bool) :
    (pack xs).logical = xs.length ∧ (pack xs).data.length = count xs.length ∧
      stream (pack xs).data = xs ++ List.replicate (low xs.length) false := by
  refine ⟨rfl, ?_, ?_⟩
  · simp [pack,copy_size]
  · have z := blank_view (count xs.length)
    rw [← (storage xs.length).1,← List.replicate_append_replicate] at z
    exact replace_span xs [] _ _ _ z (List.length_replicate)

def Valid (n : Nat) (v : Bits) : Prop :=
  v.logical = n ∧ v.data.length = count n ∧
    (stream v.data).drop n = List.replicate (low n) false

instance (n : Nat) (v : Bits) : Decidable (Valid n v) := by
  unfold Valid
  infer_instance

theorem pack_valid (xs : List Bool) : Valid xs.length (pack xs) := by
  obtain ⟨l,k,h⟩ := packed xs
  exact ⟨l,k,by rw [h]; simp⟩

theorem payload_size {n : Nat} {v : Bits} (ok : Valid n v) :
    ((stream v.data).take n).length = n := by
  have := (storage n).1
  unfold stream
  rw [List.length_take,view_size,ok.2.1]
  omega

theorem canonical {n : Nat} {v : Bits} (ok : Valid n v) :
    pack ((stream v.data).take n) = v := by
  obtain ⟨logical,_,h⟩ := packed ((stream v.data).take n)
  rw [payload_size ok] at logical h
  rw [← ok.2.2,List.take_append_drop] at h
  have d := view_injective h
  have l := logical.trans ok.1.symm
  have ext : ∀ x y : Bits, x.logical = y.logical → x.data = y.data → x = y := by
    rintro ⟨a,b⟩ ⟨a',b'⟩
    simp
    exact fun h₁ h₂ => ⟨h₁,h₂⟩
  exact ext _ _ l d

def decode (bs : Bytes) (p n cap : Nat) : Option (Bits × Nat) :=
  if p ≤ cap ∧ n ≤ cap-p ∧ p ≤ bs.length*8 ∧ n ≤ bs.length*8-p
    then some (pack (slice bs p n),p+n) else none

def encode (bs : Bytes) (p n cap : Nat) (v : Bits) : Option (Bytes × Nat) :=
  if p ≤ cap ∧ n ≤ cap-p ∧ p ≤ bs.length*8 ∧ n ≤ bs.length*8-p ∧ Valid n v
    then some (copy bs p ((stream v.data).take n),p+n) else none

theorem decoded (bs : Bytes) (p n cap : Nat) (v : Bits) (q : Nat) :
    decode bs p n cap = some (v,q) ↔
      p+n ≤ cap ∧ p+n ≤ bs.length*8 ∧ q = p+n ∧ Valid n v ∧
        (stream v.data).take n = slice bs p n := by
  unfold decode
  split
  · have hp : p+n ≤ cap := by omega
    have hb : p+n ≤ bs.length*8 := by omega
    have len := slice_size bs p n hb
    constructor
    · intro h
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj (Option.some.inj h)
      have valid := pack_valid (slice bs p n)
      rw [len] at valid
      refine ⟨hp,hb,rfl,valid,?_⟩
      rw [(packed _).2.2]
      exact (show ∀ (xs ys : List Bool) (k : Nat), xs.length = k → (xs ++ ys).take k = xs
        from by rintro xs ys _ rfl; simp) _ _ _ len
    · rintro ⟨_,_,rfl,ok,src⟩
      rw [← src,canonical ok]
  · rename_i h
    exact iff_of_false (by simp) (fun hs => h (by omega))

theorem encoded (bs out : Bytes) (p n cap : Nat) (v : Bits) (q : Nat) :
    encode bs p n cap v = some (out,q) ↔
      p+n ≤ cap ∧ p+n ≤ bs.length*8 ∧ q = p+n ∧ Valid n v ∧
      stream out = (stream bs).take p ++ ((stream v.data).take n ++ (stream bs).drop q) := by
  unfold encode
  split
  · rename_i h
    have hp : p+n ≤ cap := by omega
    have hb : p+n ≤ bs.length*8 := by omega
    have ok := h.2.2.2.2
    have e := copy_frame bs p ((stream v.data).take n) (by rw [payload_size ok]; exact hb)
    rw [payload_size ok] at e
    constructor
    · intro he
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj (Option.some.inj he)
      exact ⟨hp,hb,rfl,ok,e⟩
    · rintro ⟨_,_,rfl,_,outEq⟩
      rw [view_injective (e.trans outEq.symm)]
  · rename_i h
    exact iff_of_false (by simp) (fun hs => h ⟨by omega,by omega,by omega,by omega,hs.2.2.2.1⟩)

theorem replay {bs : Bytes} {p n cap q : Nat} {v : Bits}
    (h : decode bs p n cap = some (v,q)) :
    encode bs p n cap v = some (bs,q) := by
  obtain ⟨hp,hb,rfl,ok,read⟩ := (decoded _ _ _ _ _ _).mp h
  apply (encoded _ _ _ _ _ _ _).mpr
  exact ⟨hp,hb,rfl,ok,by rw [read]; exact split_span _ _ _⟩

theorem recovered {bs out : Bytes} {p n cap q : Nat} {v : Bits}
    (h : encode bs p n cap v = some (out,q)) :
    decode out p n cap = some (v,q) := by
  obtain ⟨hp,hb,rfl,ok,e⟩ := (encoded _ _ _ _ _ _ _).mp h
  have pre : ((stream bs).take p).length = p := by
    unfold stream
    rw [List.length_take, view_size]
    omega
  have eq := congrArg List.length e
  rw [view_size,List.length_append,List.length_append,pre,payload_size ok] at eq
  refine (decoded _ _ _ _ _ _).mpr ⟨hp,by omega,rfl,ok,?_⟩
  have drop : ∀ (xs ys : List Bool) (k : Nat), xs.length = k → (xs ++ ys).drop k = ys := by
    rintro xs ys _ rfl
    simp
  have take : ∀ (xs ys : List Bool) (k : Nat), xs.length = k → (xs ++ ys).take k = xs := by
    rintro xs ys _ rfl
    simp
  unfold slice
  rw [e,drop _ _ _ pre,take _ _ _ (payload_size ok)]

theorem controls :
    decode [255#8] 2 3 8 = some (⟨3,[224#8]⟩,5) ∧
    encode [255#8] 2 3 8 ⟨3,[160#8]⟩ = some ([239#8],5) ∧
    encode [255#8] 2 3 8 ⟨3,[161#8]⟩ = none ∧
    encode [255#8] 2 3 8 ⟨3,[]⟩ = none ∧
    encode [255#8] 2 3 8 ⟨2,[160#8]⟩ = none ∧
    decode [0#8] 8 0 8 = some (⟨0,[]⟩,8) ∧
    decode [0#8] 8 1 8 = none ∧ count 65 = 9 ∧ low 65 = 7 := by decide

end BitSlice
