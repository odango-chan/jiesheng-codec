import Layout
import Primitive

namespace Masks
open PlacementProof Primitive Wire

/- A3-COMMON-003, §§4.4.4 and 4.8. Indices are occurrence identities,
   including distinct explicit spares. Work on the selected path only. -/
def Claims (fs : List FieldRange) (bit i : Nat) : Prop :=
  ∃ f, fs[i]? = some f ∧ owns f bit

theorem claimed_mem {fs : List FieldRange} {bit i : Nat} (h : Claims fs bit i) :
    ∃ f, f ∈ fs ∧ owns f bit := by
  obtain ⟨f,hf,ho⟩ := h
  exact ⟨f,List.mem_of_getElem? hf,ho⟩

theorem no_alias {p bit i j : Nat} {fs : List FieldRange}
    (ordered : FieldsOrdered p fs) (hi : Claims fs bit i) (hj : Claims fs bit j) :
    i = j := by
  induction fs generalizing p i j with
  | nil => simp [Claims] at hi
  | cons a fs ih =>
    obtain ⟨start,rest⟩ := ordered
    have sep : owns a bit → ∀ k, Claims fs bit k → False := by
      intro ha k hk
      obtain ⟨f,hf,hb⟩ := claimed_mem hk
      have lower := fields_ordered_member_start_ge _ _ rest f hf
      unfold owns at ha hb
      omega
    cases i <;> cases j
    · rfl
    · simp [Claims] at hi
      exact False.elim (sep hi _ hj)
    · simp [Claims] at hj
      exact False.elim (sep hj _ hi)
    · exact congrArg Nat.succ (ih rest hi hj)

theorem ownership {p q bit : Nat} {fs : List FieldRange}
    (h : checkContiguous p fs = some q) (lo : p ≤ bit) (hi : bit < q) :
    ∃ i, Claims fs bit i ∧ ∀ j, Claims fs bit j → j = i := by
  obtain ⟨f,hf,ho⟩ := check_contiguous_covers _ _ _ h bit lo hi
  obtain ⟨i,hidx⟩ := List.mem_iff_getElem?.mp hf
  have claim : Claims fs bit i := ⟨f,hidx,ho⟩
  exact ⟨i,claim,fun _ hj => no_alias (check_contiguous_ordered _ _ _ h) hj claim⟩

theorem duplicate_rejected {p bit i j : Nat} {fs : List FieldRange}
    (ne : i ≠ j) (a : Claims fs bit i) (b : Claims fs bit j) :
    checkContiguous p fs = none := by
  cases h : checkContiguous p fs with
  | none => rfl
  | some q => exact False.elim (ne (no_alias (check_contiguous_ordered _ _ _ h) a b))

/- Per-bit contributions from primary writers. None is the neutral mask.
   An observer receives the saved value and never joins this list. -/
abbrev Column := List (Option Bool)

def combine : Column → Bool
  | [] => false
  | x :: xs => x.getD false || combine xs

def assemble (xs : Column) : Option Bool :=
  if (xs.filterMap id).length = 1 then some (combine xs) else none

theorem single_or (xs : Column) (b : Bool) (h : xs.filterMap id = [b]) :
    combine xs = b := by
  have empty : ∀ ys : Column, ys.filterMap id = [] → combine ys = false := by
    intro ys
    induction ys with
    | nil => intro _; rfl
    | cons y ys ih =>
      cases y <;> simp [combine] at *
      exact ih
  induction xs with
  | nil => simp at h
  | cons x xs ih =>
    cases x with
    | none => exact ih (by simpa using h)
    | some a =>
      change a :: xs.filterMap id = [b] at h
      obtain ⟨rfl,ht⟩ := List.cons.inj h
      simp [combine,empty _ ht]

theorem assemble_exact (xs : Column) (b : Bool) :
    assemble xs = some b ↔ xs.filterMap id = [b] := by
  unfold assemble
  split
  · rename_i one
    obtain ⟨a,ha⟩ := List.length_eq_one_iff.mp one
    rw [single_or xs a ha, ha]
    simp
  · rename_i bad
    exact iff_of_false (by simp) (fun h => bad (by rw [h]; rfl))

def pack : List Column → Option (List Bool)
  | [] => some []
  | x :: xs => (assemble x).bind fun b => (pack xs).map (List.cons b)

def Partition : List Column → List Bool → Prop
  | [], [] => True
  | c :: cs, b :: bs => c.filterMap id = [b] ∧ Partition cs bs
  | _, _ => False

theorem pack_exact (cs : List Column) (bs : List Bool) :
    pack cs = some bs ↔ Partition cs bs := by
  induction cs generalizing bs with
  | nil => cases bs <;> simp [pack, Partition]
  | cons c cs ih =>
    cases ha : assemble c with
    | none =>
      have bad : ∀ b, c.filterMap id ≠ [b] := by
        intro b hb
        rw [(assemble_exact c b).mpr hb] at ha
        contradiction
      cases bs <;> simp [pack,ha,Partition,bad]
    | some b =>
      have hb := (assemble_exact c b).mp ha
      cases bs <;> simp [pack,ha,Partition,hb,Option.map_eq_some_iff,ih]
      exact and_comm

theorem mask_controls :
    checkContiguous 0 [⟨0,3⟩,⟨0,3⟩] = none ∧
    checkContiguous 0 [⟨0,3⟩,⟨3,5⟩] = some 8 ∧
    assemble [some false,some false] = none ∧
    assemble [none,none] = none ∧
    pack [[some true,none],[none,some false]] = some [true,false] := by decide

end Masks
