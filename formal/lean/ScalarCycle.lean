import Scalars
import RoundTrip

namespace ScalarCycle
open Scalars ScalarOrder Octets BitSlice

/- A3-COMMON-013. Fix an interpreted scalar, its slot and a staging
   buffer. The observation retains the ordered bits in the owned interval.
   Re-emission fills other positions from the specified staging context,
   not an adjacent field decoded from a different buffer. -/
variable {α : Type}

def pair (o : Order) (f : Field α) (base : Bytes) (p cap : Nat) :
    RoundTrip.Pair α Bytes (Option (List Bool)) where
  enc x out := send o f base p cap x = some (out,p + width f)
  dec bs x := Scalars.read o f bs p cap = some (x,p + width f)
  value x := (code f x).map (digits o (width f))
  wire bs := some (slice bs p (width f))
  sendable x := ∃ n, code f x = some n
  readable bs := p + width f ≤ bs.length*8 ∧
    ∃ x, Scalars.value f (number o (slice bs p (width f))) = some x

theorem observed {o : Order} {f : Field α} {bs : Bytes} {p cap q : Nat} {x : α}
    (legal : Types.legal (decl f) = true)
    (h : Scalars.read o f bs p cap = some (x,q)) :
    p + width f ≤ bs.length*8 ∧
    Scalars.value f (number o (slice bs p (width f))) = some x ∧
    code f x = some (number o (slice bs p (width f))) ∧
    (code f x).map (digits o (width f)) = some (slice bs p (width f)) := by
  obtain ⟨n,get,hv⟩ := (Scalars.read_spec _ _ _ _ _ _ _).mp h
  obtain ⟨_,_,fit,_,rfl⟩ := (get_spec _ _ _ _ _ _ _).mp get
  have hc := (bijection _ legal _ _).mpr hv
  have inverse := digits_number o (slice bs p (width f))
  rw [slice_size _ _ _ fit] at inverse
  exact ⟨fit,hv,hc,by simp [hc,inverse]⟩

theorem compatible (o : Order) (f : Field α) (base : Bytes) (p cap : Nat)
    (legal : Types.legal (decl f) = true) (order : allowed o (width f) = true)
    (parent : p + width f ≤ cap) (physical : p + width f ≤ base.length*8) :
    RoundTrip.Compatible (pair o f base p cap) := by
  constructor
  · rintro x ⟨n,hc⟩
    obtain ⟨out,q,h⟩ := (admitted o f legal base p cap x).mpr
      ⟨order,parent,physical,n,(bijection _ legal _ _).mp hc⟩
    obtain ⟨_,_,_,_,_,_,rfl,_⟩ := (send_spec _ _ _ _ _ _ _ _).mp h
    exact ⟨out,h⟩
  · rintro bs ⟨fit,x,hv⟩
    exact ⟨x,(Scalars.read_spec _ _ _ _ _ _ _).mpr ⟨_,
      (get_spec _ _ _ _ _ _ _).mpr ⟨order,parent,fit,rfl,rfl⟩,hv⟩⟩
  · intro x out _ sent
    have rd := Scalars.roundtrip (o := o) (f := f) (bs := base) (out := out)
      (p := p) (cap := cap) (x := x) (q := p + width f) legal sent
    obtain ⟨fit,hv,_,eq⟩ := observed legal rd
    exact ⟨⟨fit,x,hv⟩,eq.symm⟩
  · intro bs x _ rd
    change Scalars.read o f bs p cap = some (x,p+width f) at rd
    obtain ⟨_,_,hc,eq⟩ := observed legal rd
    exact ⟨⟨_,hc⟩,eq⟩

def normalize (base : Bytes) (p : Nat) : Option (List Bool) → Bytes
  | none => base
  | some xs => copy base p xs

theorem policy (o : Order) (f : Field α) (base : Bytes) (p cap : Nat)
    (legal : Types.legal (decl f) = true) (x : α) (out : Bytes)
    (h : send o f base p cap x = some (out,p+width f)) :
    normalize base p (some (slice out p (width f))) = out := by
  obtain ⟨_,_,_,eq⟩ := observed legal (Scalars.roundtrip legal h)
  obtain ⟨n,hc,_,_,_,fit,_,frame⟩ := (send_spec _ _ _ _ _ _ _ _).mp h
  rw [← eq,hc,Option.map_some,normalize]
  apply view_injective
  have cut := copy_frame base p (digits o (width f) n) (by rw [digits_width]; exact fit)
  rw [digits_width] at cut
  exact cut.trans frame.symm

theorem normalized {o : Order} {f : Field α} {base bs out : Bytes} {p cap : Nat} {x : α}
    (legal : Types.legal (decl f) = true) (rd : Scalars.read o f bs p cap = some (x,p+width f))
    (wr : send o f base p cap x = some (out,p+width f)) :
    out = copy base p (slice bs p (width f)) ∧
      (out = bs ↔ copy base p (slice bs p (width f)) = bs) := by
  obtain ⟨_,_,order,_,parent,physical,_⟩ := (send_spec _ _ _ _ _ _ _ _).mp wr
  have ok := compatible o f base p cap legal order parent physical
  obtain ⟨fit,hv,_,_⟩ := observed legal rd
  exact RoundTrip.canonical (pair o f base p cap) ok (normalize base p)
    (fun a z _ h => policy _ _ _ _ _ legal a z h)
    (w := bs) (x := x) (z := out) ⟨fit,x,hv⟩ rd wr

theorem idempotent (base bs : Bytes) (p n : Nat) (fit : p+n ≤ base.length*8)
    (source : p+n ≤ bs.length*8) :
    let out := copy base p (slice bs p n)
    copy base p (slice out p n) = out := by
  have len := slice_size bs p n source
  have frame := copy_frame base p (slice bs p n) (by rw [len]; exact fit)
  rw [len] at frame
  have pre : ((stream base).take p).length = p := by
    unfold stream
    rw [List.length_take,view_size]
    omega
  have drop : ∀ (xs ys : List Bool) (k : Nat), xs.length = k → (xs ++ ys).drop k = ys := by
    rintro xs ys _ rfl
    simp
  have take : ∀ (xs ys : List Bool) (k : Nat), xs.length = k → (xs ++ ys).take k = xs := by
    rintro xs ys _ rfl
    simp
  have same : slice (copy base p (slice bs p n)) p n = slice bs p n := by
    change ((stream _).drop p).take n = _
    rw [frame,drop _ _ _ pre,take _ _ _ len]
  exact congrArg (copy base p) same

theorem controls :
    let o : Order := ⟨false,false⟩
    let f := Field.unsigned 32 3 (some (.range none (some 6)))
    Types.legal (decl f) = true ∧
    Scalars.read o f [191#8] 0 8 = some (5,3) ∧
    send o f [0#8] 0 8 5 = some ([160#8],3) ∧
    send o f [191#8] 0 8 5 = some ([191#8],3) ∧
    Scalars.read o f [255#8] 0 8 = none ∧ send o f [0#8] 0 8 7 = none := by decide

end ScalarCycle
