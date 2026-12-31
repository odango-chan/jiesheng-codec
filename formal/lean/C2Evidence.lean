import C2Scope

namespace C2Evidence
open Budget CallWire CallStack CallFunds C2Node

/- §§4.3 and 4.9. This is the value and diagnostic carrying entry.
   The old answer is its projection for accounting and wire proofs.
   The staged value is ordered, independent of export visibility.
   Capture the Located result at the gate, before restoring any frame. -/
inductive Value where
  | field (id : Nat) (bits : Bits)
  | message (field occurrence message : Nat) (members : List Value)

abbrev Detail := Located.Exit Unit Verdict.Fault
abbrev Log := List Dynamic.Event
abbrev Hits := List Coverage.Hit

inductive Output where
  | ok (state : StateAt) (events : Log) (hits : Hits) (members : List Value)
  | fail (diagnostic : Diagnostic) (book : Book) (events : Log) (hits : Hits)
      (gate : Option Detail)

def erase : Output → CallSeen.Answer
  | .ok t xs hs _ => (.ok t xs,hs)
  | .fail d b xs hs _ => (.fail d b xs,hs)

def publish (message : Nat) : Output → Except (Diagnostic × Option Detail) (Nat × Nat × List Value)
  | .ok t _ _ vs => .ok (t.pos,message,vs)
  | .fail d _ _ _ detail => .error (d,detail)

def leaf (f : StateAt → List Value) (note : Option Detail) : CallSeen.Answer → Output
  | (.ok t xs,hs) => .ok t xs hs (f t)
  | (.fail d b xs,hs) => .fail d b xs hs note

def gate (lim : Vector) (g : C2Gate.Gate) (s : StateAt) : Output :=
  let z := Located.run lim s.book (Verdict.lower (C2Gate.plan s g))
  leaf (fun _ => []) (some z.2) (stamp s (C2Gate.report s z.1 z.2),[])

def append (xs : Log) (hs : Hits) (vs : List Value) : Output → Output
  | .ok t ys ks ws => .ok t (xs ++ ys) (hs ++ ks) (vs ++ ws)
  | .fail d b ys ks note => .fail d b (xs ++ ys) (hs ++ ks) note

def follow (r : Output) (rest : StateAt → Output) : Output :=
  match r with
  | .fail .. => r
  | .ok t xs hs vs => append xs hs vs (rest t)

def leave (s : StateAt) (site : Edges.Site) : Output → Output
  | .fail d b xs hs note => .fail d (Nesting.popBook b) xs hs note
  | .ok t xs hs vs =>
    .ok ⟨t.pos,s.cap,Edges.restore site s.staged t.staged,Nesting.popBook t.book⟩ xs hs
      [.message site.field site.occurrence site.message vs]

def invoke (lim : Vector) (site : Edges.Site) (q : Nat) (seed : Bits)
    (child : StateAt → Output) (s : StateAt) : Output :=
  if s.pos ≤ q ∧ q ≤ s.cap then
    match scan lim s.book Nesting.demand order with
    | some d => .fail (freeze s (.denied s.pos d)) s.book [] [] none
    | none => leave s site (child (Edges.enter site q seed (Nesting.paid s)))
  else .fail (freeze s (.invalidBoundary s.pos)) s.book [] [] none

def body (lim : Vector) (dir : Coverage.Direction) : Script → StateAt → Output
  | .bits i data,s =>
    leaf (fun t => [.field i t.staged.value]) none (CallSeen.walk lim dir (.bits i data) s)
  | .work i l,s => leaf (fun _ => []) none (CallSeen.walk lim dir (.work i l) s)
  | .pair a b,s => follow (body lim dir a s) (body lim dir b)
  | .edge site q seed p,s => invoke lim site q seed (body lim dir p) s

def run (lim : Vector) (dir : Coverage.Direction) : Term → StateAt → Output
  | .segment p,s => body lim dir p s
  | .gate g,s => gate lim g s
  | .pair a b,s => follow (run lim dir a s) (run lim dir b)
  | .edge site q seed p,s => invoke lim site q seed (run lim dir p) s

