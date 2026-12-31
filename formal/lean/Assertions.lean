import Sequences

namespace Assertions
open Sequences

/- A-F2, §4.4.1. One active binding at a fixed occurrence. Indices order
   successful slot returns. Start and stop are the actual owned endpoints
   in this direction. The order of bindings is carrier declaration order.
   The book here counts the remaining evaluation steps only. -/
structure Span where
  carrier : Nat
  target : Nat
  site : Nat
  start : Nat
  stop : Nat
  unit : Nat
  observed : Nat

def due (i : Nat) (xs : List Span) : List Span :=
  xs.filter fun x => max x.carrier x.target == i

theorem first_ready (i : Nat) (xs : List Span) (x : Span) :
    x ∈ due i xs ↔ x ∈ xs ∧ x.carrier ≤ i ∧ x.target ≤ i ∧
      ∀ j, x.carrier ≤ j → x.target ≤ j → i ≤ j := by
  simp only [due,List.mem_filter,beq_iff_eq]
  constructor
  · rintro ⟨hm,rfl⟩
    exact ⟨hm,Nat.le_max_left _ _,Nat.le_max_right _ _,fun _ h k => Nat.max_le.mpr ⟨h,k⟩⟩
  · rintro ⟨hm,h,k,least⟩
    exact ⟨hm,Nat.le_antisymm (Nat.max_le.mpr ⟨h,k⟩)
      (least _ (Nat.le_max_left _ _) (Nat.le_max_right _ _))⟩

theorem declaration_order (i : Nat) (xs ys : List Span) :
    due i (xs ++ ys) = due i xs ++ due i ys := by
  simp [due]

def verify (x : Span) : Bool :=
  decide (x.start ≤ x.stop ∧ Frames.measure 0 (x.stop - x.start) x.unit = some x.observed)

theorem span_exact (x : Span) (hu : 0 < x.unit) :
    verify x = true ↔ x.stop = x.start + x.observed * x.unit := by
  simp only [verify,decide_eq_true_eq,Frames.measure_exact _ _ _ _ hu]
  omega

inductive Fault where
  | exhausted (site : Nat)
  | invalidLength (site : Nat)

inductive Event where
  | attempt (site : Nat)
  | compareSpan (site : Nat)

variable {V : Type}

def check (x : Span) : Step V Nat Fault Event := fun s =>
  match s.book with
  | 0 => .fail (.exhausted x.site) 0 [.attempt x.site]
  | n+1 =>
    let events := [Event.attempt x.site, Event.compareSpan x.site]
    if verify x then .ok {s with book := n} events
    else .fail (.invalidLength x.site) n events

theorem refusal_first (x : Span) (s : State V Nat) (empty : s.book = 0)
    (rest : List (Step V Nat Fault Event)) :
    run (check x :: rest) s = .fail (.exhausted x.site) 0 [.attempt x.site] := by
  simp [run,check,empty,Sequences.bind]

theorem mismatch_first (x : Span) (s : State V Nat) (n : Nat) (paid : s.book = n+1)
    (hu : 0 < x.unit) (bad : x.stop ≠ x.start + x.observed * x.unit)
    (rest : List (Step V Nat Fault Event)) :
    run (check x :: rest) s =
      .fail (.invalidLength x.site) n [.attempt x.site,.compareSpan x.site] := by
  have ne := mt (span_exact x hu).mp bad
  simp [run,check,paid,ne,Sequences.bind]

theorem prepend_ok (r : Result V Nat Fault Event) (xs : List Event) :
    (∃ t ys, prepend xs r = .ok t ys) ↔ (∃ t ys, r = .ok t ys) := by
  cases r <;> simp [prepend]

theorem all_ready (xs : List Span) (s : State V Nat) :
    (∃ t events, run (xs.map check) s = .ok t events) ↔
      xs.length ≤ s.book ∧ ∀ x ∈ xs, verify x = true := by
  induction xs generalizing s with
  | nil => simp [run]
  | cons x xs ih =>
    cases h : s.book with
    | zero => simp [run,check,h,Sequences.bind]
    | succ n =>
      by_cases pass : verify x = true
      · have step : check x s = .ok {s with book := n}
            [.attempt x.site,.compareSpan x.site] := by simp [check,h,pass]
        simp only [List.map_cons,run,step,Sequences.bind,prepend_ok,ih]
        simp [h,pass]
      · simp [run,check,h,pass,Sequences.bind]

theorem directional_example :
    let rx : Span := ⟨0,1,0,8,32,8,3⟩
    let tx : Span := {rx with stop := 24}
    let s : State Nat Nat := ⟨32,40,7,1⟩
    verify rx = true ∧ verify {rx with observed := 2} = false ∧
    verify tx = false ∧ verify {tx with observed := 2} = true ∧
    run [check rx,check tx] s = .fail (.exhausted 0) 0
      [.attempt 0,.compareSpan 0,.attempt 0] ∧
    run [check tx,check rx] s = .fail (.invalidLength 0) 0
      [.attempt 0,.compareSpan 0] := by
  exact ⟨rfl,rfl,rfl,rfl,rfl,rfl⟩

end Assertions
