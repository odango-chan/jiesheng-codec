import Decomposition

namespace Trailers
open Decomposition

/- #28 §12.42 OC-P5. Positive trailer segments form a declared
   prefix. Measure each selected slot in bits, not rounded octets.
   The owner is independent of the current occurrence count. -/
def choose : List Nat → Nat → Option (List Nat)
  | _,0 => some []
  | [],_+1 => none
  | w :: ws,r+1 =>
    if 0 < w ∧ w ≤ r+1 then (choose ws (r+1-w)).map (w :: ·) else none

theorem prefix_iff (ws : List Nat) (r : Nat) (xs : List Nat) :
    choose ws r = some xs ↔
      (∃ ys, ws = xs ++ ys) ∧ (∀ w ∈ xs, 0 < w) ∧ xs.sum = r := by
  induction ws generalizing xs r with
  | nil => cases r <;> cases xs <;> simp [choose]
  | cons w ws ih =>
    cases r with
    | zero =>
      cases xs with
      | nil => simp [choose]
      | cons x xs =>
        simp only [choose,reduceCtorEq,List.forall_mem_cons,List.sum_cons]
        exact iff_of_false id (by rintro ⟨_,⟨_,_⟩,_⟩; omega)
    | succ r =>
      cases xs with
      | nil => simp [choose]; split <;> simp
      | cons x xs =>
        rw [choose]
        constructor
        · intro ok
          split at ok
          · rename_i fit
            obtain ⟨ys,h,eq⟩ := Option.map_eq_some_iff.mp ok
            obtain ⟨rfl,rfl⟩ := List.cons.inj eq
            obtain ⟨⟨zs,hz⟩,pos,total⟩ := (ih _ _).mp h
            exact ⟨⟨zs,by simp [hz]⟩,List.forall_mem_cons.mpr ⟨fit.1,pos⟩,
              by rw [List.sum_cons]; omega⟩
          · contradiction
        · rintro ⟨⟨ys,eq⟩,pos,total⟩
          obtain ⟨rfl,rfl⟩ := List.cons.inj eq
          obtain ⟨hx,tail⟩ := List.forall_mem_cons.mp pos
          rw [List.sum_cons] at total
          rw [if_pos (by omega)]
          exact Option.map_eq_some_iff.mpr ⟨xs,(ih _ _).mpr ⟨⟨ys,rfl⟩,tail,by omega⟩,rfl⟩

def fixed : List Nat → Shape
  | [] => .absent
  | w :: ws => .pair (.raw w) (fixed ws)

theorem conserved {bs : Octets.Bytes} {p q : Nat} {x : Trace} {ws : List Nat}
    (r : Reads bs (fixed ws) p x q) : q = p + ws.sum := by
  induction ws generalizing p x with
  | nil => rw [fixed] at r; cases r; rfl
  | cons w ws ih =>
    rw [fixed] at r
    cases r with
    | pair first rest =>
      cases first
      have h := ih rest
      rw [List.sum_cons]
      omega

def close (bs : Octets.Bytes) (ws : List Nat) (p e : Nat) : Option (List Nat × Trace) := do
  if p ≤ e then
    let xs ← choose ws (e-p)
    let x ← exactRead bs (fixed xs) p e
    return (xs,x)
  else none

theorem exit_exact (bs : Octets.Bytes) (ws : List Nat) (p e : Nat)
    (xs : List Nat) (x : Trace) :
    close bs ws p e = some (xs,x) ↔
      (∃ ys, ws = xs ++ ys) ∧ (∀ w ∈ xs, 0 < w) ∧ Reads bs (fixed xs) p x e := by
  constructor
  · intro h
    rw [close] at h
    split at h
    · obtain ⟨ys,sel,k⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨y,hit,eq⟩ := Option.bind_eq_some_iff.mp k
      have pair : (ys,y) = (xs,x) := Option.some.inj eq
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj pair
      obtain ⟨i,j,_⟩ := (prefix_iff _ _ _).mp sel
      exact ⟨i,j,(exact_iff _ _ _ _ _).mp hit⟩
    · contradiction
  · rintro ⟨pre,pos,r⟩
    have endPos := conserved r
    have sel := (prefix_iff ws (e-p) xs).mpr ⟨pre,pos,by omega⟩
    have hit := (exact_iff _ _ _ _ _).mpr r
    simp [close,show p ≤ e by omega,sel,hit]

theorem truncated (bs : Octets.Bytes) (ws : List Nat) (p e : Nat) (short : bs.length*8 < e) :
    close bs ws p e = none := by
  cases h : close bs ws p e with
  | none => rfl
  | some z =>
    obtain ⟨xs,x⟩ := z
    have le := (extent ((exit_exact _ _ _ _ _ _).mp h).2.2).2
    omega

theorem controls :
    close [] [8,8] 0 0 = some ([],.absent) ∧
    close [7#8] [8,8] 0 16 = none ∧
    close [7#8,8#8] [8,8] 0 12 = none ∧
    (close [7#8,8#8] [8,8] 0 8).map Prod.fst = some [8] ∧
    choose [4,4,8] 8 = some [4,4] := by decide

end Trailers
