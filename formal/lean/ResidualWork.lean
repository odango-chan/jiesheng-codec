import Invocation

namespace ResidualWork
open Budget Located Worklist Prefixes

/- DC-P5. A prerequisite actually runs before its consumer.
   The right side observes the updated store. Test and reference
   operations are atoms. A fork is routing on their saved result.
   Arbitrary finite nested iterations include zero-width bodies. -/
variable {S D : Type}

inductive Node (S D : Type) where
  | atom (prepare : S → Except D Tick) (effect : S → Except D S)
  | waitFor (producer consumer : Node S D)
  | route (saved : S → Bool) (yes no : Node S D)
  | repeatN (count : Nat) (body : Node S D)

abbrev K (S D : Type) := S → Plan S D

def many (body : K S D → K S D) : Nat → K S D → K S D
  | 0,k => k
  | n+1,k => body (many body n k)

def expand : Node S D → K S D → K S D
  | .atom check applyEffect,k,s =>
    match check s with
    | .error d => .done (.error d)
    | .ok e => .action e fun _ =>
      match applyEffect s with
      | .error d => .done (.error d)
      | .ok u => k u
  | .waitFor a b,k,s => expand a (expand b k) s
  | .route branch a b,k,s => if branch s then expand a k s else expand b k s
  | .repeatN n a,k,s => many (expand a) n k s

def plan : List (Node S D) → K S D
  | [],s => .done (.ok s)
  | a :: rest,s => expand a (plan rest) s

def height : Node S D → Nat
  | .atom .. => 0
  | .waitFor a b | .route _ a b => max (height a) (height b) + 1
  | .repeatN _ a => height a + 1

def rank (x : Node S D) : Rank :=
  ⟨height x,match x with | .repeatN n _ => n | _ => 0,0⟩

structure Config (S D : Type) where
  store : S
  budget : Book
  todo : List (Node S D)

abbrev Result (S D : Type) := Book × Exit S D
abbrev Action (S D : Type) := Lifting.Action (Config S D) Tick (Result S D)

def step (lim : Vector) (c : Config S D) : Action S D :=
  match c.todo with
  | [] => .stop [] (c.budget,.done (.ok c.store))
  | .atom pre effect :: rest =>
    match pre c.store with
    | .error d => .stop [] (c.budget,.done (.error d))
    | .ok e =>
      let b := release c.budget e.cost
      match scan lim b e.cost.demand order with
      | some d => .stop [] (b,.refused e.whereAt d)
      | none =>
        let t := commit b e.cost.demand
        match effect c.store with
        | .error d => .stop [e] (t,.done (.error d))
        | .ok u => .next [e] ⟨u,t,rest⟩
  | .waitFor a b :: rest => .next [] {c with todo := a :: b :: rest}
  | .route branch a b :: rest => .next [] {c with todo := (if branch c.store then a else b) :: rest}
  | .repeatN 0 _ :: rest => .next [] {c with todo := rest}
  | .repeatN (n+1) a :: rest => .next [] {c with todo := a :: .repeatN n a :: rest}

def work (c : Config S D) := c.todo.map rank

theorem decreases (lim : Vector) (c u : Config S D) (xs : List Tick)
    (h : step lim c = .next xs u) : Pop (work u) (work c) := by
  obtain ⟨s,b,todo⟩ := c
  cases todo with
  | nil => simp [step] at h
  | cons x rest =>
    cases x with
    | atom check effect =>
      simp only [step] at h
      split at h
      · contradiction
      · split at h
        · contradiction
        · split at h
          · contradiction
          · obtain ⟨rfl,rfl⟩ := Lifting.Action.next.inj h
            exact Pop.replace (front := []) (rest := rest.map rank) (by simp)
    | waitFor a z =>
      obtain ⟨rfl,rfl⟩ := Lifting.Action.next.inj h
      apply Pop.replace (front := [rank a,rank z]) (rest := rest.map rank)
      simp [Less,rank,height] <;> omega
    | route branch a z =>
      obtain ⟨rfl,rfl⟩ := Lifting.Action.next.inj h
      apply Pop.replace (front := [rank (if branch s then a else z)]) (rest := rest.map rank)
      cases test : branch s <;> simp [Less,rank,height] <;> omega
    | repeatN n a =>
      cases n with
      | zero =>
        obtain ⟨rfl,rfl⟩ := Lifting.Action.next.inj h
        exact Pop.replace (front := []) (rest := rest.map rank) (by simp)
      | succ n =>
        obtain ⟨rfl,rfl⟩ := Lifting.Action.next.inj h
        apply Pop.replace (front := [rank a,rank (.repeatN n a)]) (rest := rest.map rank)
        simp [Less,rank,height]

def paid (lim : Vector) : Book → Plan S D → List Tick
  | _,.done _ => []
  | b,.action e k =>
    match scan lim (release b e.cost) e.cost.demand order with
    | some _ => []
    | none => e :: paid lim (next b e.cost) (k ())

