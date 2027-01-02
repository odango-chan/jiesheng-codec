import Checkpoint
import Allowance
import Worklist

namespace Invocation
open Budget Prefixes Located Allowance Spend

/- §§6.3 and 7. A staged value includes all reversible state.
   Only a successful return can create work for the next sibling.
   A failed return has no cleanup actions in its unpaid suffix.
   The enclosing checkpoint owns its already prepaid unwind. -/
variable {V D : Type}

structure Job (V D : Type) where
  plan : Plan V D
  authority : Path initial ((trace plan).1.map Tick.cost)

def chain : Plan V D → (V → Plan V D) → Plan V D
  | .done (.error d),_ => .done (.error d)
  | .done (.ok v),k => k v
  | .action e later,k => .action e (fun _ => chain (later ()) k)

def thenRun (lim : Vector) (k : V → Plan V D) :
    Book × Exit V D → Book × Exit V D
  | (b,.done (.ok v)) => run lim b (k v)
  | stopped => stopped

theorem actual (p : Plan V D) (k : V → Plan V D) (lim : Vector) (b : Book) :
    run lim b (chain p k) = thenRun lim k (run lim b p) := by
  induction p generalizing b with
  | done r => cases r <;> rfl
  | action e f ih =>
    rw [chain,run,run]
    cases scan lim (release b e.cost) e.cost.demand order with
    | none => exact ih () _
    | some => rfl

def extra (k : V → Plan V D) : Except D V → List Tick
  | .ok v => (trace (k v)).1
  | .error _ => []

theorem trace_chain (p : Plan V D) (k : V → Plan V D) :
    (trace (chain p k)).1 = (trace p).1 ++ extra k (trace p).2 := by
  induction p with
  | done r => cases r <;> rfl
  | action e f ih => simp only [chain,trace,ih,List.cons_append]

def after (a : Job V D) (k : V → Job V D) : Job V D where
  plan := chain a.plan (fun v => (k v).plan)
  authority := by
    rw [trace_chain,List.map_append,Spend.append]
    refine ⟨a.authority,?_⟩
    cases (trace a.plan).2 with
    | error => exact trivial
    | ok v => exact (transfer (empty _) (k v).authority).1

def leave (e : Tick) (v : V) : Plan V D :=
  .action ⟨e.whereAt,Allowance.close e.cost⟩ (fun _ => .done (.ok v))

def frame (e : Tick) (fresh : Fresh e.cost) (a : Job V D) : Job V D where
  plan := .action e (fun _ => chain a.plan (leave e))
  authority := by
    simp only [trace,List.map_cons,trace_chain,List.map_append]
    have both := permitted (.frame e.cost fresh (.leaf _ a.authority))
    cases (trace a.plan).2 with
    | ok => exact both
    | error =>
      simp only [extra,List.map_nil,List.append_nil]
      exact ⟨both.1,both.2.1,((Spend.append _ _ _).mp both.2.2).1⟩

theorem child (lim : Vector) (s : Book) (a : Job V D)
    (base : Metered.under lim s) (valid : Attained s) :
    Rel s (run (residual lim s) initial a.plan) (run lim s a.plan) :=
  equivalent _ _ _ _ _ base valid (empty s) (fun _ _ => Nat.zero_le _) a.authority

theorem handoff (lim : Vector) (s mid : Book) (a : Job V D) (k : V → Job V D)
    (base : Metered.under lim s) (valid : Attained s)
    (v : V) (accepted : run lim s a.plan = (mid,.done (.ok v))) :
    Rel mid (run (residual lim mid) initial (k v).plan)
      (run lim s (after a k).plan) ∧
    ∀ d, residual lim mid d +
      (run (residual lim s) initial a.plan).1.current d +
      (run (residual lim s) initial a.plan).1.held d = residual lim s d := by
  have first := child lim s a base valid
  have bound := (Checkpoint.guarded a.plan s lim a.authority base).1
  rw [accepted] at first bound
  have reached : Attained mid :=
    ((Located.full _ _ _ _ _).mp accepted).2.1 ▸
      end_valid s ((trace a.plan).1.map Tick.cost) valid
  refine ⟨?_,?_⟩
  · simp only [after,actual,accepted,thenRun]
    exact child _ _ _ bound reached
  · intro d
    obtain ⟨cur,held,_⟩ := first.1 d
    have inside := (bound d).1
    dsimp only at cur held inside
    unfold residual at cur held ⊢
    omega

theorem stopped (lim : Vector) (s t : Book) (a : Job V D) (k : V → Job V D)
    (i : Site) (d : Dim) (h : run lim s a.plan = (t,.refused i d)) :
    run lim s (after a k).plan = (t,.refused i d) := by
  simp only [after,actual,h,thenRun]

theorem rollback (lim : Vector) (s mid t : Book) (a : Job V D) (k : V → Job V D)
    (base : Metered.under lim s) (old v : V) (cause : D)
    (commitChild : run lim s a.plan = (mid,.done (.ok v)))
    (later : run lim mid (k v).plan = (t,.done (.error cause))) :
    Checkpoint.publicExit old s (run lim s (after a k).plan) =
      (old,Checkpoint.restore s t,.error (.failed cause)) ∧
    Metered.usage (Checkpoint.restore s t) = Metered.usage t ∧
    (Checkpoint.restore s t).held = s.held ∧
    (Checkpoint.restore s t).current .live = s.current .live ∧
    (Checkpoint.restore s t).current .depth = s.current .depth := by
  have out : run lim s (after a k).plan = (t,.done (.error cause)) := by
    simp only [after,actual,commitChild,thenRun,later]
  have g := Checkpoint.guarded _ _ _ (after a k).authority base
  rw [out] at g ⊢
  obtain ⟨_,_,held,_,live,depth,use⟩ := Checkpoint.clean s t lim g.1 g.2
  exact ⟨rfl,use,held,live,depth⟩

theorem refused (lim : Vector) (s mid t : Book) (a : Job V D) (k : V → Job V D)
    (base : Metered.under lim s) (old v : V) (i : Site) (d : Dim)
    (commitChild : run lim s a.plan = (mid,.done (.ok v)))
    (later : run lim mid (k v).plan = (t,.refused i d)) :
    Checkpoint.publicExit old s (run lim s (after a k).plan) =
      (old,Checkpoint.restore s t,.error (.exhausted i d)) ∧
    ∃ pre e post, (trace (after a k).plan).1 = pre ++ e :: post ∧
      e.whereAt = i ∧ Metered.usage (Checkpoint.restore s t) =
        Metered.usage (finish s (pre.map Tick.cost)) ∧
      (∀ j, required s (pre.map Tick.cost) j ≤ lim j) ∧
      ∃ front back, order = front ++ d :: back ∧
        (∀ j ∈ front, need t e.cost.demand j ≤ lim j) ∧ lim d < need t e.cost.demand d := by
  have out : run lim s (after a k).plan = (t,.refused i d) := by
    simp only [after,actual,commitChild,thenRun,later]
  obtain ⟨pre,e,post,eq,loc,err,use,_,_,_,paid,no⟩ :=
    Checkpoint.denial _ _ _ _ old _ _ (after a k).authority base out
  exact ⟨err,pre,e,post,eq,loc,use,paid,no⟩

end Invocation
