import C2Gate

namespace C2Node
open Budget CallStack CallWire CallFunds Coverage Sequences Nesting Transaction CallSeen

/- Closed combinations for selected C2 calls. The success relation
   and the failed prefix refer to the same state transitions as the
   physical access trace, including the zero-width gates. -/
inductive Term where
  | segment (p : Script)
  | gate (g : C2Gate.Gate)
  | pair (a b : Term)
  | edge (site : Edges.Site) (q : Nat) (seed : Bits) (child : Term)

def build (lim : Vector) (dir : Direction) : Term → Code
  | .segment p => code lim dir p
  | .gate g => C2Gate.tree lim g
  | .pair a b => .pair (build lim dir a) (build lim dir b)
  | .edge site q seed p => .edge site q seed (build lim dir p)

def perform (lim : Vector) (dir : Direction) : Term → StateAt → Answer
  | .segment p,s => walk lim dir p s
  | .gate g,s => (exec lim (C2Gate.tree lim g) s,[])
  | .pair a b,s => follow (perform lim dir a s) (perform lim dir b)
  | .edge site q seed p,s =>
    if s.pos ≤ q ∧ q ≤ s.cap then
      match scan lim s.book Nesting.demand order with
      | some d => (.fail (freeze s (.denied s.pos d)) s.book [],[])
      | none => leave s site (perform lim dir p (Edges.enter site q seed (paid s)))
    else (.fail (freeze s (.invalidBoundary s.pos)) s.book [],[])

theorem projects (lim : Vector) (dir : Direction) (p : Term) (s : StateAt) :
    (perform lim dir p s).1 = exec lim (build lim dir p) s := by
  induction p generalizing s with
  | segment p => exact CallSeen.projection lim dir p s
  | gate => rfl
  | pair a b ha hb =>
    simp only [perform,build,exec,follow,ha]
    cases eq : exec lim (build lim dir a) s with
    | fail => exact (ha s).trans eq
    | ok => simp only [hb,Sequences.bind]
  | edge site q seed p ih =>
    simp only [perform,build,exec,call]
    split
    · cases scan lim s.book Nesting.demand order with
      | some => rfl
      | none =>
        simp only [leave,ih,Edges.call]
        cases exec lim (build lim dir p) (Edges.enter site q seed (paid s)) <;> rfl
    · rfl

theorem bounds (lim : Vector) (dir : Coverage.Direction) (p : Term) (s : StateAt)
    (inside : Metered.under lim s.book) :
    Metered.under lim (spent (exec lim (build lim dir p) s)) := by
  induction p generalizing s with
  | segment p => exact CallFunds.bounded lim dir p s inside
  | gate g => exact C2Gate.limits lim g s inside
  | pair a b ha hb =>
    have mid := ha s inside
    simp only [build,exec]
    cases eq : exec lim (build lim dir a) s with
    | fail => rw [eq] at mid; exact mid
    | ok u ys =>
      rw [eq] at mid
      have last := hb u mid
      change Metered.under _ (spent (prepend ys (exec lim (build lim dir b) u)))
      cases h : exec lim (build lim dir b) u <;> rw [h] at last <;> exact last
  | edge site cap seed p ih =>
    simp only [build,exec,call]
    split
    · cases h : scan lim s.book Nesting.demand order with
      | some => exact inside
      | none =>
        have paidEq := ih (Edges.enter site cap seed (paid s)) (Budget.within h)
        have final := release_limit paidEq leaveEvent
        simp only [Edges.call]
        cases eq : exec lim (build lim dir p) (Edges.enter site cap seed (paid s)) <;>
          rw [eq] at final <;> exact final
    · exact inside

theorem tracks (lim : Vector) (dir : Direction) (p : Term) (s : StateAt) :
    Tracks s (perform lim dir p s) := by
  induction p generalizing s with
  | segment p => exact CallSeen.trace lim dir p s
  | gate g => exact C2Gate.coverage lim g s
  | pair a b ha hb => exact sequential s _ _ (ha s) hb
  | edge site q seed p ih =>
    rw [perform]
    split
    · cases scan lim s.book Nesting.demand order with
      | some => exact ⟨fun _ => rfl,True.intro⟩
      | none => exact nested s site q seed _ (ih _)
    · exact ⟨fun _ => rfl,True.intro⟩

def applyTree (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Term) :
    CallStack.Action Bits View := fun s =>
  match scan lim s.book (tariff k) order with
  | some d => .fail (freeze s (.denied s.pos d)) s.book []
  | none => close s (exec lim (build lim dir p) (prepare s k))

