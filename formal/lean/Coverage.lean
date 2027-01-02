import SliceStep
import Transaction

namespace Coverage
open Budget Transaction

/- A3-COMMON-012. One call, one physical buffer per direction. The
   accounts and coverage are irreversible evidence. Holds belong to
   other independently scheduled reservations. Each Hit describes one
   admitted access after the distinct entry and address checks. -/
inductive Direction where
  | input | output
  deriving DecidableEq

structure Ledger where
  book : Book
  seen : Direction → Nat → Bool

def initial : Ledger := ⟨Budget.initial,fun _ _ => false⟩

structure Hit where
  dir : Direction
  start : Nat
  width : Nat
  work : Nat
  allocated : Nat
  live : Nat

def fresh (s : Ledger) (h : Hit) :=
  SliceStep.fresh ⟨s.book,s.seen h.dir⟩ h.start h.width

def touches (h : Hit) (d : Direction) (i : Nat) : Prop :=
  d = h.dir ∧ ∃ bit, h.start ≤ bit ∧ bit < h.start+h.width ∧ bit/8 = i

theorem fresh_exact (s : Ledger) (h : Hit) (d : Direction) (i : Nat) :
    d = h.dir ∧ i ∈ fresh s h ↔ touches h d i ∧ s.seen d i = false := by
  unfold fresh touches
  rw [SliceStep.fresh_exact]
  constructor
  · rintro ⟨rfl,span,unused⟩
    exact ⟨⟨rfl,span⟩,unused⟩
  · rintro ⟨⟨rfl,span⟩,unused⟩
    exact ⟨rfl,span,unused⟩

theorem distinct (s : Ledger) (h : Hit) : (fresh s h).Nodup :=
  SliceStep.unique _ _ _

def demand (s : Ledger) (h : Hit) : Demand where
  debit
    | .input => if h.dir = .input then (fresh s h).length else 0
    | .output => if h.dir = .output then (fresh s h).length else 0
    | .steps => h.work
    | .allocation => h.allocated
    | .live => h.live
    | _ => 0
  reserve := Budget.zero

def pay (s : Ledger) (h : Hit) : Ledger where
  book := commit s.book (demand s h)
  seen d i := s.seen d i || (decide (d = h.dir) && SliceStep.touched h.start h.width i)

theorem paid_seen (s : Ledger) (h : Hit) (d : Direction) (i : Nat) :
    (pay s h).seen d i = true ↔ s.seen d i = true ∨ touches h d i := by
  simp only [pay,SliceStep.touched,touches,Bool.or_eq_true,Bool.and_eq_true,decide_eq_true_eq]
  constructor
  · rintro (prior | ⟨eq,span⟩)
    · exact .inl prior
    · exact .inr ⟨eq,max h.start (8*i),by omega,by omega,by omega⟩
  · rintro (prior | ⟨eq,bit,lo,hi,index⟩)
    · exact .inl prior
    · exact .inr ⟨eq,by omega,by omega,by omega⟩

theorem keeps (s : Ledger) (h : Hit) : Keeps s.book (pay s h).book := by
  intro d
  cases e : peak d <;> simp [pay,commit,e]
  exact Nat.le_max_left _ _

def dim : Direction → Dim
  | .input => .input
  | .output => .output

theorem debit (s : Ledger) (h : Hit) (d : Direction) :
    (pay s h).book.current (dim d) = s.book.current (dim d) +
      (if d = h.dir then (fresh s h).length else 0) := by
  cases h with
  | mk dir start width work allocated live => cases dir <;> cases d <;> rfl

def finish : Ledger → List Hit → Ledger
  | s,[] => s
  | s,h :: hs => finish (pay s h) hs

def charges (d : Direction) : Ledger → List Hit → List Nat
  | _,[] => []
  | s,h :: hs =>
    (if d = h.dir then fresh s h else []) ++ charges d (pay s h) hs

