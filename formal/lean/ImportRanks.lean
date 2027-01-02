import OptionTrees

namespace ImportRanks
open Imports

/- A2-COMMON-001/003. Construct the rank certificate from a finite
   resolved graph. Closure includes the file itself. An immediate
   dependency strictly loses the importing file from its closure.
   A logical finite count bounds the search. The actual rank function
   uses only bounded Boolean searches. -/
def count (p : Nat → Bool) : List Nat → Nat
  | [] => 0
  | x :: xs => (if p x then 1 else 0) + count p xs

theorem bound (p : Nat → Bool) (xs : List Nat) : count p xs ≤ xs.length := by
  induction xs with
  | nil => exact Nat.le_refl _
  | cons x xs ih =>
    rw [count,List.length_cons]
    split <;> omega

theorem monotone (xs : List Nat) (p q : Nat → Bool)
    (incl : ∀ y, p y = true → q y = true) : count p xs ≤ count q xs := by
  induction xs with
  | nil => exact Nat.le_refl _
  | cons x xs ih =>
    rw [count,count]
    by_cases h : p x = true
    · rw [if_pos h,if_pos (incl x h)]
      omega
    · rw [if_neg h]
      split <;> omega

theorem proper (xs : List Nat) (p q : Nat → Bool)
    (incl : ∀ y, p y = true → q y = true)
    (x : Nat) (hx : x ∈ xs) (hp : ¬p x = true) (hq : q x = true) :
    count p xs < count q xs := by
  induction xs with
  | nil => cases hx
  | cons y ys ih =>
    rw [count,count]
    rcases List.mem_cons.mp hx with he | hm
    · subst y
      rw [if_neg hp,if_pos hq]
      have ht := monotone ys p q incl
      omega
    · have ht := ih hm
      by_cases hy : p y = true
      · rw [if_pos hy,if_pos (incl y hy)]
        omega
      · rw [if_neg hy]
        split <;> omega

def ClosedDAG (g : Graph) :=
  ∀ x ∈ g.files, ∀ e ∈ g.imports x, e.target ∈ g.files ∧ ¬ Route g .closure e.target x

theorem rank_by_closure (g : Graph) (dag : ClosedDAG g) (p : Nat → Nat → Bool)
    (exactPath : ∀ x ∈ g.files, ∀ y, p x y = true ↔ Route g .closure x y) :
    verified g (fun x => count (p x) g.files) = true := by
  apply (verified_exact _ _).mpr
  intro x hx e he
  obtain ⟨ht,no⟩ := dag x hx e he
  refine ⟨ht,proper g.files (p e.target) (p x) ?_ x hx ?_ ?_⟩
  · intro y hy
    exact (exactPath x hx y).mpr (.step he rfl ((exactPath e.target ht y).mp hy))
  · exact fun hy => no ((exactPath e.target ht x).mp hy)
  · exact (exactPath x hx x).mpr .here

theorem finite_depth (g : Graph) (dag : ClosedDAG g) :
    ∃ r, verified g r = true ∧ ∀ x, r x ≤ g.files.length := by
  classical
  let p := fun x y => decide (Route g .closure x y)
  refine ⟨fun x => count (p x) g.files,rank_by_closure g dag p ?_,fun _ => bound _ _⟩
  intro x _ y
  simp [p]

def rank (g : Graph) (x : Nat) :=
  count (reaches g g.files.length .closure x) g.files

theorem rank_exact (g : Graph) : verified g (rank g) = true ↔ ClosedDAG g := by
  constructor
  · intro ok x hx e he
    exact ⟨((verified_exact _ _).mp ok x hx e he).1,import_acyclic ok hx he⟩
  · intro dag
    obtain ⟨r,ok,hr⟩ := finite_depth g dag
    apply rank_by_closure g dag (reaches g g.files.length .closure)
    intro x hx y
    exact ⟨route_sound _ _ _ _ _,fun h => route_complete ok h hx _ (hr x)⟩

theorem canonical {g : Graph} {r : Nat → Nat} {root n : Nat}
    {xs : List OptionTrees.Request} {ys : List OptionTrees.Item}
    (good : OptionTrees.Valid g r root n xs ys) :
    OptionTrees.certify g (rank g) root n xs = some ys := by
  apply (OptionTrees.certified _ _ _ _ _ _).mpr
  apply OptionTrees.independent_rank _ good
  apply (rank_exact g).mpr
  intro x hx e he
  exact ⟨((verified_exact _ _).mp good.1 x hx e he).1,import_acyclic good.1 hx he⟩

theorem rank_controls :
    let loop : Graph := ⟨[0,1],fun x => [⟨1-x,false⟩],[]⟩
    let missing : Graph := ⟨[0],fun _ => [⟨1,false⟩],[]⟩
    verified diamond (rank diamond) = true ∧ rank diamond 4 = 5 ∧
    verified loop (rank loop) = false ∧ verified missing (rank missing) = false := by decide

end ImportRanks
