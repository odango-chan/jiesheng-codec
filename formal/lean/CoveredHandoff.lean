import Access

namespace CoveredHandoff
open Budget Coverage Sequences Reserve Metered

/- §§4.11, 7.2–3. One parent buffer and a separate private binding.
   The physical region is offered as a view at Decode and committed
   from private bits on Encode success. The child records incremental
   usage only. No child debit is authorized for parent-owned octets.
   The driver supplies the selected site after entry, checked arithmetic
   and any storage charges. Hold the parent fee in the same preflight
   as the handoff and child cap. -/
abbrev Entry := Access.Entry
abbrev Reply := Result Access.Buffer Ledger Handoff.Fault Handoff.Log
abbrev Raw := Result Access.Buffer Book Handoff.Fault Handoff.Log
abbrev Action := Step Access.Buffer Ledger Handoff.Fault Handoff.Log

def region (a : Handoff.Site) (s : Entry) (d : Direction) : Hit :=
  ⟨d,s.pos,a.width,0,0,0⟩

def price (s : Entry) (h : Hit) := (demand s.book h).debit

def prepare (s : Entry) (h : Hit) : State Access.Buffer Book :=
  ⟨s.pos,s.cap,s.staged,
    {s.book.book with held := fun k => s.book.book.held k + price s h k}⟩

def total (s : Entry) (h : Hit) (cap : Vector) : Demand :=
  ⟨handoff,fun k => cap k + price s h k⟩

theorem atomic (s : Entry) (h : Hit) (cap lim : Vector) (ds : List Dim) :
    scan lim (prepare s h).book (request cap) ds =
    scan lim s.book.book (total s h cap) ds := by
  induction ds with
  | nil => rfl
  | cons d ds ih =>
    have eq : need (prepare s h).book (request cap) d =
        need s.book.book (total s h cap) d := by
      simp only [need,prepare,request,total]
      split <;> omega
    rw [scan,scan,fits_exact,fits_exact,eq,ih]

def close (s : Entry) (h : Hit) (b : Book) (covered : Bool) : Ledger where
  book :=
    {b with held := fun k => b.held k - price s h k
            current := fun k => b.current k + if covered then price s h k else 0}
  seen := if covered then (pay s.book h).seen else s.book.seen

def resolve (s : Entry) (h : Hit) : Raw → Reply
  | .fail d _ [] => .fail d s.book []
  | .fail d b (x :: xs) => .fail d (close s h b (decide (h.dir = .input))) (x :: xs)
  | .ok u xs => .ok ⟨u.pos,u.cap,u.staged,close s h u.book true⟩ xs

variable {R : Type}

def step (lim : Vector) (a : Handoff.Site) (d : Direction)
    (b : Handoff.Binding (List Bool) R a.width) : Action := fun s =>
  let h := region a s d
  resolve s h (Handoff.step lim a b (prepare s h))

def receive (lim : Vector) (a : Handoff.Site)
    (external : List Bool → Vector → Record (List Bool)) : Action :=
  step lim a .input (Handoff.decode a.width external)

def send (lim : Vector) (a : Handoff.Site)
    (external : List Bool → Vector → Record (Handoff.Private a.width)) : Action :=
  step lim a .output (Handoff.encode a.width external)

def Fits (a : Handoff.Site) (s : Entry) :=
  s.pos+a.width ≤ min s.cap (s.staged.data.length*8)

theorem denied (lim : Vector) (a : Handoff.Site) (d : Direction)
    (b : Handoff.Binding (List Bool) R a.width) (s : Entry)
    (fit : Fits a s) (k : Dim)
    (no : scan lim s.book.book (total s (region a s d) a.cap) order = some k) :
    step lim a d b s = .fail (.exhausted a.path s.pos k) s.book [] := by
  rw [← atomic] at no
  unfold step
  dsimp only
  rw [Handoff.denied lim a b (prepare s (region a s d)) fit k no] <;> rfl

theorem invoked (lim : Vector) (a : Handoff.Site) (d : Direction)
    (b : Handoff.Binding (List Bool) R a.width) (s : Entry)
    (fit : Fits a s)
    (paid : ∀ k, need s.book.book (total s (region a s d) a.cap) k ≤ lim k) :
    let h := region a s d
    step lim a d b s = resolve s h
      (Handoff.finished a (prepare s h) b (b.invoke s.staged s.pos a.cap)) := by
  unfold Fits at fit
  unfold step Handoff.step
  dsimp only
  rw [if_pos (by change s.pos ≤ min s.cap (s.staged.data.length*8) ∧
      a.width ≤ min s.cap (s.staged.data.length*8) - s.pos; omega),
    atomic,(grant _ _ _).mpr paid] <;> rfl

def last : Reply → Ledger
  | .fail _ b _ => b
  | .ok u _ => u.book

def touched (d : Direction) : Delegate.Verdict R → Bool
  | .staged _ => true
  | _ => decide (d = .input)

