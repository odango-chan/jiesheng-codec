import Budget

namespace Prefixes
open Budget

/- A3-COMMON-012. A logical schedule is fixed independently of limits.
   Releasing occupancy never gives back cumulative usage. A reservation
   is removed before conversion, with checked ownership owed by the site.
   High water is attained usage and excludes unused holds. -/
structure Event where
  site : Nat
  free : Vector
  unhold : Vector
  demand : Demand

def release (s : Book) (e : Event) : Book where
  current d := if peak d then s.current d - e.free d else s.current d
  high := s.high
  held d := s.held d - e.unhold d

def Legal (s : Book) (e : Event) : Prop :=
  ∀ d, e.unhold d ≤ s.held d ∧
    e.free d ≤ (if peak d then s.current d else 0)

theorem release_exact {s : Book} {e : Event} (ok : Legal s e) (d : Dim) :
    (release s e).held d + e.unhold d = s.held d ∧
    (release s e).current d + e.free d = s.current d ∧
    (release s e).high d = s.high d := by
  obtain ⟨x,y⟩ := ok d
  cases h : peak d <;> simp [release,h] at y ⊢ <;> omega

/- State changes up to an event are logical and budget-independent.
   The caller releases only after the independently scheduled cleanup. -/
def next (s : Book) (e : Event) := commit (release s e) e.demand

def finish : Book → List Event → Book
  | s, [] => s
  | s, e :: es => finish (next s e) es

def required : Book → List Event → Vector
  | _, [], _ => 0
  | s, e :: es, d =>
    max (need (release s e) e.demand d) (required (next s e) es d)

inductive Outcome where
  | success (s : Book)
  | denied (s : Book) (site : Nat) (d : Dim)

def execute (lim : Vector) : Book → List Event → Outcome
  | s, [] => .success s
  | s, e :: es =>
    match scan lim (release s e) e.demand order with
    | some d => .denied (release s e) e.site d
    | none => execute lim (next s e) es

theorem success_iff (lim : Vector) (s t : Book) (es : List Event) :
    execute lim s es = .success t ↔
      (∀ d, required s es d ≤ lim d) ∧ finish s es = t := by
  induction es generalizing s with
  | nil => simp [execute,required,finish]
  | cons e es ih =>
    rw [execute, finish]
    have bound : (∀ d, required s (e :: es) d ≤ lim d) ↔
        scan lim (release s e) e.demand order = none ∧
        ∀ d, required (next s e) es d ≤ lim d := by
      rw [grant]
      simp only [required,Nat.max_le,forall_and]
    rw [bound]
    cases h : scan lim (release s e) e.demand order <;> simp [ih]

theorem append_run (lim : Vector) (s : Book) (xs ys : List Event) :
    execute lim s (xs ++ ys) =
      match execute lim s xs with
      | .success t => execute lim t ys
      | .denied t site d => .denied t site d := by
  induction xs generalizing s with
  | nil => rfl
  | cons e xs ih =>
    simp only [List.cons_append,execute]
    cases scan lim (release s e) e.demand order
    · exact ih _
    · rfl

theorem denied_iff (lim : Vector) (s t : Book) (es : List Event) (i : Nat) (d : Dim) :
    execute lim s es = .denied t i d ↔
      ∃ xs e ys, es = xs ++ e :: ys ∧
        (∀ k, required s xs k ≤ lim k) ∧ t = release (finish s xs) e ∧
        e.site = i ∧ scan lim t e.demand order = some d := by
  constructor
  · induction es generalizing s with
    | nil => intro h; contradiction
    | cons e es ih =>
      rw [execute]
      cases h : scan lim (release s e) e.demand order with
      | some j =>
        intro bad
        obtain ⟨rfl,rfl,rfl⟩ := Outcome.denied.inj bad
        exact ⟨[],e,es,rfl,fun _ => Nat.zero_le _,rfl,rfl,h⟩
      | none =>
        intro bad
        obtain ⟨xs,f,ys,rfl,ok,ht,hi,hf⟩ := ih _ bad
        exact ⟨e :: xs,f,ys,rfl,fun k => Nat.max_le.mpr
          ⟨(grant _ _ _).mp h k,ok k⟩,ht,hi,hf⟩
  · rintro ⟨xs,e,ys,rfl,ok,rfl,rfl,h⟩
    have good := (success_iff lim s (finish s xs) xs).mpr ⟨ok,rfl⟩
    rw [append_run,good]
    simp [execute,h]

theorem prefix_bound (s : Book) (xs ys : List Event) (d : Dim) :
    required s xs d ≤ required s (xs ++ ys) d := by
  induction xs generalizing s with
  | nil => exact Nat.zero_le _
  | cons x xs ih =>
    simp only [List.cons_append,required]
    have h := ih (next s x)
    omega

theorem sufficient (s : Book) (es : List Event) :
    execute (required s es) s es = .success (finish s es) :=
  (success_iff _ _ _ _).mpr ⟨fun _ => Nat.le_refl _,rfl⟩

theorem peak_control :
    let one : Vector := fun d => if d = .depth then 1 else 0
    let enter : Event := ⟨0,zero,zero,⟨one,zero⟩⟩
    let leave : Event := ⟨1,one,zero,⟨zero,zero⟩⟩
    required initial [enter,leave,enter] .depth = 1 ∧
    required initial [enter,enter] .depth = 2 ∧
    (finish initial [enter,leave]).high .depth = 1 ∧
    (finish initial [enter,leave]).current .depth = 0 := by decide

end Prefixes
