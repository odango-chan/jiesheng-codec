import Separation

namespace Basis
open Separation

/- IR-P6. Project a successful local trace to its ordered primary
   access sites with the effective exclusive ceiling, and to the number
   of paid repeat attempts. A site is a structural occurrence, not a
   key or a value. The projection is deliberately permissive. Ignore
   data, allow either branch, any smaller bound (including a C6 suffix reserve) and any finite number
   of iterations. A delegate is kept fixed and has no local children.
   An interface with an extra child evaluator is outside this test. -/
inductive Kind where
  | c1 | c2 | c3 | c4 | c6
  deriving DecidableEq

def without (k : Kind) : Form → Prop
  | .primitive _ => k ≠ .c1
  | .pair _ a b => k ≠ .c2 ∧ without k a ∧ without k b
  | .region _ a => k ≠ .c3 ∧ without k a
  | .choice _ a b => k ≠ .c4 ∧ without k a ∧ without k b
  | .repeatBody _ a => k ≠ .c6 ∧ without k a
  | .delegate _ => True

abbrev Hits := List (Nat × Nat)

inductive Trace : Form → Nat → Hits → Nat → Prop
  | access {i b} : Trace (.primitive i) b [(i,b)] 0
  | external {i b} : Trace (.delegate i) b [] 0
  | seq {i a c b x y n m} : Trace a b x n → Trace c b y m →
      Trace (.pair i a c) b (x ++ y) (n+m)
  | limit {i b e a x n} : e ≤ b → Trace a e x n → Trace (.region i a) b x n
  | yes {i a c b x n} : Trace a b x n → Trace (.choice i a c) b x n
  | no {i a c b x n} : Trace c b x n → Trace (.choice i a c) b x n
  | zero {i a b} : Trace (.repeatBody i a) b [] 0
  | more {i a b e x y n m} : e ≤ b → Trace a e x n → Trace (.repeatBody i a) b y m →
      Trace (.repeatBody i a) b (x ++ y) (n+m+1)

def straight : Form → List Nat
  | .primitive i => [i]
  | .pair _ a b => straight a ++ straight b
  | .region _ a => straight a
  | _ => []

def size : Form → Nat
  | .primitive _ => 1
  | .pair _ a b | .choice _ a b => size a + size b
  | .region _ a => size a
  | _ => 0

variable {f : Form} {b n : Nat} {xs : Hits}

theorem no_access (h : Trace f b xs n) (free : without .c1 f) : xs = [] := by
  induction h with
  | access => exact False.elim (free rfl)
  | external | zero => rfl
  | seq _ _ ih jh => rw [ih free.2.1,jh free.2.2]; rfl
  | limit _ _ ih => exact ih free.2
  | yes _ ih => exact ih free.2.1
  | no _ ih => exact ih free.2.2
  | more _ _ _ ih jh => rw [ih free.2,jh free]; rfl

theorem single (h : Trace f b xs n) (free : without .c2 f) (nonePaid : n = 0) :
    xs.length ≤ 1 := by
  induction h with
  | access | external | zero => simp
  | seq => exact False.elim (free.1 rfl)
  | limit _ _ ih => exact ih free.2 nonePaid
  | yes _ ih => exact ih free.2.1 nonePaid
  | no _ ih => exact ih free.2.2 nonePaid
  | more => omega

theorem inherited (h : Trace f b xs n) (free : without .c3 f) (nonePaid : n = 0) :
    ∀ x ∈ xs, x.2 = b := by
  induction h with
  | access => simp
  | external | zero => simp
  | limit => exact False.elim (free.1 rfl)
  | seq _ _ ih jh =>
    intro x hx
    exact (List.mem_append.mp hx).elim (ih free.2.1 (by omega) x) (jh free.2.2 (by omega) x)
  | yes _ ih => exact ih free.2.1 nonePaid
  | no _ ih => exact ih free.2.2 nonePaid
  | more => omega

theorem fixed (h : Trace f b xs n) (free : without .c4 f) (nonePaid : n = 0) :
    xs.map Prod.fst = straight f := by
  induction h with
  | access | external | zero => rfl
  | seq _ _ ih jh =>
    rw [straight,List.map_append,ih free.2.1 (by omega),jh free.2.2 (by omega)]
  | limit _ _ ih => exact ih free.2 nonePaid
  | yes | no => exact False.elim (free.1 rfl)
  | more => omega

