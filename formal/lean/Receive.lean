import Octets

namespace Receive
open Primitive Octets

/- A3-COMMON-002 / 011, Semantic Contracts §§4.2 and 6.3.
   Fix one scheduled receiver field and its available inputs. The caller
   supplies the first denied resource dimension at each precharge, or none
   on grant (including when validation has no separate charge).
   A code from the field validator belongs to this site only. -/
inductive Fault (Resource Code : Type) where
  | overflow
  | outOfRegion
  | truncated
  | exhausted (dimension : Resource)
  | invalid (code : Code)
  deriving DecidableEq

inductive Result (Resource Code : Type) where
  | fail (position : Nat) (reason : Fault Resource Code)
  | ok (value cursor : Nat)
  deriving DecidableEq

variable {R C : Type}

def afterBounds (bs : Bytes) (p w : Nat) (readFee checkFee : Option R)
    (validate : Nat → Option C) : Result R C :=
  match readFee with
  | some dim => .fail p (.exhausted dim)
  | none =>
    let n := be (goReadBitsOctets bs p w)
    match checkFee with
    | some dim => .fail p (.exhausted dim)
    | none =>
      match validate n with
      | some reason => .fail p (.invalid reason)
      | none => .ok n (p+w)

def step (bs : Bytes) (p w cap maxPos : Nat) (readFee checkFee : Option R)
    (validate : Nat → Option C) : Result R C :=
  if p ≤ maxPos ∧ w ≤ maxPos-p then
    let endPos := p+w
    if endPos ≤ min cap (bs.length*8) then
      afterBounds bs p w readFee checkFee validate
    else if cap < bs.length*8 then .fail cap .outOfRegion
    else .fail (bs.length*8) .truncated
  else .fail p .overflow

theorem precedence (bs : Bytes) (p w cap maxPos : Nat)
    (a b : Option R) (v : Nat → Option C) :
    step bs p w cap maxPos a b v =
      if maxPos < p+w then .fail p .overflow
      else if cap < p+w ∧ cap < bs.length*8 then .fail cap .outOfRegion
      else if bs.length*8 < p+w then .fail (bs.length*8) .truncated
      else afterBounds bs p w a b v := by
  unfold step
  dsimp only
  (repeat' split) <;> first | rfl | omega

theorem checked_read (bs : Bytes) (p w cap maxPos : Nat)
    (a b : Option R) (v : Nat → Option C) (n q : Nat) :
    step bs p w cap maxPos a b v = .ok n q ↔
      p+w ≤ maxPos ∧ Octets.get bs p w cap = some (n,q) ∧
        a = none ∧ b = none ∧ v n = none := by
  rw [precedence]
  by_cases ho : maxPos < p+w
  · simp [ho, Nat.not_le_of_gt ho]
  have ok : p+w ≤ maxPos := by omega
  by_cases hc : cap < p+w
  · have denied : Octets.get bs p w cap = none := by
      unfold Octets.get
      split <;> first | rfl | omega
    rw [denied]
    (repeat' split) <;> first | omega | simp
  have within : ¬(cap < p+w ∧ cap < bs.length*8) := by omega
  rw [if_neg ho, if_neg within]
  by_cases hb : bs.length*8 < p+w
  · have denied : Octets.get bs p w cap = none := by
      unfold Octets.get
      split <;> first | rfl | omega
    simp [hb,denied]
  have grant : Octets.get bs p w cap = some (be (goReadBitsOctets bs p w),p+w) := by
    unfold Octets.get
    split <;> first | rfl | omega
  rw [if_neg hb, grant]
  cases a <;> cases b <;> simp [afterBounds,ok]
  cases hv : v (be (goReadBitsOctets bs p w)) with
  | none =>
    simp only [Result.ok.injEq]
    constructor
    · rintro ⟨rfl,rfl⟩
      exact ⟨⟨rfl,rfl⟩,hv⟩
    · exact And.left
  | some error =>
    constructor
    · intro h; contradiction
    · rintro ⟨⟨rfl,rfl⟩,bad⟩
      rw [hv] at bad
      contradiction

theorem refused_read (bs : Bytes) (p w cap maxPos : Nat)
    (r : R) (b : Option R) (v : Nat → Option C)
    (fit : p+w ≤ maxPos ∧ p+w ≤ cap ∧ p+w ≤ bs.length*8) :
    step bs p w cap maxPos (some r) b v = .fail p (.exhausted r) := by
  rw [precedence]
  (repeat' split) <;> first | rfl | omega

theorem refused_check (bs : Bytes) (p w cap maxPos : Nat)
    (r : R) (v : Nat → Option C)
    (fit : p+w ≤ maxPos ∧ p+w ≤ cap ∧ p+w ≤ bs.length*8) :
    step bs p w cap maxPos none (some r) v = .fail p (.exhausted r) := by
  rw [precedence]
  (repeat' split) <;> first | rfl | omega

theorem invalid (bs : Bytes) (p w cap maxPos : Nat)
    (v : Nat → Option C) (err : C)
    (fit : p+w ≤ maxPos ∧ p+w ≤ cap ∧ p+w ≤ bs.length*8)
    (bad : v (be (goReadBitsOctets bs p w)) = some err) :
    step (R := R) bs p w cap maxPos none none v = .fail p (.invalid err) := by
  rw [precedence]
  (repeat' split) <;> first | omega | simp [afterBounds,bad]

theorem competing_failures :
    let check := fun _ : Nat => some 7
    step [0#8] 5 4 7 8 (some 1) (some 2) check = .fail 5 .overflow ∧
    step [0#8] 5 4 7 9 (some 1) (some 2) check = .fail 7 .outOfRegion ∧
    step [0#8] 5 4 8 9 (some 1) (some 2) check = .fail 8 .truncated ∧
    step [0#8] 5 3 8 9 (some 1) (some 2) check = .fail 5 (.exhausted 1) ∧
    step [0#8] 5 3 8 9 none (some 2) check = .fail 5 (.exhausted 2) ∧
    step (R := Nat) [0#8] 5 3 8 9 none none check = .fail 5 (.invalid 7) := by decide

end Receive
