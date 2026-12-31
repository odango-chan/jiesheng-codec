import Located

namespace Allowance
open Budget Prefixes Metered Spend

/- NI-P19. Translate a child against the actual entry book.
   The parent's prior high water is tested only against its own
   limit. Current occupancy, prior cumulative use and all holds
   reduce what the child can still spend. -/
def residual (lim : Vector) (s : Book) : Vector :=
  fun d => lim d - s.current d - s.held d

def Attained (s : Book) := ∀ d, peak d = true → s.current d ≤ s.high d

theorem admits (lim : Vector) (s u v : Book) (a : Demand) (d : Dim)
    (base : under lim s) (valid : Attained s) (state : Extends s u v)
    (funded : ∀ i, peak i = true → u.high i ≤ residual lim s i) :
    fits lim v a d = fits (residual lim s) u a d := by
  obtain ⟨cur,held,_,hi⟩ := state d
  obtain ⟨inside,old⟩ := base d
  have eq : need v a d ≤ lim d ↔ need u a d ≤ residual lim s d := by
    cases mode : peak d with
    | false => simp [need,mode,residual]; omega
    | true =>
      have h := hi mode (valid d mode)
      have k := old mode
      have paid := funded d mode
      simp only [need,mode,↓reduceIte,h]
      unfold residual at *
      omega
  exact Bool.eq_iff_iff.mpr (by rw [fits_exact,fits_exact,eq])

theorem gate (lim : Vector) (s u v : Book) (a : Demand) (ds : List Dim)
    (base : under lim s) (valid : Attained s) (state : Extends s u v)
    (funded : ∀ i, peak i = true → u.high i ≤ residual lim s i) :
    scan lim v a ds = scan (residual lim s) u a ds := by
  induction ds with
  | nil => rfl
  | cons d ds ih => rw [scan,scan,admits _ _ _ _ _ _ base valid state funded,ih]

variable {V D : Type}

def Rel (s : Book) (x y : Book × Located.Exit V D) :=
  Extends s x.1 y.1 ∧ x.2 = y.2

theorem equivalent (lim : Vector) (s u v : Book) (a : Located.Plan V D)
    (base : under lim s) (valid : Attained s) (state : Extends s u v)
    (funded : ∀ i, peak i = true → u.high i ≤ residual lim s i)
    (legal : Path u ((Located.trace a).1.map Located.Tick.cost)) :
    Rel s (Located.run (residual lim s) u a) (Located.run lim v a) := by
  induction a generalizing u v with
  | done r => exact ⟨state,rfl⟩
  | action e k ih =>
    have nextBase := (permission state legal.1).2
    rw [Located.run,Located.run,gate _ _ _ _ _ _ base valid nextBase funded]
    cases entry : scan (residual lim s) (release u e.cost) e.cost.demand order with
    | some d => exact ⟨nextBase,rfl⟩
    | none => exact ih () _ _ (add nextBase e.cost.demand)
        (fun i => (within entry i).2) legal.2.2

theorem first_cut (lim : Vector) (s : Book) (a : Located.Plan V D)
    (base : under lim s) (valid : Attained s)
    (legal : Path initial ((Located.trace a).1.map Located.Tick.cost))
    (i : Located.Site) (d : Dim) :
    (Located.run (residual lim s) initial a).2 = .refused i d ↔
      (Located.run lim s a).2 = .refused i d := by
  rw [(equivalent lim s initial s a base valid (empty s) (fun _ _ => Nat.zero_le _) legal).2]

theorem attainable (s : Book) (e : Event) :
    Attained (next s e) := by
  intro d h
  simp [next,commit,h,Nat.le_max_right]

theorem end_valid (s : Book) (xs : List Event) (ok : Attained s) :
    Attained (finish s xs) := by
  induction xs generalizing s with
  | nil => exact ok
  | cons e xs ih => exact ih _ (attainable s e)

inductive Tree where
  | leaf (xs : List Event) (authority : Path initial xs)
  | siblings (a b : Tree)
  | frame (openFrame : Event) (owns : Fresh openFrame)
      (body : Tree)

def close (e : Event) : Event :=
  ⟨e.site,fun d => if peak d then e.demand.debit d else 0,
    e.demand.reserve,⟨zero,zero⟩⟩

def events : Tree → List Event
  | .leaf xs _ => xs
  | .siblings a b => events a ++ events b
  | .frame e _ a => e :: (events a ++ [close e])

theorem permitted (a : Tree) : Path initial (events a) := by
  induction a with
  | leaf xs given => exact given
  | siblings a b left right =>
    rw [events,Spend.append]
    exact ⟨left,(transfer (empty _) right).1⟩
  | frame e own a ih =>
    have first : Legal initial e := by
      intro d
      rw [(own d).1,(own d).2]
      exact ⟨Nat.zero_le _,Nat.zero_le _⟩
    obtain ⟨path,state⟩ := transfer (empty (next initial e)) ih
    refine ⟨first,.inl own,(Spend.append _ _ _).mpr ⟨path,?_,.inr ?_,trivial⟩⟩
    · intro d
      obtain ⟨cur,held,_⟩ := state d
      simp only [next,commit] at cur held
      cases mode : peak d <;> simp [close,mode] <;> omega
    · intro d
      simp [close,zero]

theorem siblings (s : Book) (a b : Tree) :
    let mid := finish s (events a)
    Extends s (finish initial (events a)) mid ∧
      Extends mid (finish initial (events b)) (finish s (events (.siblings a b))) := by
  have append_end : ∀ (xs ys : List Event) (u : Book),
      finish u (xs ++ ys) = finish (finish u xs) ys := by
    intro xs ys u
    induction xs generalizing u with
    | nil => rfl
    | cons e xs ih => exact ih (next u e)
  dsimp only
  rw [events,append_end]
  exact ⟨(transfer (empty _) (permitted a)).2,(transfer (empty _) (permitted b)).2⟩

theorem sibling_limit (lim : Vector) (s : Book) (a b : Tree) (d : Dim)
    (base : under lim s) (paid : ∀ k, required s (events a) k ≤ lim k) :
    let mid := finish s (events a)
    residual lim mid d + (finish initial (events a)).current d +
      (finish initial (events a)).held d = residual lim s d ∧
    (finish s (events (.siblings a b))).current d =
      mid.current d + (finish initial (events b)).current d := by
  have state := Metered.bounded lim _ _ _ base
    ((Prefixes.success_iff _ _ _ _).mpr ⟨paid,rfl⟩)
  have inside := (state d).1
  obtain ⟨first,second⟩ := siblings s a b
  obtain ⟨cur,held,_⟩ := first d
  exact ⟨by unfold residual; omega,(second d).1⟩

end Allowance
