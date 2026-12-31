import CallWire

namespace CallFunds
open Sequences Budget CallStack CallWire Nesting Transaction

/- A3-004 §§4.9, 6.3, 7. The public entry accepts a closed language
   of actual actions. A rollback tariff is paid before any descent.
   Use Escrow with no deferred cost. Returning a frame, dropping
   local storage and withdrawing a hold never add to usage. -/
inductive Local where
  | check (slot : Nat)
  | retain (bytes : Nat)

def bytes : Local → Nat
  | .check _ => 0
  | .retain n => n

def fee (p : Nat) (l : Local) : Prefixes.Event where
  site := p
  free := zero
  unhold := zero
  demand := ⟨fun d => match d with
    | .steps => match l with
      | .check _ => 1
      | .retain _ => 0
    | .allocation | .live => bytes l
    | _ => 0, zero⟩

def test (s : StateAt) : Local → Bool
  | .check i => decide (s.staged.facts i = some [true])
  | .retain _ => true

def program (i : Nat) (l : Local) : Escrow.Body Bits View := fun s =>
  .pay (fee s.pos l) (fun _ =>
    if test s l then .accept ⟨s.pos,s.staged,[.localEvent i],bytes l⟩
    else .reject (.invalidCondition i s.pos))

theorem lawful (i : Nat) (l : Local) (s : StateAt) :
    Spend.Path initial (Funding.reference (program i l s)).1 := by
  cases h : test s l <;>
    simp [program,h,Funding.reference,Spend.Path,Spend.Fresh,Prefixes.Legal,fee,zero]

theorem outcome (lim : Vector) (i : Nat) (l : Local) (s : StateAt) :
    Escrow.run lim 0 (program i l) s =
      match scan lim s.book (Escrow.request 0) order with
      | some d => .fail (.denied s.pos d) s.book []
      | none =>
        let base := Prefixes.release (Escrow.start s.book 0) (fee s.pos l)
        match scan lim base (fee s.pos l).demand order with
        | some d => .fail (.denied s.pos d) (Escrow.settle s.book base 0 0) []
        | none =>
          let b := Prefixes.next (Escrow.start s.book 0) (fee s.pos l)
          if test s l then
            if s.pos ≤ s.cap then
              .ok {s with book := Escrow.settle s.book b 0 (bytes l)} [.localEvent i]
            else .fail (.invariant s.pos) (Escrow.settle s.book b 0 0) []
          else .fail (.invalidCondition i s.pos) (Escrow.settle s.book b 0 0) [] := by
  rw [Escrow.run]
  cases scan lim s.book (Escrow.request 0) order with
  | some => rfl
  | none =>
    simp only [program,Funding.actual]
    cases scan lim (Prefixes.release (Escrow.start s.book 0) (fee s.pos l))
        (fee s.pos l).demand order with
    | some => rfl
    | none =>
      have live : s.book.current .live + bytes l ≤
          (Prefixes.next (Escrow.start s.book 0) (fee s.pos l)).current .live := Nat.le_refl _
      cases h : test s l <;>
        simp [h,Funding.actual,Escrow.finishCall,live]

def localCode (lim : Vector) (i : Nat) (l : Local) : Code :=
  .atom ⟨Escrow.run lim 0 (program i l),Escrow.owned _ _ _ (lawful i l),by
    intro s t xs ok
    rw [outcome] at ok
    split at ok <;> try contradiction
    try dsimp only at ok
    split at ok <;> try contradiction
    try dsimp only at ok
    split at ok <;> try contradiction
    split at ok <;> try contradiction
    obtain ⟨rfl,_⟩ := Result.ok.inj ok
    exact ⟨rfl,rfl⟩⟩

inductive Script where
  | bits (i : Nat) (data : Bits)
  | work (i : Nat) (l : Local)
  | pair (a b : Script)
  | edge (site : Edges.Site) (cap : Nat) (seed : Bits) (child : Script)