def expected (lim : Vector) (c : Config S D) :=
  let ref := plan c.todo c.store
  (paid lim c.budget ref,Located.run lim c.budget ref)

def resume (lim : Vector) : Action S D → List Tick × Result S D
  | .stop xs out => (xs,out)
  | .next xs c => (xs ++ (expected lim c).1,(expected lim c).2)

theorem checkpoint (lim : Vector) (c : Config S D) :
    resume lim (step lim c) = expected lim c := by
  obtain ⟨s,b,todo⟩ := c
  cases todo with
  | nil => rfl
  | cons x rest =>
    cases x with
    | waitFor => rfl
    | repeatN n a => cases n <;> rfl
    | route branch a z => cases test : branch s <;> simp [step,resume,expected,plan,expand,test]
    | atom check effect =>
      cases h : check s with
      | error => simp [step,h,resume,expected,plan,expand,paid,Located.run]
      | ok e =>
        cases grant : scan lim (release b e.cost) e.cost.demand order <;>
          cases out : effect s <;>
          simp [step,h,grant,out,resume,expected,plan,expand,paid,Located.run,Prefixes.next]

inductive Executes (lim : Vector) :
    Config S D → List Tick → Result S D → Prop where
  | stop {c xs ret} : step lim c = .stop xs ret → Executes lim c xs ret
  | take {c xs u ys ret} : step lim c = .next xs u → Executes lim u ys ret →
      Executes lim c (xs ++ ys) ret

theorem realizes (lim : Vector) (c : Config S D) :
    Executes lim c (expected lim c).1 (expected lim c).2 := by
  have wf := InvImage.wf (work (S := S) (D := D)) Worklist.terminating
  induction c using wf.induction with
  | h c ih =>
    have link := checkpoint lim c
    cases act : step lim c with
    | stop xs result =>
      rw [act] at link
      rw [← link]
      exact .stop act
    | next xs u =>
      rw [act] at link
      rw [← link]
      exact .take act (ih u (decreases _ _ _ _ act))

theorem complete (lim : Vector) (c : Config S D) (xs : List Tick) (out : Result S D) :
    Executes lim c xs out ↔ (xs,out) = expected lim c := by
  constructor
  · intro h
    induction h with
    | @stop c xs out halt =>
      rw [← checkpoint,halt]
      rfl
    | @take c xs u ys out advance _ ih =>
      rw [← checkpoint,advance,resume,← ih]
  · intro h
    have done := realizes lim c
    rw [← h] at done
    exact done

theorem refusal (lim : Vector) (c : Config S D) (t : Book)
    (i : Site) (d : Dim) :
    (∃ xs, Executes lim c xs (t,.refused i d)) ↔
      Cut lim c.budget t i d (trace (plan c.todo c.store)).1 := by
  rw [← Located.denied]
  simp only [complete,expected,Prod.mk.injEq]
  exact ⟨fun ⟨_,_,h⟩ => h.symm,fun h => ⟨_,rfl,h.symm⟩⟩

theorem no_reset (lim : Vector) (c : Config S D) :
    ¬ ∃ path : Nat → Config S D, path 0 = c ∧
      ∀ n, ∃ xs, step lim (path n) = .next xs (path (n+1)) := by
  have wf := InvImage.wf (work (S := S) (D := D)) Worklist.terminating
  induction c using wf.induction with
  | h c ih =>
    rintro ⟨path,eq,go⟩
    obtain ⟨xs,nextStep⟩ := go 0
    rw [eq] at nextStep
    exact ih _ (decreases _ _ _ _ nextStep) ⟨fun i => path (i+1),rfl,fun i => go (i+1)⟩

theorem restore (lim : Vector) (c : Config S D) (xs : List Tick) (t : Book)
    (i : Site) (d : Dim)
    (legal : Spend.Path initial ((trace (plan c.todo c.store)).1.map Tick.cost))
    (base : Metered.under lim c.budget) (fail : Executes lim c xs (t,.refused i d)) :
    Checkpoint.publicExit c.store c.budget (expected lim c).2 =
      (c.store,Checkpoint.restore c.budget t,.error (.exhausted i d)) ∧
    Metered.usage (Checkpoint.restore c.budget t) = Metered.usage t := by
  have h := congrArg Prod.snd ((complete _ _ _ _).mp fail).symm
  have g := Checkpoint.guarded _ _ _ legal base
  change Located.run lim c.budget (plan c.todo c.store) = (t,.refused i d) at h
  rw [h] at g
  obtain ⟨_,_,_,_,_,_,usage⟩ := Checkpoint.clean _ _ _ g.1 g.2
  rw [expected]
  dsimp only
  rw [h]
  exact ⟨rfl,usage⟩

end ResidualWork
