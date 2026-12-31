import Located
import Escrow

namespace Checkpoint
open Located Budget Prefixes

/- The old state includes cursor, indexed frames, facts, reversible
   child exports, output and pending diagnostic records. Coverage and
   usage stay in the irreversible prefix. Cleanup work is already paid.
   At the root a successful return transfers its live result to the
   caller under the chosen retention policy. -/
variable {V D : Type}

theorem same_book (a : Plan V D) (s : Book) (lim : Vector) :
    (run lim s a).1 = (Funding.actual lim s (erase a)).1 := by
  induction a generalizing s with
  | done r => cases r <;> rfl
  | action e k ih =>
    rw [run,erase,Funding.actual]
    cases scan lim (release s e.cost) e.cost.demand order
    · exact ih () _
    · rfl

def restore (base t : Book) := release t (Escrow.cleanup base t 0 0)

theorem guarded (a : Plan V D) (s : Book) (lim : Vector)
    (path : Spend.Path initial ((trace a).1.map Tick.cost))
    (entry : Metered.under lim s) :
    let t := (run lim s a).1
    Metered.under lim t ∧ Escrow.Protected s t 0 := by
  dsimp only
  rw [same_book]
  have legal : Spend.Path initial (Funding.reference (erase a)).1 := by
    rw [projection]
    exact path
  obtain ⟨l,h⟩ := Spend.retained (erase a) s lim legal
  refine ⟨Spend.bounded _ _ _ legal entry,?_⟩
  intro d
  obtain ⟨cur,held,high,_⟩ := h d
  simp only [Escrow.steps,cur,held]
  split <;> omega

theorem clean (s t : Book) (lim : Vector)
    (bound : Metered.under lim t) (h : Escrow.Protected s t 0) :
    Legal t (Escrow.cleanup s t 0 0) ∧ Metered.under lim (restore s t) ∧
    (restore s t).held = s.held ∧ (restore s t).high = t.high ∧
    (restore s t).current .live = s.current .live ∧
    (restore s t).current .depth = s.current .depth ∧
    Metered.usage (restore s t) = Metered.usage t := by
  refine ⟨(Escrow.authority _ _ _ _ h).1,?_,?_,rfl,?_,?_,?_⟩
  · intro d
    obtain ⟨le,hi⟩ := bound d
    refine ⟨?_,hi⟩
    cases m : peak d <;> simp [restore,release,m] <;> omega
  · funext d
    have held := (h d).1
    simp [restore,release,Escrow.cleanup,Escrow.steps]
    omega
  · have live := (h .live).2.1
    simp [restore,release,Escrow.cleanup,peak]
    omega
  · have depth := (h .depth).2.1
    simp [restore,release,Escrow.cleanup,peak]
    omega
  · funext d
    cases m : peak d <;> simp [Metered.usage,restore,release,m]

inductive Reason (D : Type) where
  | failed (d : D)
  | exhausted (site : Site) (dim : Dim)

def publicExit (old : V) (s : Book) :
    Book × Exit V D → V × Book × Except (Reason D) V
  | (t,.done (.ok v)) => (v,t,.ok v)
  | (t,.done (.error d)) => (old,restore s t,.error (.failed d))
  | (t,.refused i k) => (old,restore s t,.error (.exhausted i k))

theorem denial (a : Plan V D) (s t : Book) (lim : Vector) (old : V) (i : Site) (d : Dim)
    (path : Spend.Path initial ((trace a).1.map Tick.cost))
    (entry : Metered.under lim s) (bad : run lim s a = (t,.refused i d)) :
    ∃ pre e post, (trace a).1 = pre ++ e :: post ∧ e.whereAt = i ∧
      publicExit old s (run lim s a) = (old,restore s t,.error (.exhausted i d)) ∧
      Metered.usage (restore s t) = Metered.usage (finish s (pre.map Tick.cost)) ∧
      (restore s t).held = s.held ∧ (restore s t).current .live = s.current .live ∧
      (restore s t).current .depth = s.current .depth ∧
      (∀ j, required s (pre.map Tick.cost) j ≤ lim j) ∧
      ∃ front back, order = front ++ d :: back ∧
        (∀ j ∈ front, need t e.cost.demand j ≤ lim j) ∧ lim d < need t e.cost.demand d := by
  have g := guarded a s lim path entry
  rw [bad] at g
  obtain ⟨_,_,held,_,live,depth,use⟩ := clean s t lim g.1 g.2
  obtain ⟨pre,e,post,eq,loc,usage,paid,no⟩ := prior_usage _ _ _ _ _ _ bad
  rw [bad]
  exact ⟨pre,e,post,eq,loc,rfl,use.trans usage,held,live,depth,paid,first_denied _ _ _ _ _ no⟩

end Checkpoint
