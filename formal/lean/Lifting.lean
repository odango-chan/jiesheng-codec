import Sequences

namespace Lifting

/- §8.4. C includes the current phase, pending continuation, invocation
   state and fixed mode. Each event uses absolute coordinates and ledger
   baselines, so trace joining is concatenation. R includes failed exits.
   The relation first can have any number of external alternatives. -/
inductive Action (C E R : Type) where
  | stop (events : List E) (exit : R)
  | next (events : List E) (target : C)

structure Machine (C E R : Type) where
  first : C → Action C E R → Prop
  enabled : C → Action C E R → Prop
  entry : C → Prop
  link : C → List E → C → Prop
  post : C → List E → R → Prop

variable {C E R : Type}

inductive Finishes (m : Machine C E R) : C → List E → R → Prop
  | stop {c t r} : m.first c (.stop t r) → Finishes m c t r
  | next {c p b t r} : m.first c (.next p b) → Finishes m b t r →
      Finishes m c (p ++ t) r

inductive Stuck (m : Machine C E R) : C → Prop
  | here {c} : (∀ a, ¬ m.first c a) → Stuck m c
  | later {c p b} : m.first c (.next p b) → Stuck m b → Stuck m c

def Diverges (m : Machine C E R) (c : C) : Prop :=
  ∃ path : Nat → C, path 0 = c ∧ ∀ i, ∃ p, m.first (path i) (.next p (path (i+1)))

def Local (m : Machine C E R) (c : C) : Prop :=
  (∀ a, m.enabled c a ↔ m.first c a) ∧
  (∃ a, m.enabled c a) ∧
  (∀ t r, m.enabled c (.stop t r) → m.post c t r) ∧
  ∀ p b, m.enabled c (.next p b) →
    m.entry b ∧ m.link c p b ∧
    ∀ t r, m.post b t r → m.post c (p ++ t) r

def Safe (m : Machine C E R) (c : C) : Prop :=
  (∃ t r, Finishes m c t r) ∧
  (∀ t r, Finishes m c t r → m.post c t r) ∧
  ¬ Stuck m c ∧ ¬ Diverges m c

theorem continuation (m : Machine C E R) (c : C) (h : Local m c)
    (tail : ∀ p b, m.enabled c (.next p b) → Safe m b) :
    Safe m c := by
  obtain ⟨same,⟨a,ha⟩,last,step⟩ := h
  refine ⟨?_,?_,?_,?_⟩
  · cases a with
    | stop t r => exact ⟨t,r,.stop ((same _).mp ha)⟩
    | next p b =>
      obtain ⟨t,r,run⟩ := (tail p b ha).1
      exact ⟨p++t,r,.next ((same _).mp ha) run⟩
  · intro t r run
    cases run with
    | stop h => exact last _ _ ((same _).mpr h)
    | next h rest =>
      have yes := (same _).mpr h
      exact (step _ _ yes).2.2 _ _ ((tail _ _ yes).2.1 _ _ rest)
  · intro stuck
    cases stuck with
    | here no => exact no _ ((same _).mp ha)
    | later h bad => exact (tail _ _ ((same _).mpr h)).2.2.1 bad
  · rintro ⟨path,start,edges⟩
    obtain ⟨p,first⟩ := edges 0
    rw [start] at first
    exact (tail _ _ ((same _).mpr first)).2.2.2
      ⟨fun n => path (n+1),rfl,fun n => edges (n+1)⟩

theorem lift_all (m : Machine C E R) (lt : C → C → Prop) (wf : WellFounded lt)
    (rules : ∀ c, m.entry c → Local m c)
    (rank : ∀ c, m.entry c → ∀ p b, m.enabled c (.next p b) → lt b c)
    (root : C) (start : m.entry root) : Safe m root := by
  induction root using wf.induction with
  | h c ih =>
    have rule := rules c start
    apply continuation m c rule
    intro p b edge
    exact ih b (rank c start p b edge) (rule.2.2.2 p b edge).1

theorem every_transfer (m : Machine C E R) (lt : C → C → Prop) (wf : WellFounded lt)
    (rules : ∀ c, m.entry c → Local m c)
    (rank : ∀ c, m.entry c → ∀ p b, m.enabled c (.next p b) → lt b c)
    (c b : C) (p : List E) (start : m.entry c) (edge : m.enabled c (.next p b)) :
    m.link c p b ∧ ∃ t r, Finishes m b t r ∧ Finishes m c (p ++ t) r := by
  have rule := rules c start
  obtain ⟨hb,link,_⟩ := rule.2.2.2 p b edge
  obtain ⟨t,r,run⟩ := (lift_all m lt wf rules rank b hb).1
  exact ⟨link,t,r,run,.next ((rule.1 _).mp edge) run⟩

end Lifting
