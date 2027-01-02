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
  boundary : Site
  ceiling : Nat

def descriptor (g : Grammar) : Envelope.Site :=
  {g.field with reserve := Decomposition.lower g.suffix}

def price (g : Grammar) : Part :=
  ⟨.cursor g.field.width,g.source,[],[],g.field.width⟩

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
  | overflow (p : Nat)

def derivation (g : Grammar) (s : Nat) : Tick :=
  ⟨{g.boundary with pos := some s},Comparisons.charge s⟩

/- maximum is a count limit. ceiling is an absolute coordinate
   limit installed before execution, separately from both caps. -/
def derive (f : Envelope.Site) (p n s cap phys ceiling : Nat) :
    Except Failure Envelope.Window :=
  if f.included ≤ f.extra+f.width ∧ f.extra ≤ p ∧ n ≤ f.maximum then
    let base := s - f.included
    if base ≤ ceiling ∧ n ≤ (ceiling-base)/f.scale then
      let q := base+n*f.scale
      if s ≤ q then
        let bound := cap-f.reserve
        if q+f.reserve ≤ cap ∧ q ≤ phys then .ok ⟨n,s,q⟩
        else .error (.boundary (min bound phys) (decide (bound < phys)))
      else .error (.length p)
    else .error (.overflow s)
  else .error (.length p)

theorem derive_exact (f : Envelope.Site) (p n s cap phys ceiling : Nat)
    (hu : 0 < f.scale) (safe : cap ≤ ceiling) (startEq : s = p + f.width)
    (w : Envelope.Window) :
    derive f p n s cap phys ceiling = .ok w ↔
      (do
        let q ← Regions.receive s (f.extra+f.width) f.included f.scale n f.maximum cap f.reserve
        if q ≤ phys then some (⟨n,s,q⟩ : Envelope.Window) else none) = some w := by
  constructor
  · intro ok
    simp only [derive] at ok
    split at ok <;> try contradiction
    rename_i valid
    split at ok <;> try contradiction
    split at ok <;> try contradiction
    rename_i forward
    split at ok <;> try contradiction
    rename_i fit
    obtain rfl := Except.ok.inj ok
    refine Option.bind_eq_some_iff.mpr ⟨s-f.included+n*f.scale,?_,if_pos fit.2⟩
    exact (Regions.receive_exact _ _ _ _ _ _ _ _ _ hu).mpr
      ⟨valid.1,by omega,valid.2.2,forward,fit.1,rfl⟩
  · intro ok
    obtain ⟨q,frame,last⟩ := Option.bind_eq_some_iff.mp ok
    obtain ⟨a,b,c,d,e,k⟩ := (Regions.receive_exact _ _ _ _ _ _ _ _ _ hu).mp frame
    split at last
    · rename_i h
      obtain rfl := Option.some.inj last
      subst q
      have room : n ≤ (ceiling-(s-f.included))/f.scale :=
        (Nat.le_div_iff_mul_le hu).mpr (by omega)
      simp only [derive,if_pos (show f.included ≤ f.extra+f.width ∧ f.extra ≤ p ∧
        n ≤ f.maximum from ⟨a,by omega,c⟩),if_pos (And.intro (by omega : s-f.included ≤ ceiling) room),
        if_pos d,if_pos (And.intro e h)]
    · contradiction

def prefixRead (t : Ticket X) (bs : Octets.Bytes) (cap : Nat) (g : Grammar) :
    Plan (Result X) Failure :=
  if space g bs cap t.state.pos then
    .action (tick t.state (price g)) fun _ =>
      match Envelope.acquire (descriptor g) t.state.pos cap bs with
      | none => .done (.error (.length t.state.pos))
      | some (n,s) => .action (derivation g s) fun _ =>
        match derive (descriptor g) t.state.pos n s cap (bs.length*8) g.ceiling with
        | .error d => .done (.error d)
        | .ok w => .done (.ok (.opened t (advance t.state (price g) []) w))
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

def withinUse (r : Table X) (forms : Entry X → Inverse.Arm → Grammar)
    (lim : Vector) (b : Book) (bs : Octets.Bytes) (p cap : Nat)
    (seen : Coverage.Direction → Nat → Bool) (ps : List Part) :=
  enter forms lim bs cap (Disposition.select r lim b bs cap ⟨p,seen,[]⟩ ps)

/- Common siblings belong to the enclosing sequence. Deduct their
   lower bound once, before even the first key acquisition. The
   grammar suffix contains only successors local to that arm. -/
def start (r : Table X) (forms : Entry X → Inverse.Arm → Grammar)
    (lim : Vector) (b : Book) (bs : Octets.Bytes) (p cap : Nat)
    (outer : Decomposition.Shape) (seen : Coverage.Direction → Nat → Bool) (ps : List Part) :
    Book × Exit (Result X) Failure :=
  let keep := Decomposition.lower outer
  if p+keep ≤ cap then withinUse r forms lim b bs p (cap-keep) seen ps
  else (b,.done (.error (.boundary (min (cap-keep) (bs.length*8))
    (decide (cap-keep < bs.length*8)))))

