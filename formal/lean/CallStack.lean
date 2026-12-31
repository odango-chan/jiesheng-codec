import Escrow

namespace CallStack
open Sequences Budget Transaction Nesting

/- A3-004 §§4.4.2, 4.9. Work on the admitted occurrence tree after
   directional selection. A ceiling can be tighter than the parent.
   Its owner handles exactness. Children may return short of a ceiling.
   Path order is outer to inner. Refusal before entry belongs to the
   caller. After entry no caller can relabel the child's failure. -/
structure Diagnostic where
  cause : Dynamic.Fault
  message : Nat
  path : List (Nat × Nat)

variable {V W : Type}

abbrev Reply (V W : Type) := Result (Edges.Frame V W) Book Diagnostic Dynamic.Event
abbrev Raw (V W : Type) := Result (Edges.Frame V W) Book Dynamic.Fault Dynamic.Event
abbrev Action (V W : Type) := Op (Edges.Frame V W) Diagnostic Dynamic.Event

def freeze (s : Cursor V W) (d : Dynamic.Fault) : Diagnostic :=
  ⟨d,s.staged.message,s.staged.path.reverse⟩

def stamp (s : Cursor V W) : Raw V W → Reply V W
  | .ok t xs => .ok t xs
  | .fail d b xs => .fail (freeze s d) b xs

def forget : Reply V W → Raw V W
  | .ok t xs => .ok t xs
  | .fail d b xs => .fail d.cause b xs

def erase (f : Action V W) : Nesting.Task V W := fun s => forget (f s)

def call (lim : Vector) (site : Edges.Site) (q : Nat) (seed : V)
    (child : Action V W) : Action V W := fun s =>
  if s.pos ≤ q ∧ q ≤ s.cap then
    match scan lim s.book demand order with
    | some d => .fail (freeze s (.denied s.pos d)) s.book []
    | none => Edges.call site q seed popBook child (paid s)
  else .fail (freeze s (.invalidBoundary s.pos)) s.book []

structure Leaf (V W : Type) where
  step : Nesting.Task V W
  owned : Owned step
  localScope : ∀ s t xs, step s = .ok t xs →
    t.staged.message = s.staged.message ∧ t.staged.path = s.staged.path

inductive Tree (V W : Type) where
  | atom (l : Leaf V W)
  | pair (a b : Tree V W)
  | edge (site : Edges.Site) (q : Nat) (seed : V) (child : Tree V W)

def exec (lim : Vector) : Tree V W → Action V W
  | .atom l => fun s => stamp s (l.step s)
  | .pair a b => fun s => Sequences.bind (exec lim a s) (exec lim b)
  | .edge site q seed child => call lim site q seed (exec lim child)

theorem erase_pair (a b : Action V W) :
    erase (fun s => Sequences.bind (a s) b) = run [erase a,erase b] := by
  funext s
  cases h : a s with
  | fail => simp [erase,run,h,Sequences.bind,forget]
  | ok t xs => cases k : b t <;> simp [erase,run,h,k,Sequences.bind,forget,prepend]

theorem erase_call (lim : Vector) (site : Edges.Site) (q : Nat) (seed : V)
    (child : Action V W) :
    erase (call lim site q seed child) = Nesting.invoke lim site q seed (erase child) := by
  funext s
  unfold erase call Nesting.invoke
  split
  · cases scan lim s.book demand order with
    | some => rfl
    | none =>
      simp only [Edges.call]
      cases child (Edges.enter site q seed (paid s)) <;> rfl
  · rfl

theorem owned (lim : Vector) (p : Tree V W) : Owned (erase (exec lim p)) := by
  induction p with
  | atom l =>
    have h : erase (exec lim (.atom l)) = l.step := by
      funext s
      simp only [exec,erase]
      cases l.step s <;> rfl
    rw [h]
    exact l.owned
  | pair a b ha hb =>
    rw [exec,erase_pair]
    apply owned_sequence
    intro f h
    rcases List.mem_cons.mp h with rfl | rest
    · exact ha
    · obtain rfl := List.mem_singleton.mp rest
      exact hb
  | edge site q seed child hc =>
    rw [exec,erase_call]
    exact owned_call _ _ _ _ _ hc

theorem account (lim : Vector) (p : Tree V W) (s : Cursor V W) :
    let out := spent (exec lim p s)
    Keeps s.book out ∧ out.current .depth = s.book.current .depth ∧ Respects s.book out := by
  obtain ⟨⟨⟨_,hk⟩,hd⟩,hr⟩ := owned lim p
  have eq : spent (exec lim p s) = spent (erase (exec lim p) s) := by
    unfold erase
    cases exec lim p s <;> rfl
  dsimp only
  rw [eq]
  exact ⟨hk s,hd s,hr s⟩

theorem sound (lim : Vector) (p : Tree V W) : Sound (exec lim p) := by
  refine ⟨?_,fun s => (account lim p s).1⟩
  intro s t xs fit successEq
  exact (owned lim p).1.1.1 s t xs fit (by unfold erase; rw [successEq]; rfl)

