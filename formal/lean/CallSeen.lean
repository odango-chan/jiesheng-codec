import CallFunds

namespace CallSeen
open Budget CallStack CallWire CallFunds Coverage Sequences Nesting Transaction

/- The terminal projection of a message must not supply the mask for
   authorized recovery. Carry accepted physical accesses on a private
   channel in the same traversal, including the entire failed prefix. -/
abbrev Answer := Reply Bits View × List Hit

def follow (x : Answer) (rest : StateAt → Answer) : Answer :=
  match x.1 with
  | .fail .. => x
  | .ok u xs =>
    let y := rest u
    (prepend xs y.1,x.2 ++ y.2)

def leave (s : StateAt) (site : Edges.Site) (x : Answer) : Answer :=
  (match x.1 with
   | .fail d b xs => .fail d (popBook b) xs
   | .ok t xs => .ok ⟨t.pos,s.cap,Edges.restore site s.staged t.staged,popBook t.book⟩ xs,
   x.2)

def walk (lim : Vector) (dir : Direction) : Script → StateAt → Answer
  | .bits i data,s =>
    let r := CheckedWire.checked lim CheckedWire.maximum (job dir data) (entry s)
    (match r with
     | .fail d b _ => .fail (freeze s (WireLedger.fault d)) b.book []
     | .ok u _ => .ok (record s i dir data u) [.primary i s.cap],Access.events r)
  | .work i l,s => (exec lim (localCode lim i l) s,[])
  | .pair a b,s => follow (walk lim dir a s) (walk lim dir b)
  | .edge site q seed p,s =>
    if s.pos ≤ q ∧ q ≤ s.cap then
      match scan lim s.book Nesting.demand order with
      | some d => (.fail (freeze s (.denied s.pos d)) s.book [],[])
      | none => leave s site (walk lim dir p (Edges.enter site q seed (paid s)))
    else (.fail (freeze s (.invalidBoundary s.pos)) s.book [],[])

theorem projection (lim : Vector) (dir : Direction) (p : Script) (s : StateAt) :
    (walk lim dir p s).1 = exec lim (code lim dir p) s := by
  induction p generalizing s with
  | bits i data =>
    simp only [walk,code,field,exec,transfer]
    cases CheckedWire.checked lim CheckedWire.maximum (job dir data) (entry s) <;> rfl
  | work => rfl
  | pair a b ha hb =>
    simp only [walk,code,exec,follow,ha]
    cases eq : exec lim (code lim dir a) s with
    | fail => exact (ha s).trans eq
    | ok => simp only [hb,Sequences.bind]
  | edge site q seed p ih =>
    simp only [walk,code,exec,call]
    split
    · cases scan lim s.book Nesting.demand order with
      | some => rfl
      | none =>
        simp only [leave,ih,Edges.call]
        cases exec lim (code lim dir p) (Edges.enter site q seed (paid s)) <;> rfl
    · rfl

def Same (a b : Ledger) : Prop :=
  a.seen = b.seen ∧ ∀ d, a.book.current (dim d) = b.book.current (dim d)

theorem invariant (a b : Ledger) (eq : Same a b) (xs : List Hit) :
    Same (Coverage.finish a xs) (Coverage.finish b xs) := by
  induction xs generalizing a b with
  | nil => exact eq
  | cons h hs ih =>
    apply ih (pay a h) (pay b h)
    constructor
    · simp only [pay,eq.1]
    · intro d
      rw [debit,debit,eq.2]
      simp only [fresh,SliceStep.fresh,eq.1]

def Tracks (s : StateAt) (x : Answer) : Prop :=
  let b := Coverage.finish (entry s).book x.2
  (∀ d, (spent x.1).current (dim d) = b.book.current (dim d)) ∧
  match x.1 with
  | .fail .. => True
  | .ok u _ => u.staged.effects.2 = b.seen

theorem sequential (s : StateAt) (a : Answer) (f : StateAt → Answer)
    (ha : Tracks s a) (hf : ∀ u, Tracks u (f u)) :
    Tracks s (follow a f) := by
  obtain ⟨r,hs⟩ := a
  cases r with
  | fail => exact ha
  | ok u xs =>
    have same : Same (entry u).book (Coverage.finish (entry s).book hs) :=
      ⟨ha.2,ha.1⟩
    have relation := invariant _ _ same (f u).2
    have h := hf u
    simp only [Tracks,follow,Access.append] at h ⊢
    cases eq : (f u).1 with
    | fail =>
      rw [eq] at h
      exact ⟨fun d => (h.1 d).trans (relation.2 d),True.intro⟩
    | ok =>
      rw [eq] at h
      exact ⟨fun d => (h.1 d).trans (relation.2 d),h.2.trans relation.1⟩

theorem nested (s : StateAt) (site : Edges.Site) (q : Nat) (seed : Bits) (x : Answer)
    (h : Tracks (Edges.enter site q seed (paid s)) x) : Tracks s (leave s site x) := by
  have pre : Same (entry (Edges.enter site q seed (paid s))).book (entry s).book :=
    ⟨rfl,by intro d; cases d <;> rfl⟩
  have rel := invariant _ _ pre x.2
  constructor
  · intro d
    refine Eq.trans ?_ ((h.1 d).trans (rel.2 d))
    unfold leave
    cases x.1 <;> cases d <;> rfl
  · simp only [leave]
    have marks := h.2
    cases eq : x.1 with
    | fail => exact True.intro
    | ok =>
      rw [eq] at marks
      exact Eq.trans marks rel.1