theorem cumulative (s : Ledger) (hs : List Hit) (d : Direction) :
    (finish s hs).book.current (dim d) =
      s.book.current (dim d) + (charges d s hs).length := by
  induction hs generalizing s with
  | nil => rfl
  | cons h hs ih =>
    rw [finish,ih,debit,charges,List.length_append]
    by_cases e : d = h.dir <;> simp [e,Nat.add_assoc]

theorem remembered (s : Ledger) (hs : List Hit) (d : Direction) (i : Nat) :
    (finish s hs).seen d i = true ↔
      s.seen d i = true ∨ ∃ h ∈ hs, touches h d i := by
  induction hs generalizing s with
  | nil => simp [finish]
  | cons h hs ih => simp [finish,ih,paid_seen,or_assoc]

theorem charged (s : Ledger) (hs : List Hit) (d : Direction) (i : Nat) :
    i ∈ charges d s hs ↔ s.seen d i = false ∧ (finish s hs).seen d i = true := by
  induction hs generalizing s with
  | nil => cases e : s.seen d i <;> simp [charges,finish,e]
  | cons h hs ih =>
    have front : i ∈ (if d = h.dir then fresh s h else []) ↔
        touches h d i ∧ s.seen d i = false := by
      rw [← fresh_exact]
      by_cases e : d = h.dir <;> simp [e]
    rw [charges,List.mem_append,front,ih,finish]
    constructor
    · rintro (⟨hit,first⟩ | ⟨later,last⟩)
      · exact ⟨first,(remembered _ _ _ _).mpr (.inl ((paid_seen _ _ _ _).mpr (.inr hit)))⟩
      · refine ⟨?_,last⟩
        cases e : s.seen d i with
        | false => rfl
        | true =>
          rw [(paid_seen _ _ _ _).mpr (.inl e)] at later
          contradiction
    · rintro ⟨first,last⟩
      cases e : (pay s h).seen d i with
      | false => exact .inr ⟨rfl,last⟩
      | true =>
        rcases (paid_seen _ _ _ _).mp e with old|hit
        · rw [first] at old
          contradiction
        · exact .inl ⟨hit,first⟩

theorem once (s : Ledger) (hs : List Hit) (d : Direction) : (charges d s hs).Nodup := by
  induction hs generalizing s with
  | nil => exact List.nodup_nil
  | cons h hs ih =>
    rw [charges]
    by_cases e : d = h.dir
    · rw [if_pos e,List.nodup_append]
      refine ⟨distinct _ _,ih _,?_⟩
      intro i hi j hj eq
      subst j
      have hit := ((fresh_exact s h d i).mp ⟨e,hi⟩).1
      have mark := (paid_seen s h d i).mpr (.inr hit)
      have clean := ((charged _ _ _ _).mp hj).1
      rw [mark] at clean
      contradiction
    · rw [if_neg e,List.nil_append]
      exact ih _

theorem history (s : Ledger) (hs : List Hit) (d : Direction) (i : Nat) :
    i ∈ charges d s hs ↔ s.seen d i = false ∧ ∃ h ∈ hs, touches h d i := by
  rw [charged,remembered]
  cases s.seen d i <;> simp

theorem retry (s : Ledger) (h : Hit) :
    fresh (pay s h) h = [] ∧
    (pay (pay s h) h).book.current .steps = s.book.current .steps + h.work + h.work := by
  refine ⟨?_,rfl⟩
  apply List.eq_nil_iff_forall_not_mem.mpr
  intro i mem
  obtain ⟨hit,prior⟩ := (fresh_exact (pay s h) h h.dir i).mp ⟨rfl,mem⟩
  rw [(paid_seen _ _ _ _).mpr (.inr hit)] at prior
  contradiction

theorem direction_controls :
    let r : Hit := ⟨.input,6,3,3,0,0⟩
    let w : Hit := ⟨.output,6,2,2,0,0⟩
    let hs := [r,w,r,w]
    charges .input initial hs = [0,1] ∧
    charges .output initial hs = [0] ∧
    (finish initial hs).book.current .steps = 10 := by decide

end Coverage
