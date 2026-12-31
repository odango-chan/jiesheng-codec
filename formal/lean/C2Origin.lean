import C2Evidence

namespace C2Origin
open Budget CallWire CallFunds C2Evidence

/- A located fault belongs to the first failing gate. Its witness
   and refusal site survive every enclosing call. No suffix is
   reachable after failure. Budget and coverage are projected by
   C2Evidence.projection. -/
def caught (d : CallStack.Diagnostic) (e : Detail) : Output → Prop
  | .fail why _ _ _ note => why = d ∧ note = some e
  | .ok .. => False

def target (s : StateAt) (d : CallStack.Diagnostic) : Detail → Prop
  | .done (.ok _) => False
  | .done (.error why) => CallStack.freeze s (C2Gate.problem s why) = d
  | .refused i dim => CallStack.freeze s (.denied (i.pos.getD s.pos) dim) = d

def origin (lim : Vector) (dir : Coverage.Direction) (d : CallStack.Diagnostic)
    (e : Detail) : C2Node.Term → StateAt → Prop
  | .segment _,_ => False
  | .gate g,s =>
    (Located.run lim s.book (Verdict.lower (C2Gate.plan s g))).2 = e ∧ target s d e
  | .pair a b,s =>
    origin lim dir d e a s ∨
      ∃ u xs, C2Scope.Accepts lim dir a s u xs ∧ origin lim dir d e b u
  | .edge site q seed p,s =>
    (s.pos ≤ q ∧ q ≤ s.cap) ∧ scan lim s.book Nesting.demand order = none ∧
      origin lim dir d e p (Edges.enter site q seed (Nesting.paid s))

theorem sequence (d : CallStack.Diagnostic) (e : Detail) (r : Output)
    (rest : StateAt → Output) :
    caught d e (follow r rest) ↔ caught d e r ∨
      ∃ u xs, (erase r).1 = .ok u xs ∧ caught d e (rest u) := by
  cases r with
  | fail => simp [follow,caught,erase]
  | ok u xs hs vs =>
    have eq : caught d e (append xs hs vs (rest u)) ↔ caught d e (rest u) := by
      cases rest u <;> rfl
    constructor
    · intro bad
      exact .inr ⟨u,xs,rfl,eq.mp bad⟩
    · rintro (bad | ⟨t,ys,ok,h⟩)
      · exact False.elim bad
      · obtain ⟨rfl,rfl⟩ := Sequences.Result.ok.inj ok
        exact eq.mpr h

theorem boundary (lim : Vector) (d : CallStack.Diagnostic) (e : Detail)
    (site : Edges.Site) (q : Nat) (seed : Bits) (child : StateAt → Output) (s : StateAt) :
    caught d e (invoke lim site q seed child s) ↔
      (s.pos ≤ q ∧ q ≤ s.cap) ∧ scan lim s.book Nesting.demand order = none ∧
      caught d e (child (Edges.enter site q seed (Nesting.paid s))) := by
  rw [invoke]
  split
  · rename_i fit
    cases scan lim s.book Nesting.demand order with
    | some => simp [caught]
    | none =>
      cases child (Edges.enter site q seed (Nesting.paid s)) <;> simp [fit,leave,caught]
  · rename_i bad
    simp [bad,caught]

theorem unlocated (lim : Vector) (dir : Coverage.Direction) (p : Script) (s : StateAt)
    (d : CallStack.Diagnostic) (e : Detail) : ¬ caught d e (body lim dir p s) := by
  have never (f : StateAt → List Value) (r : CallSeen.Answer) :
      ¬ caught d e (leaf f none r) := by
    obtain ⟨r,hs⟩ := r
    cases r <;> simp [leaf,caught]
  induction p generalizing s with
  | bits | work => exact never _ _
  | pair a b ha hb => simp [body,sequence,ha,hb]
  | edge site q seed p ih => simp [body,boundary,ih]

theorem detected (lim : Vector) (dir : Coverage.Direction) (d : CallStack.Diagnostic)
    (e : Detail) (p : C2Node.Term) (s : StateAt) :
    caught d e (run lim dir p s) ↔ origin lim dir d e p s := by
  induction p generalizing s with
  | segment p => exact iff_false_intro (unlocated lim dir p s d e)
  | gate g =>
    rw [run,origin,gate]
    cases Located.run lim s.book (Verdict.lower (C2Gate.plan s g)) with
    | mk b exit =>
      constructor
      · intro bad
        cases exit with
        | refused i j =>
          obtain ⟨eq,h⟩ := bad
          obtain rfl := Option.some.inj h
          exact ⟨rfl,eq⟩
        | done r =>
          cases r with
          | ok => exact False.elim bad
          | error why =>
            obtain ⟨eq,h⟩ := bad
            obtain rfl := Option.some.inj h
            exact ⟨rfl,eq⟩
      · rintro ⟨eq,h⟩
        change exit = e at eq
        subst e
        cases exit with
        | refused => exact ⟨h,rfl⟩
        | done r =>
          cases r with
          | ok => exact False.elim h
          | error => exact ⟨h,rfl⟩
  | pair a b ha hb =>
    simp only [run,origin,sequence,ha,hb,execution,C2Node.projects,CallStack.returns,
      C2Scope.Accepts]
  | edge site q seed p ih =>
    simp only [run,origin,boundary,ih]

theorem complete (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : C2Node.Term)
    (s : StateAt) (d : CallStack.Diagnostic) (e : Detail) :
    publish s.staged.message (observed lim dir k p s) = .error (d,some e) ↔
      scan lim s.book (tariff k) order = none ∧
      origin lim dir d e p (prepare s k) := by
  rw [observed,← detected]
  cases scan lim s.book (tariff k) order with
  | some => simp [publish]
  | none =>
    cases run lim dir p (prepare s k) <;> simp [finish,publish,caught]

end C2Origin
