import Budget

namespace Reserve
open Budget

/- A3-COMMON-010/012. The parent prepays a handoff and holds a full
   eight-dimensional allowance. Child usage is incremental, with local
   maxima for the peak dimensions. No child occupancy survives release.
   Retained output storage must be budgeted separately by the caller. -/
def handoff : Vector := fun d => if d = .steps then 1 else 0

def request (cap : Vector) : Demand := ⟨handoff,cap⟩

def reserve (s : Book) (cap : Vector) := commit s (request cap)

def reconcile (s : Book) (cap usage : Vector) : Book where
  current d := if peak d then s.current d else s.current d + usage d
  high d := if peak d then max (s.high d) (s.current d + usage d) else s.high d
  held d := s.held d - cap d

def Certified (cap usage : Vector) : Prop := ∀ d, usage d ≤ cap d

theorem released (s : Book) (cap usage : Vector) (d : Dim) :
    (reconcile (reserve s cap) cap usage).held d = s.held d := by
  simp [reconcile,reserve,commit,request]

theorem cumulative (s : Book) (cap usage : Vector) (d : Dim) (cum : peak d = false) :
    (reconcile (reserve s cap) cap usage).current d =
      s.current d + handoff d + usage d := by
  simp [reconcile,reserve,commit,request,cum]

theorem attained (s : Book) (cap usage : Vector) (d : Dim) (live : peak d = true) :
    (reconcile (reserve s cap) cap usage).current d = s.current d ∧
    (reconcile (reserve s cap) cap usage).high d = max (s.high d) (s.current d + usage d) := by
  have free : handoff d = 0 := by cases d <;> simp [peak,handoff] at *
  simp [reconcile,reserve,commit,request,live,free]
  omega

theorem reconciled {s : Book} {cap usage lim : Vector}
    (paid : scan lim s (request cap) order = none) (valid : Certified cap usage) (d : Dim) :
    let t := reconcile (reserve s cap) cap usage
    t.current d + t.held d ≤ lim d ∧ (peak d = true → t.high d ≤ lim d) := by
  have h := (grant _ _ _).mp paid d
  have sub := valid d
  dsimp only
  rw [released]
  cases mode : peak d with
  | false =>
    rw [cumulative _ _ _ _ mode]
    simp [need,request,mode] at h
    exact ⟨by omega,by simp⟩
  | true =>
    obtain ⟨cur,hi⟩ := attained s cap usage d mode
    rw [cur,hi]
    simp [need,request,mode] at h
    constructor <;> intros <;> omega

inductive Status where
  | exactUsage
  | upperBound
  deriving DecidableEq

/- Failure to verify any component loses the entire certificate. -/
def settle (s : Book) (cap : Vector) (report : Option Vector) : Book × Status :=
  match report with
  | none => (reconcile s cap cap,.upperBound)
  | some u =>
    if order.all (fun d => decide (u d ≤ cap d)) then
      (reconcile s cap u,.exactUsage)
    else (reconcile s cap cap,.upperBound)

theorem precise (s : Book) (cap u : Vector) :
    (settle s cap (some u)).2 = .exactUsage ↔ Certified cap u := by
  have checked : order.all (fun d => decide (u d ≤ cap d)) = true ↔ Certified cap u := by
    simp only [List.all_eq_true, decide_eq_true_eq,Certified]
    exact ⟨fun h d => h d (complete d),fun h d _ => h d⟩
  rw [settle]
  split
  · rename_i h
    exact iff_of_true rfl (checked.mp h)
  · rename_i h
    exact iff_of_false (by simp) (mt checked.mpr h)

theorem conservative (s : Book) (cap : Vector) (report : Option Vector)
    (bad : (settle s cap report).2 ≠ .exactUsage) :
    settle s cap report = (reconcile s cap cap,.upperBound) := by
  cases report with
  | none => rfl
  | some u =>
    rw [settle] at bad ⊢
    split <;> simp_all

end Reserve
