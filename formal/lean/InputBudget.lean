import Access
import Receivers

namespace InputBudget
open Budget Coverage Prefixes Funding

/- PE-P6 and §7. A symbolic input event stores an absolute bit start
   in site and a bit width in the input slot. Zero is a non-read.
   Only the interpretation below turns that slot into a debit.
   The caller supplies a single physical input identity per ledger.
   Other dimensions, holds and release points are unchanged. -/
def hit (e : Event) : Hit :=
  ⟨.input,e.site,e.demand.debit .input,e.demand.debit .steps,0,0⟩

def price (s : Ledger) (e : Event) : Event :=
  {e with demand := {e.demand with debit := fun dim =>
    if dim = .input then (fresh s (hit e)).length else e.demand.debit dim}}

def advance (s : Ledger) (e : Event) : Ledger :=
  ⟨next s.book (price s e),(pay s (hit e)).seen⟩

def bill : Ledger → List Event → List Event
  | _, [] => []
  | s, e :: es => price s e :: bill (advance s e) es

variable {A D X : Type}

/- The precharge happens before demanding the continuation. A refusal
   leaves the attempted octets untouched. Both failure paths retain
   the irreversible ledger, outside any transaction's staged data. -/
def execute (lim : Vector) : Ledger → Program A D → Ledger × Verdict A D
  | s, .accept x => (s,.result (.ok x))
  | s, .reject d => (s,.result (.error d))
  | s, .pay e k =>
    let a := price s e
    match scan lim (release s.book a) a.demand order with
    | none => execute lim (advance s e) (k ())
    | some d => (⟨release s.book a,s.seen⟩,.refused a.site d)

/- Proof-only projection of the paid prefix, including failed checks. -/
def paid (lim : Vector) : Ledger → Program A D → List Hit
  | _, .accept _ => []
  | _, .reject _ => []
  | s, .pay e k =>
    let a := price s e
    match scan lim (release s.book a) a.demand order with
    | none => hit e :: paid lim (advance s e) (k ())
    | some _ => []

def convert (s : Ledger) : Program A D → Program A D
  | .accept x => .accept x
  | .reject d => .reject d
  | .pay e k => .pay (price s e) (fun u => convert (advance s e) (k u))

theorem conversion (s : Ledger) (p : Program A D) :
    reference (convert s p) = (bill s (reference p).1,(reference p).2) := by
  induction p generalizing s with
  | accept => rfl
  | reject => rfl
  | pay _ _ ih => simp only [convert,reference,ih,bill]

theorem simulation (lim : Vector) (s : Ledger) (p : Program A D) :
    ((execute lim s p).1.book,(execute lim s p).2) = actual lim s.book (convert s p) := by
  induction p generalizing s with
  | accept => rfl
  | reject => rfl
  | pay e k ih =>
    simp only [execute,actual,convert]
    cases scan lim (release s.book (price s e)) (price s e).demand order with
    | some => rfl
    | none => exact ih () (advance s e)

theorem result (lim : Vector) (s : Ledger) (p : Program A D) (r : Except D A) :
    (execute lim s p).2 = .result r ↔
      (∀ d, required s.book (bill s (reference p).1) d ≤ lim d) ∧ (reference p).2 = r := by
  have iffResult := Funding.result_iff (convert s p) lim s.book
  constructor
  · intro ok
    have same := (simulation lim s p).symm
    rw [ok] at same
    obtain ⟨fit,_,ret⟩ := (iffResult _ _).mp same
    rw [conversion] at fit ret
    exact ⟨fit,ret⟩
  · rintro ⟨fit,ret⟩
    have ok := (iffResult (Prefixes.finish s.book (bill s (reference p).1)) r).mpr
      (by rw [conversion]; exact ⟨fit,rfl,ret⟩)
    exact (Prod.mk.inj ((simulation lim s p).trans ok)).2

theorem refusal (lim : Vector) (s : Ledger) (p : Program A D) (i : Nat) (d : Dim) :
    (execute lim s p).2 = .refused i d ↔
      ∃ xs e ys, bill s (reference p).1 = xs ++ e :: ys ∧
        (∀ k, required s.book xs k ≤ lim k) ∧
        (execute lim s p).1.book = release (Prefixes.finish s.book xs) e ∧
        e.site = i ∧ scan lim (execute lim s p).1.book e.demand order = some d := by
  have iffResult := first_refusal (convert s p) lim s.book (execute lim s p).1.book i d
  rw [conversion,← simulation] at iffResult
  simpa using iffResult

