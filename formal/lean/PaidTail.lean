import Comparisons
import Residuals
import Decomposition
import Spend
import Coverage

namespace PaidTail
open Comparisons Budget Funding Continuation Decomposition

/- A-F2. Receive only. The Load evidence for this disposition
   authorizes an independently completed self-delimiting prefix.
   The caller supplies the bound derived from the outer frame and
   the cost of the discard record. The discard has no value field. -/
structure Data where
  seen : Coverage.Direction → Nat → Bool
  prefixValue : Trace
  records : List Residuals.Record

structure Site where
  stop : Nat
  work : Nat
  allocate : Nat
  live : Nat

def access (r : Site) (p : Nat) : Coverage.Hit :=
  ⟨.input,p,r.stop-p,r.work,r.allocate,r.live⟩

def fee (r : Site) (x : Comparisons.Outcome Data) : Prefixes.Event :=
  ⟨x.stop,zero,zero,Coverage.demand ⟨Budget.initial,x.data.seen⟩ (access r x.stop)⟩

def save (r : Site) (x : Comparisons.Outcome Data) : Comparisons.Outcome Data :=
  let seen := (Coverage.pay ⟨Budget.initial,x.data.seen⟩ (access r x.stop)).seen
  let recd := Residuals.capture .discard [] x.stop r.stop
  ⟨r.stop,{x.data with seen := seen, records := x.data.records ++ [recd]},x.value⟩

inductive Reason where
  | overrun (e : Nat)
  | child (site : Nat)

abbrev Effect := Program (Comparisons.Outcome Data) (Comparisons.Fault Reason)

def tail (r : Site) (x : Comparisons.Outcome Data) : Effect :=
  if x.stop ≤ r.stop then
    if x.stop = r.stop then .accept x
    else .pay (fee r x) fun _ => .accept (save r x)
  else .reject (.inner (.overrun r.stop))

def attach (r : Site) (a : Child Data Reason) : Child Data Reason :=
  fun p s => plug (pass (tail r)) (a p s)

theorem pay (r : Site) (x : Comparisons.Outcome Data) (s : Book) :
    Prefixes.release s (fee r x) = s ∧
    Prefixes.next s (fee r x) =
      (Coverage.pay ⟨s,x.data.seen⟩ (access r x.stop)).book := by
  have eq := Spend.unchanged s (fee r x) (fun _ => ⟨rfl,rfl⟩)
  exact ⟨eq,by rw [Prefixes.next,eq] <;> rfl⟩

theorem refused (r : Site) (x : Comparisons.Outcome Data) (s : Book) (lim : Vector) (d : Dim)
    (short : x.stop < r.stop)
    (cut : scan lim s (fee r x).demand order = some d) :
    actual lim s (tail r x) = (s,.refused x.stop d) := by
  rw [tail,if_pos (Nat.le_of_lt short),if_neg (Nat.ne_of_lt short),actual,(pay _ _ _).1,cut]
  rfl

theorem saved (r : Site) (x : Comparisons.Outcome Data) (s t : Book) (lim : Vector) (y : Comparisons.Outcome Data)
    (short : x.stop < r.stop) :
    actual lim s (tail r x) = (t,.result (.ok y)) ↔
      (∀ d, need s (fee r x).demand d ≤ lim d) ∧
      (Coverage.pay ⟨s,x.data.seen⟩ (access r x.stop)).book = t ∧ save r x = y := by
  rw [tail,if_pos (Nat.le_of_lt short),if_neg (Nat.ne_of_lt short),actual,
    (pay _ _ _).1,← grant]
  cases scan lim s (fee r x).demand order with
  | some => simp
  | none => simp [actual,(pay _ _ _).2]

theorem failed (r : Site) (a : Child Data Reason) (p : Nat) (s : Data) (lim : Vector)
    (b c : Book) (e : Comparisons.Fault Reason)
    (bad : actual lim b (a p s) = (c,.result (.error e))) :
    actual lim b (attach r a p s) = (c,.result (.error e)) :=
  forward_failure _ _ _ _ _ _ bad

theorem measured (r : Site) (a : Child Data Reason) (lim : Vector) (b h c : Book)
    (i : Nat) (s t : Exit Data) (x : Comparisons.Outcome Data) (bs : Octets.Bytes) (shape : Shape)
    (rs : List Returns.Binding) (q : Returns.Binding)
    (belongs : q ∈ rs) (target : q.target = i) (prior : q.carrier < i)
    (unitPos : 0 < q.unit)
    (body : actual lim b (a s.pos s.data) = (h,.result (.ok x)))
    (parsed : parse bs shape s.pos r.stop = some (x.data.prefixValue,x.stop))
    (available : r.stop ≤ bs.length*8)
    (ok : actual lim b (step rs i s (attach r a)) = (c,.result (.ok t))) :
    Reads bs shape s.pos t.data.prefixValue x.stop ∧
    t.pos = r.stop ∧ t.pos ≤ bs.length*8 ∧
    r.stop = s.pos + (s.history q.carrier).value*q.unit ∧
    t.data.records = if x.stop = r.stop then x.data.records else
      x.data.records ++ [⟨x.stop,r.stop,none⟩] := by
  obtain ⟨reads,fit⟩ := sound _ _ _ _ _ _ parsed
  obtain ⟨start,stop,earlier,matched⟩ := cursor _ _ _ _ _ _ _ _ ok
  have span := matched q belongs (by omega) unitPos
  rw [target,start,stop,earlier _ prior] at span
  obtain ⟨z,y,payment,rfl,_⟩ := (step_ok _ _ _ _ _ _ _ _).mp ok
  rw [attach,pass_to_parent _ _ _ _ _ _ body] at payment
  by_cases same : x.stop = r.stop
  · rw [tail,if_pos fit,if_pos same,actual] at payment
    obtain rfl := Except.ok.inj (Verdict.result.inj (Prod.mk.inj payment).2)
    rw [if_pos same]
    exact ⟨reads,same,Nat.le_trans (Nat.le_of_eq same) available,same.symm.trans span,rfl⟩
  · obtain ⟨_,_,rfl⟩ := (saved _ _ _ _ _ _ (by omega : x.stop < r.stop)).mp payment
    rw [if_neg same]
    exact ⟨reads,rfl,available,span,rfl⟩

end PaidTail
