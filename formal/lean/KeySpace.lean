import ObjectSets

namespace KeySpace
open ObjectRows

/- A2-COMMON-001/003 and §4.5. A logical finite domain, not a
   proposed implementation. It omits no in-width tuple. A narrower
   reachable set needs independent evidence for its restriction. -/
def tuples : List Nat → List Key
  | [] => [[]]
  | w :: ws => (List.range (2^w)).flatMap fun i =>
      (tuples ws).map (List.cons i)

theorem complete (ws : List Nat) (k : Key) : k ∈ tuples ws ↔ within ws k = true := by
  induction ws generalizing k with
  | nil => cases k <;> simp [tuples,within]
  | cons w ws ih =>
    cases k with
    | nil => rw [tuples,List.mem_flatMap]; simp [within]
    | cons x xs =>
      rw [tuples,List.mem_flatMap,within,Bool.and_eq_true,decide_eq_true_eq]
      constructor
      · rintro ⟨i,hi,h⟩
        obtain ⟨ys,hy,he⟩ := List.mem_map.mp h
        obtain ⟨rfl,rfl⟩ := List.cons.inj he
        exact ⟨List.mem_range.mp hi,(ih _).mp hy⟩
      · rintro ⟨hx,ht⟩
        exact ⟨x,List.mem_range.mpr hx,List.mem_map.mpr ⟨xs,(ih _).mpr ht,rfl⟩⟩

def distinct : List Key → List Key
  | [] => []
  | x :: xs => if x ∈ xs then distinct xs else x :: distinct xs

theorem retained (xs : List Key) (k : Key) : k ∈ distinct xs ↔ k ∈ xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    rw [distinct]
    split
    · rename_i m
      rw [ih,List.mem_cons]
      exact ⟨Or.inr,fun h => h.elim (fun e => e.symm ▸ m) id⟩
    · rw [List.mem_cons,List.mem_cons,ih]

theorem once (xs : List Key) : (distinct xs).Nodup := by
  induction xs with
  | nil => exact .nil
  | cons x xs ih =>
    rw [distinct]
    split
    · exact ih
    · rename_i m
      exact List.nodup_cons.mpr ⟨fun h => m ((retained _ _).mp h),ih⟩

def domain (ws : List Nat) := distinct (tuples ws)

theorem covers (ws : List Nat) (k : Key) : k ∈ domain ws ↔ within ws k = true := by
  rw [domain,retained,complete]

theorem separation (ws : List Nat) (ts : List (List Test)) :
    TableKeys.separate (domain ws) ts = true ↔
    ts.Pairwise (fun a b => ∀ k, within ws k = true → matchesKey a k → ¬ matchesKey b k) := by
  simp only [TableKeys.unique_exact,covers]

theorem effective (ws : List Nat) (prior : List (List Test)) (now : List Test) (k : Key) :
    k ∈ TableKeys.effective (domain ws) prior now ↔
    within ws k = true ∧ (∀ t ∈ prior, ¬ matchesKey t k) ∧ matchesKey now k := by
  rw [TableKeys.effective_exact,covers]

variable {X : Type}

theorem writable (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (request : Inverse.Request Key) (evidence : Key → Bool) (k : Key) :
    k ∈ Inverse.index (table rs fb) (domain ws) request evidence ↔
    evidence k = true ∧ ∃ e, lookup ws rs fb (some k) = .chosen e ∧
      Inverse.permits request k e.edge = true := by
  rw [candidates,covers]
  constructor
  · rintro ⟨hw,he,t,hs,hp⟩
    exact ⟨he,t,(lookup_exact _ _ _ _ _).mpr ⟨hw,hs⟩,hp⟩
  · rintro ⟨he,t,h,hp⟩
    obtain ⟨hw,hs⟩ := (lookup_exact _ _ _ _ _).mp h
    exact ⟨hw,he,t,hs,hp⟩

theorem missing_key_control :
    let a : List Test := [⟨2,2⟩]
    let b : List Test := [⟨1,1⟩]
    TableKeys.separate [[0],[1],[2]] [a,b] = true ∧
    TableKeys.separate (domain [2]) [a,b] = false ∧
    TableKeys.separate (domain [2,1]) [a ++ [⟨1,1⟩],b ++ [⟨0,1⟩]] = true ∧
    [3,2] ∉ domain [2,1] := by decide

end KeySpace
