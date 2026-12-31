import Acquisition

namespace Disposition
open Located Acquisition Budget ObjectRows Phases

/- §§4.5, 4.6, 4.12. A ticket owns the key, marks and exact
   post-acquisition cursor. Only a VALUE ticket hands control to
   the dependent length grammar. EMPTY exports the key. A different
   targetless disposition goes to its own handler, without using
   the branch parser or turning it into an unknown-key lookup. -/
variable {X : Type}

structure Table (X : Type) where
  ctx : Site
  ordinary : List (Rule X)
  fallback : Option (Entry X)

def lookup (r : Table X) (p : Nat) (s : State) :=
  rows {r.ctx with pos := some p} s.key r.fallback r.ordinary

inductive Stop where
  | acquisition (cause : Acquisition.Fault)
  | decision (cause : Dispatch.Stop)

structure Ticket (X : Type) where
  state : State
  entry : Entry X

def choose (r : Table X) (lim : Vector) (p : Nat) :
    Book × Exit State Acquisition.Fault → Book × Exit (Ticket X) Stop
  | (b,.refused i d) => (b,.refused i d)
  | (b,.done (.error x)) => (b,.done (.error (.acquisition x)))
  | (b,.done (.ok t)) =>
    match run lim b (lookup r p t) with
    | (c,.refused i d) => (c,.refused i d)
    | (c,.done (.error x)) => (c,.done (.error (.decision x)))
    | (c,.done (.ok e)) => (c,.done (.ok ⟨t,e⟩))

def select (r : Table X) (lim : Vector) (b : Book) (bs : Octets.Bytes) (cap : Nat)
    (s : State) (ps : List Part) :=
  choose r lim s.pos (run lim b (Acquisition.read bs cap ps s))

theorem row (r : Table X) (lim : Vector) (b c : Book) (p : Nat) (t : State)
    (e : Entry X) :
    run lim b (lookup r p t) = (c,.done (.ok e)) ↔
      let costs := (Decision.visits t.key (r.ordinary.map compile)).map Dispatch.cost
      EffectiveRow r.ordinary r.fallback t.key e ∧
        (∀ d, Prefixes.required b costs d ≤ lim d) ∧ Prefixes.finish b costs = c := by
  rw [common,lookup,row_projection,Funding.result_iff,Dispatch.actual_rows]
  have hit : (match first t.key r.ordinary <|> r.fallback with
      | none => Except.error Dispatch.Stop.unknown
      | some x => Except.ok x) = .ok e ↔ EffectiveRow r.ordinary r.fallback t.key e := by
    unfold EffectiveRow
    rw [← ObjectRows.indexed,← ObjectRows.missing]
    cases first t.key r.ordinary <;> cases r.fallback <;> simp
  dsimp only
  rw [hit]
  exact ⟨fun h => ⟨h.2.2,h.1,h.2.1⟩,fun h => ⟨h.2.1,h.2.2,h.1⟩⟩

theorem selected (r : Table X) (lim : Vector) (b c : Book) (bs : Octets.Bytes)
    (cap : Nat) (s t : State) (ps : List Part) (e : Entry X) :
    select r lim b bs cap s ps = (c,.done (.ok ⟨t,e⟩)) ↔
    ∃ m, run lim b (Acquisition.read bs cap ps s) = (m,.done (.ok t)) ∧
      run lim m (lookup r s.pos t) = (c,.done (.ok e)) := by
  unfold select
  constructor
  · intro ok
    cases h : run lim b (Acquisition.read bs cap ps s) with
    | mk m out =>
      rw [h] at ok
      cases out with
      | refused => contradiction
      | done v =>
        cases v with
        | error => contradiction
        | ok u =>
          rw [choose] at ok
          split at ok
          · contradiction
          · contradiction
          · rename_i z y hy
            obtain ⟨rfl,eq⟩ := Prod.mk.inj ok
            obtain ⟨rfl,rfl⟩ := Ticket.mk.inj (Except.ok.inj (Exit.done.inj eq))
            exact ⟨m,by first | rfl | exact h,hy⟩
  · rintro ⟨m,hd,tl⟩
    rw [hd,choose,tl]

theorem paid_selection (r : Table X) (lim : Vector) (b c : Book) (bs : Octets.Bytes)
    (cap p : Nat) (seen : Coverage.Direction → Nat → Bool) (t : State)
    (ps : List Part) (e : Entry X) :
    select r lim b bs cap ⟨p,seen,[]⟩ ps = (c,.done (.ok ⟨t,e⟩)) ↔
      ∃ xs, Evidence bs cap ⟨p,seen,[]⟩ ps t xs ∧
        EffectiveRow r.ordinary r.fallback t.key e ∧
        let events := xs.map Tick.cost ++
          (Decision.visits t.key (r.ordinary.map compile)).map Dispatch.cost
        (∀ d, Prefixes.required b events d ≤ lim d) ∧ Prefixes.finish b events = c := by
  simp only [selected,Acquisition.paid,row]
  have both : ∀ (xs ys : List Prefixes.Event),
      (∀ d, Prefixes.required b (xs ++ ys) d ≤ lim d) ↔
        (∀ d, Prefixes.required b xs d ≤ lim d) ∧
        (∀ d, Prefixes.required (Prefixes.finish b xs) ys d ≤ lim d) := by
    intro xs ys
    simp only [Continuation.threshold,Nat.max_le,forall_and]
  have join : ∀ (xs ys : List Prefixes.Event) (z : Book),
      Prefixes.finish z (xs ++ ys) = Prefixes.finish (Prefixes.finish z xs) ys := by
    intro xs ys z
    induction xs generalizing z with
    | nil => rfl
    | cons x xs ih => exact ih _
  simp only [both,join]
  constructor
  · rintro ⟨m,⟨xs,ev,paid,rfl⟩,hit,next,last⟩
    exact ⟨xs,ev,hit,⟨paid,next⟩,last⟩
  · rintro ⟨xs,ev,hit,⟨paid,next⟩,last⟩
    exact ⟨_,⟨xs,ev,paid,rfl⟩,hit,next,last⟩

