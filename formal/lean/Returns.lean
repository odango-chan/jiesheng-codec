import Assertions

namespace Returns
open Sequences Assertions

/- A-F2. Indices enumerate active returns in this scope. Bindings have
   distinct, available endpoints within that schedule. Slot callbacks
   receive only the working state. They cannot forge earlier endpoints.
   Values at unset indices of the history function are unreachable here.
   The projection to evaluation steps is the one used by Assertions. -/
structure Binding where
  carrier : Nat
  target : Nat
  unit : Nat

structure Entry where
  start : Nat
  stop : Nat
  value : Nat

abbrev Journal := Nat → Entry

structure Scope (V : Type) where
  data : V
  history : Journal

structure Slot (V D E : Type) where
  child : Step V Nat D E
  readCarrier : V → Nat

variable {V D E : Type}

abbrev Action (V D E : Type) :=
  Step (Scope V) Nat (Sum D Fault) (Sum E Event)

def snapshot (h : Journal) (r : Binding) : Span :=
  ⟨r.carrier,r.target,(h r.carrier).start,(h r.target).start,(h r.target).stop,
    r.unit,(h r.carrier).value⟩

def ready (h : Journal) (i : Nat) (rs : List Binding) : List Span :=
  (rs.filter fun r => max r.carrier r.target == i).map (snapshot h)

theorem ready_order (h : Journal) (i : Nat) (rs : List Binding) :
    ready h i rs = due i (rs.map (snapshot h)) := by
  induction rs with
  | nil => rfl
  | cons r rs ih =>
    unfold ready due at ih ⊢
    by_cases hit : max r.carrier r.target = i <;>
      simp [snapshot,hit] at ih ⊢ <;> exact ih

theorem available (h : Journal) (i : Nat) (rs : List Binding) (x : Span)
    (member : x ∈ ready h i rs) :
    x.carrier ≤ i ∧ x.target ≤ i ∧ x.site = (h x.carrier).start ∧
    x.start = (h x.target).start ∧ x.stop = (h x.target).stop ∧
    x.observed = (h x.carrier).value := by
  rw [ready_order] at member
  obtain ⟨hm,hc,ht,_⟩ := (first_ready _ _ _).mp member
  obtain ⟨r,_,rfl⟩ := List.mem_map.mp hm
  exact ⟨hc,ht,rfl,rfl,rfl,rfl⟩

def view (s : State (Scope V) Nat) : State V Nat :=
  ⟨s.pos,s.cap,s.staged.data,s.book⟩

def record (i : Nat) (slot : Slot V D E) (s : State (Scope V) Nat) (u : State V Nat) :
    State (Scope V) Nat :=
  ⟨u.pos,u.cap,⟨u.staged,fun j =>
    if j = i then ⟨s.pos,u.pos,slot.readCarrier u.staged⟩ else s.staged.history j⟩,u.book⟩

theorem actual_return (i : Nat) (slot : Slot V D E) (s : State (Scope V) Nat)
    (u : State V Nat) :
    (record i slot s u).staged.history i = ⟨s.pos,u.pos,slot.readCarrier u.staged⟩ ∧
    ∀ j, j < i → (record i slot s u).staged.history j = s.staged.history j := by
  constructor
  · simp [record]
  · intro j hj
    simp [record,Nat.ne_of_lt hj]

def compareReady (rs : List Binding) (i : Nat) : Action V D E := fun s =>
  match run ((ready s.staged.history i rs).map check) s with
  | .ok t xs => .ok t (xs.map Sum.inr)
  | .fail d b xs => .fail (.inr d) b (xs.map Sum.inr)

def returning (rs : List Binding) (i : Nat) (slot : Slot V D E) : Action V D E := fun s =>
  match slot.child (view s) with
  | .fail d b xs => .fail (.inl d) b (xs.map Sum.inl)
  | .ok u xs => prepend (xs.map Sum.inl) (compareReady rs i (record i slot s u))

def schedule (rs : List Binding) : Nat → List (Slot V D E) → List (Action V D E)
  | _, [] => []
  | i, a :: rest => returning rs i a :: schedule rs (i+1) rest

theorem no_check_after_failure (rs : List Binding) (i : Nat) (slot : Slot V D E)
    (s : State (Scope V) Nat) (d : D) (b : Nat) (xs : List E)
    (rest : List (Action V D E)) (bad : slot.child (view s) = .fail d b xs) :
    run (returning rs i slot :: rest) s = .fail (.inl d) b (xs.map Sum.inl) := by
  simp [run,returning,bad,Sequences.bind]

