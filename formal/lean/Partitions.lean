import Extents
import Layout

namespace Partitions
open Extents PlacementProof

/- NI-P20 and NI-P29. Witness a count-indexed product and rebuild
   the physical spans starting at zero. Empty pieces own no bit. -/
def fields (p : Nat) : List Bits → List FieldRange
  | [] => []
  | x :: xs => ⟨p,x.length⟩ :: fields (p+x.length) xs

theorem contiguous (p : Nat) (xs : List Bits) :
    checkContiguous p (fields p xs) = some (p + xs.flatten.length) := by
  induction xs generalizing p with
  | nil => rfl
  | cons x xs ih => simp [fields,checkContiguous,ih,Nat.add_assoc]

theorem contained (p : Nat) (xs : List Bits) (f : FieldRange) (hm : f ∈ fields p xs) :
    p ≤ f.start ∧ f.start + f.width ≤ p + xs.flatten.length := by
  induction xs generalizing p with
  | nil => contradiction
  | cons x xs ih =>
    rw [List.flatten_cons,List.length_append]
    rw [fields,List.mem_cons] at hm
    rcases hm with rfl | h
    · exact ⟨Nat.le_refl _,by simp⟩
    · obtain ⟨lo,hi⟩ := ih (p+x.length) h
      omega

theorem partition (xs : List Bits) (i : Nat) :
    i < xs.flatten.length ↔
      ∃ f, f ∈ fields 0 xs ∧ owns f i ∧
        ∀ g, g ∈ fields 0 xs → owns g i → g = f := by
  constructor
  · exact check_contiguous_unique_owner _ _ (by simpa using contiguous 0 xs) i
  · rintro ⟨f,hf,⟨_,hi⟩,_⟩
    have upper := (contained 0 xs f hf).2
    omega

variable {W : Type}

theorem compose (w : W) (items : List (Shape W)) (parts : List Bits)
    (count : parts.length = items.length)
    (legal : ∀ (i : Nat) a, items[i]? = some a → ∃ x, parts[i]? = some x ∧ Emits w a x) :
    Emits w (product items) parts.flatten := by
  induction items generalizing parts with
  | nil =>
    cases parts with
    | nil => exact Emits.atom (by simp)
    | cons => simp at count
  | cons a items ih =>
    cases parts with
    | nil => simp at count
    | cons x xs =>
      obtain ⟨y,eq,first⟩ := legal 0 a rfl
      have same : x = y := Option.some.inj eq
      subst y
      rw [product,List.flatten_cons]
      exact Emits.pair first (ih xs (by simpa using count)
        (fun i b h => legal (i+1) b h))

theorem measured (xs : List Bits) :
    (xs.map List.length).sum = xs.flatten.length := by
  induction xs with
  | nil => rfl
  | cons x xs ih => rw [List.map_cons,List.sum_cons,ih,List.flatten_cons,List.length_append]

/- All occurrence-specific choices share w. The caller supplies the
   physical target and certified minimum. Reconstruct each predecessor
   and check the protected suffix at every iteration. -/
theorem attainable (w : W) (items : List (Shape W)) (start cap suffix a n : Nat)
    (minimum : ∀ item ∈ items, ∀ x, Emits w item x → a ≤ x.length) :
    n ∈ sizes w (product items) ∧ start+n+suffix ≤ cap ↔
      ∃ parts : List Bits, parts.length = items.length ∧
        (∀ (i : Nat) item, items[i]? = some item → ∃ x, parts[i]? = some x ∧ Emits w item x) ∧
        Counted.walk cap suffix a start items.length (parts.map List.length) =
          some (start+n) := by
  constructor
  · rintro ⟨hm,fit⟩
    obtain ⟨wire,emit,len⟩ := realize _ _ _ hm
    obtain ⟨xs,count,joined,legal⟩ := reconstruct _ _ _ emit
    refine ⟨xs,count,legal,(Counted.walk_exact _ _ _ _ _ _ _).mpr ?_⟩
    rw [List.length_map,measured,joined,len]
    refine ⟨count,?_,fit,rfl⟩
    intro k hk
    obtain ⟨x,hx,rfl⟩ := List.mem_map.mp hk
    obtain ⟨i,h⟩ := List.mem_iff_getElem?.mp hx
    have hi : i < items.length := by
      rw [← count]
      exact (List.getElem?_eq_some_iff.mp h).choose
    have g : items[i]? = some items[i] := List.getElem?_eq_getElem hi
    obtain ⟨y,hy,ok⟩ := legal i _ g
    have same := Option.some.inj (h.symm.trans hy)
    subst y
    exact minimum _ (List.mem_of_getElem? g) x ok
  · rintro ⟨xs,count,legal,walk⟩
    obtain ⟨_,_,fit,hq⟩ := (Counted.walk_exact _ _ _ _ _ _ _).mp walk
    rw [measured] at fit hq
    have h := covers _ _ _ (compose w items xs count legal)
    rw [show n = xs.flatten.length by omega]
    exact ⟨h,fit⟩

end Partitions