theorem settlement (a : Handoff.Site) (s : Entry) (h : Hit)
    (b : Handoff.Binding (List Bool) R a.width) (r : Record R) :
    let c := Delegate.finish (prepare s h).book a.cap s.pos a.width (response a.cap r)
    last (resolve s h (Handoff.finished a (prepare s h) b r)) =
      close s h c.book (touched h.dir c.verdict) := by
  unfold Handoff.finished
  dsimp only
  rw [show (prepare s h).pos = s.pos from rfl]
  cases (Delegate.finish (prepare s h).book a.cap s.pos a.width
    (response a.cap r)).verdict <;> rfl

def accounted (cap : Vector) (r : Record R) : Vector :=
  (account cap r.evidence).getD cap

theorem reconcile_once (a : Handoff.Site) (s : Entry) (h : Hit)
    (r : Record R) :
    (Delegate.finish (prepare s h).book a.cap s.pos a.width (response a.cap r)).book =
      reconcile (reserve (prepare s h).book a.cap) a.cap (accounted a.cap r) := by
  have z := (settles (prepare s h).book a.cap r.evidence).2.2
  change (settle (reserve (prepare s h).book a.cap) a.cap
    (account a.cap r.evidence)).1 = _
  unfold accounted
  cases e : account a.cap r.evidence with
  | none => rfl
  | some u =>
    rw [e] at z
    exact congrArg Prod.fst (show settle (reserve (prepare s h).book a.cap)
      a.cap (some u) = (reconcile (reserve (prepare s h).book a.cap) a.cap u,.exactUsage)
      from z)

theorem private_usage (cap : Vector) (r : Record R) (k : Dim) (free : cap k = 0) :
    accounted cap r k = 0 := by
  unfold accounted
  cases e : account cap r.evidence with
  | none => exact free
  | some u =>
    have bound := cap_valid cap r.evidence u e k
    change u k = 0
    omega

theorem accounting (lim : Vector) (a : Handoff.Site) (d : Direction)
    (b : Handoff.Binding (List Bool) R a.width) (s : Entry)
    (fit : Fits a s)
    (paid : ∀ k, need s.book.book (total s (region a s d) a.cap) k ≤ lim k) :
    let h := region a s d
    let r := b.invoke s.staged s.pos a.cap
    let c := Delegate.finish (prepare s h).book a.cap s.pos a.width (response a.cap r)
    let t := last (step lim a d b s)
    let used := touched d c.verdict
    (∀ k, t.book.held k = s.book.book.held k) ∧
    (∀ k, peak k = false → t.book.current k =
      s.book.book.current k + handoff k + accounted a.cap r k +
        (if used then price s h k else 0)) ∧
    (∀ k, peak k = true → t.book.high k =
      max (s.book.book.high k) (s.book.book.current k + accounted a.cap r k)) ∧
    t.seen = (if used then (pay s.book h).seen else s.book.seen) := by
  dsimp only
  rw [invoked _ _ _ _ _ fit paid,settlement,reconcile_once]
  refine ⟨?_,?_,?_,rfl⟩
  · intro k
    simp only [close,released]
    exact Nat.add_sub_cancel _ _
  · intro k mode
    simp only [close,Reserve.cumulative _ _ _ k mode] <;> rfl
  · intro k mode
    exact (attained (prepare s (region a s d)).book a.cap
      (accounted a.cap (b.invoke s.staged s.pos a.cap)) k mode).2

theorem no_overlap (lim : Vector) (a : Handoff.Site) (d : Direction)
    (b : Handoff.Binding (List Bool) R a.width) (s : Entry)
    (fit : Fits a s)
    (paid : ∀ k, need s.book.book (total s (region a s d) a.cap) k ≤ lim k)
    (localOnly : a.cap (dim d) = 0) :
    let h := region a s d
    let r := b.invoke s.staged s.pos a.cap
    let c := Delegate.finish (prepare s h).book a.cap s.pos a.width (response a.cap r)
    let t := last (step lim a d b s)
    t.book.current (dim d) = s.book.book.current (dim d) +
      (if touched d c.verdict then (fresh s.book h).length else 0) ∧
    (touched d c.verdict = true → fresh t h = []) := by
  have z := accounting lim a d b s fit paid
  dsimp only at z ⊢
  constructor
  · rw [z.2.1 (dim d) (by cases d <;> rfl),private_usage _ _ _ localOnly]
    cases d <;> rfl
  · intro used
    have seen := z.2.2.2
    rw [if_pos used] at seen
    apply List.eq_nil_iff_forall_not_mem.mpr
    intro i hi
    obtain ⟨span,prior⟩ := (fresh_exact _ _ _ i).mp ⟨rfl,hi⟩
    rw [seen,(paid_seen _ _ _ _).mpr (.inr span)] at prior
    contradiction

end CoveredHandoff