def code (lim : Vector) (dir : Coverage.Direction) : Script → Code
  | .bits i xs => field lim i dir xs
  | .work i l => localCode lim i l
  | .pair a b => .pair (code lim dir a) (code lim dir b)
  | .edge site q seed p => .edge site q seed (code lim dir p)

theorem transfer_limit (lim : Vector) (dir : Coverage.Direction) (i : Nat) (xs : Bits)
    (s : StateAt) (inside : Metered.under lim s.book) :
    Metered.under lim (spent (transfer lim i dir xs s)) := by
  rw [transfer,CheckedWire.checked_step]
  cases eq : Access.step lim CheckedWire.maximum (job dir xs) (entry s) with
  | ok t log =>
    obtain ⟨_,paidEq,rfl,_⟩ := (Access.accepted _ _ _ _ _ _).mp eq
    exact Budget.within ((grant _ _ _).mpr paidEq)
  | fail d b log =>
    have same : b = (entry s).book := by
      rw [Access.precedence] at eq
      split at eq
      · exact (Result.fail.inj eq).2.1.symm
      split at eq
      · exact (Result.fail.inj eq).2.1.symm
      split at eq
      · exact (Result.fail.inj eq).2.1.symm
      · contradiction
    subst b
    exact inside

theorem release_limit {lim : Vector} {b : Book} (ok : Metered.under lim b)
    (e : Prefixes.Event) : Metered.under lim (Prefixes.release b e) := by
  intro d
  have h := ok d
  refine ⟨?_,h.2⟩
  cases mode : peak d <;> simp [Prefixes.release,mode] <;> omega

theorem bounded (lim : Vector) (dir : Coverage.Direction) (p : Script) (s : StateAt)
    (inside : Metered.under lim s.book) :
    Metered.under lim (spent (exec lim (code lim dir p) s)) := by
  have stamp_eq (u : StateAt) (r : Raw Bits View) : spent (stamp u r) = spent r := by
    cases r <;> rfl
  induction p generalizing s with
  | bits i xs =>
    simp only [code,field,exec,stamp_eq]
    exact transfer_limit _ _ _ _ _ inside
  | work i l =>
    simp only [code,localCode,exec,stamp_eq]
    exact Escrow.all_bounds lim 0 (program i l) s (lawful i l s) inside
  | pair a b ha hb =>
    have mid := ha s inside
    simp only [code,exec]
    cases eq : exec lim (code lim dir a) s with
    | fail => rw [eq] at mid; exact mid
    | ok u ys =>
      rw [eq] at mid
      have last := hb u mid
      change Metered.under _ (spent (prepend ys (exec lim (code lim dir b) u)))
      cases h : exec lim (code lim dir b) u <;> rw [h] at last <;> exact last
  | edge site cap seed p ih =>
    simp only [code,exec,call]
    split
    · cases h : scan lim s.book demand order with
      | some => exact inside
      | none =>
        have paidEq := ih (Edges.enter site cap seed (paid s)) (Budget.within h)
        have final := release_limit paidEq leaveEvent
        simp only [Edges.call]
        cases eq : exec lim (code lim dir p) (Edges.enter site cap seed (paid s)) <;>
          rw [eq] at final <;> exact final
    · exact inside

def undo (base b : Book) := Prefixes.release b (Escrow.cleanup base b 0 0)

theorem rollback (base b : Book) (h : Escrow.Protected base b 0) :
    Prefixes.Legal b (Escrow.cleanup base b 0 0) ∧
    (undo base b).held = base.held ∧ (undo base b).current .live = base.current .live ∧
    (undo base b).current .depth = base.current .depth ∧
    (undo base b).high = b.high ∧ Metered.usage (undo base b) = Metered.usage b := by
  refine ⟨(Escrow.authority base b 0 0 h).1,?_,?_,?_,rfl,?_⟩
  · funext d
    have hold := (h d).1
    simp [undo,Prefixes.release,Escrow.cleanup]
    omega
  · have live := (h .live).2.1
    simp [undo,Prefixes.release,Escrow.cleanup,peak]
    omega
  · have dep := (h .depth).2.1
    simp [undo,Prefixes.release,Escrow.cleanup,peak]
    omega
  · funext d
    cases e : peak d <;> simp [Metered.usage,undo,Prefixes.release,e]