def finish (s : StateAt) : Output → Output
  | .ok t xs hs vs => .ok t xs hs vs
  | .fail d b xs hs detail => .fail d (undo s.book b) xs hs detail

def observed (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Term) (s : StateAt) : Output :=
  match scan lim s.book (tariff k) order with
  | some d => .fail (freeze s (.denied s.pos d)) s.book [] [] none
  | none => finish s (run lim dir p (prepare s k))

theorem erase_leaf (f : StateAt → List Value) (note : Option Detail) (r : CallSeen.Answer) :
    erase (leaf f note r) = r := by
  obtain ⟨r,hs⟩ := r
  cases r <;> rfl

theorem erase_follow (r : Output) (rest : StateAt → Output) :
    erase (follow r rest) = CallSeen.follow (erase r) (fun u => erase (rest u)) := by
  cases r with
  | fail => rfl
  | ok t xs hs vs =>
    simp only [follow,erase,CallSeen.follow]
    cases rest t <;> rfl

theorem erase_leave (s : StateAt) (site : Edges.Site) (r : Output) :
    erase (leave s site r) = CallSeen.leave s site (erase r) := by
  cases r <;> rfl

theorem script (lim : Vector) (dir : Coverage.Direction) (p : Script) (s : StateAt) :
    erase (body lim dir p s) = CallSeen.walk lim dir p s := by
  induction p generalizing s with
  | bits | work => exact erase_leaf _ _ _
  | pair a b ha hb =>
    simp only [body,erase_follow,ha,hb,CallSeen.walk]
  | edge site q seed p ih =>
    rw [body,invoke,CallSeen.walk]
    split
    · cases scan lim s.book Nesting.demand order with
      | some => rfl
      | none => simp only [erase_leave,ih]
    · rfl

theorem execution (lim : Vector) (dir : Coverage.Direction) (p : Term) (s : StateAt) :
    erase (run lim dir p s) = perform lim dir p s := by
  induction p generalizing s with
  | segment p => exact script lim dir p s
  | gate g =>
    simp only [run,gate,erase_leaf]
    rfl
  | pair a b ha hb =>
    simp only [run,erase_follow,ha,hb,perform]
  | edge site q seed p ih =>
    rw [run,invoke,perform]
    split
    · cases scan lim s.book Nesting.demand order with
      | some => rfl
      | none => simp only [erase_leave,ih]
    · rfl

theorem projection (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Term) (s : StateAt) :
    erase (observed lim dir k p s) = C2Node.observed lim dir k p s := by
  rw [observed,C2Node.observed]
  cases scan lim s.book (tariff k) order with
  | some => rfl
  | none =>
    simp only [← execution]
    cases run lim dir p (prepare s k) <;> rfl

theorem connected (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : Term) (s : StateAt) :
    let out := erase (observed lim dir k p s)
    out.1 = applyTree lim dir k p s ∧ CallSeen.Tracks s out := by
  rw [projection]
  exact C2Node.correct _ _ _ _ _

theorem violation (lim : Vector) (g : C2Gate.Gate) (s : StateAt)
    (b : Book) (d : Verdict.Fault)
    (actual : Located.run lim s.book (Verdict.lower (C2Gate.plan s g)) = (b,.done (.error d))) :
    gate lim g s = .fail (freeze s (C2Gate.problem s d)) b [] [] (some (.done (.error d))) := by
  rw [gate,actual]
  rfl

theorem refusal (lim : Vector) (g : C2Gate.Gate) (s : StateAt)
    (b : Book) (i : Located.Site) (d : Dim)
    (actual : Located.run lim s.book (Verdict.lower (C2Gate.plan s g)) = (b,.refused i d)) :
    gate lim g s = .fail (freeze s (.denied (i.pos.getD s.pos) d)) b [] [] (some (.refused i d)) := by
  rw [gate,actual]
  rfl

end C2Evidence
