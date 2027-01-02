import Extents

namespace Feasibility
open Extents

/- JS-P4, JR-P2, NI-P24. Names identify premises, not array offsets.
   Hold the candidate domain and all independently generated fragments
   fixed. The tested predicate occurs only in the named premise table.
   Each world carries one activation and one indexed path per use. -/
variable {W : Type}

def without (tested : Nat) (ids : List Nat) := ids.filter fun j => j != tested

def candidates (worlds : List W) (test : Nat → W → Bool) (ids : List Nat) :=
  worlds.filter fun w => ids.all fun j => test j w

theorem remove_iff (worlds : List W) (test : Nat → W → Bool) (ids : List Nat)
    (tested : Nat) (w : W) :
    w ∈ candidates worlds test (without tested ids) ↔
      w ∈ worlds ∧ ∀ j ∈ ids, j ≠ tested → test j w = true := by
  simp [candidates,without,List.all_eq_true]
  intro _
  constructor
  · intro h j hj ne
    exact (h j hj).resolve_left ne
  · intro h j hj
    by_cases eq : j = tested
    · exact Or.inl eq
    · exact Or.inr (h j hj eq)

theorem maximum_without (worlds : List W) (test : Nat → W → Bool) (ids : List Nat)
    (tested : Nat) (a : Shape W)
    (ne : exactSet (candidates worlds test (without tested ids)) a ≠ []) :
    ∃ w ∈ worlds, (∀ j ∈ ids, j ≠ tested → test j w = true) ∧
      ∃ x, Emits w a x ∧ ∀ v ∈ worlds, (∀ j ∈ ids, j ≠ tested → test j v = true) →
        ∀ y, Emits v a y → y.length ≤ x.length := by
  obtain ⟨w,hw,x,hx,_,bound⟩ := witnessed_maximum _ _ ne
  obtain ⟨hm,good⟩ := (remove_iff _ _ _ _ _).mp hw
  exact ⟨w,hm,good,x,hx,fun v hv fit => bound v ((remove_iff _ _ _ _ _).mpr ⟨hv,fit⟩)⟩

def proper (ys xs : List Nat) : Prop :=
  (∀ j ∈ ys, j ∈ xs) ∧ ∃ j ∈ xs, j ∉ ys

theorem deletion_test (worlds : List W) (test : Nat → W → Bool) (ids : List Nat)
    (conflict : candidates worlds test ids = []) :
    (candidates worlds test ids = [] ∧
      ∀ ys, proper ys ids → ∃ w, w ∈ candidates worlds test ys) ↔
    ∀ j ∈ ids, ∃ w, w ∈ candidates worlds test (without j ids) := by
  constructor
  · rintro ⟨_,h⟩ j hj
    apply h
    exact ⟨fun k hk => (List.mem_filter.mp hk).1, j,hj,by simp [without]⟩
  · intro all
    refine ⟨conflict,?_⟩
    rintro ys ⟨subset,j,hj,removed⟩
    obtain ⟨w,hw⟩ := all j hj
    obtain ⟨hm,ok⟩ := (remove_iff _ _ _ _ _).mp hw
    refine ⟨w,List.mem_filter.mpr ⟨hm,List.all_eq_true.mpr ?_⟩⟩
    intro k hk
    exact ok k (subset k hk) (by rintro rfl; exact removed hk)

def polarity (parent child : W → Bool) (wanted : Bool) (worlds : List W) :=
  worlds.filter fun w => parent w && child w == wanted

theorem forced_or_suppressed (parent child : W → Bool) (wanted : Bool) (worlds : List W) :
    polarity parent child wanted worlds = [] ↔
      ∀ w ∈ worlds, parent w = true → child w ≠ wanted := by
  constructor
  · intro h w hw active eq
    have mem : w ∈ polarity parent child wanted worlds :=
      List.mem_filter.mpr ⟨hw,by simp [active,eq]⟩
    rw [h] at mem
    contradiction
  · intro h
    cases e : polarity parent child wanted worlds with
    | nil => rfl
    | cons w ws =>
      have mem : w ∈ polarity parent child wanted worlds := by rw [e]; simp
      obtain ⟨hw,k⟩ := List.mem_filter.mp mem
      simp at k
      exact False.elim (h w hw k.1 k.2)

/- BK-P3. Size is evaluated only under activation. Count measures
   occurrences in the designated projection, not their summed widths. -/
def admissible (active : Bool) (bounds : List Counted.Interval)
    (values : Option (List Bits)) : Bool :=
  match values with
  | none => !active
  | some xs => active && bounds.all fun i => Counted.within i xs.length

theorem size_intersection (active : Bool) (bounds : List Counted.Interval)
    (xs : List Bits) :
    admissible active bounds (some xs) = true ↔
      active = true ∧ ∀ i ∈ bounds, i.low ≤ xs.length ∧ xs.length ≤ i.high := by
  simp [admissible,List.all_eq_true,Counted.within]

theorem empty_controls :
    let zero := [Counted.Interval.mk 0 0]
    admissible false zero none = true ∧ admissible true zero none = false ∧
    admissible true zero (some []) = true ∧ admissible false zero (some []) = false ∧
    admissible true zero (some [[]]) = false ∧
    admissible true [⟨1,1⟩] (some [[]]) = true ∧
    admissible true [⟨1,2⟩,⟨0,1⟩] (some [[],[]]) = false := by decide

end Feasibility
