import Spend
import Nesting

namespace Escrow
open Budget Prefixes Transaction

/- NAS-R08. A fixed cleanup charge is reserved before any effect.
   It covers a bounded terminal path, including undo. The protected
   allowance is inaccessible to the body. A successful exit may transfer
   a checked amount of live storage. All other local occupancy ends. -/
def steps (k : Nat) : Vector := fun d => if d = .steps then k else 0
def request (k : Nat) : Demand := ⟨zero,steps k⟩
def start (base : Book) (k : Nat) := commit base (request k)

def Protected (base b : Book) (k : Nat) : Prop :=
  ∀ d, base.held d + steps k d ≤ b.held d ∧
    base.current d ≤ b.current d ∧ base.high d ≤ b.high d

def cleanup (base b : Book) (k keep : Nat) : Event where
  site := 0
  free d := if peak d then b.current d - base.current d -
    (if d = .live then keep else 0) else 0
  unhold d := b.held d - base.held d
  demand := ⟨steps k,zero⟩

def settle (base b : Book) (k keep : Nat) := next b (cleanup base b k keep)

theorem cannot_spend {A D : Type} (p : Funding.Program A D) (base : Book)
    (lim : Vector) (k : Nat) (path : Spend.Path initial (Funding.reference p).1) :
    Protected base (Funding.actual lim (start base k) p).1 k := by
  obtain ⟨l,rel⟩ := Spend.retained p (start base k) lim path
  intro d
  obtain ⟨cur,held,hi,_⟩ := rel d
  have before : base.high d ≤ (start base k).high d := by
    cases h : peak d <;> simp [start,commit,h,Nat.le_max_left]
  refine ⟨?_,?_,Nat.le_trans before hi⟩
  · rw [held]
    exact Nat.le_add_right _ _
  · rw [cur]
    exact Nat.le_add_right _ _

theorem authority (base b : Book) (k keep : Nat) (h : Protected base b k) :
    Legal b (cleanup base b k keep) ∧ Spend.Covered (cleanup base b k keep) := by
  constructor <;> intro d <;> have available := (h d).1 <;>
    cases mode : peak d <;> simp [cleanup,mode,zero] <;> omega

theorem prepaid (lim : Vector) (base b : Book) (k keep : Nat) (h : Protected base b k)
    (bounded : Metered.under lim b) :
    scan lim (release b (cleanup base b k keep))
      (cleanup base b k keep).demand order = none ∧
    Metered.under lim (settle base b k keep) := by
  obtain ⟨ok,covered⟩ := authority base b k keep h
  have paid := Spend.guaranteed lim _ _ bounded ok covered
  exact ⟨paid,Budget.within paid⟩

theorem exact_exit (base b : Book) (k keep : Nat) (h : Protected base b k)
    (retained : base.current .live + keep ≤ b.current .live) :
    let t := settle base b k keep
    t.held = base.held ∧ t.current .depth = base.current .depth ∧
    t.current .live = base.current .live + keep ∧
    (∀ d, peak d = false → t.current d = b.current d + steps k d) ∧
    (∀ d, t.high d = if peak d then max (b.high d) (t.current d) else b.high d) := by
  refine ⟨?_,?_,?_,?_,fun _ => rfl⟩
  · funext d
    have held := (h d).1
    simp [settle,next,commit,release,cleanup,zero]
    omega
  · have depth := (h .depth).2.1
    simp [settle,next,commit,release,cleanup,peak,steps]
    omega
  · simp [settle,next,commit,release,cleanup,peak,steps]
    omega
  · intro d mode
    simp [settle,next,commit,release,cleanup,mode]

def Preserved (s t : Book) :=
  Keeps s t ∧ t.current .depth = s.current .depth ∧ Nesting.Respects s t

theorem preserved (base b : Book) (k keep : Nat) (h : Protected base b k)
    (retained : base.current .live + keep ≤ b.current .live) :
    Preserved base (settle base b k keep) := by
  obtain ⟨holds,depth,live,_,_⟩ := exact_exit _ _ _ _ h retained
  have prior : Keeps base b := fun d => ⟨fun _ => (h d).2.1,(h d).2.2⟩
  refine ⟨chain prior (preserve b (cleanup base b k keep)).2,depth,?_,?_⟩
  · intro d
    rw [holds]
    exact Nat.le_refl _
  · rw [live]
    exact Nat.le_add_right _ _