theorem abort (lim : Vector) (p : Tree V W) (s : Cursor V W)
    (d : Diagnostic) (b : Book) (xs : List Dynamic.Event)
    (bad : exec lim p s = .fail d b xs) :
    publish (exec lim p s) = .error d ∧ unwind s (exec lim p s) = {s with book := b} ∧
    Keeps s.book b ∧ b.current .depth = s.book.current .depth ∧ Respects s.book b := by
  have h := account lim p s
  rw [bad] at h ⊢
  exact ⟨rfl,rfl,h⟩

def Returns (lim : Vector) : Tree V W → Cursor V W → Cursor V W → List Dynamic.Event → Prop
  | .atom l, s,t,xs => l.step s = .ok t xs
  | .pair a b, s,t,xs =>
    ∃ u ys zs, Returns lim a s u ys ∧ Returns lim b u t zs ∧ xs = ys ++ zs
  | .edge site q seed child, s,t,xs =>
    (s.pos ≤ q ∧ q ≤ s.cap) ∧ (∀ d, need s.book demand d ≤ lim d) ∧
    ∃ u, Returns lim child (Edges.enter site q seed (paid s)) u xs ∧
      t = ⟨u.pos,s.cap,Edges.restore site s.staged u.staged,popBook u.book⟩

theorem returns (lim : Vector) (p : Tree V W) (s t : Cursor V W) (xs : List Dynamic.Event) :
    exec lim p s = .ok t xs ↔ Returns lim p s t xs := by
  induction p generalizing s t xs with
  | atom l =>
    simp only [exec,Returns]
    cases l.step s <;> simp [stamp]
  | pair a b ha hb =>
    simp only [exec,bind_ok_iff,Returns,ha,hb]
  | edge site q seed child hc =>
    rw [exec,Returns,call,← grant]
    split
    · rename_i fit
      cases bill : scan lim s.book demand order with
      | some => simp
      | none => simp only [fit,true_and,Edges.call_ok,hc]; rfl
    · rename_i bad
      simp [bad]

theorem local_id (lim : Vector) (p : Tree V W) (s t : Cursor V W) (xs : List Dynamic.Event)
    (ok : Returns lim p s t xs) :
    t.staged.message = s.staged.message ∧ t.staged.path = s.staged.path := by
  induction p generalizing s t xs with
  | atom l => exact l.localScope s t xs ok
  | pair a b ha hb =>
    obtain ⟨u,ys,zs,h,k,_⟩ := ok
    exact ⟨(hb u t zs k).1.trans (ha s u ys h).1,(hb u t zs k).2.trans (ha s u ys h).2⟩
  | edge site q seed child _ =>
    obtain ⟨_,_,u,_,rfl⟩ := ok
    exact ⟨rfl,rfl⟩

theorem scope (lim : Vector) (site : Edges.Site) (q : Nat) (seed : V) (p : Tree V W)
    (s t : Cursor V W) (xs : List Dynamic.Event)
    (ok : exec lim (.edge site q seed p) s = .ok t xs) :
    let start := Edges.enter site q seed (paid s)
    (∀ i j, site.incoming i = some j → start.staged.facts i = s.staged.facts j) ∧
    (∀ i, site.incoming i = none → start.staged.facts i = none) ∧
    start.staged.children = [] ∧ start.staged.effects = s.staged.effects ∧
    ∃ u, Returns lim p start u xs ∧
      u.staged.message = site.message ∧
      u.staged.path.reverse = s.staged.path.reverse ++ [(site.field,site.occurrence)] ∧
      s.pos ≤ t.pos ∧ t.pos = u.pos ∧ t.pos ≤ q ∧ t.cap = s.cap ∧
      t.staged.message = s.staged.message ∧ t.staged.path = s.staged.path ∧
      t.staged.value = s.staged.value ∧ t.staged.effects = u.staged.effects ∧
      t.staged.children = (site.field,site.occurrence,site.message,u.staged.value) ::
        s.staged.children ∧
      (∀ i j, site.outgoing i = some j → t.staged.facts i = u.staged.facts j) ∧
      (∀ i, site.outgoing i = none → t.staged.facts i = s.staged.facts i) ∧
      Prefixes.Legal u.book leaveEvent ∧ t.book = popBook u.book := by
  obtain ⟨fit,_,u,h,rfl⟩ := (returns _ _ _ _ _).mp ok
  have successEq := (returns _ _ _ _ _).mpr h
  have bounds := (sound lim p).1 _ _ _ fit.1 successEq
  have dep := (account lim p (Edges.enter site q seed (paid s))).2.1
  rw [successEq] at dep
  obtain ⟨msg,path⟩ := local_id _ _ _ _ _ h
  exact ⟨fun i j => Edges.import_slot _ _ i j _ _,
    fun i hi => (Edges.fresh _ _ i _ _ hi).1,rfl,rfl,u,h,msg,
    (congrArg List.reverse path).trans (logical_path (paid s) site q seed),
    bounds.1,rfl,Nat.le_trans bounds.2.1 (Nat.le_of_eq bounds.2.2),rfl,
    rfl,rfl,rfl,rfl,rfl,fun i j => Edges.export_slot _ _ _ i j,
    fun i hi => (Edges.parent_frame _ _ _ i hi).1,(balanced s.book u.book dep).1,rfl⟩

