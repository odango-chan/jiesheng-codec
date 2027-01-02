import Occurrences

namespace Recovery
open Sequences Occurrences

/- A3-COMMON-009, §4.7.1. The owner supplies a resolved key and field,
   a separately verified end, and an ordered local-syntax permission
   table at this site. Input is clipped to its actual available extent.
   Global, higher-priority and non-syntax faults use the terminal arm.
   The budget operation covers work, mandatory evidence and new coverage.
   Its successful result is the next ledger, never the entry ledger. -/
inductive Fault (D : Type) where
  | terminal (detail : D)
  | localSyntax (reason : Nat) (detail : D)

structure Rule (Q D E : Type) where
  field : Option Nat
  key : Option Nat
  stop : Nat
  permit : Nat → Option Nat
  debit : Nat → Nat → Nat → Nat → Nat → Q → Except D Q
  attempt : Nat → Nat → Nat → E
  record : Nat → Nat → Nat → Nat → Nat → E

structure Outer (V A : Type) where
  committed : List (Item V)
  facts : A

variable {V A Q D E : Type}

abbrev Owner (V A Q D E : Type) := Step (Outer V A) Q (Fault D) E

def skipped (r : Rule Q D E) (start rule reason : Nat) : Item V :=
  ⟨r.field,r.key,start,r.stop,.skip rule reason⟩

def resume (r : Rule Q D E) (rule reason : Nat) (s : State (Outer V A) Q) (b : Q) :
    State (Outer V A) Q :=
  ⟨r.stop,s.cap,⟨s.staged.committed ++ [skipped r s.pos rule reason],s.staged.facts⟩,b⟩

def recover (r : Rule Q D E) (reason : Nat) (d : D) (s : State (Outer V A) Q)
    (b : Q) (xs : List E) : Result (Outer V A) Q (Fault D) E :=
  match r.permit reason with
  | none => .fail (.localSyntax reason d) b xs
  | some rule =>
    if s.pos < r.stop ∧ r.stop ≤ s.cap then
      let i := s.staged.committed.length
      let pay := r.attempt i s.pos r.stop
      match r.debit i s.pos r.stop rule reason b with
      | .error err => .fail (.terminal err) b (xs ++ [pay])
      | .ok next => .ok (resume r rule reason s next)
          (xs ++ [pay,r.record i s.pos r.stop rule reason])
    else .fail (.localSyntax reason d) b xs

/- The supplied action is the entire ordinary path including the Keep
   disposition. Even a recoverable error must be raised by that path. -/
def protect (r : Rule Q D E) (ordinary : Owner V A Q D E) : Owner V A Q D E := fun s =>
  match ordinary s with
  | .ok t xs => .ok t xs
  | .fail (.terminal d) b xs => .fail (.terminal d) b xs
  | .fail (.localSyntax reason d) b xs => recover r reason d s b xs

theorem propagates (r : Rule Q D E) (ordinary : Owner V A Q D E)
    (s : State (Outer V A) Q) (d : D) (b : Q) (xs : List E)
    (fault : ordinary s = .fail (.terminal d) b xs) :
    protect r ordinary s = .fail (.terminal d) b xs := by
  simp [protect,fault]

theorem no_permission (r : Rule Q D E) (ordinary : Owner V A Q D E)
    (s : State (Outer V A) Q) (reason : Nat) (d : D) (b : Q) (xs : List E)
    (fault : ordinary s = .fail (.localSyntax reason d) b xs)
    (forbid : r.permit reason = none ∨ r.stop ≤ s.pos ∨ s.cap < r.stop) :
    protect r ordinary s = .fail (.localSyntax reason d) b xs := by
  cases h : r.permit reason with
  | none => simp [protect,fault,recover,h]
  | some rule =>
    have bad : ¬ (s.pos < r.stop ∧ r.stop ≤ s.cap) := by
      simp [h] at forbid
      omega
    simp [protect,fault,recover,h,bad]

theorem paid_skip (r : Rule Q D E) (ordinary : Owner V A Q D E)
    (s t : State (Outer V A) Q) (reason : Nat) (d : D) (b : Q) (xs ys : List E)
    (fault : ordinary s = .fail (.localSyntax reason d) b xs) :
    protect r ordinary s = .ok t ys ↔
      let i := s.staged.committed.length
      ∃ rule next, r.permit reason = some rule ∧ s.pos < r.stop ∧ r.stop ≤ s.cap ∧
        r.debit i s.pos r.stop rule reason b = .ok next ∧
        t = resume r rule reason s next ∧
        ys = xs ++ [r.attempt i s.pos r.stop,r.record i s.pos r.stop rule reason] := by
  constructor
  · cases h : r.permit reason with
    | none => simp [protect,fault,recover,h]
    | some rule =>
      by_cases fit : s.pos < r.stop ∧ r.stop ≤ s.cap
      · cases k : r.debit s.staged.committed.length s.pos r.stop rule reason b with
        | error => simp [protect,fault,recover,h,fit,k]
        | ok next =>
          intro ok
          simp only [protect,fault,recover,h,if_pos fit,k,Result.ok.injEq] at ok
          exact ⟨rule,next,rfl,fit.1,fit.2,k,ok.1.symm,ok.2.symm⟩
      · simp [protect,fault,recover,h,fit]
  · rintro ⟨rule,next,h,lo,hi,k,rfl,rfl⟩
    simp [protect,fault,recover,h,lo,hi,k]

theorem denial (r : Rule Q D E) (ordinary : Owner V A Q D E)
    (s : State (Outer V A) Q) (rule reason : Nat) (d err : D) (b : Q) (xs : List E)
    (fault : ordinary s = .fail (.localSyntax reason d) b xs)
    (permission : r.permit reason = some rule)
    (fit : s.pos < r.stop ∧ r.stop ≤ s.cap)
    (bad : r.debit s.staged.committed.length s.pos r.stop rule reason b = .error err) :
    protect r ordinary s = .fail (.terminal err) b
      (xs ++ [r.attempt s.staged.committed.length s.pos r.stop]) ∧
    unwind s (protect r ordinary s) = {s with book := b} := by
  simp [protect,fault,recover,permission,fit,bad,unwind]

theorem skipped_frame (r : Rule Q D E) (ordinary : Owner V A Q D E)
    (s t : State (Outer V A) Q) (reason : Nat) (d : D) (b : Q) (xs ys : List E)
    (fault : ordinary s = .fail (.localSyntax reason d) b xs)
    (ok : protect r ordinary s = .ok t ys) :
    s.pos < t.pos ∧ t.pos = r.stop ∧ t.pos ≤ s.cap ∧ t.cap = s.cap ∧
    t.staged.facts = s.staged.facts ∧
    t.staged.committed.length = s.staged.committed.length + 1 ∧
    kept t.staged.committed = kept s.staged.committed := by
  obtain ⟨rule,next,_,lo,hi,_,ht,_⟩ := (paid_skip r ordinary s t reason d b xs ys fault).mp ok
  subst t
  exact ⟨lo,rfl,hi,rfl,rfl,by simp [resume],by simp [resume,kept_append,skipped,kept]⟩

end Recovery
