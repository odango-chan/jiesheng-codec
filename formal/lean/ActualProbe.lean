import Pending
import InputBudget
import ItemHeaders

namespace ActualProbe
open Pending Receivers Coverage Located Budget

/- ER-P3. Reconstruct the inspection point from the paid framing,
   the actual history at this owner and a successful prefix of the
   selected row list. There is no input for field identity, prior
   values, probe cursor or number of newly accessed octets. -/
abbrev Bits := TypedBody.Bits

structure Owner where
  policy : Policy
  framing : ItemHeaders.Scheme
  inspect : Nat → Nat → Header → Prefixes.Event
  table : Nat → List TypedBody.Row
  priority : Nat → Nat
  site : Nat → Site
  record : Nat → Demand

def readings (s : Ledger) (p w : Nat) :=
  (Coverage.fresh s ⟨.input,p,w,0,0,0⟩).length

def raw (o : Owner) (i f : Nat) (h : Header) (wire : Bits) : TypedBody.Context :=
  ⟨stamp o.policy i f h,wire,fun _ w => w⟩

def make (o : Owner) (p cap i f : Nat) (h : Header) (r : TypedBody.Row)
    (s : Ledger) (q : Nat) (prior : List Bits) : Probe :=
  ⟨o.site r.source,o.policy,i,f,h,p,q,cap,r,o.priority r.source,prior,readings s,o.record r.source⟩

variable {V : Type}

inductive Reached (o : Owner) (lim : Vector) (wire : Bits) (p cap : Nat)
    (history : List (Occurrences.Item V)) (b : Ledger) : Ledger → Probe → Prop where
  | ready {headerPaid s : Ledger} {h f pre r rest q prior}
      (framed : InputBudget.execute lim b
        (ItemHeaders.frame o.framing (fun _ w => w) (wire.take cap) p cap) =
          (headerPaid,.result (.ok h)))
      (admitted : scan lim (Prefixes.release headerPaid.book
        (InputBudget.price headerPaid (o.inspect history.length p h)))
        (InputBudget.price headerPaid (o.inspect history.length p h)).demand order = none)
      (chosen : classify o.policy p h history = .select f)
      (atRow : o.table f = pre ++ r :: rest)
      (previous : InputBudget.execute lim (InputBudget.advance headerPaid (o.inspect history.length p h))
        (TypedBody.run (raw o history.length f h wire) () pre h.body []) =
          (s,.result (.ok (q,prior,())))) :
      Reached o lim wire p cap history b s
        (make o p cap history.length f h r s q prior)

variable {o : Owner} {lim : Vector} {wire : Bits} {p cap : Nat}
  {history : List (Occurrences.Item V)} {b s : Ledger} {x : Probe}

theorem source (h : Reached o lim wire p cap history b s x) :
    x.header = ItemHeaders.observed o.framing wire p ∧ x.header.stop ≤ cap ∧
    cap ≤ wire.length ∧ x.index = history.length ∧
    classify o.policy p x.header history = .select x.field ∧ x.row ∈ o.table x.field ∧
    x.owner = o.policy ∧ x.start = p ∧ x.limit = cap ∧
    x.priority = o.priority x.row.source ∧ x.fresh = readings s := by
  cases h with
  | ready framed _ chosen atRow _ =>
    have actual := ((InputBudget.result _ _ _ _).mp (congrArg Prod.snd framed)).2
    obtain ⟨eq,_,_,fit,avail⟩ := ItemHeaders.measured _ _ _ _ _ _ actual
    refine ⟨eq,fit,avail,rfl,chosen,?_,rfl,rfl,rfl,rfl,rfl⟩
    simp [make,atRow]

theorem prior_values (h : Reached o lim wire p cap history b s x) :
    ∃ pre rest, o.table x.field = pre ++ x.row :: rest ∧
    (Funding.reference (TypedBody.run (raw o x.index x.field x.header wire) ()
      pre x.header.body [])).2 = .ok (x.pos,x.prior,()) := by
  cases h with
  | ready _ _ _ atRow previous =>
    exact ⟨_,_,atRow,((InputBudget.result _ _ _ _).mp (congrArg Prod.snd previous)).2⟩

theorem actual_bytes (h : Reached o lim wire p cap history b s x) :
    (atProbe x).cost.demand.debit .input =
      (Coverage.fresh s ⟨.input,x.pos,TypedBody.width x.row.test,0,0,0⟩).length := by
  cases h with
  | @ready _ _ _ _ _ r _ _ _ _ _ _ _ _ =>
    let w := TypedBody.width r.test
    change (if w = 0 then 0 else readings s _ w) = _
    split
    · rename_i hw
      simp only [make,show TypedBody.width r.test = 0 from hw]
      have empty : ∀ ys : List Nat, ys.filter (fun _ => false) = [] := by
        intro ys
        induction ys with
        | nil => rfl
        | cons _ _ ih => exact ih
      simp [Coverage.fresh,SliceStep.fresh,SliceStep.touched,empty]
    · rfl

theorem no_alias (h : Reached o lim wire p cap history b s x)
    (f : Nat) (known : o.policy.known x.header.key = some f) :
    x.field = f ∧ (Occurrences.framed f history).length < o.policy.limit f := by
  have selected := (source h).2.2.2.2.1
  unfold classify at selected
  cases mandatory : x.header.mandatory with
  | some => simp [mandatory] at selected
  | none =>
    by_cases room : Occurrences.rank f history ≤ o.policy.limit f
    · simp [mandatory,known,room] at selected
      exact ⟨selected.symm,(Receivers.known o.policy p f x.header history mandatory known).mp
        (by simp [classify,mandatory,known,room])⟩
    · cases excess : o.policy.excess f with
      | none => simp [mandatory,known,room,excess] at selected
      | some pair => obtain ⟨_,_⟩ := pair; simp [mandatory,known,room,excess] at selected

end ActualProbe
