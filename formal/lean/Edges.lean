import Sequences

namespace Edges
open Sequences

/- A3-COMMON-004, §§4.4.2 and 4.9. Instantiate V with typed facts
   and W with the staged effects appropriate to one direction. Facts
   include presence and availability. Use absolute slot identities.
   The maps are fixed by the admitted lexical edge at this occurrence.
   The selected root starts after the frame charge and containment check.
   Its log includes child exit checks. Unwind releases occupancy only. -/
structure Site where
  message : Nat
  field : Nat
  occurrence : Nat
  incoming : Nat → Option Nat
  outgoing : Nat → Option Nat

structure Frame (V W : Type) where
  path : List (Nat × Nat)
  message : Nat
  facts : Nat → Option V
  value : V
  children : List (Nat × Nat × Nat × V)
  effects : W

variable {V W Q D E : Type}

def enter (site : Site) (bound : Nat) (seed : V)
    (s : State (Frame V W) Q) : State (Frame V W) Q :=
  ⟨s.pos, bound,
    ⟨(site.field,site.occurrence) :: s.staged.path, site.message,
      fun slot => (site.incoming slot).bind s.staged.facts,
      seed, [], s.staged.effects⟩, s.book⟩

def restore (site : Site) (parent child : Frame V W) : Frame V W :=
  {parent with
    facts := fun slot => match site.outgoing slot with
      | none => parent.facts slot
      | some src => child.facts src
    children := (site.field, site.occurrence, site.message, child.value) :: parent.children
    effects := child.effects}

theorem fresh (site : Site) (bound slot : Nat) (seed : V)
    (s : State (Frame V W) Q) (hidden : site.incoming slot = none) :
    (enter site bound seed s).staged.facts slot = none ∧
    (enter site bound seed s).staged.children = [] ∧
    (enter site bound seed s).staged.path =
      (site.field,site.occurrence) :: s.staged.path := by
  simp [enter,hidden]

theorem import_slot (site : Site) (bound slot src : Nat) (seed : V)
    (s : State (Frame V W) Q) (link : site.incoming slot = some src) :
    (enter site bound seed s).staged.facts slot = s.staged.facts src := by
  simp [enter,link]

theorem export_slot (site : Site) (parent child : Frame V W) (slot src : Nat)
    (link : site.outgoing slot = some src) :
    (restore site parent child).facts slot = child.facts src := by
  simp [restore,link]

theorem parent_frame (site : Site) (parent child : Frame V W) (slot : Nat)
    (hidden : site.outgoing slot = none) :
    (restore site parent child).facts slot = parent.facts slot ∧
    (restore site parent child).path = parent.path ∧
    (restore site parent child).message = parent.message ∧
    (restore site parent child).children =
      (site.field,site.occurrence,site.message,child.value) :: parent.children := by
  simp [restore,hidden]

def call (site : Site) (bound : Nat) (seed : V) (release : Q → Q)
    (child : Step (Frame V W) Q D E) : Step (Frame V W) Q D E := fun s =>
  match child (enter site bound seed s) with
  | .fail d b xs => .fail d (release b) xs
  | .ok t xs => .ok ⟨t.pos,s.cap,restore site s.staged t.staged,release t.book⟩ xs

theorem call_ok (site : Site) (bound : Nat) (seed : V) (release : Q → Q)
    (child : Step (Frame V W) Q D E) (s t : State (Frame V W) Q) (xs : List E) :
    call site bound seed release child s = .ok t xs ↔
      ∃ u, child (enter site bound seed s) = .ok u xs ∧
        t = ⟨u.pos,s.cap,restore site s.staged u.staged,release u.book⟩ := by
  constructor
  · cases h : child (enter site bound seed s) with
    | fail => simp [call,h]
    | ok u ys =>
      intro ok
      simp only [call,h,Result.ok.injEq] at ok
      exact ⟨u,by rw [← ok.2,h],ok.1.symm⟩
  · rintro ⟨u,h,rfl⟩
    simp [call,h]

theorem call_bound (site : Site) (bound : Nat) (seed : V) (release : Q → Q)
    (child : Step (Frame V W) Q D E) (s t : State (Frame V W) Q) (xs : List E)
    (lo : s.pos ≤ bound) (hi : bound ≤ s.cap) (legal : Bounded child)
    (ok : call site bound seed release child s = .ok t xs) :
    s.pos ≤ t.pos ∧ t.pos ≤ bound ∧ t.pos ≤ s.cap ∧ t.cap = s.cap := by
  obtain ⟨u,h,rfl⟩ := (call_ok _ _ _ _ _ _ _ _).mp ok
  obtain ⟨hp,hb,he⟩ := legal (enter site bound seed s) u xs lo h
  have upper : u.pos ≤ bound := Nat.le_trans hb (Nat.le_of_eq he)
  exact ⟨hp,upper,Nat.le_trans upper hi,rfl⟩

theorem call_fail (site : Site) (bound : Nat) (seed : V) (release : Q → Q)
    (child : Step (Frame V W) Q D E) (s : State (Frame V W) Q)
    (d : D) (b : Q) (xs : List E)
    (bad : child (enter site bound seed s) = .fail d b xs) :
    call site bound seed release child s = .fail d (release b) xs ∧
    unwind s (call site bound seed release child s) = {s with book := release b} := by
  simp [call,bad,unwind]

theorem successor (site : Site) (bound : Nat) (seed : V) (release : Q → Q)
    (child : Step (Frame V W) Q D E) (rest : List (Step (Frame V W) Q D E))
    (s u : State (Frame V W) Q) (xs : List E)
    (ok : child (enter site bound seed s) = .ok u xs) :
    run (call site bound seed release child :: rest) s =
      prepend xs (run rest ⟨u.pos,s.cap,restore site s.staged u.staged,release u.book⟩) := by
  simp [run,call,ok,Sequences.bind]

/- Depth component for one admitted invocation. Other dimensions use
   separate checks of the same demand before taking this transition. -/
structure Depth (Q : Type) where
  live : Nat
  high : Nat
  held : Nat
  other : Q

def push (limit : Nat) (q : Depth Q) : Option (Depth Q) :=
  if q.high ≤ limit ∧ q.live ≤ limit ∧ q.held < limit - q.live then
    some {q with live := q.live + 1, high := max q.high (q.live + 1)}
  else none

def pop (q : Depth Q) : Depth Q := {q with live := q.live - 1}

theorem push_exact (limit : Nat) (q r : Depth Q) :
    push limit q = some r ↔ q.high ≤ limit ∧ q.live + q.held + 1 ≤ limit ∧
      r = {q with live := q.live + 1, high := max q.high (q.live + 1)} := by
  unfold push
  split
  · constructor
    · intro h
      exact ⟨by omega,by omega,(Option.some.inj h).symm⟩
    · rintro ⟨_,_,rfl⟩
      rfl
  · constructor
    · intro h
      contradiction
    · rintro ⟨h,k,_⟩
      omega

theorem release_peak (limit : Nat) (q r : Depth Q) (ok : push limit q = some r) :
    (pop r).live = q.live ∧ (pop r).high = max q.high (q.live + 1) ∧
    (pop r).high ≤ limit ∧ (pop r).held = q.held ∧ (pop r).other = q.other := by
  obtain ⟨hi,hc,rfl⟩ := (push_exact _ _ _).mp ok
  exact ⟨rfl,rfl, Nat.max_le.mpr ⟨hi,by omega⟩,rfl,rfl⟩

end Edges
