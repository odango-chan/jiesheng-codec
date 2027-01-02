import Located
import Lifting

namespace Worklist
open Lifting

/- DC-P5 and §8.4. One LIFO list includes future siblings, exits,
   waits, cleanup and suspended return checks. Eliminating its head
   may insert any finite number of smaller tasks, even at width zero.
   The relation is independent of limits and successful payment. -/
structure Rank where
  height : Nat
  remaining : Nat
  phase : Nat

def Less (a b : Rank) : Prop :=
  a.height < b.height ∨ a.height = b.height ∧
    (a.remaining < b.remaining ∨ a.remaining = b.remaining ∧ a.phase < b.phase)

theorem descent : WellFounded Less := by
  constructor
  rintro ⟨h,n,k⟩
  induction h using Nat.strongRecOn generalizing n k with
  | ind h ih =>
    induction n using Nat.strongRecOn generalizing k with
    | ind n jh =>
      induction k using Nat.strongRecOn with
      | ind k kh =>
        constructor
        rintro ⟨a,b,c⟩ lt
        change a < h ∨ a = h ∧ (b < n ∨ b = n ∧ c < k) at lt
        rcases lt with x | ⟨rfl,y | ⟨rfl,z⟩⟩
        · exact ih a x b c
        · exact jh b y c
        · exact kh c z

inductive Pop : List Rank → List Rank → Prop where
  | replace {head : Rank} {front rest : List Rank} :
    (∀ r ∈ front, Less r head) → Pop (front ++ rest) (head :: rest)

theorem push (r : Rank) (rest : List Rank) (ok : Acc Pop rest) :
    Acc Pop (r :: rest) := by
  induction r using descent.induction generalizing rest with
  | h r ih =>
    constructor
    intro ys changeHead
    cases changeHead with
    | @replace _ front _ lt =>
      induction front with
      | nil => exact ok
      | cons a xs jh =>
        obtain ⟨first,tail⟩ := List.forall_mem_cons.mp lt
        exact ih a first _ (jh tail)

theorem terminating : WellFounded Pop := by
  constructor
  intro xs
  induction xs with
  | nil => exact Acc.intro _ (by intro _ step; cases step)
  | cons r rs ih => exact push r rs ih

theorem wait (h n p : Nat) (deps : List Nat) (rest : List Rank)
    (earlier : ∀ d ∈ deps, d < h) :
    Pop ((deps.map fun d => Rank.mk d n p) ++ ⟨h,n,p⟩ :: rest) (⟨h,n,p+1⟩ :: rest) := by
  have join : Rank.mk h n p :: rest = [Rank.mk h n p] ++ rest := rfl
  rw [join,← List.append_assoc]
  apply Pop.replace
  intro r hr
  rcases List.mem_append.mp hr with first | last
  · obtain ⟨d,mem,rfl⟩ := List.mem_map.mp first
    exact .inl (earlier d mem)
  · obtain rfl := List.mem_singleton.mp last
    exact .inr ⟨rfl,.inr ⟨rfl,Nat.lt_succ_self _⟩⟩

theorem iteration (h n p q k : Nat) (rest : List Rank) :
    Pop (⟨h,k,q⟩ :: ⟨h+1,n+1,p⟩ :: ⟨h+1,n,q⟩ :: rest)
      (⟨h+1,n+1,p+1⟩ :: rest) := by
  apply Pop.replace (front := [⟨h,k,q⟩,⟨h+1,n+1,p⟩,⟨h+1,n,q⟩])
  simp [Less]

theorem recover (h n p : Nat) (rest : List Rank) :
    Pop (⟨h,n,1⟩ :: ⟨h,n,0⟩ :: rest) (⟨h,n,p+2⟩ :: rest) := by
  apply Pop.replace (front := [⟨h,n,1⟩,⟨h,n,0⟩])
  simp [Less]

theorem no_reset (r : Rank) (xs : List Rank) : ¬ Pop (r :: xs) (r :: xs) :=
  by
    have deny : ∀ ys, ¬ Pop ys ys := by
      intro ys
      induction ys using terminating.induction with
      | h ys ih => exact fun step => ih ys step step
    exact deny _

variable {C E R : Type}

theorem scheduled (m : Machine C E R) (pending : C → List Rank)
    (rules : ∀ c, m.entry c → Local m c)
    (move : ∀ c, m.entry c → ∀ p b, m.enabled c (.next p b) → Pop (pending b) (pending c))
    (root : C) (start : m.entry root) : Safe m root :=
  lift_all m (InvImage Pop pending) (InvImage.wf pending terminating) rules move root start

/- A scheduled action has a smaller outstanding prefix on admission.
   The count is a proof index, never evaluated by the interpreter.
   A denial or terminal event has no successor. -/
variable {V D : Type}
def pending (a : Located.Plan V D) : List Rank :=
  [⟨0,0,(Located.trace a).1.length⟩]

theorem paid (e : Located.Tick) (k : Unit → Located.Plan V D) :
    Pop (pending (k ())) (pending (.action e k)) := by
  apply Pop.replace (front := pending (k ())) (rest := [])
  simp [pending,Less,Located.trace]

end Worklist