structure Output (V W : Type) where
  pos : Nat
  staged : Edges.Frame V W
  log : List Dynamic.Event
  bytes : Nat

abbrev Body (V W : Type) :=
  Nesting.Cursor V W → Funding.Program (Output V W) Dynamic.Fault

variable {V W : Type}

def finishCall (s : Nesting.Cursor V W) (k : Nat) (b : Book) :
    Funding.Verdict (Output V W) Dynamic.Fault →
      Sequences.Result (Edges.Frame V W) Book Dynamic.Fault Dynamic.Event
  | .refused p d => .fail (.denied p d) (settle s.book b k 0) []
  | .result (.error d) => .fail d (settle s.book b k 0) []
  | .result (.ok out) =>
    if s.pos ≤ out.pos ∧ out.pos ≤ s.cap ∧ s.book.current .live + out.bytes ≤ b.current .live
      then .ok ⟨out.pos,s.cap,out.staged,settle s.book b k out.bytes⟩ out.log
      else .fail (.invariant s.pos) (settle s.book b k 0) []

/- This projection is terminal. Failure evidence remains available
   through the source program and the exact denied prefix. Event sites
   in this adapter are absolute bit positions. -/
def run (lim : Vector) (k : Nat) (program : Body V W) : Nesting.Task V W := fun s =>
  match scan lim s.book (request k) order with
  | some d => .fail (.denied s.pos d) s.book []
  | none =>
    let z := Funding.actual lim (start s.book k) (program s)
    finishCall s k z.1 z.2

theorem post (s : Nesting.Cursor V W) (k : Nat) (b : Book)
    (r : Funding.Verdict (Output V W) Dynamic.Fault) (h : Protected s.book b k) :
    Preserved s.book (spent (finishCall s k b r)) := by
  have failed := preserved s.book b k 0 h (h .live).2.1
  cases r with
  | refused => exact failed
  | result o =>
    cases o with
    | error => exact failed
    | ok x =>
      rw [finishCall]
      split
      · rename_i good
        exact preserved _ _ _ _ h good.2.2
      · exact failed

theorem owned (lim : Vector) (k : Nat) (program : Body V W)
    (paths : ∀ s, Spend.Path initial (Funding.reference (program s)).1) :
    Nesting.Owned (run lim k program) := by
  have all : ∀ s : Nesting.Cursor V W, Preserved s.book (spent (run lim k program s)) := by
    intro s
    unfold run
    split
    · exact ⟨stable _,rfl,fun _ => Nat.le_refl _,Nat.le_refl _⟩
    · exact post _ _ _ _ (cannot_spend (program s) s.book lim k (paths s))
  refine ⟨⟨⟨?_,fun s => (all s).1⟩,fun s => (all s).2.1⟩,fun s => (all s).2.2⟩
  intro s t xs _ ok
  unfold run at ok
  split at ok
  · contradiction
  · dsimp only at ok
    unfold finishCall at ok
    split at ok <;> try contradiction
    split at ok
    · rename_i good
      obtain ⟨rfl,_⟩ := Sequences.Result.ok.inj ok
      exact ⟨good.1,good.2.1,rfl⟩
    · contradiction

theorem failed (lim : Vector) (k : Nat) (program : Body V W) (s : Nesting.Cursor V W)
    (p : Nat) (d : Dim) (b : Book)
    (ready : scan lim s.book (request k) order = none)
    (bad : Funding.actual lim (start s.book k) (program s) = (b,.refused p d)) :
    run lim k program s = .fail (.denied p d) (settle s.book b k 0) [] ∧
    Sequences.unwind s (run lim k program s) = {s with book := settle s.book b k 0} := by
  rw [run,ready]
  simp only [bad]
  exact ⟨rfl,rfl⟩

theorem all_bounds (lim : Vector) (k : Nat) (program : Body V W) (s : Nesting.Cursor V W)
    (path : Spend.Path initial (Funding.reference (program s)).1)
    (inside : Metered.under lim s.book) :
    Metered.under lim (spent (run lim k program s)) := by
  unfold run
  split
  · exact inside
  · rename_i allowed
    have covered := cannot_spend (program s) s.book lim k path
    have under := Spend.bounded (program s) (start s.book k) lim path (Budget.within allowed)
    have ok := fun n => (prepaid lim s.book _ k n covered under).2
    dsimp only
    unfold finishCall
    split <;> try exact ok 0
    split
    · exact ok _
    · exact ok 0

end Escrow
