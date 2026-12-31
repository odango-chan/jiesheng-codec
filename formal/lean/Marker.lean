import Regions

namespace Marker

/- R3, §4.7. The marker is the independently checked MSB bit list.
   Every element includes its owned key, prefixes and content. A receive
   width stream summarizes the returns of corresponding successful items.
   This model isolates the deterministic window decisions after admission
   of the required charges. The limit counts occurrences, never probes. -/
abbrev Bits := List Bool

inductive Stop where
  | hit (index start : Nat)
  | short (firstExcluded : Nat)
  | excess (start : Nat)
  | missingItem (start : Nat)
  | badItem (start : Nat)

def seek (m : Bits) (cap : Nat) : List Nat → Bits → Nat → Nat → Stop
  | [], wire, i, p =>
    if wire.length < m.length then .short (p + wire.length)
    else if wire.take m.length = m then .hit i p
    else if cap ≤ i then .excess p else .missingItem p
  | w :: ws, wire, i, p =>
    if wire.length < m.length then .short (p + wire.length)
    else if wire.take m.length = m then .hit i p
    else if cap ≤ i then .excess p
    else if 0 < w ∧ w ≤ wire.length then seek m cap ws (wire.drop w) (i+1) (p+w)
    else .badItem p

/- A full window may cross several boundaries. -/
def Clear (m : Bits) (items : List Bits) : Prop :=
  ∀ (left : List Bits) (x : Bits) (right : List Bits), items = left ++ (x :: right) →
    ((items.flatten ++ m).drop left.flatten.length).take m.length ≠ m

theorem clear_nil (m : Bits) : Clear m [] := by
  intro left x right eq
  cases left <;> simp at eq

theorem skip_item (x y : Bits) (n : Nat) :
    (x ++ y).drop (x.length + n) = y.drop n := by
  rw [← List.drop_drop]
  simp

theorem clear_cons (m x : Bits) (items : List Bits) :
    Clear m (x :: items) ↔
      (x ++ (items.flatten ++ m)).take m.length ≠ m ∧ Clear m items := by
  constructor
  · intro h
    constructor
    · simpa [List.append_assoc] using h [] x items rfl
    · intro left y right eq
      have k := h (x :: left) y right (by simp [eq])
      simpa [List.append_assoc,skip_item] using k
  · rintro ⟨head,tail⟩ left y right eq
    cases left with
    | nil => simpa [List.append_assoc] using head
    | cons z left =>
      obtain ⟨rfl,k⟩ := List.cons.inj eq
      simpa [List.append_assoc,skip_item] using tail left y right k

theorem seek_iff (m : Bits) (cap : Nat) (items : List Bits) (i p : Nat)
    (positive : ∀ x ∈ items, 0 < x.length) (fit : i + items.length ≤ cap) :
    seek m cap (items.map List.length) (items.flatten ++ m) i p =
      .hit (i + items.length) (p + items.flatten.length) ↔ Clear m items := by
  induction items generalizing i p with
  | nil => simp [seek, clear_nil]
  | cons x xs ih =>
    have hx := positive x (by simp)
    have tail : ∀ y ∈ xs, 0 < y.length := fun y hy => positive y (List.mem_cons_of_mem x hy)
    rw [List.length_cons] at fit
    have hi : ¬ cap ≤ i := by omega
    have full : ¬ (x ++ (xs.flatten ++ m)).length < m.length := by
      rw [List.length_append,List.length_append]
      omega
    have fits : x.length ≤ (x ++ (xs.flatten ++ m)).length := by
      rw [List.length_append]
      omega
    rw [clear_cons]
    simp only [List.map_cons,List.flatten_cons,List.append_assoc,seek,if_neg full]
    by_cases hit : (x ++ (xs.flatten ++ m)).take m.length = m
    · simp [hit] <;> omega
    · have rem := ih (i+1) (p+x.length) tail (by omega)
      rw [if_neg hit, if_neg hi, if_pos (And.intro hx fits)]
      simp only [List.drop_left,List.length_cons,List.length_append,hit,not_false_eq_true,
        true_and]
      rw [show i + (xs.length + 1) = i+1+xs.length by omega,
        ← Nat.add_assoc]
      exact rem

theorem final_probe (m suffix : Bits) (limit p : Nat) (widths : List Nat) :
    seek m limit widths (m ++ suffix) limit p = .hit limit p := by
  cases widths <;> simp [seek] <;> omega

theorem short_probe (m wire : Bits) (limit p : Nat) (widths : List Nat)
    (short : wire.length < m.length) :
    seek m limit widths wire limit p = .short (p + wire.length) := by
  cases widths <;> simp [seek,short]

theorem miss_at_limit (m wire : Bits) (limit p : Nat) (widths : List Nat)
    (full : m.length ≤ wire.length) (miss : wire.take m.length ≠ m) :
    seek m limit widths wire limit p = .excess p := by
  cases widths <;> simp [seek,Nat.not_lt.mpr full,miss]

def ownerEnd (parent : Bool) (p w : Nat) := if parent then p else p+w

theorem marker_once (parent : Bool) (p w : Nat) :
    ownerEnd parent p w + (if parent then w else 0) = p+w := by
  cases parent <;> simp [ownerEnd]

theorem marker_controls :
    let ff := List.replicate 8 true
    let zero := List.replicate 8 false
    let m := ff ++ ff
    seek m 2 [8,8] (ff ++ zero ++ m) 0 0 = .hit 2 16 ∧
    seek m 1 [8] (ff ++ m) 0 0 = .hit 0 0 ∧
    seek m 2 [8,8] (zero ++ ff ++ m) 0 0 = .hit 1 8 ∧
    seek m 0 [] ff 0 0 = .short 8 ∧
    seek m 0 [] (zero ++ zero) 0 0 = .excess 0 := by
  exact ⟨rfl,rfl,rfl,rfl,rfl⟩

end Marker
