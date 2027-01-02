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
  let h := Access.hit s.pos (job a)
  let physical := s.staged.1.data.length*8
  cases st : Access.step lim maxPos (job a) (enter s) with
  | ok t log =>
    have act : action lim maxPos i (job a) s = .ok (leave t) [.primary i s.cap] := by
      simp [action,st]
    obtain ⟨fit,paid,rfl,rfl⟩ := (Access.accepted _ _ _ _ _ _).mp st
    have hfit : h.start+h.width ≤ maxPos ∧ h.start+h.width ≤ s.cap ∧
        h.start+h.width ≤ physical := by
      simpa [Access.Fits,h,physical,enter] using fit
    have nolarge : ¬ maxPos < h.start+h.width := by
      have := hfit.1
      omega
    have nooutside : ¬ min s.cap physical < h.start+h.width := by
      have a1 := hfit.2.1
      have a2 := hfit.2.2
      omega
    have noneScan : scan lim s.book (Coverage.demand (enter s).book h) order = none :=
      (Budget.grant _ _ _).mpr paid
    have noDenied : ∀ k, ¬ FirstDenied lim s.book (Coverage.demand (enter s).book h) k := by
      intro k hk
      have sc := (denied _ _ _ _).mpr hk
      rw [noneScan] at sc
      contradiction
    rw [act]
    simp only [reduceCtorEq,false_iff]
    rintro ⟨_,_,bad⟩
    simp only [h,physical,nolarge,nooutside,if_false] at bad
    obtain ⟨k,hk,_⟩ := bad
    exact noDenied k hk
  | fail f ledger log =>
    have act : action lim maxPos i (job a) s =
        .fail (WireLedger.fault f) ledger.book [] := by
      simp [action,st]
    rw [Access.precedence] at st
    simp only [enter] at st
    by_cases large : maxPos < h.start+h.width
    · rw [if_pos (by simpa [h] using large)] at st
      simp only [Result.fail.injEq] at st
      obtain ⟨rfl,rfl,rfl⟩ := st
      rw [act]
      simp only [reason,h,large,if_pos,WireLedger.fault,enter,
        Result.fail.injEq]
      grind
    · rw [if_neg (by simpa [h] using large)] at st
      by_cases outside : min s.cap physical < h.start+h.width
      · rw [if_pos (by simpa [h,physical] using outside)] at st
        simp only [Result.fail.injEq] at st
        obtain ⟨rfl,rfl,rfl⟩ := st
        rw [act]
        unfold Access.outside
        by_cases trunc : (Access.hit s.pos (job a)).dir = .input ∧ physical ≤ s.cap
        · simp only [reason,h,physical,large,outside,trunc,if_pos,
            WireLedger.fault,enter,Result.fail.injEq,true_and]
          grind
        · simp only [reason,h,physical,large,outside,trunc,if_pos,
            WireLedger.fault,enter,Result.fail.injEq]
          grind
      · rw [if_neg (by simpa [h,physical] using outside)] at st
        cases sc : scan lim s.book
            (Coverage.demand { book := s.book, seen := s.staged.snd }
              (Access.hit s.pos (job a))) order with
        | none => simp [sc] at st
        | some k =>
          rw [sc] at st
          simp only [Result.fail.injEq] at st
          obtain ⟨rfl,rfl,rfl⟩ := st
          rw [act]
          simp [reason,h,physical,large,outside,WireLedger.fault,enter,sc,← denied]
          grind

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
