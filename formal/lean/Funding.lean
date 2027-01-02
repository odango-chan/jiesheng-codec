import Prefixes

namespace Funding
open Budget Prefixes

/- §§6.2–3, 7. For one direction and fixed external environment, each
   continuation computes the effect and the selected remaining program
   only after admission. A local recovery schedules further actions.
   Terminal return and failure have no outgoing edges. -/
inductive Program (A D : Type) where
  | accept (x : A)
  | reject (d : D)
  | pay (event : Event) (resume : Unit → Program A D)

inductive Verdict (A D : Type) where
  | result (out : Except D A)
  | refused (site : Nat) (dim : Dim)

variable {A D : Type}

def reference : Program A D → List Event × Except D A
  | .accept x => ([],.ok x)
  | .reject d => ([],.error d)
  | .pay e k => let t := reference (k ()); (e :: t.1,t.2)

def actual (lim : Vector) : Book → Program A D → Book × Verdict A D
  | s,.accept x => (s,.result (.ok x))
  | s,.reject d => (s,.result (.error d))
  | s,.pay e k =>
    match scan lim (release s e) e.demand order with
    | none => actual lim (next s e) (k ())
    | some d => (release s e,.refused e.site d)

def lower (r : Except D A) : Outcome → Book × Verdict A D
  | .success t => (t,.result r)
  | .denied t i d => (t,.refused i d)

theorem simulation (p : Program A D) (lim : Vector) (s : Book) :
    actual lim s p = lower (reference p).2 (execute lim s (reference p).1) := by
  induction p generalizing s with
  | accept => rfl
  | reject => rfl
  | pay e k ih =>
    simp only [actual,reference,execute]
    cases scan lim (release s e) e.demand order
    · exact ih () (next s e)
    · rfl

theorem result_iff (p : Program A D) (lim : Vector) (s t : Book) (r : Except D A) :
    actual lim s p = (t,.result r) ↔
    (∀ d, required s (reference p).1 d ≤ lim d) ∧
      finish s (reference p).1 = t ∧ (reference p).2 = r := by
  rw [simulation,← and_assoc,← success_iff]
  cases execute lim s (reference p).1 <;> simp [lower]

theorem first_refusal (p : Program A D) (lim : Vector) (s t : Book) (i : Nat) (d : Dim) :
    actual lim s p = (t,.refused i d) ↔
    ∃ xs e ys, (reference p).1 = xs ++ e :: ys ∧
      (∀ k, required s xs k ≤ lim k) ∧ t = release (finish s xs) e ∧
      e.site = i ∧ scan lim t e.demand order = some d := by
  rw [simulation,← denied_iff]
  cases execute lim s (reference p).1 <;> simp [lower]

theorem rejection (p : Program A D) (s : Book) (cause : D)
    (rejected : (reference p).2 = .error cause) (lim : Vector) :
    (∀ t x, actual lim s p ≠ (t,.result (.ok x))) ∧
    ((∀ d, required s (reference p).1 d ≤ lim d) →
      actual lim s p = (finish s (reference p).1,.result (.error cause))) := by
  constructor
  · intro t x h
    have bad := ((result_iff _ _ _ _ _).mp h).2.2
    rw [rejected] at bad
    contradiction
  · exact fun paid => (result_iff _ _ _ _ _).mpr ⟨paid,rfl,rejected⟩

/- Relational source outputs need not be deterministic. Each compiled
   branch is justified by a local source rule. No rule licenses an
   arbitrary early stop. Credits play no role in selecting the branch. -/
inductive Source (A D : Type) where
  | returns (allows : A → Prop)
  | stops (cause : D)
  | action (event : Event) (rest : Source A D)

inductive Select : Source A D → Program A D → Prop
  | choose {allowed : A → Prop} {x} : allowed x → Select (.returns allowed) (.accept x)
  | halt {d} : Select (.stops d) (.reject d)
  | proceed {e src k} : Select src (k ()) → Select (.action e src) (.pay e k)

def contract : Source A D → List Event × Except D (A → Prop)
  | .returns allowed => ([],.ok allowed)
  | .stops d => ([],.error d)
  | .action e src => let t := contract src; (e :: t.1,t.2)

def allowedBy : Except D (A → Prop) → Except D A → Prop
  | .ok pred,.ok x => pred x
  | .error d,.error c => d = c
  | _,_ => False

theorem faithful {src : Source A D} {p : Program A D} (h : Select src p) :
    (reference p).1 = (contract src).1 ∧ allowedBy (contract src).2 (reference p).2 := by
  induction h with
  | choose good => exact ⟨rfl,good⟩
  | halt => exact ⟨rfl,rfl⟩
  | proceed _ ih => exact ⟨congrArg (List.cons _) ih.1,ih.2⟩

theorem complete {src : Source A D} {p : Program A D} (h : Select src p)
    (s : Book) (lim : Vector) (funded : ∀ d, required s (contract src).1 d ≤ lim d) :
    ∃ r, actual lim s p = (finish s (contract src).1,.result r) ∧
      allowedBy (contract src).2 r := by
  obtain ⟨hs,post⟩ := faithful h
  refine ⟨_,(result_iff _ _ _ _ _).mpr ⟨?_,?_,rfl⟩,post⟩ <;> rw [hs]
  exact funded

theorem choices :
    let src : Source Nat Nat := .returns (fun n => n = 1 ∨ n = 2)
    Select src (.accept 1) ∧ Select src (.accept 2) ∧
      ¬ Select src (.accept 3) ∧ ¬ Select src (.reject 7) := by
  refine ⟨.choose (Or.inl rfl),.choose (Or.inr rfl),?_,?_⟩
  · intro h
    have bad : 3 = 1 ∨ 3 = 2 := (faithful h).2
    omega
  · intro h
    exact (faithful h).2

end Funding
