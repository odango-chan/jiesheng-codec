import Delegate
import Atomic

namespace Separation
open Budget

/- A3-COMMON-018, §§4.6.1, 4.9 and 4.11. A local interpretation
   fixes all visible inputs, parameters and local operations across the
   two external environments. A carrier can itself be a function of
   direction, continuation, budget and state. No local operation receives
   the response environment. Ordinary child meanings remain available. -/
inductive Form where
  | primitive (site : Nat)
  | pair (site : Nat) (a b : Form)
  | region (site : Nat) (body : Form)
  | choice (site : Nat) (yes no : Form)
  | repeatBody (site : Nat) (item : Form)
  | delegate (site : Nat)

structure Algebra (A : Type) where
  access : Nat → A
  sequence : Nat → A → A → A
  bounded : Nat → A → A
  choose : Nat → A → A → A
  loop : Nat → A → A

variable {A : Type}

def meaning (a : Algebra A) (response : Nat → A) : Form → A
  | .primitive i => a.access i
  | .pair i x y => a.sequence i (meaning a response x) (meaning a response y)
  | .region i x => a.bounded i (meaning a response x)
  | .choice i x y => a.choose i (meaning a response x) (meaning a response y)
  | .repeatBody i x => a.loop i (meaning a response x)
  | .delegate i => response i

def localOnly : Form → Prop
  | .primitive _ => True
  | .delegate _ => False
  | .pair _ x y | .choice _ x y => localOnly x ∧ localOnly y
  | .region _ x | .repeatBody _ x => localOnly x

theorem independent (a : Algebra A) (x y : Nat → A) (f : Form) (h : localOnly f) :
    meaning a x f = meaning a y f := by
  induction f with
  | primitive => rfl
  | delegate => contradiction
  | pair i p q ih jh => rw [meaning,meaning,ih h.1,jh h.2]
  | region i p ih => rw [meaning,meaning,ih h]
  | choice i p q ih jh => rw [meaning,meaning,ih h.1,jh h.2]
  | repeatBody i p ih => rw [meaning,meaning,ih h]

theorem no_local_replacement (a : Algebra A) (x y : Nat → A) (i : Nat)
    (different : x i ≠ y i) :
    ¬ ∃ f, localOnly f ∧ ∀ r ∈ [x,y], meaning a r f = meaning a r (.delegate i) := by
  rintro ⟨f,h,eq⟩
  have e := independent a x y f h
  rw [eq x (by simp),eq y (by simp)] at e
  exact different e

/- Same byte and sufficient budget. The binding is allowed to report
   different typed observations and incremental work for this byte. -/
def environment (b : Bool) (bits : List Bool) (_ : Nat) (_ : Vector) :
    Delegate.Response Bool :=
  ⟨some (fun d => if d = .steps then (if b then 2 else 1) else 0),
   .success bits.length b⟩

def observe (b : Bool) : Option (Bool × Nat) := do
  let r ← Delegate.receive (fun _ => 8) (fun _ => 2) initial 0 8 8
    (environment b) [false,false,false,false,false,false,true,false]
  match r.verdict with
  | .staged v => some (v,r.book.current .steps)
  | _ => none

theorem external_witness :
    observe false = some (false,2) ∧ observe true = some (true,3) := by decide

theorem c10 (a : Algebra (Option (Bool × Nat))) :
    ¬ ∃ f, localOnly f ∧ ∀ b, meaning a (fun _ => observe b) f = observe b := by
  rintro ⟨f,h,eq⟩
  have e := independent a (fun _ => observe false) (fun _ => observe true) f h
  rw [eq false,eq true,external_witness.1,external_witness.2] at e
  contradiction

theorem boundary_witness :
    Wire.takeField (List.replicate 24 false) 8 16 24 ≠ none ∧
    Wire.takeField (List.replicate 24 false) 8 16 16 = none := by decide

end Separation
