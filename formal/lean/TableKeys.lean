import MaskMatch
import Codebooks

namespace TableKeys
open ObjectRows

/- A2-COMMON-001/003. Source columns are not interchangeable with
   field numbers or enum numbers. The empty MASK vector means the
   default of all ones in each declared width. -/
def masks (widths supplied : List Nat) :=
  if supplied = [] then widths.map (fun w => 2^w - 1) else supplied

def build : List Nat → Key → List Nat → Option (List Test)
  | [],[],[] => some []
  | w :: ws,k :: ks,m :: ms =>
    if 1 ≤ w ∧ w ≤ 64 then
      if k < 2^w ∧ m < 2^w ∧ (k &&& m) = k then
        (build ws ks ms).map (List.cons (Test.mk k m))
      else none
    else none
  | _,_,_ => none

inductive Columns : List Nat → Key → List Nat → List Test → Prop
  | nil : Columns [] [] [] []
  | next {w ws k ks m ms tests} :
      1 ≤ w → w ≤ 64 → k < 2^w → m < 2^w → (k &&& m) = k →
      Columns ws ks ms tests →
      Columns (w :: ws) (k :: ks) (m :: ms) (⟨k,m⟩ :: tests)

theorem exact_columns (ws : List Nat) (ks : Key) (ms : List Nat) (tests : List Test) :
    build ws ks ms = some tests ↔ Columns ws ks ms tests := by
  constructor
  · induction ws generalizing ks ms tests with
    | nil =>
      cases ks with
      | cons => simp [build]
      | nil =>
        cases ms with
        | cons => simp [build]
        | nil =>
          intro h
          have he : [] = tests := Option.some.inj h
          subst tests; exact .nil
    | cons w ws ih =>
      cases ks with
      | nil => simp [build]
      | cons k ks =>
        cases ms with
        | nil => simp [build]
        | cons m ms =>
          intro h
          rw [build] at h
          split at h
          · rename_i width
            split at h
            · rename_i ok
              obtain ⟨tail,ht,rfl⟩ := (Codebooks.mapped _ _ _).mp h
              exact .next width.1 width.2 ok.1 ok.2.1 ok.2.2 (ih ks ms tail ht)
            · contradiction
          · contradiction
  · intro h
    induction h with
    | nil => rfl
    | next lo hi hk hm masked _ ih => simp [build,lo,hi,hk,hm,masked,ih]

theorem shape {ws ms : List Nat} {ks : Key} {ts : List Test} (h : Columns ws ks ms ts) :
    ws.length = ts.length ∧ ts.map Test.code = ks ∧ ts.map Test.mask = ms ∧
    ∀ t ∈ ts, MaskMatch.normalized t := by
  induction h with
  | nil => simp
  | next _ _ _ _ he _ ih =>
    simp only [List.length_cons,List.map_cons,List.forall_mem_cons]
    rw [ih.1,ih.2.1,ih.2.2.1]
    exact ⟨rfl,rfl,rfl,he,ih.2.2.2⟩

def ordinary (ws : List Nat) (key masksGiven : List Nat) :=
  if ws ≠ [] ∧ ∀ w ∈ ws, 1 ≤ w ∧ w ≤ 64 then build ws key (masks ws masksGiven)
  else none

theorem row_shape {ws : List Nat} {key masksGiven : List Nat} {ts : List Test}
    (h : ordinary ws key masksGiven = some ts) :
    ts ≠ [] ∧ ts.map Test.code = key ∧ ts.map Test.mask = masks ws masksGiven ∧
    ∀ t ∈ ts, MaskMatch.normalized t := by
  unfold ordinary at h
  split at h
  · rename_i ok
    obtain ⟨len,hs⟩ := shape ((exact_columns _ _ _ _).mp h)
    refine ⟨?_,hs⟩
    intro he
    subst ts
    exact ok.1 (by simpa using len)
  · contradiction

def separate (keys : List Key) : List (List Test) → Bool
  | [] => true
  | t :: ts => ts.all (fun u => (MaskMatch.collisions keys t u).isEmpty) && separate keys ts

theorem unique_exact (keys : List Key) (ts : List (List Test)) :
    separate keys ts = true ↔
    ts.Pairwise (fun a b => ∀ k ∈ keys, matchesKey a k → ¬ matchesKey b k) := by
  induction ts with
  | nil => simp [separate]
  | cons t ts ih =>
    simp only [separate,Bool.and_eq_true,List.all_eq_true,List.pairwise_cons,ih]
    have he : ∀ xs : List Key, xs.isEmpty = true ↔ xs = [] := by
      intro xs
      cases xs <;> simp
    simp only [he,MaskMatch.disjoint]

def effective (keys : List Key) (prior : List (List Test)) (now : List Test) :=
  keys.filter fun k => (prior.all fun t => !(tuple t k)) && tuple now k

theorem effective_exact (keys : List Key) (prior : List (List Test)) (now : List Test) (k : Key) :
    k ∈ effective keys prior now ↔
    k ∈ keys ∧ (∀ t ∈ prior, ¬ matchesKey t k) ∧ matchesKey now k := by
  have no : ∀ t, (!tuple t k) = true ↔ ¬ matchesKey t k := by
    intro t
    rw [← tuple_exact]
    cases tuple t k <;> simp
  simp only [effective,List.mem_filter,Bool.and_eq_true,List.all_eq_true,
    no,tuple_exact]

theorem table_controls :
    let a : List Test := [⟨0,2⟩]
    let b : List Test := [⟨0,3⟩]
    (ordinary [2] [0] []).map (List.map Test.mask) = some [3] ∧
    (ordinary [2] [0] [0]).map (List.map Test.mask) = some [0] ∧
    (ordinary [2] [1] [2]).isSome = false ∧
    (ordinary [2] [4] []).isSome = false ∧
    (ordinary [2,2] [1] []).isSome = false ∧
    separate [[0],[1]] [a,b] = false ∧ separate [[1],[2]] [a,b] = true ∧
    effective [[0],[1]] [a] b = [] ∧ effective [[0],[1]] [b] a = [[1]] := by decide

end TableKeys