/- A failure derivation contains just the visited prefix, ending at
   one failed local action or one pre-entry check. There is no rule
   that replaces the original fault by an enclosing failure. -/
def Fails (lim : Vector) : Tree V W → Cursor V W → Diagnostic → Book → List Dynamic.Event → Prop
  | .atom l, s,d,b,xs => ∃ cause, l.step s = .fail cause b xs ∧ d = freeze s cause
  | .pair a c, s,d,b,xs =>
    Fails lim a s d b xs ∨
    ∃ u ys zs, Returns lim a s u ys ∧ Fails lim c u d b zs ∧ xs = ys ++ zs
  | .edge site q seed child, s,d,b,xs =>
    if s.pos ≤ q ∧ q ≤ s.cap then
      match scan lim s.book demand order with
      | some dim => d = freeze s (.denied s.pos dim) ∧ b = s.book ∧ xs = []
      | none => ∃ inner, Fails lim child (Edges.enter site q seed (paid s)) d inner xs ∧
          b = popBook inner
    else d = freeze s (.invalidBoundary s.pos) ∧ b = s.book ∧ xs = []

theorem bind_bad (r : Reply V W) (f : Action V W)
    (d : Diagnostic) (b : Book) (xs : List Dynamic.Event) :
    Sequences.bind r f = .fail d b xs ↔
    r = .fail d b xs ∨ ∃ u ys zs, r = .ok u ys ∧ f u = .fail d b zs ∧ xs = ys ++ zs := by
  cases r with
  | fail => simp [Sequences.bind]
  | ok t ys =>
    constructor
    · cases h : f t with
      | ok => simp [Sequences.bind,prepend,h]
      | fail e c zs =>
        intro bad
        simp only [Sequences.bind,prepend,h,Result.fail.injEq] at bad
        obtain ⟨rfl,rfl,rfl⟩ := bad
        exact .inr ⟨t,ys,zs,rfl,h,rfl⟩
    · rintro (bad | ⟨u,us,zs,eq,h,rfl⟩)
      · contradiction
      · obtain ⟨rfl,rfl⟩ := Result.ok.inj eq
        simp [Sequences.bind,h,prepend]

theorem fails (lim : Vector) (p : Tree V W) (s : Cursor V W)
    (d : Diagnostic) (b : Book) (xs : List Dynamic.Event) :
    exec lim p s = .fail d b xs ↔ Fails lim p s d b xs := by
  induction p generalizing s b xs with
  | atom l =>
    simp only [exec,Fails]
    constructor
    · cases l.step s with
      | ok => simp [stamp]
      | fail e c zs =>
        intro bad
        obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
        exact ⟨e,rfl,rfl⟩
    · rintro ⟨cause,h,rfl⟩
      rw [h]
      rfl
  | pair a c ha hc =>
    simp only [exec,bind_bad,Fails,ha,hc,returns]
  | edge site q seed child hc =>
    rw [exec,Fails,call]
    split
    · cases scan lim s.book demand order with
      | some => simp [eq_comm]
      | none =>
        simp only [Edges.call,← hc]
        constructor
        · cases exec lim child (Edges.enter site q seed (paid s)) with
          | ok => simp
          | fail e c zs =>
            intro bad
            obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
            exact ⟨c,rfl,rfl⟩
        · rintro ⟨inner,h,rfl⟩
          rw [h]
    · simp [eq_comm]

theorem frozen (lim : Vector) (site : Edges.Site) (q : Nat) (seed : V)
    (p : Tree V W) (s : Cursor V W) (d : Diagnostic) (b : Book) (xs : List Dynamic.Event)
    (fit : s.pos ≤ q ∧ q ≤ s.cap) (bill : scan lim s.book demand order = none)
    (bad : exec lim p (Edges.enter site q seed (paid s)) = .fail d b xs) :
    let result := exec lim (.edge site q seed p) s
    result = .fail d (popBook b) xs ∧ publish result = .error d ∧
    unwind s result = {s with book := popBook b} ∧
    Prefixes.Legal b leaveEvent ∧ (popBook b).held = b.held ∧
    (popBook b).high = b.high ∧ (popBook b).current .depth = s.book.current .depth := by
  have dep := (account lim p (Edges.enter site q seed (paid s))).2.1
  rw [bad] at dep
  obtain ⟨legal,depth,holds,hi,_⟩ := balanced s.book b dep
  dsimp only
  rw [exec,call,if_pos fit,bill]
  simp only [Edges.call,bad]
  exact ⟨True.intro,rfl,rfl,legal,holds,hi,depth⟩

end CallStack
