import Regions

namespace Counted

/- A3-COMMON-008. Semantic Contracts §§4.4.3, 4.7, 4.7.2.
   For direct counts require the count surface, global and case bounds.
   Only a cardinality-preserving interpretation can narrow with SIZE now.
   Actual item widths are independently framed physical occurrences. -/
structure Interval where
  low : Nat
  high : Nat

def within (i : Interval) (n : Nat) : Bool := decide (i.low ≤ n ∧ n ≤ i.high)

structure Domain where
  bits : Nat
  globalRange : Interval
  branch : Interval
  size : Interval
  preserves : Bool

def allowed (d : Domain) (n : Nat) : Bool :=
  decide (n < 2^d.bits) && within d.globalRange n && within d.branch n &&
    (!d.preserves || within d.size n)

theorem domain_exact (d : Domain) (n : Nat) :
    allowed d n = true ↔ n < 2^d.bits ∧
      d.globalRange.low ≤ n ∧ n ≤ d.globalRange.high ∧
      d.branch.low ≤ n ∧ n ≤ d.branch.high ∧
      (d.preserves = true → d.size.low ≤ n ∧ n ≤ d.size.high) := by
  cases h : d.preserves <;> simp [allowed,within,h,and_assoc]

def outgoing (d : Domain) (needed : Bool) (items : Option (List Nat))
    (claim : Option Nat) : Option Nat :=
  let n := match items with
    | none => 0
    | some ws => ws.length
  if items.isSome = needed ∧ allowed d n = true ∧ (claim = none ∨ claim = some n)
  then some n else none

theorem selected_count (d : Domain) (ws : List Nat) (claim : Option Nat) (n : Nat) :
    outgoing d true (some ws) claim = some n ↔
      ws.length = n ∧ allowed d n = true ∧ (claim = none ∨ claim = some n) := by
  constructor
  · simp only [outgoing]
    split
    · rename_i h
      intro ok
      have he := Option.some.inj ok
      subst n
      exact ⟨rfl,h.2⟩
    · intro bad
      contradiction
  · rintro ⟨rfl,had,hc⟩
    simp [outgoing,had,hc]

/- Reserve the suffix and k later items before invoking this child.
   A zero minimum here requires an independently admitted finite count.
   The checked quotient precedes every actual product in the ceiling. -/
def ceiling (p cap suffix k a : Nat) : Option Nat :=
  if p ≤ cap ∧ suffix ≤ cap-p then
    if a = 0 then some (cap-suffix)
    else if k ≤ (cap-p-suffix)/a then some (cap-suffix-k*a) else none
  else none

theorem ceiling_exact (p cap suffix k a q : Nat) :
    ceiling p cap suffix k a = some q ↔ p ≤ q ∧ q + k*a + suffix = cap := by
  by_cases ha : a = 0
  · subst a
    simp only [ceiling,if_true,Nat.mul_zero]
    split <;> simp <;> omega
  · simp only [ceiling,if_neg ha,Nat.le_div_iff_mul_le (Nat.pos_of_ne_zero ha)]
    (repeat' split) <;> simp <;> omega

def walk (cap suffix a : Nat) : Nat → Nat → List Nat → Option Nat
  | p, 0, [] => if p ≤ cap ∧ suffix ≤ cap-p then some p else none
  | p, n+1, w :: ws =>
    (ceiling p cap suffix n a).bind fun bound =>
      if a ≤ w ∧ w ≤ bound-p then walk cap suffix a (p+w) n ws else none
  | _, _, _ => none

theorem minimum_sum (ws : List Nat) (a : Nat) (minimum : ∀ w ∈ ws, a ≤ w) :
    ws.length * a ≤ ws.sum := by
  induction ws with
  | nil => simp
  | cons w ws ih =>
    have h := minimum w (by simp)
    have k := ih (fun x hx => minimum x (List.mem_cons_of_mem w hx))
    rw [List.length_cons,List.sum_cons,Nat.add_mul,Nat.one_mul]
    omega

theorem walk_exact (cap suffix a p n q : Nat) (ws : List Nat) :
    walk cap suffix a p n ws = some q ↔
      ws.length = n ∧ (∀ w ∈ ws, a ≤ w) ∧ p + ws.sum + suffix ≤ cap ∧ q = p + ws.sum := by
  induction ws generalizing p n with
  | nil =>
    cases n with
    | zero => unfold walk; split <;> simp <;> omega
    | succ => simp [walk]
  | cons w ws ih =>
    cases n with
    | zero => simp [walk]
    | succ n =>
      constructor
      · intro h
        cases he : ceiling p cap suffix n a with
        | none => simp [walk,he] at h
        | some bound =>
          simp only [walk,he,Option.bind_some] at h
          split at h
          · rename_i hw
            obtain ⟨hn,hmin,hc,hq⟩ := (ih (p+w) n).mp h
            exact ⟨by simp [hn],by simp [hw.1]; exact hmin,by rw [List.sum_cons]; omega,
              by rw [List.sum_cons]; omega⟩
          · contradiction
      · rintro ⟨hn,hmin,hc,hq⟩
        simp only [List.length_cons,Nat.succ.injEq] at hn
        rw [List.sum_cons] at hc hq
        have ha := hmin w (by simp)
        have hr : ∀ x ∈ ws, a ≤ x := fun x hx => hmin x (List.mem_cons_of_mem w hx)
        have hm := minimum_sum ws a hr
        rw [hn] at hm
        have he := (ceiling_exact p cap suffix n a (cap-suffix-n*a)).mpr
          ⟨by omega,by omega⟩
        have hw : a ≤ w ∧ w ≤ cap-suffix-n*a-p := ⟨ha,by omega⟩
        simp only [walk,he,Option.bind_some,if_pos hw]
        exact (ih (p+w) n).mpr ⟨hn,hr,by omega,by omega⟩

theorem prefix_reserve (cap suffix a p n q : Nat) (left right : List Nat)
    (ok : walk cap suffix a p n (left ++ right) = some q) :
    left.length ≤ n ∧ p + left.sum + (n-left.length)*a + suffix ≤ cap ∧
    q = p + left.sum + right.sum := by
  obtain ⟨hn,hr,hc,hq⟩ := (walk_exact _ _ _ _ _ _ _).mp ok
  have hm := minimum_sum right a (fun x hx => hr x (List.mem_append_right left hx))
  rw [List.length_append] at hn
  have add : (left ++ right).sum = left.sum + right.sum := by
    clear ok hn hr hc hq
    induction left with
    | nil => simp
    | cons x xs ih => simp [ih,Nat.add_assoc]
  rw [add] at hc hq
  rw [show n-left.length = right.length by omega]
  omega

theorem strict_progress (p q cap : Nat) (forward : p < q) (bounded : q ≤ cap) :
    cap - q < cap - p := by omega

theorem counted_controls :
    let d : Domain := ⟨3,⟨0,5⟩,⟨0,3⟩,⟨1,1⟩,false⟩
    outgoing d true none none = none ∧
    outgoing d false (some []) none = none ∧
    outgoing d true (some []) (some 0) = some 0 ∧
    outgoing {d with preserves := true} true (some []) none = none ∧
    walk 32 8 8 8 2 [8,8] = some 24 ∧
    walk 24 8 8 8 2 [8,8] = none ∧
    walk 32 8 8 8 1 [8,8] = none ∧
    walk 32 8 8 8 0 [] = some 8 ∧
    walk 32 8 0 8 2 [0,0] = some 8 := by decide

end Counted