def tariff (k : Nat) : Demand := ⟨Escrow.steps k,zero⟩

def prepare (s : StateAt) (k : Nat) := {s with book := commit s.book (tariff k)}

def close (s : StateAt) : Reply Bits View → Reply Bits View
  | .ok u xs => .ok u xs
  | .fail d b xs => .fail d (undo s.book b) xs

def launch (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Script) :
    CallStack.Action Bits View := fun s =>
  match scan lim s.book (tariff k) order with
  | some d => .fail (freeze s (.denied s.pos d)) s.book []
  | none => close s (exec lim (code lim dir p) (prepare s k))

theorem precharge (s : StateAt) (k : Nat) :
    (prepare s k).book.current .steps = s.book.current .steps + k ∧
    (prepare s k).book.held = s.book.held ∧
    (prepare s k).book.current .depth = s.book.current .depth ∧
    (prepare s k).book.current .live = s.book.current .live := ⟨rfl,rfl,rfl,rfl⟩

theorem limits (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Script) (s : StateAt)
    (inside : Metered.under lim s.book) :
    Metered.under lim (spent (launch lim dir k p s)) := by
  rw [launch]
  cases h : scan lim s.book (tariff k) order with
  | some => exact inside
  | none =>
    have paidEq := bounded lim dir p (prepare s k) (Budget.within h)
    cases eq : exec lim (code lim dir p) (prepare s k) with
    | ok => rw [eq] at paidEq; exact paidEq
    | fail d b xs =>
      rw [eq] at paidEq
      exact release_limit paidEq (Escrow.cleanup s.book b 0 0)

theorem success (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Script) (s t : StateAt)
    (xs : List Dynamic.Event) :
    launch lim dir k p s = .ok t xs ↔ scan lim s.book (tariff k) order = none ∧
      Returns lim (code lim dir p) (prepare s k) t xs := by
  rw [launch,← returns]
  cases scan lim s.book (tariff k) order with
  | some => simp
  | none =>
    cases exec lim (code lim dir p) (prepare s k) <;> simp [close]

theorem released (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Script)
    (s : StateAt) (d : Diagnostic) (b : Book) (xs : List Dynamic.Event)
    (paidEq : scan lim s.book (tariff k) order = none)
    (bad : Fails lim (code lim dir p) (prepare s k) d b xs) :
    let r := launch lim dir k p s
    r = .fail d (undo s.book b) xs ∧ publish r = .error d ∧
    (unwind s r).staged = s.staged ∧ (unwind s r).pos = s.pos ∧
    Prefixes.Legal b (Escrow.cleanup s.book b 0 0) ∧
    (spent r).held = s.book.held ∧ (spent r).current .live = s.book.current .live ∧
    (spent r).current .depth = s.book.current .depth ∧
    (spent r).high = b.high ∧ Metered.usage (spent r) = Metered.usage b := by
  have eq := (fails _ _ _ _ _ _).mpr bad
  obtain ⟨_,_,kept,dep,holds,live⟩ := CallStack.abort _ _ _ _ _ _ eq
  have protection : Escrow.Protected s.book b 0 := by
    intro j
    have h := kept j
    have hi : s.book.high j ≤ (prepare s k).book.high j := by
      cases e : peak j <;> simp [prepare,commit,e,Nat.le_max_left]
    refine ⟨?_,?_,Nat.le_trans hi h.2⟩
    · simpa [Escrow.steps,prepare,commit,tariff,zero] using holds j
    · cases mode : peak j with
      | false => exact Nat.le_trans (Nat.le_add_right _ _) (h.1 mode)
      | true =>
        cases j <;> try contradiction
        · exact Nat.le_of_eq dep.symm
        · exact live
  dsimp only
  rw [launch,paidEq]
  rw [eq]
  exact ⟨rfl,rfl,rfl,rfl,rollback _ _ protection⟩