theorem compare_state (xs : List Span) (s t : State V Nat) (events : List Event)
    (ok : run (xs.map check) s = .ok t events) :
    t = {s with book := s.book - xs.length} := by
  induction xs generalizing s events with
  | nil =>
    simp only [List.map_nil,run,Result.ok.injEq] at ok
    exact ok.1.symm
  | cons x xs ih =>
    obtain ⟨u,_,ys,step,tail,_⟩ := (bind_ok_iff (check x s) (run (xs.map check)) t events).mp ok
    cases h : s.book with
    | zero => simp [check,h] at step
    | succ n =>
      by_cases pass : verify x = true
      · simp only [check,h,if_pos pass,Result.ok.injEq] at step
        rw [ih u ys tail,← step.1]
        simp [h]
      · simp [check,h,pass] at step

theorem checked_handoff (rs : List Binding) (i : Nat) (slot : Slot V D E)
    (s : State (Scope V) Nat) (u : State V Nat) (xs : List E)
    (ok : slot.child (view s) = .ok u xs) :
    let t := record i slot s u
    let pending := ready t.staged.history i rs
    (∃ events, returning rs i slot s = .ok {t with book := u.book - pending.length} events) ↔
      pending.length ≤ u.book ∧ ∀ x ∈ pending, verify x = true := by
  dsimp only
  refine Iff.trans ?_ (all_ready (ready (record i slot s u).staged.history i rs)
    (record i slot s u))
  cases k : run ((ready (record i slot s u).staged.history i rs).map check) (record i slot s u) with
  | fail => simp [returning,ok,compareReady,k,prepend]
  | ok t ys =>
    have h := compare_state _ _ _ _ k
    subst t
    simp only [returning,ok,compareReady,k,prepend]
    simp [record]

theorem no_successor (rs : List Binding) (i : Nat) (slot : Slot V D E)
    (s : State (Scope V) Nat) (u : State V Nat) (xs : List E)
    (d : Fault) (b : Nat) (ys : List Event)
    (ok : slot.child (view s) = .ok u xs)
    (bad : run ((ready (record i slot s u).staged.history i rs).map check)
      (record i slot s u) = .fail d b ys)
    (rest : List (Action V D E)) :
    returning rs i slot s = .fail (.inr d) b (xs.map Sum.inl ++ ys.map Sum.inr) ∧
    unwind s (run (returning rs i slot :: rest) s) = {s with book := b} := by
  simp [run,returning,ok,compareReady,bad,prepend,Sequences.bind,unwind]

theorem before_commit (rs : List Binding) (slots : List (Slot V D E))
    (commit : Action V D E) (s t : State (Scope V) Nat) (zs : List (Sum E Event)) :
    run (schedule rs 0 slots ++ [commit]) s = .ok t zs ↔
      ∃ u xs ys, Path (schedule rs 0 slots) s u xs ∧
        run [commit] u = .ok t ys ∧ zs = xs ++ ys := by
  rw [run_append,bind_ok_iff]
  simp only [run_ok_iff]

/- A later carrier checks the already completed target. Exhaustion,
   mismatch and success are distinct at the same physical return. -/
def field (width value : Nat) : Slot Nat Nat Nat :=
  ⟨fun s => .ok {s with pos := s.pos + width, staged := value} [s.pos], id⟩

theorem later_carrier :
    let s : State (Scope Nat) Nat := ⟨0,40,⟨0,fun _ => ⟨0,0,0⟩⟩,1⟩
    let rs : List Binding := [⟨1,0,8⟩]
    let program := fun n => schedule rs 0 [field 24 0,field 8 n,field 8 7]
    run (program 2) s = .fail (.inr (.invalidLength 24)) 0
      [.inl 0,.inl 24,.inr (.attempt 24),.inr (.compareSpan 24)] ∧
    run (program 2) {s with book := 0} = .fail (.inr (.exhausted 24)) 0
      [.inl 0,.inl 24,.inr (.attempt 24)] ∧
    (unwind s (run (program 3) s)).pos = 40 ∧
    (unwind s (run (program 2) s)).pos = 0 := by
  exact ⟨rfl,rfl,rfl,rfl⟩

end Returns