theorem trace (lim : Vector) (dir : Direction) (p : Script) (s : StateAt) :
    Tracks s (walk lim dir p s) := by
  induction p generalizing s with
  | bits i data =>
    have h := Access.tracks lim CheckedWire.maximum (job dir data) (entry s)
    simp only [walk,CheckedWire.checked_step]
    cases eq : Access.step lim CheckedWire.maximum (job dir data) (entry s) with
    | fail d b ys =>
      rw [eq] at h
      exact ⟨fun g => congrArg (fun l : Ledger => l.book.current (dim g)) h,True.intro⟩
    | ok t ys =>
      rw [eq] at h
      exact ⟨fun g => congrArg (fun l : Ledger => l.book.current (dim g)) h,congrArg Ledger.seen h⟩
  | work i l =>
    simp only [walk,localCode,exec,outcome]
    split
    · exact ⟨fun _ => rfl,True.intro⟩
    split
    · exact ⟨by intro d; cases d <;> rfl,True.intro⟩
    split
    · split
      · exact ⟨by intro d; cases d <;> rfl,rfl⟩
      · exact ⟨by intro d; cases d <;> rfl,True.intro⟩
    · exact ⟨by intro d; cases d <;> rfl,True.intro⟩
  | pair a b ha hb => exact sequential s _ _ (ha s) hb
  | edge site q seed p ih =>
    rw [walk]
    split
    · cases scan lim s.book Nesting.demand order with
      | some => exact ⟨fun _ => rfl,True.intro⟩
      | none => exact nested s site q seed _ (ih _)
    · exact ⟨fun _ => rfl,True.intro⟩

def execute (lim : Vector) (dir : Direction) (k : Nat) (p : Script) (s : StateAt) : Answer :=
  match scan lim s.book (tariff k) order with
  | some d => (.fail (freeze s (.denied s.pos d)) s.book [],[])
  | none =>
    let x := walk lim dir p (prepare s k)
    (close s x.1,x.2)

theorem terminal (lim : Vector) (dir : Direction) (k : Nat) (p : Script) (s : StateAt) :
    (execute lim dir k p s).1 = launch lim dir k p s ∧ Tracks s (execute lim dir k p s) := by
  rw [execute,launch]
  cases scan lim s.book (tariff k) order with
  | some => exact ⟨rfl,fun _ => rfl,True.intro⟩
  | none =>
    refine ⟨by simp only [projection],?_⟩
    let x := walk lim dir p (prepare s k)
    have h : Tracks (prepare s k) x := trace lim dir p _
    have pre : Same (entry (prepare s k)).book (entry s).book :=
      ⟨rfl,by intro d; cases d <;> rfl⟩
    have rel := invariant _ _ pre x.2
    change Tracks s (close s x.1,x.2)
    constructor
    · intro d
      refine Eq.trans ?_ ((h.1 d).trans (rel.2 d))
      cases x.1 <;> cases d <;> rfl
    · have marks := h.2
      simp only [close]
      cases eq : x.1 with
      | fail => exact True.intro
      | ok =>
        rw [eq] at marks
        exact Eq.trans marks rel.1

def resumeAt (s : StateAt) (x : Answer) : StateAt :=
  let saved := unwind s x.1
  {saved with staged := {saved.staged with
    effects := (saved.staged.effects.1,(Coverage.finish (entry s).book x.2).seen)}}

theorem charged_once (lim : Vector) (dir : Direction) (k : Nat) (p : Script) (s : StateAt)
    (d : Direction) :
    let x := execute lim dir k p s
    (spent x.1).current (dim d) =
      s.book.current (dim d) + (charges d (entry s).book x.2).length ∧
    (charges d (entry s).book x.2).Nodup :=
  ⟨((terminal lim dir k p s).2.1 d).trans (cumulative _ _ _),once _ _ _⟩

theorem retry (lim : Vector) (dir : Direction) (k : Nat) (p : Script) (s : StateAt)
    (d : Diagnostic) (b : Book) (xs : List Dynamic.Event) (prior : Hit)
    (bad : (execute lim dir k p s).1 = .fail d b xs)
    (seen : prior ∈ (execute lim dir k p s).2) :
    let t := resumeAt s (execute lim dir k p s)
    t.staged.effects.1 = s.staged.effects.1 ∧ t.staged.facts = s.staged.facts ∧
    t.staged.children = s.staged.children ∧ t.pos = s.pos ∧ t.book = b ∧
    fresh (entry t).book prior = [] ∧
    (pay (entry t).book prior).book.current .steps = b.current .steps + prior.work := by
  dsimp only [resumeAt]
  rw [bad]
  refine ⟨rfl,rfl,rfl,rfl,rfl,?_,rfl⟩
  apply List.eq_nil_iff_forall_not_mem.mpr
  intro j hj
  obtain ⟨span,absent⟩ := (fresh_exact _ prior prior.dir j).mp ⟨rfl,hj⟩
  change (Coverage.finish (entry s).book (execute lim dir k p s).2).seen prior.dir j = false at absent
  rw [(remembered _ _ _ _).mpr (.inr ⟨prior,seen,span⟩)] at absent
  contradiction

end CallSeen
