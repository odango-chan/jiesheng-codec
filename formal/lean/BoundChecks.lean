import ProofBind
import ProducerPaths
import OrderKeys

namespace BoundChecks
open Located Verdict

/- Ordered and presence branches of the C2 compiler. Each active
   exit has an immutable collection of list ledgers and activation
   decisions. An unavailable field cannot use its parent's ledger,
   another spelling or an observation from the opposite direction. -/
variable {V : Type}

structure ListKey where
  path : InstanceReads.Path
  sending : Bool
  words : List String
  field : Nat
  deriving DecidableEq

structure Snapshot (V : Type) where
  route : CallPaths.Route
  counts : IndexedSites.Counts
  lists : List (ListKey × OrderKeys.Stage V)
  decisions : List (ProducerPaths.Key × Bool)

def single {K A : Type} [DecidableEq K] (xs : List (K × A)) (key : K) : Option A :=
  match xs.filter (fun x => decide (x.1 = key)) with
  | [(_,a)] => some a
  | _ => none

theorem unique {K A : Type} [DecidableEq K] (xs : List (K × A)) (key : K) (a : A) :
    single xs key = some a ↔ xs.filter (fun x => decide (x.1 = key)) = [(key,a)] := by
  constructor
  · intro ok
    rw [single] at ok
    split at ok
    · rename_i k y eq
      obtain rfl := Option.some.inj ok
      have mem : (k,y) ∈ xs.filter (fun x => decide (x.1 = key)) := by rw [eq]; simp
      have e : k = key := of_decide_eq_true (List.mem_filter.mp mem).2
      rw [eq,e]
    · contradiction
  · intro h
    rw [single,h]

def context (s : Snapshot V) (p : InstanceReads.Path) (send : Bool)
    (r : ExitInputs.Rule) (i : Nat) :=
  single s.lists ⟨p,send,r.slots,i⟩

def decision (s : Snapshot V) (p : InstanceReads.Path) (send : Bool)
    (a : Operands.Site) (i : Site) (b : Operands.Binding) : Site × Option Bool :=
  let key := ProducerPaths.resolveKey s.route send a s.counts p b
  match key with
  | none => (i,none)
  | some k =>
    let loc := {i with path := k.owner.flatMap (fun x => [x.1,x.2]) ++ [k.field]}
    (loc,if b.activation then single s.decisions k else none)

def applyRule (s : Snapshot V) (send : Bool) (a : Operands.Site)
    (origin : String → C2Gate.Facts → Site) (r : ExitInputs.Rule)
    (bound : ExitInputs.Bound) : C2Gate.Rule := fun f =>
  let i := origin r.id f
  match bound with
  | .predicates _ => .ask i fun _ => .stop (.error (.missing i))
  | .exclusive bs => .ask i fun _ =>
    PairRules.slots i false (bs.map (decision s f.path send a i))
  | .ordered m list x y view =>
    match context s f.path send r list with
    | none => .ask i fun _ => .stop (.error (.missing i))
    | some ledger => OrderKeys.runRule i list ledger m x y view

def bind (s : Snapshot V) (e : ProofBind.Env V) (send : Bool) (r : ExitInputs.Rule) :=
  (ExitInputs.bind e.ctx.source e.ctx.depth send r).map
    (applyRule s send e.ctx.source e.whereAt r)

def program (s : Snapshot V) (e : ProofBind.Env V) : ProofBind.Env V :=
  {e with other := bind s e}

theorem order (s : Snapshot V) (e : ProofBind.Env V) (send : Bool)
    (r : ExitInputs.Rule) (m : ExitInputs.KindOf) (list x y : Nat)
    (f : C2Gate.Facts) (ledger : OrderKeys.Stage V)
    (mode : r.kind.getD .test ≠ .test)
    (h : ExitInputs.bind e.ctx.source e.ctx.depth send r =
      some (.ordered m list x y (ExitInputs.project r send)))
    (present : context s f.path send r list = some ledger) :
    let i := e.whereAt r.id f
    let view := ExitInputs.project r send
    ∃ op, ProofBind.compile (program s e) send r = some op ∧
      op f = OrderKeys.runRule i list ledger m x y view ∧
      (result (op f) = .ok () ↔
        ∃ xs, OrderKeys.select i ledger view = some xs ∧
          Pairs.AllCuts (m == .adjacent) x y false (xs.map Prod.snd)) := by
  let op := applyRule s send e.ctx.source e.whereAt r
    (.ordered m list x y (ExitInputs.project r send))
  have eq : op f = OrderKeys.runRule (e.whereAt r.id f) list ledger m x y
      (ExitInputs.project r send) := by
    simp only [op,applyRule,present]
  exact ⟨op,by simp [ProofBind.compile,mode,program,bind,h,op],eq,by rw [eq]; apply OrderKeys.cuts⟩

theorem at_most_one (s : Snapshot V) (e : ProofBind.Env V) (send : Bool)
    (r : ExitInputs.Rule) (bs : List Operands.Binding) (f : C2Gate.Facts)
    (mode : r.kind.getD .test ≠ .test)
    (h : ExitInputs.bind e.ctx.source e.ctx.depth send r = some (.exclusive bs))
    (values : List (Site × Bool))
    (ready : bs.map (decision s f.path send e.ctx.source (e.whereAt r.id f)) =
      values.map fun x => (x.1,some x.2)) :
    ∃ op, ProofBind.compile (program s e) send r = some op ∧
      (result (op f) = .ok () ↔ ((values.map Prod.snd).filter id).length ≤ 1) := by
  refine ⟨applyRule s send e.ctx.source e.whereAt r (.exclusive bs),
    by simp [ProofBind.compile,mode,program,bind,h],?_⟩
  simp only [applyRule,result,ready,PairRules.available]
  simpa using PairRules.at_most (e.whereAt r.id f) false values

theorem directions (r : ExitInputs.Rule) :
    ExitInputs.project r true = .emitted ∧
    (ExitInputs.project r false = .framed ↔ r.physical = some true) ∧
    (ExitInputs.project r false = .effective ↔ r.physical ≠ some true) := by
  cases h : r.physical with
  | none => simp [ExitInputs.project,h]
  | some b => cases b <;> simp [ExitInputs.project,h]

end BoundChecks
