import Located
import TypedBody
import Diagnosis
import CheckedWire

namespace Pending
open Budget Located Diagnosis

/- ER-P3. The scheduler already holds a provisional terminal
   candidate. It may only inspect its authorized finite continuation.
   A bounded local recovery is one more paid action. It cannot
   erase the pending candidate. No result of this pass is published. -/
structure Probe where
  site : Site
  owner : Receivers.Policy
  index : Nat
  field : Nat
  header : Receivers.Header
  start : Nat
  pos : Nat
  limit : Nat
  row : TypedBody.Row
  priority : Nat
  prior : List TypedBody.Bits
  fresh : Nat → Nat → Nat
  recordFee : Demand

def ctx (x : Probe) (wire : TypedBody.Bits) : TypedBody.Context :=
  ⟨Receivers.stamp x.owner x.index x.field x.header,wire,x.fresh⟩

def origin (x : Probe) := x.owner.path ++ [x.index,x.field]

def candidate (x : Probe) : Fault :=
  ⟨x.priority,x.pos,x.row.source,origin x⟩

def atProbe (x : Probe) : Tick :=
  ⟨{x.site with path := origin x, pos := some x.pos, row := some x.row.source},
    TypedBody.charge (ctx x []) x.pos x.row⟩

def atRecord (x : Probe) (rule : Nat) : Tick :=
  ⟨{x.site with path := origin x, pos := some x.header.stop, row := some rule},
    ⟨x.header.stop,zero,zero,x.recordFee⟩⟩

def safe (wire : TypedBody.Bits) (x : Probe) : Bool :=
  decide (x.start ≤ x.header.body ∧ x.start < x.header.stop ∧ x.header.stop ≤ x.limit ∧ x.header.stop ≤ CheckedWire.maximum) &&
    x.header.mandatory.isNone && TypedBody.safe (ctx x wire) x.pos x.row

def permit (wire : TypedBody.Bits) (x : Probe) :=
  Receivers.permission x.owner x.index x.field x.header
    (TypedBody.label (ctx x wire) x.row) (.child x.pos x.row.code)

def passes (wire : TypedBody.Bits) (x : Probe) :=
  TypedBody.passes (ctx x wire) x.pos x.prior x.row.test

def candidates (wire : TypedBody.Bits) (x : Probe) : List Fault :=
  if passes wire x || (permit wire x).isSome then [] else [candidate x]

def fees (wire : TypedBody.Bits) (x : Probe) :=
  atProbe x :: (if passes wire x then [] else
    match permit wire x with
    | none => []
    | some id => [atRecord x id])

inductive Error where
  | invalid (whereAt : Site)
  | stopped (whereAt : Site) (cause : Access.Fault)
  | protocol (winner : Fault)

def failure (wire : TypedBody.Bits) (x : Probe) : Error :=
  let cap := min x.limit x.header.stop
  let loc := fun p => {(atProbe x).whereAt with pos := some p}
  if CheckedWire.maximum < x.pos + TypedBody.width x.row.test then
    .stopped (loc x.pos) (.overflow x.pos)
  else if cap < x.pos + TypedBody.width x.row.test ∨ cap < x.header.stop ∨
      wire.length < x.header.stop then
    if wire.length ≤ cap then .stopped (loc wire.length) (.truncated wire.length)
    else .stopped (loc cap) (.region cap)
  else .invalid (atProbe x).whereAt

abbrev Task := Plan Unit Error

def inspect (wire : TypedBody.Bits) : List Probe → Fault → Task
  | [],f => .done (.error (.protocol f))
  | x :: xs,f =>
    if safe wire x then .action (atProbe x) fun _ =>
      if passes wire x then inspect wire xs f else
      match permit wire x with
      | none => inspect wire xs (best f (candidate x))
      | some r => .action (atRecord x r) fun _ => inspect wire xs f
    else .done (.error (failure wire x))

theorem bounded (wire : TypedBody.Bits) (x : Probe) (ok : safe wire x = true) :
    x.header.body ≤ x.pos ∧ x.pos ≤ x.header.stop ∧
    x.header.stop ≤ min x.limit wire.length ∧ (candidate x).path = origin x ∧
    (candidate x).pos = x.pos ∧
    x.pos + TypedBody.width x.row.test ≤ x.header.stop := by
  simp only [safe,Bool.and_eq_true,decide_eq_true_eq,TypedBody.safe,ctx,Receivers.stamp] at ok
  cases h : x.row.test <;> simp [h,TypedBody.width,candidate] at ok ⊢ <;> omega

