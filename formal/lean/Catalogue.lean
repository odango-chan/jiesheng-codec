import OptionGroups

namespace Catalogue

/- A2-COMMON-001, historical #28 BK-P1 and RG-P1.
   Fix the complete ordered rows for one version. The first trial orders
   the full catalogue by ASCII symbol. The extension keeps that block
   first and appends the remaining kinds. The proofs hold for any such
   order and do not assume a spelling convention for other profiles.
   The old dispatch models use selectors with group offsets. Here the
   identity is the complete retained row, including its original ID. -/
variable {α β : Type} [DecidableEq β]

def position (key : α → β) (q : β) : List α → Option Nat
  | [] => none
  | a :: xs => if key a = q then some 0 else (position key q xs).map Nat.succ

def number (key : α → β) (xs : List α) (q : β) :=
  (position key q xs).map Nat.succ

def row (xs : List α) : Nat → Option α
  | 0 => none
  | n + 1 => xs[n]?

theorem position_exact (key : α → β) (xs : List α) (q : β) (n : Nat)
    (hd : (xs.map key).Nodup) :
    position key q xs = some n ↔ ∃ x, xs[n]? = some x ∧ key x = q := by
  induction xs generalizing n with
  | nil => simp [position]
  | cons a xs ih =>
    obtain ⟨ha,ht⟩ := List.nodup_cons.mp hd
    cases n with
    | zero =>
      by_cases h : key a = q <;> simp [position,h]
    | succ n =>
      by_cases h : key a = q
      · subst q
        constructor
        · simp [position]
        · rintro ⟨x,hx,he⟩
          have hx' : xs[n]? = some x := hx
          exact False.elim (ha (List.mem_map.mpr ⟨x,List.mem_of_getElem? hx',he⟩))
      · simp [position,h,ih n ht]

theorem number_exact (key : α → β) (xs : List α) (q : β) (n : Nat)
    (hd : (xs.map key).Nodup) :
    number key xs q = some n ↔ ∃ x, row xs n = some x ∧ key x = q := by
  cases n with
  | zero => simp [number, row]
  | succ n => simpa [number,row] using position_exact key xs q n hd

theorem number_exists (key : α → β) (xs : List α) (x : α)
    (hd : (xs.map key).Nodup) (hx : x ∈ xs) :
    ∃ n, number key xs (key x) = some n ∧ row xs n = some x ∧ 0 < n := by
  obtain ⟨i,hi⟩ := List.mem_iff_getElem?.mp hx
  exact ⟨i+1,(number_exact _ _ _ _ hd).mpr ⟨x,hi,rfl⟩,hi,Nat.succ_pos _⟩

theorem inverse (key : α → β) (xs : List α) (x : α) (n : Nat)
    (hd : (xs.map key).Nodup) (hx : x ∈ xs) :
    number key xs (key x) = some n ↔ row xs n = some x := by
  constructor
  · intro h
    obtain ⟨i,hi,hr,_⟩ := number_exists key xs x hd hx
    have eq := Option.some.inj (hi.symm.trans h)
    subst n
    exact hr
  · exact fun hr => (number_exact _ _ _ _ hd).mpr ⟨x,hr,rfl⟩

theorem injective_on_rows (key : α → β) (xs : List α) (x y : α)
    (hd : (xs.map key).Nodup) (hx : x ∈ xs) (hy : y ∈ xs)
    (he : key x = key y) : x = y := by
  obtain ⟨i,hi,hr,_⟩ := number_exists key xs x hd hx
  rw [he] at hi
  exact Option.some.inj (hr.symm.trans ((inverse _ _ _ _ hd hy).mp hi))

theorem block_stable (key : α → β) (xs extra : List α) (x : α)
    (hd : (xs.map key).Nodup) (hd' : ((xs ++ extra).map key).Nodup) (hx : x ∈ xs) :
    number key (xs ++ extra) (key x) = number key xs (key x) := by
  obtain ⟨n,h,hr,_⟩ := number_exists key xs x hd hx
  rw [h]
  apply (number_exact _ _ _ _ hd').mpr
  refine ⟨x,?_,rfl⟩
  cases n with
  | zero => simp [row] at hr
  | succ i =>
    change xs[i]? = some x at hr
    have hi : i < xs.length := by
      apply Nat.lt_of_not_ge
      intro hn
      rw [List.getElem?_eq_none hn] at hr
      contradiction
    change (xs ++ extra)[i]? = some x
    rw [List.getElem?_append_left hi, hr]

/- Assign numbers before filtering. The emitted records can be selected
   by arbitrary predicates, including an empty client-specific selection. -/
def emit (key : α → β) (xs : List α) (keep : α → Bool) :=
  xs.filterMap fun x =>
    if keep x then (number key xs (key x)).map (fun n => (x,n)) else none

theorem emit_exact (key : α → β) (xs : List α) (keep : α → Bool) (x : α) (n : Nat)
    (hd : (xs.map key).Nodup) :
    (x,n) ∈ emit key xs keep ↔ keep x = true ∧ row xs n = some x := by
  unfold emit
  rw [List.mem_filterMap]
  constructor
  · rintro ⟨y,hy,he⟩
    split at he
    · rename_i hk
      obtain ⟨m,hm,hp⟩ := Option.map_eq_some_iff.mp he
      cases hp
      exact ⟨hk,(inverse _ _ _ _ hd hy).mp hm⟩
    · contradiction
  · rintro ⟨hk,hr⟩
    have hx : x ∈ xs := by
      cases n with
      | zero => simp [row] at hr
      | succ i => exact List.mem_of_getElem? (i := i) hr
    refine ⟨x,hx,?_⟩
    rw [if_pos hk]
    exact Option.map_eq_some_iff.mpr ⟨n,(inverse _ _ _ _ hd hx).mpr hr,rfl⟩

theorem restriction_stable (key : α → β) (xs : List α) (p q : α → Bool)
    (x : α) (i j : Nat) (hd : (xs.map key).Nodup)
    (hp : (x,i) ∈ emit key xs p) (hq : (x,j) ∈ emit key xs q) : i = j := by
  have hx : x ∈ xs := by
    have hr := ((emit_exact _ _ _ _ _ hd).mp hp).2
    cases i with
    | zero => simp [row] at hr
    | succ n => exact List.mem_of_getElem? (i := n) hr
  have hi := (inverse _ _ _ _ hd hx).mpr ((emit_exact _ _ _ _ _ hd).mp hp).2
  have hj := (inverse _ _ _ _ hd hx).mpr ((emit_exact _ _ _ _ _ hd).mp hq).2
  exact Option.some.inj (hi.symm.trans hj)

/- #28 candidate K only, after validating the original R- prefix and
   nonempty ASCII suffix. No reverse punctuation inference. -/
def trialName (delegation : Bool) (suffix : List Char) : List Char :=
  let tag := "DELEGATED-".toList
  let body := if tag.isPrefixOf suffix then suffix.drop tag.length else suffix
  (if delegation then 'D' else 'L') :: '_' ::
    body.map (fun c => if c = '-' then '_' else c)

theorem catalogue_controls :
    trialName true "A-B".toList = trialName true "A_B".toList ∧
    trialName true "DELEGATED-A".toList = trialName true "A".toList ∧
    trialName true "A".toList ≠ trialName false "A".toList ∧
    ¬ ([1,1].map (id : Nat → Nat)).Nodup ∧
    row [10,20,30] 0 = none ∧
    emit id [10,20,30] (fun x => x == 30) = [(30,3)] ∧
    number id [30] 30 = some 1 ∧ number id [10,20,30] 30 = some 3 ∧
    number id [30,10,20] 30 = some 1 := by decide

end Catalogue
