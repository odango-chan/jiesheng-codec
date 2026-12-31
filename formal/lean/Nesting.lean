import Edges
import Dynamic

namespace Nesting
open Edges Sequences Budget Transaction

/- §§4.9 and 7. A call after directional selection, with one depth
   unit. Storage for the value and the frame has a separate lifetime.
   Track a frame demand against every existing hold, release only
   the depth owned by this invocation, on both paths. -/
def demand : Demand := ⟨fun d => if d = .depth then 1 else 0,zero⟩
def leaveEvent : Prefixes.Event := ⟨0,demand.debit,zero,⟨zero,zero⟩⟩
def popBook (b : Book) := Prefixes.release b leaveEvent

variable {V W : Type}
abbrev Cursor (V W : Type) := State (Frame V W) Book
abbrev Task (V W : Type) := Dynamic.Action (Frame V W)

def Safe (a : Task V W) :=
  Sound a ∧ ∀ s, (spent (a s)).current .depth = s.book.current .depth

theorem sequence (as' : List (Task V W)) (ok : ∀ a ∈ as', Safe a) : Safe (run as') := by
  refine ⟨compose _ (fun a h => (ok a h).1),?_⟩
  intro s
  induction as' generalizing s with
  | nil => rfl
  | cons a rest ih =>
    obtain ⟨ha,hr⟩ := List.forall_mem_cons.mp ok
    have h := ha.2 s
    rw [run]
    cases eq : a s with
    | fail => rw [eq] at h; exact h
    | ok u xs =>
      rw [eq] at h
      have hi := ih hr u
      change (spent (prepend xs (run rest u))).current .depth = _
      cases last : run rest u <;> rw [last] at hi <;> exact hi.trans h

def paid (s : Cursor V W) := {s with book := commit s.book demand}

def invoke (lim : Vector) (site : Site) (q : Nat) (seed : V)
    (child : Task V W) : Task V W := fun s =>
  if s.pos ≤ q ∧ q ≤ s.cap then
    match scan lim s.book demand order with
    | some d => .fail (.denied s.pos d) s.book []
    | none => call site q seed popBook child (paid s)
  else .fail (.invalidBoundary s.pos) s.book []

theorem success (lim : Vector) (site : Site) (q : Nat) (seed : V)
    (child : Task V W) (s t : Cursor V W) (xs : List Dynamic.Event) :
    invoke lim site q seed child s = .ok t xs ↔
      (s.pos ≤ q ∧ q ≤ s.cap) ∧ (∀ d, need s.book demand d ≤ lim d) ∧
      ∃ u, child (enter site q seed (paid s)) = .ok u xs ∧
        t = ⟨u.pos,s.cap,restore site s.staged u.staged,popBook u.book⟩ := by
  unfold invoke
  rw [← grant]
  split
  · rename_i fit
    cases h : scan lim s.book demand order with
    | some d => simp
    | none => simp only [fit,true_and,call_ok]; rfl
  · rename_i bad
    simp [bad]

theorem balanced (before after : Book)
    (depth : after.current .depth = (commit before demand).current .depth) :
    Prefixes.Legal after leaveEvent ∧
    (popBook after).current .depth = before.current .depth ∧
    (popBook after).held = after.held ∧ (popBook after).high = after.high ∧
    (∀ d, d ≠ .depth → (popBook after).current d = after.current d) := by
  change after.current .depth = before.current .depth + 1 at depth
  refine ⟨?_,?_,?_,rfl,?_⟩
  · intro d
    cases d <;> simp [leaveEvent,demand,zero,peak,depth]
  · simp [popBook,Prefixes.release,leaveEvent,peak,demand,depth]
  · funext d
    simp [popBook,Prefixes.release,leaveEvent,zero]
  · intro d ne
    simp [popBook,Prefixes.release,leaveEvent,demand,ne]

theorem safe_call (lim : Vector) (site : Site) (q : Nat) (seed : V)
    (child : Task V W) (hc : Safe child) : Safe (invoke lim site q seed child) := by
  have kept : ∀ s : Cursor V W, Keeps s.book (spent (invoke lim site q seed child s)) ∧
      (spent (invoke lim site q seed child s)).current .depth = s.book.current .depth := by
    intro s
    unfold invoke
    split
    · cases h : scan lim s.book demand order with
      | some d => exact ⟨stable _,rfl⟩
      | none =>
        let u := enter site q seed (paid s)
        have pre : Keeps s.book u.book := by
          intro d
          cases e : peak d <;> simp [u,enter,paid,commit,e,Nat.le_max_left]
        have mid := chain pre (hc.1.2 u)
        have post := (preserve (spent (child u)) leaveEvent).1
        have all := chain mid post
        have dep := (balanced s.book (spent (child u)) (hc.2 u)).2.1
        change Keeps s.book (spent (call site q seed popBook child (paid s))) ∧ _
        unfold call
        cases eq : child (enter site q seed (paid s)) <;>
          unfold u at all dep <;> rw [eq] at all dep <;> exact ⟨all,dep⟩
    · exact ⟨stable _,rfl⟩
  refine ⟨⟨?_,fun s => (kept s).1⟩,fun s => (kept s).2⟩
  intro s t xs _ ok
  obtain ⟨fit,_,u,h,rfl⟩ := (success _ _ _ _ _ _ _ _).mp ok
  obtain ⟨lo,hi,eq⟩ := hc.1.1 _ _ _ fit.1 h
  change u.cap = q at eq
  exact ⟨lo,Nat.le_trans hi (eq.symm ▸ fit.2),rfl⟩

theorem failed (lim : Vector) (site : Site) (q : Nat) (seed : V)
    (child : Task V W) (s : Cursor V W) (rest : List (Task V W))
    (d : Dynamic.Fault) (b : Book) (xs : List Dynamic.Event)
    (fit : s.pos ≤ q ∧ q ≤ s.cap) (bill : scan lim s.book demand order = none)
    (bad : child (enter site q seed (paid s)) = .fail d b xs) :
    let result := run (invoke lim site q seed child :: rest) s
    result = .fail d (popBook b) xs ∧ unwind s result = {s with book := popBook b} := by
  simp [run,invoke,fit,bill,call,bad,Sequences.bind,unwind]


/- Protect every hold and the parent's pre-existing live bytes.
   A child may retain newly allocated storage in a staged value.
   Safe alone only bounds cursor, cumulative usage, peaks and depth. -/
def Respects (a b : Book) :=
  (∀ d, a.held d ≤ b.held d) ∧ a.current .live ≤ b.current .live

def Owned (a : Task V W) :=
  Safe a ∧ ∀ s, Respects s.book (spent (a s))

theorem retained (s : Cursor V W) (site : Site) (q : Nat) (seed : V)
    (child : Task V W) (hc : Owned child) :
    Respects s.book (spent (call site q seed popBook child (paid s))) := by
  let u := enter site q seed (paid s)
  have h := hc.2 u
  have isolation : Respects s.book (popBook (spent (child u))) := by
    constructor
    · intro d
      simpa [u,enter,paid,commit,demand,zero,popBook,Prefixes.release,leaveEvent]
        using h.1 d
    · simpa [u,enter,paid,commit,demand,popBook,Prefixes.release,leaveEvent,peak]
        using h.2
  unfold call
  unfold u at isolation
  cases eq : child (enter site q seed (paid s)) <;> rw [eq] at isolation <;> exact isolation

theorem owned_call (lim : Vector) (site : Site) (q : Nat) (seed : V)
    (child : Task V W) (hc : Owned child) : Owned (invoke lim site q seed child) := by
  refine ⟨safe_call _ _ _ _ _ hc.1,?_⟩
  intro s
  unfold invoke
  split
  · cases scan lim s.book demand order with
    | none => exact retained s site q seed child hc
    | some => exact ⟨fun _ => Nat.le_refl _,Nat.le_refl _⟩
  · exact ⟨fun _ => Nat.le_refl _,Nat.le_refl _⟩

theorem owned_sequence (ops : List (Task V W)) (ok : ∀ a ∈ ops, Owned a) : Owned (run ops) := by
  refine ⟨sequence _ (fun a h => (ok a h).1),?_⟩
  intro s
  induction ops generalizing s with
  | nil => exact ⟨fun _ => Nat.le_refl _,Nat.le_refl _⟩
  | cons a rest ih =>
    obtain ⟨ha,hr⟩ := List.forall_mem_cons.mp ok
    have h := ha.2 s
    rw [run]
    cases eq : a s with
    | fail => rw [eq] at h; exact h
    | ok u xs =>
      rw [eq] at h
      have hi := ih hr u
      have chain : Respects s.book (spent (run rest u)) :=
        ⟨fun d => Nat.le_trans (h.1 d) (hi.1 d),Nat.le_trans h.2 hi.2⟩
      change Respects _ (spent (prepend xs (run rest u)))
      cases last : run rest u <;> rw [last] at chain <;> exact chain

theorem logical_path (s : Cursor V W) (site : Site) (q : Nat) (seed : V) :
    (enter site q seed s).staged.path.reverse =
      s.staged.path.reverse ++ [(site.field,site.occurrence)] := by
  simp [enter]

end Nesting