theorem finite (h : Trace f b xs n) (free : without .c6 f) :
    xs.length ≤ size f ∧ n = 0 := by
  induction h with
  | access | external => exact ⟨Nat.le_refl _,rfl⟩
  | seq _ _ ih jh =>
    obtain ⟨ha,ea⟩ := ih free.2.1
    obtain ⟨hb,eb⟩ := jh free.2.2
    rw [List.length_append,size,ea,eb]
    exact ⟨Nat.add_le_add ha hb,rfl⟩
  | limit _ _ ih => exact ih free.2
  | yes _ ih =>
    have ht := ih free.2.1
    rw [size]
    omega
  | no _ ih =>
    have ht := ih free.2.2
    rw [size]
    omega
  | zero | more => exact False.elim (free.1 rfl)

theorem c1 :
    Trace (.primitive 3) 8 [(3,8)] 0 ∧
      ¬ ∃ g, without .c1 g ∧ Trace g 8 [(3,8)] 0 := by
  refine ⟨.access,?_⟩
  rintro ⟨_,h,t⟩
  have e := no_access t h
  contradiction

theorem c2 :
    Trace (.pair 0 (.primitive 1) (.primitive 2)) 8 [(1,8),(2,8)] 0 ∧
      ¬ ∃ g, without .c2 g ∧ Trace g 8 [(1,8),(2,8)] 0 := by
  refine ⟨.seq (x := [(1,8)]) (y := [(2,8)]) (n := 0) (m := 0) .access .access,?_⟩
  rintro ⟨_,h,t⟩
  have bad : 2 ≤ 1 := single t h rfl
  omega

theorem c3 :
    Trace (.region 0 (.primitive 1)) 24 [(1,16)] 0 ∧
      ¬ ∃ g, without .c3 g ∧ Trace g 24 [(1,16)] 0 := by
  refine ⟨.limit (e := 16) (by decide) .access,?_⟩
  rintro ⟨_,h,t⟩
  have bad : 16 = 24 := inherited t h rfl (1,16) (by simp)
  contradiction

def branch := Form.choice 0 (.primitive 1) (.primitive 2)

theorem c4 :
    Trace branch 8 [(1,8)] 0 ∧ Trace branch 8 [(2,8)] 0 ∧
      ¬ ∃ g, without .c4 g ∧ Trace g 8 [(1,8)] 0 ∧ Trace g 8 [(2,8)] 0 := by
  refine ⟨.yes .access,.no .access,?_⟩
  rintro ⟨_,h,t,u⟩
  have bad : [1] = ([2] : List Nat) := (fixed t h rfl).trans (fixed u h rfl).symm
  exact (by decide : ([1] : List Nat) ≠ [2]) bad

theorem attempts (m b : Nat) :
    Trace (.repeatBody 0 (.primitive 1)) b (List.replicate m (1,b)) m := by
  induction m with
  | zero => exact .zero
  | succ m ih =>
    rw [List.replicate_succ]
    simpa only [List.singleton_append,Nat.zero_add] using
      (Trace.more (i := 0) (Nat.le_refl _) Trace.access ih)

theorem c6 (g : Form) (free : without .c6 g) :
    ∃ m, Trace (.repeatBody 0 (.primitive 1)) m (List.replicate m (1,m)) m ∧
      ∀ k, ¬ Trace g m (List.replicate m (1,m)) k := by
  refine ⟨size g + 1,attempts _ _,?_⟩
  intro k h
  have bad := (finite h free).1
  rw [List.length_replicate] at bad
  omega

theorem paid_witness :
    Trace (.repeatBody 0 (.primitive 1)) 8 [(1,8)] 1 ∧
      ¬ ∃ g, without .c6 g ∧ Trace g 8 [(1,8)] 1 := by
  refine ⟨attempts 1 8,?_⟩
  rintro ⟨_,h,t⟩
  have bad := (finite t h).2
  contradiction

theorem reserve_witness :
    Trace (.repeatBody 0 (.primitive 1)) 16 [(1,8),(1,16)] 2 := by
  exact Trace.more (e := 8) (by decide) (.access (i := 1)) (attempts 1 16)

end Basis
