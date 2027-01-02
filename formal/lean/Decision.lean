import Budget

namespace Decision

/- A3-COMMON-005/016. Generalize select_branch_some_mem and
   select_branch_none_of_all_false from NAS #152 BranchSelectionProof.lean
   at e87ce8adf53550152b2f3858e69aecd599a373fd,
   blob 33ced38019755863c376991a7ec156cf4e5371c9.
   Work only after typed columns are available. The ordinary predicates
   are total. A miss is distinct from denial and from an unavailable key.
   K is the complete tuple, T the selected scoped result. -/
structure Row (K T : Type) where
  site : Nat
  test : K → Bool
  value : T

variable {K T : Type}

def Effective (k : K) (rows : List (Row K T)) (r : Row K T) : Prop :=
  ∃ pre post, rows = pre ++ r :: post ∧
    (∀ x ∈ pre, x.test k = false) ∧ r.test k = true

def select (k : K) : List (Row K T) → Option (Row K T)
  | [] => none
  | r :: rs => if r.test k then some r else select k rs

theorem miss (k : K) (rs : List (Row K T)) :
    select k rs = none ↔ ∀ r ∈ rs, r.test k = false := by
  induction rs with
  | nil => simp [select]
  | cons r rs ih => cases h : r.test k <;> simp [select,h,ih]

theorem skip (k : K) (pre post : List (Row K T))
    (no : ∀ x ∈ pre, x.test k = false) :
    select k (pre ++ post) = select k post := by
  induction pre with
  | nil => rfl
  | cons r rs ih =>
    obtain ⟨h,hs⟩ := List.forall_mem_cons.mp no
    simp [select,h,ih hs]

theorem hit (k : K) (rs : List (Row K T)) (r : Row K T) :
    select k rs = some r ↔ Effective k rs r := by
  constructor
  · induction rs with
    | nil => intro h; contradiction
    | cons x xs ih =>
      rw [select]
      split
      · rename_i yes
        intro h
        obtain rfl := Option.some.inj h
        exact ⟨[],xs,rfl,by simp,yes⟩
      · rename_i no
        intro h
        obtain ⟨pre,post,rfl,bad,yes⟩ := ih h
        exact ⟨x::pre,post,rfl,List.forall_mem_cons.mpr ⟨by simpa using no,bad⟩,yes⟩
  · rintro ⟨pre,post,rfl,bad,yes⟩
    rw [skip _ _ _ bad,select,if_pos yes]

theorem unique {k : K} {rs : List (Row K T)} {a b : Row K T}
    (ha : Effective k rs a) (hb : Effective k rs b) : a = b :=
  Option.some.inj (((hit _ _ _).mpr ha).symm.trans ((hit _ _ _).mpr hb))

theorem unordered (k : K) (rs : List (Row K T))
    (disjoint : ∀ x ∈ rs, ∀ y ∈ rs, x.test k = true → y.test k = true → x = y)
    (r : Row K T) : select k rs = some r ↔ r ∈ rs ∧ r.test k = true := by
  constructor
  · intro h
    obtain ⟨pre,post,rfl,_,yes⟩ := (hit _ _ _).mp h
    exact ⟨by simp,yes⟩
  · rintro ⟨hr,yes⟩
    cases h : select k rs with
    | none =>
      have absent := (miss _ _).mp h r hr
      simp [yes] at absent
    | some x =>
      obtain ⟨pre,post,eq,_,ok⟩ := (hit _ _ _).mp h
      exact congrArg some (disjoint x (by rw [eq]; simp) r hr ok yes)

/- R2. Projection to evaluation steps for an already scheduled decision
   at a fixed position, phase and indexed path. No extra fee on miss. -/
def visits (k : K) : List (Row K T) → List Nat
  | [] => []
  | r :: rs => r.site :: (if r.test k then [] else visits k rs)

inductive Answer (K T : Type) where
  | denied (site : Nat)
  | done (value : Option (Row K T)) (remaining : Nat)

def probe (k : K) : List (Row K T) → Nat → List Nat × Answer K T
  | [], n => ([],.done none n)
  | r :: _, 0 => ([],.denied r.site)
  | r :: rs, n+1 =>
    if r.test k then ([r.site],.done (some r) n)
    else
      let result := probe k rs n
      (r.site :: result.1,result.2)

theorem paid (k : K) (rs : List (Row K T)) (n : Nat) :
    (probe k rs n).1 = (visits k rs).take n := by
  induction rs generalizing n with
  | nil => simp [probe,visits]
  | cons r rs ih =>
    cases n with
    | zero => rfl
    | succ n => cases h : r.test k <;> simp [probe,visits,h,ih]

theorem denied (k : K) (rs : List (Row K T)) (n i : Nat) :
    (probe k rs n).2 = .denied i ↔ (visits k rs)[n]? = some i := by
  induction rs generalizing n with
  | nil => simp [probe,visits]
  | cons r rs ih =>
    cases n with
    | zero => simp [probe,visits]
    | succ n => cases h : r.test k <;> simp [probe,visits,h,ih]

theorem decided (k : K) (rs : List (Row K T)) (n left : Nat) (x : Option (Row K T)) :
    (probe k rs n).2 = .done x left ↔
      select k rs = x ∧ (visits k rs).length + left = n := by
  induction rs generalizing n with
  | nil => simp [probe,visits,select,eq_comm]
  | cons r rs ih =>
    cases n with
    | zero => simp [probe,visits]
    | succ n =>
      cases h : r.test k <;> simp [probe,visits,select,h,ih,Nat.succ_add,eq_comm]

theorem control :
    let r : Row Nat Nat := ⟨9,fun k => k == 0,7⟩
    let s : Row Nat Nat := ⟨3,fun _ => true,8⟩
    (probe 0 [r,s] 1).1 = [9] ∧
    (probe 1 [r,s] 1).2 = .denied 3 ∧
    (probe 1 [r,s] 3).2 = .done (some s) 1 ∧
    (probe 1 [r] 1).2 = .done none 0 := by
  exact ⟨rfl,rfl,rfl,rfl⟩

end Decision
