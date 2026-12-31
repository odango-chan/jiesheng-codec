import Transaction
import Delegate

namespace Metered
open Budget Reserve Prefixes Transaction

/- The isolation boundary must supply a faithful private execution
   trace. A missing trace is never treated as a zero-cost run. The
   parent computes usage, including peaks, without trusting a number
   claimed by the external implementation. -/
def usage (b : Book) : Vector :=
  fun d => if peak d then b.high d else b.current d

def under (cap : Vector) (s : Book) : Prop :=
  ∀ d, s.current d + s.held d ≤ cap d ∧ (peak d = true → s.high d ≤ cap d)

theorem bounded (cap : Vector) (xs : List Event) (s t : Book) (base : under cap s)
    (h : execute cap s xs = .success t) : under cap t := by
  induction xs generalizing s with
  | nil => obtain rfl := Outcome.success.inj h; exact base
  | cons e es ih =>
    rw [execute] at h
    cases ha : scan cap (release s e) e.demand order with
    | some => simp [ha] at h
    | none =>
      rw [ha] at h
      exact ih (next s e) (within ha) h

def account (cap : Vector) : Option (List Event) → Option Vector
  | none => none
  | some xs =>
    match execute cap initial xs with
    | .denied _ _ _ => none
    | .success t => some (usage t)

theorem exact_report (cap : Vector) (xs : List Event) (u : Vector) :
    account cap (some xs) = some u ↔
      (∀ d, required initial xs d ≤ cap d) ∧ usage (finish initial xs) = u := by
  constructor
  · rw [account]
    cases h : execute cap initial xs with
    | denied => intro h; contradiction
    | success b =>
      obtain ⟨fits,rfl⟩ := (success_iff _ _ _ _).mp h
      exact fun eq => ⟨fits,Option.some.inj eq⟩
  · rintro ⟨fits,rfl⟩
    rw [account,(success_iff cap initial (finish initial xs) xs).mpr ⟨fits,rfl⟩]

theorem cap_valid (cap : Vector) (trace : Option (List Event)) (u : Vector)
    (h : account cap trace = some u) : Certified cap u := by
  cases trace with
  | none => contradiction
  | some xs =>
    obtain ⟨fits,rfl⟩ := (exact_report _ _ _).mp h
    have base : under cap initial := by simp [under,initial,zero]
    have b := bounded cap xs initial (finish initial xs) base
      ((success_iff _ _ _ _).mpr ⟨fits,rfl⟩)
    intro d
    obtain ⟨cur,hi⟩ := b d
    unfold usage
    split
    · exact hi (by assumption)
    · omega

theorem no_refund (s : Book) (cap u : Vector) :
    Keeps s (reconcile (reserve s cap) cap u) := by
  intro d
  constructor
  · intro h
    rw [cumulative _ _ _ _ h]
    omega
  · cases h : peak d with
    | true => rw [(attained s cap u d h).2]; exact Nat.le_max_left _ _
    | false => simp [reconcile,reserve,commit,h]

theorem settles (s : Book) (cap : Vector) (trace : Option (List Event)) :
    let z := settle (reserve s cap) cap (account cap trace)
    Keeps s z.1 ∧ (∀ d, z.1.held d = s.held d) ∧
      (match account cap trace with
      | none => z = (reconcile (reserve s cap) cap cap,.upperBound)
      | some u => z = (reconcile (reserve s cap) cap u,.exactUsage)) := by
  dsimp only
  cases h : account cap trace with
  | none => exact ⟨no_refund _ _ _,released _ _ _,rfl⟩
  | some u =>
    have ok := (precise (reserve s cap) cap u).mpr (cap_valid _ _ _ h)
    simp only [settle] at ok ⊢
    split
    · exact ⟨no_refund _ _ _,released _ _ _,rfl⟩
    · rename_i hn
      rw [if_neg hn] at ok
      contradiction

structure Record (V : Type) where
  evidence : Option (List Event)
  reply : Delegate.Reply V

variable {V : Type}

def response (cap : Vector) (r : Record V) : Delegate.Response V :=
  ⟨account cap r.evidence,r.reply⟩

theorem authorized (lim cap : Vector) (s : Book) (p w : Nat)
    (invoke : Unit → Record V) (v : V) :
    (Delegate.call lim cap s p w (fun _ _ c => response c (invoke ())) ()).verdict =
      .staged v ↔
    (∀ d, need s (request cap) d ≤ lim d) ∧
    (∃ xs, (invoke ()).evidence = some xs ∧ ∀ d, required initial xs d ≤ cap d) ∧
    (invoke ()).reply = .success w v := by
  rw [Delegate.success_iff]
  apply and_congr_right
  intro _
  apply and_congr_left
  intro _
  change (∃ u, account cap (invoke ()).evidence = some u ∧ Certified cap u) ↔ _
  cases h : (invoke ()).evidence with
  | none => simp [account]
  | some xs =>
    constructor
    · rintro ⟨u,hv,_⟩
      exact ⟨xs,rfl,((exact_report _ _ _).mp hv).1⟩
    · rintro ⟨ys,eq,fit⟩
      obtain rfl := Option.some.inj eq
      have ok := (exact_report cap xs _).mpr ⟨fit,rfl⟩
      exact ⟨_,ok,cap_valid _ _ _ ok⟩

end Metered
