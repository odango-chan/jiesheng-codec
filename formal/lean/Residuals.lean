import Sequences

namespace Residuals
open Sequences

/- A3-COMMON-006. Receive-only tail of §4.4 after a verified
   self-delimiting child. The entire interval must be available.
   A discard disposition requires a separately admitted IgnoreSuffix
   rule. Retention is for AllowTrailingOpaque. ExplicitRemainder
   uses Sequences.explicit_tail with a bounded declared child.
   These actions record no logical occurrence or value. -/
inductive Mode where
  | retain
  | discard

structure Record where
  first : Nat
  stop : Nat
  payload : Option (List Bool)

def capture (mode : Mode) (wire : List Bool) (p q : Nat) : Record :=
  ⟨p,q,match mode with
    | .retain => some ((wire.drop p).take (q-p))
    | .discard => none⟩

theorem retained_length (wire : List Bool) (p q : Nat) (hi : q ≤ wire.length) :
    (capture .retain wire p q).payload.map List.length = some (q-p) := by
  simp [capture]
  omega

theorem retained_frame (left body right : List Bool) :
    (capture .retain (left ++ body ++ right) left.length
      (left.length + body.length)).payload = some body := by
  simp [capture,List.append_assoc]

theorem discard_frame (a b : List Bool) (p q : Nat) :
    capture .discard a p q = capture .discard b p q ∧
      (capture .discard a p q).payload = none := ⟨rfl,rfl⟩

structure Staged (V : Type) where
  data : V
  records : List Record

variable {V Q D E : Type}

/- The debit receives both endpoints. A refusal changes no component.
   Charge events are kept even if a later assertion fails. -/
structure Rule (Q D E : Type) where
  mode : Mode
  debit : Nat → Nat → Q → Except D Q
  attempt : Nat → Nat → E
  effect : Record → E

def close (r : Rule Q D E) (wire : List Bool) : Step (Staged V) Q D E := fun s =>
  if s.pos = s.cap then .ok s [] else
    let paid := r.attempt s.pos s.cap
    match r.debit s.pos s.cap s.book with
    | .error d => .fail d s.book [paid]
    | .ok b =>
      let recd := capture r.mode wire s.pos s.cap
      .ok ⟨s.cap,s.cap,⟨s.staged.data,recd :: s.staged.records⟩,b⟩
        [paid,r.effect recd]

theorem no_residual (r : Rule Q D E) (wire : List Bool) (s : State (Staged V) Q)
    (done : s.pos = s.cap) : close r wire s = .ok s [] := by
  simp [close,done]

theorem refused (r : Rule Q D E) (wire : List Bool) (s : State (Staged V) Q)
    (d : D) (short : s.pos < s.cap)
    (bad : r.debit s.pos s.cap s.book = .error d) :
    close r wire s = .fail d s.book [r.attempt s.pos s.cap] := by
  simp [close,Nat.ne_of_lt short,bad]

theorem close_exact (r : Rule Q D E) (wire : List Bool) (s t : State (Staged V) Q)
    (xs : List E) (short : s.pos < s.cap) :
    close r wire s = .ok t xs ↔
      ∃ b, r.debit s.pos s.cap s.book = .ok b ∧
        let recd := capture r.mode wire s.pos s.cap
        t = ⟨s.cap,s.cap,⟨s.staged.data,recd :: s.staged.records⟩,b⟩ ∧
        xs = [r.attempt s.pos s.cap,r.effect recd] := by
  constructor
  · cases h : r.debit s.pos s.cap s.book with
    | error d => simp [refused r wire s d short h]
    | ok b =>
      intro ok
      simp only [close,if_neg (Nat.ne_of_lt short),h,Result.ok.injEq] at ok
      exact ⟨b,rfl,ok.1.symm,ok.2.symm⟩
  · rintro ⟨b,h,ht,hx⟩
    simp [close,Nat.ne_of_lt short,h,ht,hx]

def receive (r : Rule Q D E) (wire : List Bool)
    (child : Step (Staged V) Q D E) : Step (Staged V) Q D E := fun s =>
  Sequences.bind (child s) (close r wire)

theorem no_repair (r : Rule Q D E) (wire : List Bool)
    (child : Step (Staged V) Q D E) (s : State (Staged V) Q)
    (d : D) (b : Q) (xs : List E) (bad : child s = .fail d b xs) :
    receive r wire child s = .fail d b xs := by
  simp [receive,bad,Sequences.bind]

theorem handoff (r : Rule Q D E) (wire : List Bool)
    (child : Step (Staged V) Q D E) (s t : State (Staged V) Q)
    (xs : List E) (hp : s.pos ≤ s.cap) (legal : Bounded child)
    (ok : receive r wire child s = .ok t xs) :
    t.pos = s.cap ∧ t.cap = s.cap ∧
      ∃ u ys zs, child s = .ok u ys ∧ s.pos ≤ u.pos ∧ u.pos ≤ t.pos ∧
        t.staged.data = u.staged.data ∧ xs = ys ++ zs ∧
        close r wire u = .ok t zs := by
  obtain ⟨u,ys,zs,h,k,join⟩ := (bind_ok_iff (child s) (close r wire) t xs).mp ok
  obtain ⟨lo,hi,hc⟩ := legal s u ys hp h
  have frame : t.pos = u.cap ∧ t.cap = u.cap ∧ t.staged.data = u.staged.data := by
    cases Nat.eq_or_lt_of_le hi with
    | inl eq =>
      rw [no_residual r wire u eq] at k
      obtain ⟨ht,_⟩ := Result.ok.inj k
      subst t
      exact ⟨eq,rfl,rfl⟩
    | inr lt =>
      obtain ⟨_,_,ht,_⟩ := (close_exact r wire u t zs lt).mp k
      subst t
      exact ⟨rfl,rfl,rfl⟩
  exact ⟨frame.1.trans hc,frame.2.1.trans hc,
    u,ys,zs,h,lo,by rw [frame.1]; exact hi,frame.2.2,join,k⟩

/- Check the physical window before invoking the body, including when
   the body returns at its entry. The caller supplies the diagnostic. -/
def checked (bad : D) (r : Rule Q D E) (wire : List Bool)
    (child : Step (Staged V) Q D E) : Step (Staged V) Q D E := fun s =>
  if s.pos ≤ s.cap ∧ s.cap ≤ wire.length then receive r wire child s
  else .fail bad s.book []

theorem truncated (bad : D) (r : Rule Q D E) (wire : List Bool)
    (child : Step (Staged V) Q D E) (s : State (Staged V) Q)
    (short : wire.length < s.cap) :
    checked bad r wire child s = .fail bad s.book [] := by
  simp [checked, Nat.not_le.mpr short]

theorem checked_handoff (bad : D) (r : Rule Q D E) (wire : List Bool)
    (child : Step (Staged V) Q D E) (s t : State (Staged V) Q)
    (xs : List E) (legal : Bounded child) (ok : checked bad r wire child s = .ok t xs) :
    s.pos ≤ t.pos ∧ t.pos = s.cap ∧ t.cap = s.cap ∧ t.pos ≤ wire.length := by
  unfold checked at ok
  split at ok
  · rename_i fit
    obtain ⟨hp,hc,_⟩ := handoff r wire child s t xs fit.1 legal ok
    exact ⟨by omega,hp,hc,by omega⟩
  · contradiction

theorem empty_window_control (bad : D) (r : Rule Q D E) (x : Staged V) (b : Q) :
    checked bad r [] (fun s => .ok s []) ⟨0,1,x,b⟩ = .fail bad b [] := by
  exact truncated _ _ _ _ _ (show 0 < 1 by decide)

end Residuals
