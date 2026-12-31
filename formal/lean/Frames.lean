import Wire

namespace Frames
open Wire

/- A3-COMMON-006. The independently verified preceding envelope
   has length prior. The parent has already consumed the included bits.
   scale is positive, e.g. one bit or eight bits per length unit. -/
def decodeEnd (p prior inc scale len cap : Nat) : Option Nat :=
  if inc ≤ prior ∧ prior ≤ p then
    let base := p - inc
    if p ≤ cap ∧ 0 < scale then
      if len ≤ (cap - base) / scale then
        let stop := base + len * scale
        if p ≤ stop then some stop else none
      else none
    else none
  else none

theorem bad_envelope (p prior inc scale len cap : Nat)
    (bad : prior < inc ∨ p < prior) :
    decodeEnd p prior inc scale len cap = none := by
  rw [decodeEnd,if_neg (by omega)]

theorem guarded_product (p prior inc scale len cap : Nat)
    (env : inc ≤ prior ∧ prior ≤ p) (inside : p ≤ cap) (pos : 0 < scale)
    (fits : len ≤ (cap - (p - inc)) / scale) :
    p - inc + inc = p ∧ len * scale ≤ cap - (p - inc) ∧
    p - inc + len * scale ≤ cap := by
  have bound := (Nat.le_div_iff_mul_le pos).mp fits
  omega

theorem boundary_exact (p prior inc scale len cap q : Nat) (hu : 0 < scale) :
    decodeEnd p prior inc scale len cap = some q ↔
      inc ≤ prior ∧ prior ≤ p ∧ p ≤ q ∧ q ≤ cap ∧ q = p - inc + len * scale := by
  simp only [decodeEnd, Nat.le_div_iff_mul_le hu]
  (repeat' split) <;> simp <;> omega

def measure (inc width scale : Nat) : Option Nat :=
  if 0 < scale ∧ (inc + width) % scale = 0
  then some ((inc + width) / scale) else none

theorem measure_exact (inc width scale len : Nat) (hu : 0 < scale) :
    measure inc width scale = some len ↔ inc + width = len * scale := by
  constructor
  · unfold measure
    split
    · intro e
      have he := Option.some.inj e
      have div := Nat.mod_add_div (inc + width) scale
      rw [he, Nat.mul_comm scale len] at div
      omega
    · simp
  · intro e
    simp [measure, e, hu, Nat.mul_div_cancel _ hu]

theorem length_bridge (p prior inc width scale len cap : Nat)
    (hinc : inc ≤ prior) (hprior : prior ≤ p) (hu : 0 < scale) :
    decodeEnd p prior inc scale len cap = some (p + width) ↔
      p + width ≤ cap ∧ measure inc width scale = some len := by
  rw [boundary_exact _ _ _ _ _ _ _ hu, measure_exact _ _ _ _ hu]
  omega

/- A3-COMMON-004. Widths are the independently justified consumptions of
   successful children in one direction. An absent child consumes zero. -/
def walk (cap : Nat) (p : Nat) : List Nat → Option Nat
  | [] => some p
  | w :: rest => (advance p w cap).bind fun q => walk cap q rest

theorem walk_exact (cap p : Nat) (ws : List Nat) (q : Nat) (hp : p ≤ cap) :
    walk cap p ws = some q ↔ p + ws.sum ≤ cap ∧ q = p + ws.sum := by
  induction ws generalizing p with
  | nil => simp [walk, hp, eq_comm]
  | cons w ws ih =>
    by_cases h : p + w ≤ cap
    · have e := (advance_exact p w cap (p + w)).mpr ⟨h,rfl⟩
      simp only [walk, e, Option.bind_some, List.sum_cons, ← Nat.add_assoc]
      exact ih (p+w) h
    · have e := (advance_fails p w cap).mpr (by omega)
      simp [walk, e]
      omega

theorem walk_append (cap p : Nat) (xs ys : List Nat) :
    walk cap p (xs ++ ys) = (walk cap p xs).bind (fun q => walk cap q ys) := by
  induction xs generalizing p with
  | nil => rfl
  | cons w xs ih =>
    cases e : advance p w cap <;> simp [walk, e, ih]

def nested (p bound cap : Nat) (body tail : List Nat) : Option Nat := do
  let actual ← walk bound p body
  if actual = bound then walk cap bound tail else none

theorem exact_handoff (p bound cap q : Nat) (body tail : List Nat)
    (hp : p ≤ bound) (hc : bound ≤ cap) :
    nested p bound cap body tail = some q ↔
      p + body.sum = bound ∧ bound + tail.sum ≤ cap ∧ q = bound + tail.sum := by
  by_cases h : p + body.sum = bound
  · have e := (walk_exact bound p body bound hp).mpr ⟨by omega, h.symm⟩
    simp [nested, e, h, walk_exact cap bound tail q hc]
  · have bad : walk bound p body ≠ some bound := by
      intro success
      exact h ((walk_exact bound p body bound hp).mp success).2.symm
    cases e : walk bound p body with
    | none => simp [nested, e, h]
    | some r =>
      have ne : r ≠ bound := by
        intro eq
        exact bad (eq ▸ e)
      simp [nested, e, ne, h]

theorem bounded_sequence (p prior inc scale len cap bound q : Nat) (body tail : List Nat)
    (hu : 0 < scale) (frame : decodeEnd p prior inc scale len cap = some bound)
    (ok : nested p bound cap body tail = some q) :
    measure inc body.sum scale = some len ∧ q = p + body.sum + tail.sum ∧ q ≤ cap := by
  obtain ⟨hi,hr,hp,hc,_⟩ := (boundary_exact _ _ _ _ _ _ _ hu).mp frame
  obtain ⟨he,ht,hq⟩ := (exact_handoff _ _ _ _ _ _ hp hc).mp ok
  have agree := (length_bridge p prior inc body.sum scale len cap hi hr hu).mp (he.symm ▸ frame)
  exact ⟨agree.2, by omega, by omega⟩

/- Included octet belongs to the parent. Body underfill cannot hand control
   to a sibling. Empty Exact success does not imply positive progress. -/
theorem frame_controls :
    decodeEnd 8 8 8 8 2 24 = some 16 ∧
    decodeEnd 8 8 9 8 2 24 = none ∧
    decodeEnd 8 8 8 8 2 15 = none ∧
    measure 8 7 8 = none ∧
    nested 8 16 24 [3,0,5] [8] = some 24 ∧
    nested 8 16 24 [7] [8] = none ∧
    nested 8 16 24 [9] [] = none ∧
    nested 8 8 8 [] [] = some 8 := by decide

end Frames