theorem limits (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Term) (s : StateAt)
    (inside : Metered.under lim s.book) :
    Metered.under lim (spent (applyTree lim dir k p s)) := by
  rw [applyTree]
  cases h : scan lim s.book (tariff k) order with
  | some => exact inside
  | none =>
    have paidEq := bounds lim dir p (prepare s k) (Budget.within h)
    cases eq : exec lim (build lim dir p) (prepare s k) with
    | ok => rw [eq] at paidEq; exact paidEq
    | fail d b xs =>
      rw [eq] at paidEq
      exact release_limit paidEq (Escrow.cleanup s.book b 0 0)

theorem success (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Term) (s t : StateAt)
    (xs : List Dynamic.Event) :
    applyTree lim dir k p s = .ok t xs ↔ scan lim s.book (tariff k) order = none ∧
      Returns lim (build lim dir p) (prepare s k) t xs := by
  rw [applyTree,← returns]
  cases scan lim s.book (tariff k) order with
  | some => simp
  | none =>
    cases exec lim (build lim dir p) (prepare s k) <;> simp [close]

theorem released (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Term)
    (s : StateAt) (d : Diagnostic) (b : Book) (xs : List Dynamic.Event)
    (paidEq : scan lim s.book (tariff k) order = none)
    (bad : Fails lim (build lim dir p) (prepare s k) d b xs) :
    let r := applyTree lim dir k p s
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
  rw [applyTree,paidEq]
  rw [eq]
  exact ⟨rfl,rfl,rfl,rfl,CallFunds.rollback _ _ protection⟩

def observed (lim : Vector) (dir : Direction) (k : Nat) (p : Term) (s : StateAt) : Answer :=
  match scan lim s.book (tariff k) order with
  | some d => (.fail (freeze s (.denied s.pos d)) s.book [],[])
  | none =>
    let x := perform lim dir p (prepare s k)
    (close s x.1,x.2)

theorem correct (lim : Vector) (dir : Direction) (k : Nat) (p : Term) (s : StateAt) :
    (observed lim dir k p s).1 = applyTree lim dir k p s ∧ Tracks s (observed lim dir k p s) := by
  rw [observed,applyTree]
  cases scan lim s.book (tariff k) order with
  | some => exact ⟨rfl,fun _ => rfl,True.intro⟩
  | none =>
    refine ⟨by simp only [projects],?_⟩
    let x := perform lim dir p (prepare s k)
    have h : Tracks (prepare s k) x := tracks lim dir p _
    have pre : Same (entry (prepare s k)).book (entry s).book :=
      ⟨rfl,by intro d; cases d <;> rfl⟩
    have rel := invariant _ _ pre x.2
    change Tracks s (close s x.1,x.2)
    constructor
    · intro d
      refine Eq.trans ?_ ((h.1 d).trans (rel.2 d))
      cases x.1 <;> cases d <;> rfl
    · have marks := h.2
      simp only [close]
      cases eq : x.1 with
      | fail => exact True.intro
      | ok =>
        rw [eq] at marks
        exact Eq.trans marks rel.1

theorem charged_once (lim : Vector) (dir : Direction) (k : Nat) (p : Term) (s : StateAt)
    (d : Direction) :
    let x := observed lim dir k p s
    (spent x.1).current (dim d) =
      s.book.current (dim d) + (charges d (entry s).book x.2).length ∧
    (charges d (entry s).book x.2).Nodup :=
  ⟨((correct lim dir k p s).2.1 d).trans (cumulative _ _ _),once _ _ _⟩

theorem retry (lim : Vector) (dir : Direction) (k : Nat) (p : Term) (s : StateAt)
    (d : Diagnostic) (b : Book) (xs : List Dynamic.Event) (prior : Hit)
    (bad : (observed lim dir k p s).1 = .fail d b xs)
    (seen : prior ∈ (observed lim dir k p s).2) :
    let t := resumeAt s (observed lim dir k p s)
    t.staged.effects.1 = s.staged.effects.1 ∧ t.staged.facts = s.staged.facts ∧
    t.staged.children = s.staged.children ∧ t.pos = s.pos ∧ t.book = b ∧
    fresh (entry t).book prior = [] ∧
    (pay (entry t).book prior).book.current .steps = b.current .steps + prior.work := by
  dsimp only [resumeAt]
  rw [bad]
  refine ⟨rfl,rfl,rfl,rfl,rfl,?_,rfl⟩
  apply List.eq_nil_iff_forall_not_mem.mpr
  intro j hj
  obtain ⟨span,absent⟩ := (fresh_exact _ prior prior.dir j).mp ⟨rfl,hj⟩
  change (Coverage.finish (entry s).book (observed lim dir k p s).2).seen prior.dir j = false at absent
  rw [(remembered _ _ _ _).mpr (.inr ⟨prior,seen,span⟩)] at absent
  contradiction

end C2Node