inductive Route where
  | branch (arm : Inverse.Arm) (start : Nat)
  | singleton (identity : Nat) (retained : Key) (pos : Nat)
  | nonvalue (code : Nat) (pos : Nat)
  deriving DecidableEq

def route (t : Ticket X) : Route :=
  match t.entry.edge.action with
  | .value arm => .branch arm t.state.pos
  | .empty id => .singleton id t.state.key t.state.pos
  | .nonvalue d => .nonvalue d t.state.pos

/- The span is an independent length specification. Only a branch
   has a form. An EMPTY or disposition ticket remains distinguishable
   from a malformed length. Do not count this relation as a paid read. -/
def window (bs : Octets.Bytes) (cap : Nat) (next : Bool)
    (form : Entry X → Inverse.Arm → Form) (t : Ticket X) :=
  match route t with
  | .branch arm p => some (openAt bs p cap next (form t.entry arm))
  | _ => none

theorem skips (bs : Octets.Bytes) (cap : Nat) (next : Bool)
    (form : Entry X → Inverse.Arm → Form) (t : Ticket X) :
    window bs cap next form t = none ↔
    (∃ id, t.entry.edge.action = .empty id ∧
      route t = .singleton id t.state.key t.state.pos) ∨
    (∃ d, t.entry.edge.action = .nonvalue d ∧ route t = .nonvalue d t.state.pos) := by
  cases h : t.entry.edge.action <;> simp [window,route,h]

theorem branch (bs : Octets.Bytes) (cap : Nat) (next : Bool)
    (form : Entry X → Inverse.Arm → Form) (t : Ticket X) (z : Option Span) :
    window bs cap next form t = some z ↔
    ∃ arm, t.entry.edge.action = .value arm ∧
      openAt bs t.state.pos cap next (form t.entry arm) = z := by
  cases h : t.entry.edge.action <;> simp [window,route,h]

theorem handoff (r : Table X) (lim : Vector) (b c : Book) (bs : Octets.Bytes)
    (cap p : Nat) (seen : Coverage.Direction → Nat → Bool) (t : State)
    (ps : List Part) (e : Entry X) (next : Bool)
    (form : Entry X → Inverse.Arm → Form) (z : Option Span)
    (ok : select r lim b bs cap ⟨p,seen,[]⟩ ps = (c,.done (.ok ⟨t,e⟩))) :
    window bs cap next form ⟨t,e⟩ = some z ↔
    ∃ arm, e.edge.action = .value arm ∧ EffectiveRow r.ordinary r.fallback t.key e ∧
      openAt bs (p + (ps.map fun a => width a.source).sum) cap next (form e arm) = z := by
  obtain ⟨xs,ev,hit,_⟩ := (paid_selection _ _ _ _ _ _ _ _ _ _ _).mp ok
  have eq := (Acquisition.once ev).1
  rw [branch]
  simp only [eq,hit,true_and]

theorem evidence_error (r : Table X) (lim : Vector) (b c : Book) (bs : Octets.Bytes)
    (cap : Nat) (s : State) (ps : List Part) (d : Acquisition.Fault)
    (bad : run lim b (Acquisition.read bs cap ps s) = (c,.done (.error d))) :
    select r lim b bs cap s ps = (c,.done (.error (.acquisition d))) := by
  rw [select,bad,choose]

theorem refused (r : Table X) (lim : Vector) (b c : Book) (bs : Octets.Bytes)
    (cap : Nat) (s : State) (ps : List Part) (i : Site) (d : Dim)
    (bad : run lim b (Acquisition.read bs cap ps s) = (c,.refused i d)) :
    select r lim b bs cap s ps = (c,.refused i d) := by
  rw [select,bad,choose]

def site : Site := ⟨0,0,1,[1],[],0,none,none,none⟩
def prefixPart : Part := ⟨.cursor 8,site,[.field 0 8],[8],1⟩
def sample (a : Inverse.Action) : Entry Unit :=
  ⟨1,[],none,⟨a,false,0⟩,fun _ => True⟩
def fixture (a : Inverse.Action) (bs : Octets.Bytes) :=
  let table : Table Unit := ⟨site,[⟨[⟨0,255⟩],sample a⟩],none⟩
  let out := select table (fun _ => 20) initial bs (bs.length*8)
    ⟨0,fun _ _ => false,[]⟩ [prefixPart]
  match out.2 with
  | .done (.ok t) => some (route t,window bs (bs.length*8) false
      (fun _ _ => .field Envelope.octet) t)
  | _ => none

theorem controls :
    fixture (.empty 2) [0#8] = some (.singleton 2 [0] 8,none) ∧
    fixture (.nonvalue 3) [0#8] = some (.nonvalue 3 8,none) ∧
    fixture (.value (.member 1 1)) [0#8,1#8,7#8] =
      some (.branch (.member 1 1) 8,some (some ⟨16,24,some 1⟩)) ∧
    fixture (.value (.member 1 1)) [] = none :=
  ⟨rfl,rfl,rfl,rfl⟩

end Disposition
