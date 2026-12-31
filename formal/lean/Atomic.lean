import Masks
import Sequences

namespace Atomic
open PlacementProof Wire Primitive Masks

/- One active group, already scheduled. Its bounded observation is a
   saved bit vector. The declared observer indices are relative to it. -/
def view (saved : List Bool) (offset width : Nat) : Option (List Bool) :=
  if offset ≤ saved.length ∧ width ≤ saved.length - offset
  then some ((saved.drop offset).take width) else none

theorem split_read (bits : List Bool) (p n m : Nat) :
    readBitsLoop bits p (n+m) =
      readBitsLoop bits p n ++ readBitsLoop bits (p+n) m := by
  induction n generalizing p with
  | zero => simp [readBitsLoop]
  | succ n ih =>
    rw [Nat.succ_add, readBitsLoop, readBitsLoop bits p (n+1), ih]
    rw [show p+1+n = p+(n+1) by omega]
    rfl

theorem saved_exact {bits saved : List Bool} {p w cap q : Nat}
    (ok : takeField bits p w cap = some (saved,q)) (i n : Nat) :
    view saved i n =
      if i+n ≤ w then some (readBitsLoop bits (p+i) n) else none := by
  obtain ⟨_,_,rfl,_⟩ := (take_exact _ _ _ _ _ _).mp ok
  unfold view
  rw [read_size]
  by_cases fit : i+n ≤ w
  · rw [if_pos (by omega), if_pos fit]
    have dec : w = i + (n + (w-i-n)) := by omega
    have drop : ∀ (xs ys : List Bool) (k : Nat), xs.length = k → (xs ++ ys).drop k = ys := by
      rintro xs ys _ rfl
      simp
    have take : ∀ (xs ys : List Bool) (k : Nat), xs.length = k → (xs ++ ys).take k = xs := by
      rintro xs ys _ rfl
      simp
    rw [dec, split_read, split_read bits (p+i),drop _ _ _ (read_size _ _ _),
      take _ _ _ (read_size _ _ _)]
  · rw [if_neg (by omega), if_neg fit]

theorem partition_size {cs : List Column} {bs : List Bool}
    (h : Partition cs bs) : bs.length = cs.length := by
  induction cs generalizing bs with
  | nil => cases bs <;> simp_all [Partition]
  | cons c cs ih =>
    cases bs with
    | nil => contradiction
    | cons b bs => exact congrArg Nat.succ (ih h.2)

/- The group commits once. A failed assembly never reaches the write.
   The whole list is the parent buffer, without any alignment assumption. -/
def send (bits : List Bool) (p cap : Nat) (cs : List Column) :=
  (pack cs).bind fun bs => emit bits p bs.length cap (be bs)

theorem admitted (bits : List Bool) (p cap : Nat) (cs : List Column) :
    (∃ out q, send bits p cap cs = some (out,q)) ↔
      p+cs.length ≤ cap ∧ p+cs.length ≤ bits.length ∧ ∃ bs, Partition cs bs := by
  constructor
  · rintro ⟨out,q,h⟩
    unfold send at h
    obtain ⟨bs,hb,he⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨hc,hfit,_⟩ := (emit_exact _ _ _ _ _ _ _).mp he
    have parts := (pack_exact cs bs).mp hb
    rw [partition_size parts] at hc hfit
    exact ⟨hc,hfit,bs,parts⟩
  · rintro ⟨hc,hfit,bs,parts⟩
    rw [← partition_size parts] at hc hfit
    rw [send,(pack_exact _ _).mpr parts,Option.bind_some]
    exact ⟨_,_,(emit_exact _ _ _ _ _ _ _).mpr ⟨hc,hfit,be_bound bs,rfl,rfl⟩⟩

theorem sent {bits out : List Bool} {p cap q : Nat} {cs : List Column}
    (h : send bits p cap cs = some (out,q)) :
    q = p + cs.length ∧ out.length = bits.length ∧
    Partition cs (readBitsLoop out p cs.length) ∧
    ∀ i, i < p ∨ q ≤ i → getStreamBit out i = getStreamBit bits i := by
  unfold send at h
  obtain ⟨bs,hb,he⟩ := Option.bind_eq_some_iff.mp h
  have parts := (pack_exact _ _).mp hb
  rw [← partition_size parts]
  obtain ⟨_,_,_,hq,sz,_,frame⟩ := write_spec he
  have got := read_written he
  rw [digits_be] at got
  have eq := ((take_exact _ _ _ _ _ _).mp got).2.2.1
  exact ⟨hq,sz,by rw [← eq]; exact parts,frame⟩

theorem group_controls :
    takeField [true,false,false,true] 0 8 8 = none ∧
    view [true,false,false,true] 2 3 = none ∧
    send [false,false,false,true] 1 3 [[some true],[some true]] =
      some ([false,true,true,true],3) ∧
    send [false,false] 0 2 [[some true],[some false,some false]] = none := by decide

end Atomic
