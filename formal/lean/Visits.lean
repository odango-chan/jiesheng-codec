import Matches
import Budget

namespace Visits
open Sequences

/- A3-COMMON-017, IR-P4 and CL-P3. Project a single scheduled check.
   P identifies a path, V the value selected by the typed projection.
   Each visit is one atomic charged action with a fixed demand known
   before the test. More complex expressions require separate actions.
   The child's outer trace and staged payload are held by the owner. -/
inductive Fault (P : Type) where
  | refused (path : P) (dimension : Budget.Dim)
  | unavailable (path : P)
  | violation (rule : Nat) (path : P)

variable {P V : Type}

abbrev Action (P : Type) := Step (List P) Budget.Book (Fault P) P

def visit (lim : Budget.Vector) (fee : P → Budget.Demand) (cap : Nat)
    (test : V → Option Bool) (x : P × V) : Action P := fun s =>
  match Budget.scan lim s.book (fee x.1) Budget.order with
  | some d => .fail (.refused x.1 d) s.book [x.1]
  | none =>
    let paid := Budget.commit s.book (fee x.1)
    match test x.2 with
    | none => .fail (.unavailable x.1) paid [x.1]
    | some b =>
      let seen := if b then Matches.push cap s.staged x.1 else s.staged
      .ok {s with staged := seen, book := paid} [x.1]

theorem before_test (lim : Budget.Vector) (fee : P → Budget.Demand) (cap : Nat)
    (test : V → Option Bool) (x : P × V) (s : State (List P) Budget.Book)
    (rest : List (Action P)) (d : Budget.Dim)
    (denied : Budget.scan lim s.book (fee x.1) Budget.order = some d) :
    run (visit lim fee cap test x :: rest) s = .fail (.refused x.1 d) s.book [x.1] ∧
    ∃ left right, Budget.order = left ++ d :: right ∧
      (∀ k ∈ left, Budget.need s.book (fee x.1) k ≤ lim k) ∧
      lim d < Budget.need s.book (fee x.1) d := by
  exact ⟨by simp [run,visit,denied,Sequences.bind],Budget.first_denied _ _ _ _ _ denied⟩

theorem missing (lim : Budget.Vector) (fee : P → Budget.Demand) (cap : Nat)
    (test : V → Option Bool) (x : P × V) (s : State (List P) Budget.Book)
    (rest : List (Action P)) (unknown : test x.2 = none)
    (grant : Budget.scan lim s.book (fee x.1) Budget.order = none) :
    run (visit lim fee cap test x :: rest) s =
      .fail (.unavailable x.1) (Budget.commit s.book (fee x.1)) [x.1] := by
  simp [run,visit,grant,unknown,Sequences.bind]

theorem successful (lim : Budget.Vector) (fee : P → Budget.Demand) (cap : Nat)
    (test : V → Option Bool) (xs : List (P × V)) (s t : State (List P) Budget.Book)
    (events : List P) (ok : run (xs.map (visit lim fee cap test)) s = .ok t events) :
    events = xs.map Prod.fst ∧ t.pos = s.pos ∧ t.cap = s.cap ∧
      (∀ x ∈ xs, test x.2 ≠ none) ∧
      t.staged = Matches.scan cap (fun v => test v == some true) s.staged xs := by
  induction xs generalizing s events with
  | nil =>
    simp only [List.map_nil,run,Result.ok.injEq] at ok
    rw [← ok.1,← ok.2]
    simp [Matches.scan]
  | cons x xs ih =>
    obtain ⟨p,v⟩ := x
    obtain ⟨u,front,back,h,k,join⟩ :=
      (bind_ok_iff (visit lim fee cap test (p,v) s)
        (run (xs.map (visit lim fee cap test))) t events).mp ok
    obtain ⟨trace,pos,bound,known,summary⟩ := ih u back k
    cases debit : Budget.scan lim s.book (fee p) Budget.order with
    | some => simp [visit,debit] at h
    | none =>
      cases value : test v with
      | none => simp [visit,debit,value] at h
      | some b =>
        simp only [visit,debit,value,Result.ok.injEq] at h
        refine ⟨by rw [join,← h.2,trace]; rfl,?_,?_,?_,?_⟩
        · rw [pos,← h.1]
        · rw [bound,← h.1]
        · exact List.forall_mem_cons.mpr ⟨by simp [value],known⟩
        · rw [summary,← h.1]
          cases b <;> simp [Matches.scan,value]

/- An upper bound m needs a strictly larger witness capacity. The
   violation points at physical path m in the ordered match sequence. -/
def upper (rule m : Nat) : Action P := fun s =>
  match s.staged[m]? with
  | none => .ok s []
  | some p => .fail (.violation rule p) s.book []

theorem first_excess (lim : Budget.Vector) (fee : P → Budget.Demand) (cap rule m : Nat)
    (test : V → Option Bool) (xs : List (P × V)) (s t : State (List P) Budget.Book)
    (events : List P) (ok : run (xs.map (visit lim fee cap test)) s = .ok t events)
    (fresh : s.staged = []) (fits : m < cap) (p : P)
    (offending : (Matches.hits (fun v => test v == some true) xs)[m]? = some p) :
    run (xs.map (visit lim fee cap test) ++ [upper rule m]) s =
      .fail (.violation rule p) t.book events := by
  obtain ⟨_,_,_,_,summary⟩ := successful lim fee cap test xs s t events ok
  have e : t.staged[m]? = some p := by
    rw [summary,fresh,Matches.first_excess _ _ _ _ fits,offending]
  rw [run_append,ok]
  simp [run,upper,e,Sequences.bind,prepend]

end Visits
