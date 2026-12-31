import Occurrences

namespace Projection
open Occurrences

/- §4.7.1. Number the complete physical ledger before filtering.
   Distinct gaps in the original order remain distinguishable. -/
variable {V : Type}

def keepAt (f : Nat) (entry : Nat × Item V) : Option (Nat × V) :=
  if entry.2.field = some f then
    match entry.2.action with
    | .keep v => some (entry.1,v)
    | .skip _ _ => none
  else none

def project (f i : Nat) (xs : List (Item V)) :=
  (indexed i xs).filterMap (keepAt f)

theorem values (f i : Nat) (xs : List (Item V)) :
    (project f i xs).map Prod.snd = kept (framed f xs) := by
  induction xs generalizing i with
  | nil => rfl
  | cons x xs ih =>
    unfold project framed at ih ⊢
    by_cases matchSlot : x.field = some f
    · cases h : x.action <;> simp [indexed,keepAt,matchSlot,h,kept,ih]
    · simp [indexed,keepAt,matchSlot,ih]

theorem indexed_iff (i j : Nat) (xs : List (Item V)) (x : Item V) :
    (j,x) ∈ indexed i xs ↔ ∃ n, xs[n]? = some x ∧ j = i+n := by
  constructor
  · induction xs generalizing i with
    | nil => simp [indexed]
    | cons y ys ih =>
      rw [indexed,List.mem_cons]
      rintro (h | h)
      · obtain ⟨rfl,rfl⟩ := Prod.mk.inj h
        exact ⟨0,rfl,rfl⟩
      · obtain ⟨n,k,e⟩ := ih (i+1) h
        exact ⟨n+1,by simpa using k,by omega⟩
  · rintro ⟨n,h,rfl⟩
    exact List.mem_of_getElem? (identity_at i n x xs h)

theorem original_index (f i j : Nat) (v : V) (xs : List (Item V)) :
    (j,v) ∈ project f i xs ↔
      ∃ n x, xs[n]? = some x ∧ j = i+n ∧ x.field = some f ∧ x.action = .keep v := by
  constructor
  · intro h
    obtain ⟨⟨k,x⟩,hm,hit⟩ := List.mem_filterMap.mp h
    obtain ⟨n,hn,hk⟩ := (indexed_iff i k xs x).mp hm
    by_cases link : x.field = some f
    · cases act : x.action with
      | skip => simp [keepAt,link,act] at hit
      | keep y =>
        simp [keepAt,link,act] at hit
        exact ⟨n,x,hn,hit.1.symm.trans hk,link,by rw [act,hit.2]⟩
    · simp [keepAt,link] at hit
  · rintro ⟨n,x,hn,hj,link,act⟩
    exact List.mem_filterMap.mpr ⟨(j,x),(indexed_iff _ _ _ _).mpr ⟨n,hn,hj⟩,
      by simp [keepAt,link,act]⟩

theorem gaps (f : Nat) (v : V) :
    let skipAt := fun p => (⟨some f,none,p,p+8,.skip 1 2⟩ : Item V)
    let takeAt := fun p => (⟨some f,none,p,p+8,.keep v⟩ : Item V)
    let a := [skipAt 0,takeAt 8]
    let b := [takeAt 0,skipAt 8]
    kept (framed f a) = [v] ∧ kept (framed f b) = [v] ∧
    project f 0 a = [(1,v)] ∧ project f 0 b = [(0,v)] := by
  simp [kept,framed,project,indexed,keepAt]

end Projection