def root : StateAt :=
  ⟨1,8,⟨[],100,(fun i => if i = 5 then some [true] else none),[],[],
    (⟨[0],[]⟩,fun _ _ => false)⟩,initial⟩

def link (dst src i : Nat) : Option Nat := if i = dst then some src else none

def outer : Edges.Site := ⟨101,20,2,link 9 5,link 15 13⟩

def inner (visible : Bool) : Edges.Site :=
  ⟨102,30,7,(if visible then link 11 9 else fun _ => none),link 13 0⟩

def exampleRun (lim : Vector) (visible : Bool) (dir : Coverage.Direction) :=
  launch lim dir 1 (.edge outer 7 [] (.edge (inner visible) 6 []
    (.pair (.bits 0 [true]) (.work 11 (.check 11))))) root

theorem send_control :
    match exampleRun (fun _ => 8) true .output with
    | .ok t xs =>
      t.pos = 2 ∧ t.cap = 8 ∧ t.staged.facts 15 = some [true] ∧
      t.staged.facts 13 = none ∧ t.staged.effects.1.data = [64] ∧
      t.staged.children = [(20,2,101,[])] ∧ t.staged.message = 100 ∧
      t.book.high .depth = 2 ∧ t.book.current .depth = 0 ∧
      t.book.current .steps = 3 ∧ t.book.held .steps = 0 ∧
      xs = [.primary 0 6,.localEvent 11]
    | .fail .. => False := by
  exact ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

theorem receive_control :
    match exampleRun (fun _ => 8) true .input with
    | .ok t _ =>
      t.pos = 2 ∧ t.staged.facts 15 = some [false] ∧ t.staged.effects.1.data = [0] ∧
      t.book.current .input = 1 ∧ t.book.current .output = 0
    | .fail .. => False := by
  exact ⟨rfl,rfl,rfl,rfl,rfl⟩

theorem hidden_control :
    let r := exampleRun (fun _ => 8) false .output
    publish r = .error ⟨.invalidCondition 11 2,102,[(20,2),(30,7)]⟩ ∧
    (unwind root r).staged = root.staged ∧ (unwind root r).pos = 1 ∧
    (spent r).current .output = 1 ∧ (spent r).current .steps = 3 ∧
    (spent r).current .depth = 0 ∧ (spent r).held .steps = 0 := by
  exact ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

theorem denial_control :
    let r := exampleRun (fun d => if d = .steps then 2 else 8) false .output
    publish r = .error ⟨.denied 2 .steps,102,[(20,2),(30,7)]⟩ ∧
    (unwind root r).staged = root.staged ∧ (spent r).current .steps = 2 ∧
    (spent r).current .depth = 0 ∧ (spent r).held .steps = 0 := by
  exact ⟨rfl,rfl,rfl,rfl,rfl⟩

theorem sibling_control :
    let p := Script.pair (.edge outer 7 [] (.work 7 (.retain 1))) (.work 12 (.check 12))
    let r := launch (fun _ => 8) .input 1 p root
    publish r = .error ⟨.invalidCondition 12 1,100,[]⟩ ∧
    (spent r).current .live = 0 ∧ (spent r).high .live = 1 ∧
    (spent r).current .allocation = 1 ∧ (spent r).current .steps = 2 ∧
    (spent r).current .depth = 0 ∧ (spent r).high .depth = 1 ∧
    (unwind root r).staged.children = [] := by
  exact ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

end CallFunds