theorem before_key (r : Table X) (forms : Entry X → Inverse.Arm → Grammar)
    (lim : Vector) (b : Book) (bs : Octets.Bytes) (p cap : Nat)
    (outer : Decomposition.Shape) (seen : Coverage.Direction → Nat → Bool)
    (a : Part) (ps : List Part)
    (room : p+Decomposition.lower outer ≤ cap)
    (inner : cap-Decomposition.lower outer < bs.length*8)
    (short : cap < p + width a.source + Decomposition.lower outer) :
    start r forms lim b bs p cap outer seen (a :: ps) =
      (b,.done (.error (.key (.acquisition (.region (cap-Decomposition.lower outer)))))) := by
  have stop : ¬ Acquisition.fits bs (cap-Decomposition.lower outer) ⟨p,seen,[]⟩ a := by
    simp only [Acquisition.fits]
    omega
  simp only [start,if_pos room,withinUse,Disposition.select,Acquisition.too_short _ _ _ _ _ _ _ stop,
    if_pos inner,Disposition.choose,enter]

def costs (g : Grammar) (s : State) :=
  [(tick s (price g)).cost,(derivation g (s.pos+g.field.width)).cost]

theorem paid (t : Ticket X) (bs : Octets.Bytes) (cap : Nat) (g : Grammar)
    (lim : Vector) (b c : Book) (w : Envelope.Window) (hu : 0 < g.field.scale)
    (safe : cap ≤ g.ceiling) :
    run lim b (prefixRead t bs cap g) =
      (c,.done (.ok (.opened t (advance t.state (price g) []) w))) ↔
    Envelope.read (descriptor g) t.state.pos cap bs = some w ∧
    (∀ d, Prefixes.required b (costs g t.state) d ≤ lim d) ∧
    Prefixes.finish b (costs g t.state) = c := by
  rw [full]
  cases acq : Envelope.acquire (descriptor g) t.state.pos cap bs with
  | none =>
    cases avail : space g bs cap t.state.pos <;>
      simp [prefixRead,avail,trace,Envelope.read,acq]
  | some pair =>
    obtain ⟨n,s⟩ := pair
    obtain ⟨_,inside,phys,eq,_⟩ := (Envelope.front_exact _ _ _ _ _ _).mp acq
    have avail : space g bs cap t.state.pos = true := decide_eq_true ⟨inside,phys⟩
    have spec : derive (descriptor g) t.state.pos n s cap (bs.length*8) g.ceiling = .ok w ↔
        Envelope.read (descriptor g) t.state.pos cap bs = some w := by
      rw [Envelope.read,acq]
      exact derive_exact (descriptor g) t.state.pos n s cap (bs.length*8) g.ceiling hu safe eq w
    rw [← spec]
    cases res : derive (descriptor g) t.state.pos n s cap (bs.length*8) g.ceiling with
    | error => simp [prefixRead,avail,trace,acq,res]
    | ok win =>
      change s = t.state.pos + g.field.width at eq
      subst s
      simp [prefixRead,avail,trace,acq,res,costs,and_assoc,and_comm]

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
    (hu : 0 < (forms e a).field.scale) (safe : cap ≤ (forms e a).ceiling) :
    let g := forms e a
    let next := advance s (price g) []
    s.pos = p + (ps.map fun part => width part.source).sum ∧
    EffectiveRow r.ordinary r.fallback s.key e ∧
    (withinUse r forms lim b bs p cap seen ps = (c,.done (.ok (.opened ⟨s,e⟩ next w))) ↔
      Envelope.read (descriptor g) s.pos cap bs = some w ∧
      (∀ d, Prefixes.required m (costs g s) d ≤ lim d) ∧
      Prefixes.finish m (costs g s) = c) := by
  obtain ⟨xs,ev,hit,_⟩ := (paid_selection _ _ _ _ _ _ _ _ _ _ _).mp selected
  refine ⟨(Acquisition.once ev).1,hit,?_⟩
  simp only [withinUse,selected,enter,branch]
  exact paid ⟨s,e⟩ bs cap (forms e a) lim m c w hu safe

theorem no_retry (forms : Entry X → Inverse.Arm → Grammar)
    (lim : Vector) (bs : Octets.Bytes) (cap : Nat) (m : Book) (i : Site) (d : Dim) :
    enter forms lim bs cap (m,.refused i d) = (m,.refused i d) := rfl

def fixture (cap budget : Nat) (bs : Octets.Bytes) :=
  let table : Table Unit := ⟨site,[⟨[⟨0,255⟩],sample (.value (.member 1 1))⟩],none⟩
  let g : Grammar := ⟨Envelope.octet,.absent,site,site,65535⟩
  start table (fun _ _ => g) (fun _ => budget) initial bs 0 cap (.raw 8)
    (fun _ _ => false) [prefixPart]

def extent (out : Book × Exit (Result Unit) Failure) :=
  match out.2 with
  | .done (.ok (.opened _ _ w)) => some (w.start,w.stop)
  | _ => none

theorem controls :
    fixture 8 0 [0#8] = (initial,.done (.error (.key (.acquisition (.region 0))))) ∧
    extent (fixture 24 40 [0#8,0#8,99#8]) = some (16,16) ∧
    (fixture 24 40 [0#8,1#8,99#8]).2 = .done (.error (.boundary 16 true)) ∧
    (fixture 32 40 [0#8,1#8]).2 = .done (.error (.boundary 16 false)) ∧
    derive Envelope.octet 8 2 16 24 24 24 = .error (.overflow 16) :=
  ⟨rfl,rfl,rfl,rfl,rfl⟩

end SelectedLength