theorem full (lim : Vector) (s : Ledger) (p : Program A D) (r : Except D A)
    (ok : (execute lim s p).2 = .result r) :
    paid lim s p = (reference p).1.map hit := by
  induction p generalizing s with
  | accept => rfl
  | reject => rfl
  | pay e k ih =>
    simp only [execute,paid,reference,List.map_cons] at ok ⊢
    cases test : scan lim (release s.book (price s e)) (price s e).demand order with
    | some => simp [test] at ok
    | none =>
      rw [test] at ok
      exact congrArg (List.cons (hit e)) (ih () (advance s e) ok)

/- Compare only physical marks and actual input usage with the
   independent Coverage fold. Other actions can change the book. -/
def Agrees (s t : Ledger) : Prop :=
  s.seen = t.seen ∧ s.book.current .input = t.book.current .input

theorem same_fresh (s t : Ledger) (h : Hit) (eq : s.seen = t.seen) :
    fresh s h = fresh t h := by
  unfold fresh SliceStep.fresh
  rw [eq]

theorem same_finish (s t : Ledger) (hs : List Hit) (eq : Agrees s t) :
    Agrees (Coverage.finish s hs) (Coverage.finish t hs) := by
  induction hs generalizing s t with
  | nil => exact eq
  | cons h hs ih =>
    apply ih
    have delta := same_fresh _ _ h eq.1
    constructor
    · funext d i
      simp only [pay,eq.1]
    · change (pay s h).book.current (dim .input) = (pay t h).book.current (dim .input)
      rw [debit,debit,delta]
      unfold dim
      rw [eq.2]

theorem accounting (lim : Vector) (s : Ledger) (p : Program A D) :
    Agrees (execute lim s p).1 (Coverage.finish s (paid lim s p)) := by
  induction p generalizing s with
  | accept => exact ⟨rfl,rfl⟩
  | reject => exact ⟨rfl,rfl⟩
  | pay e k ih =>
    simp only [execute,paid]
    cases scan lim (release s.book (price s e)) (price s e).demand order with
    | some => exact ⟨rfl,rfl⟩
    | none =>
      have first : Agrees (advance s e) (pay s (hit e)) := ⟨rfl,rfl⟩
      have tail := same_finish _ _ (paid lim (advance s e) (k ())) first
      have here := ih () (advance s e)
      exact ⟨here.1.trans tail.1,here.2.trans tail.2⟩

def Exact (s t : Ledger) (hs : List Hit) : Prop :=
  (charges .input s hs).Nodup ∧
    t.book.current .input = s.book.current .input + (charges .input s hs).length ∧
    (∀ i, i ∈ charges .input s hs ↔
      s.seen .input i = false ∧ ∃ h ∈ hs, touches h .input i) ∧
    ∀ d i, t.seen d i = true ↔ s.seen d i = true ∨ ∃ h ∈ hs, touches h d i

theorem exact_usage (s t : Ledger) (hs : List Hit)
    (eq : Agrees t (Coverage.finish s hs)) : Exact s t hs := by
  exact ⟨once _ _ _,eq.2.trans (cumulative s hs .input),Coverage.history s hs .input,
    fun d i => by rw [eq.1,remembered]⟩

theorem all_paths (lim : Vector) (s : Ledger) (p : Program A D) :
    Exact s (execute lim s p).1 (paid lim s p) :=
  exact_usage _ _ _ (accounting lim s p)

theorem across (lim : Vector) (s : Ledger) (p : Program A D) (q : Program X D) :
    let t := (execute lim s p).1
    Exact s (execute lim t q).1 (paid lim s p ++ paid lim t q) := by
  have first := accounting lim s p
  have last := accounting lim (execute lim s p).1 q
  have eq := same_finish _ _ (paid lim (execute lim s p).1 q) first
  dsimp only
  apply exact_usage
  rw [Access.append]
  exact ⟨last.1.trans eq.1,last.2.trans eq.2⟩

theorem resume (lim : Vector) (s t : Ledger) (p : Program A D) (r : Except D A)
    (k : Except D A → Receivers.Program X) (ok : execute lim s p = (t,.result r)) :
    execute lim s (Receivers.follow p k) = execute lim t (k r) := by
  induction p generalizing s with
  | accept a =>
    obtain ⟨rfl,h⟩ := Prod.mk.inj ok
    obtain rfl := Verdict.result.inj h
    rfl
  | reject d =>
    obtain ⟨rfl,h⟩ := Prod.mk.inj ok
    obtain rfl := Verdict.result.inj h
    rfl
  | pay e child ih =>
    simp only [Receivers.follow,execute] at ok ⊢
    cases test : scan lim (release s.book (price s e)) (price s e).demand order with
    | some => simp [test] at ok
    | none =>
      rw [test] at ok
      exact ih () (advance s e) ok

theorem keeps (lim : Vector) (s : Ledger) (p : Program A D) :
    Transaction.Keeps s.book (execute lim s p).1.book := by
  have owned := Receivers.retains (convert s p) lim s.book
  rw [← simulation] at owned
  exact owned

end InputBudget
