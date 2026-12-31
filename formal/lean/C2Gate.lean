import CallSeen
import Verdict

namespace C2Gate
open Budget CallWire Nesting Sequences Transaction Verdict

/- A discharged C2 gate can only return a ledger. A proposed
   continuation, cursor or write map cannot be returned by an exit
   predicate. The owner supplies preallocated bounded witness slots.
   Keep the detailed Located result as private evidence. -/
structure Facts where
  message : Nat
  path : List (Nat × Nat)
  slots : Nat → Option Bits
  children : List (Nat × Nat × Nat × Bits)

def facts (s : StateAt) : Facts :=
  ⟨s.staged.message,s.staged.path.reverse,s.staged.facts,s.staged.children⟩

abbrev Rule := Facts → Check Unit

inductive Gate where
  | enter (site : Located.Site)
  | move (site : Located.Site)
  | exactEnd (site : Located.Site)
  | free
  | checks (rs : List Rule)

def once (site : Located.Site) (s : StateAt) : Check Unit :=
  .ask {site with pos := some s.pos} (fun _ => .stop (.ok ()))

def plan (s : StateAt) : Gate → Check Unit
  | .enter i | .move i => once i s
  | .free => .stop (.ok ())
  | .exactEnd i =>
    if s.pos = s.cap then .stop (.ok ())
    else .stop (.error (.child i s.pos))
  | .checks rs => ordered (rs.map fun r => r (facts s))

def problem (s : StateAt) : Verdict.Fault → Dynamic.Fault
  | .missing i => .invalidCondition i.owner (i.pos.getD s.pos)
  | .violation i w _ => .invalidCondition i.owner (w.pos.getD s.pos)
  | .child _ _ => .trailing s.pos

def report (s : StateAt) (b : Book) : Located.Exit Unit Verdict.Fault → CallStack.Raw Bits View
  | .done (.ok _) => .ok {s with book := b} []
  | .done (.error d) => .fail (problem s d) b []
  | .refused i d => .fail (.denied (i.pos.getD s.pos) d) b []

def step (lim : Vector) (g : Gate) : Nesting.Task Bits View := fun s =>
  let z := Located.run lim s.book (lower (plan s g))
  report s z.1 z.2

theorem pass (lim : Vector) (g : Gate) (s t : StateAt) (xs : List Dynamic.Event) :
    step lim g s = .ok t xs ↔
      (∀ d, Prefixes.required s.book (bill (sites (plan s g))) d ≤ lim d) ∧
      result (plan s g) = .ok () ∧ t = {s with book := Prefixes.finish s.book (bill (sites (plan s g)))} ∧ xs = [] := by
  constructor
  · rw [step]
    cases eq : Located.run lim s.book (lower (plan s g)) with
    | mk b exit =>
      cases exit with
      | refused => simp [report]
      | done r =>
        cases r with
        | error => simp [report]
        | ok u =>
          intro h
          obtain ⟨rfl,rfl⟩ := Result.ok.inj h
          obtain ⟨fit,rfl,res⟩ := (Verdict.complete _ _ _ _ _).mp eq
          exact ⟨fit,res,rfl,rfl⟩
  · rintro ⟨fit,ok,rfl,rfl⟩
    have eq := (Verdict.complete lim s.book _ (plan s g) (.ok ())).mpr ⟨fit,rfl,ok⟩
    rw [step,eq]
    rfl

theorem meter (lim : Vector) (g : Gate) (s : StateAt) :
    ∃ xs, spent (step lim g s) = Prefixes.finish s.book (bill xs) ∧
      (∀ d, Prefixes.required s.book (bill xs) d ≤ lim d) := by
  rw [step]
  cases eq : Located.run lim s.book (lower (plan s g)) with
  | mk b exit =>
    cases exit with
    | refused i d =>
      obtain ⟨pre,_,_,fit,last,_⟩ := (decline _ _ _ _ _ _).mp eq
      exact ⟨pre,last,fit⟩
    | done r =>
      obtain ⟨fit,last,_⟩ := (Verdict.complete _ _ _ _ _).mp eq
      exact ⟨sites (plan s g),by cases r <;> exact last.symm,fit⟩

theorem retention (s : Book) (xs : List Located.Site) :
    Keeps s (Prefixes.finish s (bill xs)) := by
  induction xs generalizing s with
  | nil => exact stable _
  | cons i xs ih => exact chain (preserve s (tick i).cost).2 (ih _)

