import Spend
import Handoff

namespace ChildLease
open Budget Prefixes Reserve

/- C10, NAS-R08. Validate release authority from an empty private
   account before accepting a report. The caller still has to bind
   the trace to the actual isolated child. Invalid ownership and
   missing evidence both lose the entire usage certificate. -/
def checked : Option (List Event) → Option (List Event)
  | none => none
  | some xs => if Spend.verify initial xs then some xs else none

variable {R : Type}

def sanitize (r : Metered.Record R) : Metered.Record R :=
  {r with evidence := checked r.evidence}

theorem evidence (cap : Vector) (xs : List Event) (u : Vector) :
    Metered.account cap (checked (some xs)) = some u ↔
      Spend.Path initial xs ∧ (∀ d, required initial xs d ≤ cap d) ∧
      Metered.usage (finish initial xs) = u := by
  rw [checked]
  split
  · rename_i valid
    rw [Metered.exact_report,← Spend.verify_exact,valid,eq_self,true_and]
  · rename_i invalid
    have bad := mt (Spend.verify_exact initial xs).mpr invalid
    simp [Metered.account,bad]

theorem conservative_cut (s : Book) (cap : Vector) (p w : Nat)
    (r : Metered.Record R) (bad : checked r.evidence = none) :
    let c := Delegate.finish s cap p w (Metered.response cap (sanitize r))
    c.verdict = .badUsage ∧ c.status = .upperBound ∧
    c.book = reconcile (reserve s cap) cap cap ∧ c.calls = 1 := by
  have lost : (sanitize r).evidence = none := bad
  simp only [Delegate.finish,Metered.response,lost,Metered.account,settle]
  exact ⟨trivial,trivial,trivial,trivial⟩

/- One externally observable handoff request. The internal conversion
   and release are fully covered. They cannot introduce a new cut.
   A peak debit represents occupancy at the child's peak relative to
   the caller. Child memory retained by the caller is a separate event. -/
def hold (site : Nat) (cap : Vector) : Event :=
  ⟨site,zero,zero,request cap⟩

def convert (site : Nat) (cap u : Vector) : Event :=
  ⟨site,zero,cap,⟨u,zero⟩⟩

def drop (site : Nat) (u : Vector) : Event :=
  ⟨site,fun d => if peak d then u d else 0,zero,⟨zero,zero⟩⟩

def events (site : Nat) (cap u : Vector) :=
  [hold site cap,convert site cap u,drop site u]

theorem held (s : Book) (p : Nat) (cap : Vector) :
    release s (hold p cap) = s ∧ next s (hold p cap) = reserve s cap := by
  have eq := Spend.unchanged s (hold p cap) (fun _ => ⟨rfl,rfl⟩)
  exact ⟨eq,by rw [next,eq] <;> rfl⟩

theorem authority (s : Book) (p : Nat) (cap u : Vector) (ok : Certified cap u) :
    let b := reserve s cap
    let c := next b (convert p cap u)
    Legal b (convert p cap u) ∧ Spend.Covered (convert p cap u) ∧
    Legal c (drop p u) ∧ Spend.Covered (drop p u) := by
  refine ⟨?_,?_,?_,?_⟩
  · intro d
    simp [reserve,commit,request,convert,zero]
  · intro d
    simpa [convert,zero] using ok d
  · intro d
    cases mode : peak d <;> simp [drop,mode,next,commit,convert,zero]
  · intro d
    simp [drop,zero]

theorem certified (p : Nat) (cap u : Vector) (ok : Certified cap u) :
    Spend.Path initial (events p cap u) := by
  obtain ⟨h,paid,g,released⟩ := authority initial p cap u ok
  rw [events,Spend.Path,(held initial p cap).2]
  exact ⟨fun d => ⟨Nat.zero_le _,Nat.zero_le _⟩,.inl (fun _ => ⟨rfl,rfl⟩),
    h,.inr paid,g,.inr released,trivial⟩

theorem translated (s : Book) (p : Nat) (cap u : Vector) :
    finish s (events p cap u) = reconcile (reserve s cap) cap u := by
  rw [events,finish,(held _ _ _).2,finish,finish,finish]
  have same : ∀ a b : Book, (∀ d, a.current d = b.current d) →
      (∀ d, a.high d = b.high d) → (∀ d, a.held d = b.held d) → a = b := by
    rintro ⟨c,h,r⟩ ⟨c',h',r'⟩ ec eh er
    obtain rfl : c = c' := funext ec
    obtain rfl : h = h' := funext eh
    obtain rfl : r = r' := funext er
    rfl
  apply same <;> intro d <;> cases mode : peak d <;>
    simp [next,release,convert,drop,commit,reconcile,mode,zero] <;> omega

theorem execute_once (lim : Vector) (s : Book) (p : Nat) (cap u : Vector)
    (ok : Certified cap u) :
    execute lim s (events p cap u) =
      match scan lim s (request cap) order with
      | some d => .denied s p d
      | none => .success (reconcile (reserve s cap) cap u) := by
  obtain ⟨legal,paid,free,done⟩ := authority s p cap u ok
  rw [← translated s p,events,execute,(held _ _ _).1,finish,(held _ _ _).2]
  cases gate : scan lim s (request cap) order with
  | some d => simp [hold,gate]
  | none =>
    have first := Spend.guaranteed lim _ _ (Budget.within gate) legal paid
    have last := Spend.guaranteed lim _ _ (Budget.within first) free done
    have start : scan lim s (hold p cap).demand order = none := gate
    rw [start]
    change execute lim (reserve s cap) [convert p cap u,drop p u] = _
    change scan lim (release (reserve s cap) (convert p cap u)) (convert p cap u).demand order = none at first
    change scan lim (release (next (reserve s cap) (convert p cap u)) (drop p u)) (drop p u).demand order = none at last
    rw [execute,first]
    change execute lim (next (reserve s cap) (convert p cap u)) [drop p u] = _
    rw [execute,last] <;> rfl

theorem actual_report (s : Book) (p w : Nat) (cap : Vector) (r : Metered.Record R) :
    let trace := (sanitize r).evidence
    let u := (Metered.account cap trace).getD cap
    let c := Delegate.finish s cap p w (Metered.response cap (sanitize r))
    Certified cap u ∧ Spend.Path initial (events p cap u) ∧
      c.book = finish s (events p cap u) ∧
      c.status = if (Metered.account cap trace).isSome then .exactUsage else .upperBound := by
  let trace := (sanitize r).evidence
  have z := (Metered.settles s cap trace).2.2
  dsimp only
  rw [translated]
  unfold Delegate.finish Metered.response
  dsimp only
  cases e : Metered.account cap (sanitize r).evidence with
  | none =>
    have full : Certified cap cap := fun _ => Nat.le_refl _
    exact ⟨full,certified _ _ _ full,rfl,rfl⟩
  | some u =>
    have bound := Metered.cap_valid _ _ _ e
    unfold trace at z
    rw [e] at z
    have exactCost : settle (reserve s cap) cap (some u) =
        (reconcile (reserve s cap) cap u,.exactUsage) := z
    rw [exactCost]
    exact ⟨bound,certified _ _ _ bound,rfl,rfl⟩

theorem malicious :
    let fake : Event := ⟨7,zero,fun _ => 1,⟨zero,zero⟩⟩
    Metered.account zero (some [fake]) = some zero ∧ checked (some [fake]) = none := by
  dsimp only
  refine ⟨(Metered.exact_report _ _ _).mpr ⟨?_,?_⟩,rfl⟩
  · intro d
    cases d <;> decide
  · funext d
    cases d <;> rfl

end ChildLease
