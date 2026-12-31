import Disposition

namespace SelectedLength
open Budget Located Acquisition Disposition ObjectRows

/- CL-P2. At one fixed Decode use. The row retains ownership of
   its grammar. A VALUE here uses a prefixed length. The active
   successor fixes the reserve. The bound includes the installed
   machine ceiling. Sites and field widths have been loaded. -/
variable {X : Type}

structure Grammar where
  field : Envelope.Site
  suffix : Decomposition.Shape
  source : Site
  steps : Nat

def descriptor (g : Grammar) : Envelope.Site :=
  {g.field with reserve := Decomposition.lower g.suffix}

def price (g : Grammar) : Part :=
  ⟨.cursor g.field.width,g.source,[],[],g.steps⟩

def space (g : Grammar) (bs : Octets.Bytes) (cap p : Nat) :=
  decide (p + g.field.width + Decomposition.lower g.suffix ≤ cap ∧
          p + g.field.width ≤ bs.length*8)

inductive Result (X : Type) where
  | noBody (t : Ticket X)
  | opened (t : Ticket X) (next : State) (w : Envelope.Window)

inductive Failure where
  | key (d : Disposition.Stop)
  | boundary (p : Nat) (inner : Bool)
  | length (p : Nat)

def prefixRead (t : Ticket X) (bs : Octets.Bytes) (cap : Nat) (g : Grammar) :
    Plan (Result X) Failure :=
  if space g bs cap t.state.pos then
    .action (tick t.state (price g)) fun _ =>
      match Envelope.read (descriptor g) t.state.pos cap bs with
      | none => .done (.error (.length t.state.pos))
      | some w => .done (.ok (.opened t (advance t.state (price g) []) w))
  else
    let bound := cap - Decomposition.lower g.suffix
    .done (.error (.boundary (min bound (bs.length*8)) (decide (bound < bs.length*8))))

def enter (forms : Entry X → Inverse.Arm → Grammar) (lim : Vector) (bs : Octets.Bytes)
    (cap : Nat) : Book × Exit (Ticket X) Disposition.Stop → Book × Exit (Result X) Failure
  | (b,.refused i d) => (b,.refused i d)
  | (b,.done (.error reason)) => (b,.done (.error (.key reason)))
  | (b,.done (.ok t)) =>
    match t.entry.edge.action with
    | .value a => run lim b (prefixRead t bs cap (forms t.entry a))
    | _ => (b,.done (.ok (.noBody t)))

def start (r : Table X) (forms : Entry X → Inverse.Arm → Grammar)
    (lim : Vector) (b : Book) (bs : Octets.Bytes) (p cap : Nat)
    (seen : Coverage.Direction → Nat → Bool) (ps : List Part) :=
  enter forms lim bs cap (Disposition.select r lim b bs cap ⟨p,seen,[]⟩ ps)

theorem paid (t : Ticket X) (bs : Octets.Bytes) (cap : Nat) (g : Grammar)
    (lim : Vector) (b c : Book) (w : Envelope.Window) (hu : 0 < g.field.scale) :
    let a := price g
    run lim b (prefixRead t bs cap g) =
      (c,.done (.ok (.opened t (advance t.state a []) w))) ↔
    Envelope.read (descriptor g) t.state.pos cap bs = some w ∧
    (∀ d, need b (tick t.state a).cost.demand d ≤ lim d) ∧
    commit b (tick t.state a).cost.demand = c := by
  dsimp only
  have clear := Spend.unchanged b (tick t.state (price g)).cost
    (fun _ => ⟨rfl,rfl⟩)
  have legal (x : Envelope.Window)
      (h : Envelope.read (descriptor g) t.state.pos cap bs = some x) :
      space g bs cap t.state.pos = true := by
    obtain ⟨_,pos,_,_,_,_,lo,hi,avail,_⟩ :=
      (Envelope.read_exact (descriptor g) _ _ _ _ hu).mp h
    simp only [descriptor] at pos hi
    simp only [space,decide_eq_true_eq]
    omega
  cases bound : space g bs cap t.state.pos with
  | false =>
    have no : Envelope.read (descriptor g) t.state.pos cap bs ≠ some w :=
      fun h => by have yes := legal w h; rw [bound] at yes; contradiction
    simp [prefixRead,bound,run,no]
  | true =>
    rw [prefixRead,if_pos bound,run,clear,← grant]
    cases scan lim b (tick t.state (price g)).cost.demand order <;>
      cases Envelope.read (descriptor g) t.state.pos cap bs <;>
      simp [run,Prefixes.next,clear,and_comm]

theorem denied (t : Ticket X) (bs : Octets.Bytes) (cap : Nat) (g : Grammar)
    (lim : Vector) (b : Book) (d : Dim) (safe : space g bs cap t.state.pos = true)
    (no : scan lim b (tick t.state (price g)).cost.demand order = some d) :
    run lim b (prefixRead t bs cap g) =
      (b,.refused (tick t.state (price g)).whereAt d) := by
  have eq := Spend.unchanged b (tick t.state (price g)).cost
    (fun _ => ⟨rfl,rfl⟩)
  rw [prefixRead,if_pos safe,run,eq,no]

theorem no_body (forms : Entry X → Inverse.Arm → Grammar)
    (lim : Vector) (bs : Octets.Bytes) (cap : Nat) (b : Book) (t : Ticket X)
    (no : ∀ arm, t.entry.edge.action ≠ .value arm) :
    enter forms lim bs cap (b,.done (.ok t)) = (b,.done (.ok (.noBody t))) := by
  cases h : t.entry.edge.action with
  | value a => exact False.elim (no a h)
  | empty | nonvalue => simp [enter,h]

theorem combined (r : Table X) (forms : Entry X → Inverse.Arm → Grammar)
    (lim : Vector) (b m c : Book) (bs : Octets.Bytes) (p cap : Nat)
    (seen : Coverage.Direction → Nat → Bool) (ps : List Part)
    (s : State) (e : Entry X) (a : Inverse.Arm) (w : Envelope.Window)
    (selected : Disposition.select r lim b bs cap ⟨p,seen,[]⟩ ps =
      (m,.done (.ok ⟨s,e⟩))) (branch : e.edge.action = .value a)
    (hu : 0 < (forms e a).field.scale) :
    let g := forms e a
    let next := advance s (price g) []
    s.pos = p + (ps.map fun part => width part.source).sum ∧
    EffectiveRow r.ordinary r.fallback s.key e ∧
    (start r forms lim b bs p cap seen ps = (c,.done (.ok (.opened ⟨s,e⟩ next w))) ↔
      Envelope.read (descriptor g) s.pos cap bs = some w ∧
      (∀ d, need m (tick s (price g)).cost.demand d ≤ lim d) ∧
      commit m (tick s (price g)).cost.demand = c) := by
  obtain ⟨xs,ev,hit,_⟩ := (paid_selection _ _ _ _ _ _ _ _ _ _ _).mp selected
  refine ⟨(Acquisition.once ev).1,hit,?_⟩
  simp only [start,selected,enter,branch]
  exact paid ⟨s,e⟩ bs cap (forms e a) lim m c w hu

theorem no_retry (forms : Entry X → Inverse.Arm → Grammar)
    (lim : Vector) (bs : Octets.Bytes) (cap : Nat) (m : Book) (i : Site) (d : Dim) :
    enter forms lim bs cap (m,.refused i d) = (m,.refused i d) := rfl

end SelectedLength