theorem eligible (wire : TypedBody.Bits) (x : Probe) (r : Nat) (ok : safe wire x = true)
    (bad : passes wire x = false) (rule : permit wire x = some r) :
    Receivers.Authorized x.owner x.index x.field x.header
      (TypedBody.label (ctx x wire) x.row) (.child x.pos x.row.code) r ∧
    TypedBody.Violated (ctx x wire) x.pos x.prior x.row.test ∧
    x.header.mandatory = none ∧ x.start < x.header.stop ∧
    x.header.stop ≤ min x.limit wire.length := by
  have bound := bounded wire x ok
  simp only [safe,Bool.and_eq_true,decide_eq_true_eq,Option.isNone_iff_eq_none] at ok
  exact ⟨Receivers.syntax_only _ _ _ _ _ _ _ rule,
    (TypedBody.violated_iff _ _ _ _ ok.2).mp bad,ok.1.2,ok.1.1.2.1,bound.2.2.1⟩

theorem pending (wire : TypedBody.Bits) (f : Fault) (xs : List Probe)
    (ok : ∀ x ∈ xs, safe wire x = true) :
    trace (inspect wire xs f) =
      (xs.flatMap (fees wire),.error (.protocol (winner f (xs.flatMap (candidates wire))))) := by
  induction xs generalizing f with
  | nil => rfl
  | cons x xs ih =>
    obtain ⟨hd,tl⟩ := List.forall_mem_cons.mp ok
    cases test : passes wire x with
    | true => simp [inspect,hd,trace,test,fees,candidates,ih f tl]
    | false =>
      cases allow : permit wire x <;>
        simp [inspect,hd,trace,test,fees,candidates,allow,ih _ tl,winner]

theorem paid_decision (wire : TypedBody.Bits) (f : Fault) (xs : List Probe)
    (ok : ∀ x ∈ xs, safe wire x = true) (lim : Vector) (s : Book)
    (funds : ∀ d, Prefixes.required s ((xs.flatMap (fees wire)).map Tick.cost) d ≤ lim d) :
    ∃ win, run lim s (inspect wire xs f) =
        (Prefixes.finish s ((xs.flatMap (fees wire)).map Tick.cost),.done (.error (.protocol win))) ∧
      win ∈ f :: xs.flatMap (candidates wire) ∧
      ∀ other ∈ f :: xs.flatMap (candidates wire), Earlier win other := by
  refine ⟨_,?_,minimal f _⟩
  rw [full,pending wire f xs ok]
  exact ⟨funds,rfl,rfl⟩

theorem no_catch (wire : TypedBody.Bits) (f : Fault) (xs : List Probe)
    (ok : ∀ x ∈ xs, safe wire x = true) (lim : Vector) (s t : Book)
    (site : Site) (d : Dim) :
    run lim s (inspect wire xs f) = (t,.refused site d) ↔
      Cut lim s t site d (xs.flatMap (fees wire)) := by
  rw [denied,pending wire f xs ok]

theorem resume (wire : TypedBody.Bits) (x : Probe) (r : Nat)
    (ok : safe wire x = true) (bad : passes wire x = false)
    (rule : permit wire x = some r) (lim : Vector) (s : Book) (xs : List Probe) (f : Fault)
    (probe : scan lim s (atProbe x).cost.demand order = none)
    (paid : scan lim (commit s (atProbe x).cost.demand) x.recordFee order = none) :
    run lim s (inspect wire (x :: xs) f) =
      run lim (commit (commit s (atProbe x).cost.demand) x.recordFee) (inspect wire xs f) := by
  have a : ∀ b, Prefixes.release b (atProbe x).cost = b :=
    fun b => Spend.unchanged b _ (fun _ => ⟨rfl,rfl⟩)
  have b : ∀ t, Prefixes.release t (atRecord x r).cost = t :=
    fun t => Spend.unchanged t _ (fun _ => ⟨rfl,rfl⟩)
  simp only [inspect,if_pos ok,bad,rule,Bool.false_eq_true,if_false,run,Prefixes.next,a,b,probe]
  have eq : (atRecord x r).cost.demand = x.recordFee := rfl
  rw [eq,paid]

theorem crossing (wire : TypedBody.Bits) (x : Probe) (xs : List Probe)
    (lim : Vector) (b : Book) (f : Fault)
    (inside : x.header.stop ≤ x.limit)
    (finite : x.pos + TypedBody.width x.row.test ≤ CheckedWire.maximum)
    (cross : x.header.stop < x.pos + TypedBody.width x.row.test) :
    let p := min x.header.stop wire.length
    let i := {(atProbe x).whereAt with pos := some p}
    run lim b (inspect wire (x :: xs) f) =
      (b,.done (.error (.stopped i (if wire.length ≤ x.header.stop then
        .truncated wire.length else .region x.header.stop)))) := by
  have no : safe wire x ≠ true := by
    intro h
    have := (bounded wire x h).2.2.2.2.2
    omega
  rw [inspect,if_neg no,run]
  by_cases cut : wire.length ≤ x.header.stop
  · simp [failure,Nat.not_lt.mpr finite,Nat.min_eq_right inside,cross,cut,Nat.min_eq_right cut]
  · have h : x.header.stop ≤ wire.length := by omega
    simp [failure,Nat.not_lt.mpr finite,Nat.min_eq_right inside,cross,cut,Nat.min_eq_left h]

end Pending
