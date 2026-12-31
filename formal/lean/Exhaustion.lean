import Residuals

namespace Exhaustion
open Sequences

/- §§4.7 and 4.7.1. C6 with END at a previously verified exact cap.
   minimum is positive. threshold = 0 means Strict, a nonzero threshold
   is an admitted FINISH_BELOW_BITS no greater than minimum.
   Item actions include the instance debit and process one complete
   physical occurrence on success. No extra item is attempted on a tail. -/
structure Policy (Q D E : Type) where
  minimum : Nat
  threshold : Nat
  trailing : Nat → D
  excess : Nat → D
  invariant : Nat → D
  charge : Nat → Nat → Q → Except D Q
  attempt : Nat → Nat → E
  record : Residuals.Record → E

variable {V Q D E : Type}

abbrev Store (V : Type) := Residuals.Staged V

def finish (p : Policy Q D E) : Step (Store V) Q D E :=
  Residuals.close ⟨.discard,p.charge,p.attempt,p.record⟩ []

def stop (p : Policy Q D E) (s : State (Store V) Q) : Result (Store V) Q D E :=
  if s.pos = s.cap then .ok s []
  else if s.cap - s.pos < p.threshold then finish p s
  else .fail (p.trailing s.pos) s.book []

def loop (p : Policy Q D E) (item : Nat → Step (Store V) Q D E) :
    Nat → Nat → Step (Store V) Q D E
  | 0, _, s =>
    if s.cap - s.pos < p.minimum then stop p s
    else .fail (p.excess s.pos) s.book []
  | remaining+1, i, s =>
    if s.cap - s.pos < p.minimum then stop p s
    else Sequences.bind (item i s) fun t =>
      if s.pos + p.minimum ≤ t.pos ∧ t.pos ≤ t.cap ∧ t.cap = s.cap then
        loop p item remaining (i+1) t
      else .fail (p.invariant s.pos) t.book []

theorem empty_end (p : Policy Q D E) (item : Nat → Step (Store V) Q D E)
    (k i : Nat) (s : State (Store V) Q) (positive : 0 < p.minimum)
    (done : s.pos = s.cap) : loop p item k i s = .ok s [] := by
  cases k <;> simp [loop,stop,done,positive]

theorem strict_tail (p : Policy Q D E) (item : Nat → Step (Store V) Q D E)
    (k i : Nat) (s : State (Store V) Q) (nonempty : s.pos < s.cap)
    (small : s.cap - s.pos < p.minimum) (strict : p.threshold ≤ s.cap - s.pos) :
    loop p item k i s = .fail (p.trailing s.pos) s.book [] := by
  cases k <;> simp [loop,small,stop,Nat.ne_of_lt nonempty,Nat.not_lt.mpr strict]

theorem finish_tail (p : Policy Q D E) (item : Nat → Step (Store V) Q D E)
    (k i : Nat) (s : State (Store V) Q) (nonempty : s.pos < s.cap)
    (cert : p.threshold ≤ p.minimum) (short : s.cap - s.pos < p.threshold) :
    loop p item k i s = finish p s := by
  have small := Nat.lt_of_lt_of_le short cert
  cases k <;> simp [loop,small,stop,Nat.ne_of_lt nonempty,short]

theorem no_retry (p : Policy Q D E) (item : Nat → Step (Store V) Q D E)
    (k i : Nat) (s : State (Store V) Q) (room : p.minimum ≤ s.cap - s.pos)
    (d : D) (b : Q) (xs : List E) (bad : item i s = .fail d b xs) :
    loop p item (k+1) i s = .fail d b xs := by
  simp [loop,Nat.not_lt.mpr room,bad,Sequences.bind]

theorem stop_bound (p : Policy Q D E) (s t : State (Store V) Q) (xs : List E)
    (lo : s.pos ≤ s.cap) (ok : stop p s = .ok t xs) :
    t.pos = s.cap ∧ t.cap = s.cap ∧ t.staged.data = s.staged.data := by
  by_cases h : s.pos = s.cap
  · simp only [stop,if_pos h,Result.ok.injEq] at ok
    rw [← ok.1]
    exact ⟨h,rfl,rfl⟩
  · have lt : s.pos < s.cap := by omega
    by_cases small : s.cap - s.pos < p.threshold
    · simp only [stop,if_neg h,if_pos small,finish] at ok
      obtain ⟨_,_,he,_⟩ := (Residuals.close_exact _ _ s t xs lt).mp ok
      subst t
      exact ⟨rfl,rfl,rfl⟩
    · simp [stop,h,small] at ok

theorem exact_end (p : Policy Q D E) (item : Nat → Step (Store V) Q D E)
    (k i : Nat) (s t : State (Store V) Q) (xs : List E)
    (lo : s.pos ≤ s.cap) (ok : loop p item k i s = .ok t xs) :
    t.pos = s.cap ∧ t.cap = s.cap := by
  induction k generalizing i s xs with
  | zero =>
    rw [loop] at ok
    split at ok
    · obtain ⟨h,e,_⟩ := stop_bound p s t xs lo ok
      exact ⟨h,e⟩
    · contradiction
  | succ k ih =>
    rw [loop] at ok
    split at ok
    · obtain ⟨h,e,_⟩ := stop_bound p s t xs lo ok
      exact ⟨h,e⟩
    · rw [bind_ok_iff] at ok
      obtain ⟨u,_,ys,_,next,_⟩ := ok
      split at next
      · rename_i good
        obtain ⟨h,e⟩ := ih (i+1) u ys good.2.1 next
        exact ⟨h.trans good.2.2,e.trans good.2.2⟩
      · contradiction

/- An independently inferred cap of remaining bits / minimum suffices.
   The strict decrease is independent of any declared MAX_PHYSICAL. -/
theorem decrease (a p q cap k : Nat) (positive : 0 < a) (step : p+a ≤ q)
    (bound : q ≤ cap) (ample : (cap-p)/a ≤ k) :
    cap-q < cap-p ∧ (cap-q)/a + 1 ≤ k := by
  have h := Nat.div_mul_le_self (cap-q) a
  have le : (cap-q)/a + 1 ≤ (cap-p)/a := by
    rw [Nat.le_div_iff_mul_le positive,Nat.add_mul,Nat.one_mul]
    omega
  exact ⟨by omega,Nat.le_trans le ample⟩

end Exhaustion
