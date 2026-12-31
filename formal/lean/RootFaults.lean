import TreeFaults
import Messages

namespace RootFaults
open Budget Sequences Dynamic Structure WireLedger Messages Reject

/- A closed fragment for MC-P1/5. The local error relation has
   absolute bit tests and a first unpaid dimension. No input,
   emission, guard or delegate oracle is supplied. Raw output
   words are already chosen by the caller's measurement. -/
def reason (limit : Vector) (maxPos : Nat) (a : Transfer) : Bad View := fun s d b xs =>
  let h := Access.hit s.pos (job a)
  let last := h.start+h.width
  let physical := s.staged.1.data.length*8
  b = s.book ∧ xs = [] ∧
    if maxPos < last then d = .overflow s.pos
    else if min s.cap physical < last then
      d = if h.dir = .input ∧ physical ≤ s.cap then .short physical
          else .invalidBoundary (min physical s.cap)
    else ∃ k, FirstDenied limit s.book (Coverage.demand (enter s).book h) k ∧
      d = .denied h.start k

theorem primitive (lim : Vector) (maxPos i : Nat) (a : Transfer) :
    Rejects (action lim maxPos i (job a)) (reason lim maxPos a) := by
  intro s d b xs
  rw [action,Access.precedence]
  let h := Access.hit s.pos (job a)
  let physical := s.staged.1.data.length*8
  simp only [reason,enter,← denied]
  by_cases large : maxPos < h.start+h.width
  · simp [h] at large
    simp [large,WireLedger.fault,eq_comm,and_assoc,and_comm,and_left_comm]
  · unfold h at large
    rw [if_neg large,if_neg large]
    by_cases outside : min s.cap physical < h.start+h.width
    · unfold physical h at outside
      rw [if_pos outside,if_pos outside]
      unfold Access.outside
      split <;> simp [WireLedger.fault,eq_comm,and_assoc,and_comm,and_left_comm]
    · unfold physical h at outside
      rw [if_neg outside,if_neg outside]
      cases scan lim s.book (Coverage.demand (enter s).book h) order with
      | none => simp
      | some k => simp [WireLedger.fault,eq_comm,and_assoc,and_comm,and_left_comm]

def errors (lim : Vector) (maxPos : Nat) (fields : Nat → Transfer) :
    TreeFaults.Errors View :=
  ⟨fun i => reason lim maxPos (fields i),fun _ _ _ _ _ => False⟩

theorem linked (lim : Vector) (maxPos : Nat) (fields : Nat → Transfer) (t : Tree) :
    TreeFaults.covers (errors lim maxPos fields) (build lim maxPos fields t) := by
  induction t with
  | field i => exact primitive lim maxPos i (fields i)
  | pair _ _ _ ha hb | choose _ _ _ ha hb => exact ⟨ha,hb⟩
  | window _ _ _ _ ih | many _ _ _ _ _ ih => exact ih

theorem exact_failure (lim : Vector) (maxPos : Nat) (fields : Nat → Transfer)
    (t : Tree) (s : State View Book) (d : Fault) (b : Book) (xs : List Event) :
    let p := build lim maxPos fields t
    let env := ports lim maxPos fields
    run (Transaction.plan [eval lim p] Fault.trailing) s = .fail d b xs ↔
      TreeFaults.failure env (errors lim maxPos fields) lim p s d b xs ∨
      ∃ u, Denotation.spec env lim p s u xs ∧ (u.pos ≠ u.cap ∨ u.pos % 8 ≠ 0) ∧
        d = .trailing u.pos ∧ b = u.book :=
  TreeFaults.root _ _ _ _ (closed _ _ _ _) (linked _ _ _ _) _ _ _ _

def state : State View Book := ⟨0,8,(⟨[0#8],[]⟩,fun _ _ => false),initial⟩
def sample (cap steps : Nat) :=
  let lim := fun i : Dim => if i = .steps then steps else 5
  let tree := Tree.window 2 ⟨0,0,8,2,255,0⟩ (by decide) (.field 1)
  let p := build lim 64 (fun _ => .read 8) tree
  run (Transaction.plan [eval lim p] Fault.trailing) {state with cap := cap}

theorem controls :
    sample 8 0 = .fail (.denied 0 .steps) initial [.boundary 0] ∧
    sample 8 1 = .fail (.invalidBoundary 0) (commit initial (fee (.boundary 0))) [.boundary 0] ∧
    sample 16 1 = .fail (.denied 0 .steps) (commit initial (fee (.boundary 0))) [.boundary 0] ∧
    sample 16 9 = .fail (.trailing 8)
      (commit (commit initial (fee (.boundary 0)))
        (Coverage.demand ⟨initial,fun _ _ => false⟩ ⟨.input,0,8,8,0,0⟩))
      [.boundary 0,.primary 1 16] :=
  ⟨rfl,rfl,rfl,rfl⟩

end RootFaults