theorem owned (lim : Vector) (g : Gate) : Owned (step lim g) := by
  refine ⟨⟨⟨?_,?_⟩,?_⟩,?_⟩
  · intro s t xs inside ok
    obtain ⟨_,_,rfl,_⟩ := (pass _ _ _ _ _).mp ok
    exact ⟨Nat.le_refl _,inside,rfl⟩
  · intro s
    obtain ⟨xs,h,_⟩ := meter lim g s
    rw [h]
    exact retention _ _
  · intro s
    obtain ⟨xs,h,_⟩ := meter lim g s
    rw [h]
    exact (Verdict.paid s.book xs).2.2 .depth (by decide)
  · intro s
    obtain ⟨xs,h,_⟩ := meter lim g s
    obtain ⟨_,held,cur⟩ := Verdict.paid s.book xs
    rw [h]
    unfold Respects
    rw [held,cur .live (by decide)]
    exact ⟨fun _ => Nat.le_refl _,Nat.le_refl _⟩

def tree (lim : Vector) (g : Gate) : Code :=
  .atom ⟨step lim g,owned lim g,by
    intro s t xs ok
    obtain ⟨_,_,rfl,_⟩ := (pass _ _ _ _ _).mp ok
    exact ⟨rfl,rfl⟩⟩

theorem limits (lim : Vector) (g : Gate) (s : StateAt) (inside : Metered.under lim s.book) :
    Metered.under lim (spent (CallStack.exec lim (tree lim g) s)) := by
  obtain ⟨xs,h,fit⟩ := meter lim g s
  have he : spent (CallStack.exec lim (tree lim g) s) = spent (step lim g s) := by
    simp only [tree,CallStack.exec]
    cases step lim g s <;> rfl
  rw [he,h]
  exact Metered.bounded _ _ _ _ inside ((Prefixes.success_iff _ _ _ _).mpr ⟨fit,rfl⟩)

theorem coverage (lim : Vector) (g : Gate) (s : StateAt) :
    CallSeen.Tracks s (CallStack.exec lim (tree lim g) s,[]) := by
  obtain ⟨xs,h,_⟩ := meter lim g s
  simp only [tree,CallStack.exec]
  cases eq : step lim g s with
  | fail =>
    rw [eq] at h
    constructor
    · intro d
      exact (congrArg (fun b : Book => b.current (Coverage.dim d)) h).trans
        ((Verdict.paid s.book xs).2.2 (Coverage.dim d) (by cases d <;> decide))
    · exact True.intro
  | ok t ys =>
    rw [eq] at h
    obtain ⟨_,_,rfl,_⟩ := (pass _ _ _ _ _).mp eq
    exact ⟨fun d => (Verdict.paid s.book (sites (plan s g))).2.2 (Coverage.dim d) (by cases d <;> decide),rfl⟩

theorem stationary (lim : Vector) (g : Gate) (s t : StateAt) (xs : List Dynamic.Event)
    (ok : CallStack.Returns lim (tree lim g) s t xs) :
    t.pos = s.pos ∧ t.cap = s.cap ∧ t.staged = s.staged ∧ xs = [] ∧
    t.book.current .steps = s.book.current .steps + (sites (plan s g)).length := by
  obtain ⟨_,_,rfl,rfl⟩ := (pass lim g s t xs).mp ok
  exact ⟨rfl,rfl,rfl,rfl,(Verdict.paid s.book (sites (plan s g))).1⟩

theorem transition (lim : Vector) (i : Located.Site) (s : StateAt) :
    step lim (.move i) s =
      match scan lim s.book (CallFunds.tariff 1) order with
      | some d => .fail (.denied s.pos d) s.book []
      | none => .ok {s with book := commit s.book (CallFunds.tariff 1)} [] := by
  have free : Prefixes.release s.book (tick {i with pos := some s.pos}).cost = s.book :=
    Spend.unchanged _ _ (fun _ => ⟨rfl,rfl⟩)
  simp only [step,plan,once,lower,Located.run,free]
  have eq : (tick {i with pos := some s.pos}).cost.demand = CallFunds.tariff 1 := rfl
  simp only [Prefixes.next,free,eq]
  cases scan lim s.book (CallFunds.tariff 1) order <;> rfl

end C2Gate
