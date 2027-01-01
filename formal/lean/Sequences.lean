import Regions

namespace Sequences

/- A3-COMMON-004. Fix one direction and one stream of external responses.
   V carries reversible values, bindings, indices, retained data and wire
   ownership. Q carries irreversible accounting. D is the frozen diagnostic
   including path. E labels ordered evidence, including refused actions.
   An action's log is relative to its entry, with absolute coordinates. -/
structure State (V Q : Type) where
  pos : Nat
  cap : Nat
  staged : V
  book : Q

inductive Result (V Q D E : Type) where
  | ok (last : State V Q) (events : List E)
  | fail (fault : D) (book : Q) (events : List E)

abbrev Step (V Q D E : Type) := State V Q → Result V Q D E

variable {V Q D E : Type}

def prepend (xs : List E) : Result V Q D E → Result V Q D E
  | .ok t ys => .ok t (xs ++ ys)
  | .fail d b ys => .fail d b (xs ++ ys)

/- Generalize the fail-closed bind and traversal from NAS #152,
   e87ce8adf53550152b2f3858e69aecd599a373fd,
   formal/lean/ErrorPropagationProof.lean, blob
   7979352bac890de6015009460cfbc09d31548aa6. Keep the actual state
   and ledger at each step. Preserve the entire first failure prefix. -/
def bind (r : Result V Q D E) (next : Step V Q D E) : Result V Q D E :=
  match r with
  | .ok t xs => prepend xs (next t)
  | .fail d b xs => .fail d b xs

theorem bind_assoc (r : Result V Q D E) (f g : Step V Q D E) :
    bind (bind r f) g = bind r (fun t => bind (f t) g) := by
  cases r with
  | fail => rfl
  | ok t xs =>
    cases h : f t with
    | fail => simp [bind, h, prepend]
    | ok u ys =>
      cases k : g u <;> simp [bind, h, k, prepend, List.append_assoc]

def run : List (Step V Q D E) → Step V Q D E
  | [], s => .ok s []
  | f :: fs, s => bind (f s) (run fs)

theorem run_append (fs gs : List (Step V Q D E)) (s : State V Q) :
    run (fs ++ gs) s = bind (run fs s) (run gs) := by
  induction fs generalizing s with
  | nil => cases h : run gs s <;> simp [run, bind, prepend, h]
  | cons f fs ih =>
    rw [List.cons_append, run, run, bind_assoc]
    exact congrArg (bind (f s)) (funext ih)

theorem bind_ok_iff (r : Result V Q D E) (f : Step V Q D E) (t : State V Q)
    (zs : List E) :
    bind r f = .ok t zs ↔
      ∃ u xs ys, r = .ok u xs ∧ f u = .ok t ys ∧ zs = xs ++ ys := by
  constructor
  · cases r with
    | fail => simp [bind]
    | ok u xs =>
      cases h : f u with
      | fail => simp [bind, h, prepend]
      | ok v ys =>
        intro ok
        simp only [bind, h, prepend, Result.ok.injEq] at ok
        obtain ⟨rfl,rfl⟩ := ok
        exact ⟨u,xs,ys,rfl,h,rfl⟩
  · rintro ⟨u,xs,ys,rfl,h,rfl⟩
    simp [bind,h,prepend]

/- Declarative factorization of a successful schedule. All intermediate
   states, including the environments of empty and inactive children,
   must match. No independent restart at a guessed cursor is possible. -/
def Path : List (Step V Q D E) → State V Q → State V Q → List E → Prop
  | [], s, t, zs => s = t ∧ zs = []
  | f :: fs, s, t, zs =>
    ∃ u xs ys, f s = .ok u xs ∧ Path fs u t ys ∧ zs = xs ++ ys

theorem run_ok_iff (fs : List (Step V Q D E)) (s t : State V Q) (zs : List E) :
    run fs s = .ok t zs ↔ Path fs s t zs := by
  induction fs generalizing s zs with
  | nil => simp [run, Path, eq_comm]
  | cons f fs ih => simp only [run, bind_ok_iff, Path, ih]

theorem first_failure (fs : List (Step V Q D E)) (s : State V Q)
    (d : D) (b : Q) (zs : List E) :
    run fs s = .fail d b zs ↔
      ∃ left f right u xs ys,
        fs = left ++ (f :: right) ∧ Path left s u xs ∧
        f u = .fail d b ys ∧ zs = xs ++ ys := by
  constructor
  · induction fs generalizing s zs with
    | nil => simp [run]
    | cons f fs ih =>
      cases h : f s with
      | fail c q xs =>
        intro bad
        simp only [run, h, bind, Result.fail.injEq] at bad
        obtain ⟨h1,h2,h3⟩ := bad
        subst d
        subst b
        subst zs
        exact ⟨[],f,fs,s,[],xs,rfl,⟨rfl,rfl⟩,h,rfl⟩
      | ok t xs =>
        intro bad
        cases k : run fs t with
        | ok => simp [run, h, bind, k, prepend] at bad
        | fail c q ys =>
          simp only [run, h, bind, k, prepend, Result.fail.injEq] at bad
          obtain ⟨h1,h2,h3⟩ := bad
          subst d
          subst b
          subst zs
          obtain ⟨left,g,right,u,as',bs,e,p,fail,join⟩ := ih t ys k
          refine ⟨f :: left,g,right,u,xs ++ as',bs,?_,?_,fail,?_⟩
          · rw [e, List.cons_append]
          · exact ⟨t,xs,as',h,p,rfl⟩
          · rw [join, List.append_assoc]
  · rintro ⟨left,f,right,u,xs,ys,rfl,path,bad,rfl⟩
    rw [run_append, (run_ok_iff _ _ _ _).mpr path]
    simp [bind, run, bad, prepend]

theorem first_failure_prefix_unique (fs : List (Step V Q D E)) {s : State V Q}
    {left left' : List (Step V Q D E)} {f f' : Step V Q D E}
    {right right' : List (Step V Q D E)} {u u' : State V Q}
    {xs xs' : List E} {ys ys' : List E} {d : D} {b : Q}
    (eq : fs = left ++ (f :: right)) (eq' : fs = left' ++ (f' :: right'))
    (path : Path left s u xs) (path' : Path left' s u' xs')
    (fail : f u = .fail d b ys) (fail' : f' u' = .fail d b ys') :
    left = left' ∧ f = f' ∧ right = right' ∧ u = u' ∧ xs = xs' ∧ ys = ys' := by
  revert fs
  induction left generalizing left' s u u' xs xs' with
  | nil =>
    intro fs eq eq'
    obtain ⟨rfl,rfl⟩ := path
    cases left' with
    | nil =>
      obtain ⟨rfl,rfl⟩ := path'
      have hfs : f :: right = f' :: right' := by simpa using eq.symm.trans eq'
      obtain ⟨rfl,rfl⟩ := List.cons.inj hfs
      have hy : ys = ys' := by
        have := fail.symm.trans fail'
        exact (Result.fail.inj this).2.2
      exact ⟨rfl,rfl,rfl,rfl,rfl,hy⟩
    | cons a as =>
      have hfs : f :: right = a :: (as ++ (f' :: right')) := by
        simpa using eq.symm.trans eq'
      obtain ⟨rfl,_⟩ := List.cons.inj hfs
      obtain ⟨t,ts,rest,hok,hpath,rfl⟩ := path'
      rw [fail] at hok
      contradiction
  | cons a as ih =>
    intro fs eq eq'
    obtain ⟨t,ts,rest,hok,hpath,rfl⟩ := path
    cases left' with
    | nil =>
      have hfs : a :: (as ++ (f :: right)) = f' :: right' := by
        simpa using eq.symm.trans eq'
      obtain ⟨rfl,_⟩ := List.cons.inj hfs
      obtain ⟨rfl,rfl⟩ := path'
      rw [hok] at fail'
      contradiction
    | cons a' as' =>
      have hfs : a :: (as ++ (f :: right)) = a' :: (as' ++ (f' :: right')) := by
        simpa using eq.symm.trans eq'
      obtain ⟨rfl,hrest⟩ := List.cons.inj hfs
      obtain ⟨t',ts',rest',hok',hpath',rfl⟩ := path'
      have same := hok.symm.trans hok'
      obtain ⟨rfl,rfl⟩ := Result.ok.inj same
      obtain ⟨hl,hf,hr,hu,hxs,hys⟩ :=
        ih hpath hpath' fail fail' (as ++ f :: right) rfl hrest
      exact ⟨congrArg (List.cons a) hl,hf,hr,hu,by rw [hxs],hys⟩

theorem first_failure_unique (fs : List (Step V Q D E)) (s : State V Q)
    (d : D) (b : Q) (zs : List E) (bad : run fs s = .fail d b zs) :
    ∃ left f right u xs ys,
      fs = left ++ (f :: right) ∧ Path left s u xs ∧
      f u = .fail d b ys ∧ zs = xs ++ ys ∧
      ∀ left' f' right' u' xs' ys',
        fs = left' ++ (f' :: right') → Path left' s u' xs' →
        f' u' = .fail d b ys' → zs = xs' ++ ys' →
        left' = left ∧ f' = f ∧ right' = right ∧
        u' = u ∧ xs' = xs ∧ ys' = ys := by
  obtain ⟨left,f,right,u,xs,ys,eq,path,fail,join⟩ :=
    (first_failure fs s d b zs).mp bad
  refine ⟨left,f,right,u,xs,ys,eq,path,fail,join,?_⟩
  intro left' f' right' u' xs' ys' eq' path' fail' _
  obtain ⟨hl,hf,hr,hu,hxs,hys⟩ := first_failure_prefix_unique fs
    (s := s) (left := left) (left' := left')
    (f := f) (f' := f') (right := right) (right' := right')
    (u := u) (u' := u') (xs := xs) (xs' := xs')
    (ys := ys) (ys' := ys') (d := d) (b := b)
    eq eq' path path' fail fail'
  exact ⟨hl.symm,hf.symm,hr.symm,hu.symm,hxs.symm,hys.symm⟩

/- A bounded transfer may bind new facts and spend budget. Require local
   preservation only at legal entries, in the direction under study. -/
def Bounded (f : Step V Q D E) : Prop :=
  ∀ (s t : State V Q) xs, s.pos ≤ s.cap → f s = .ok t xs →
    s.pos ≤ t.pos ∧ t.pos ≤ t.cap ∧ t.cap = s.cap

theorem sequence_bounded (fs : List (Step V Q D E))
    (localStep : ∀ f ∈ fs, Bounded f) : Bounded (run fs) := by
  intro s t zs hp ok
  induction fs generalizing s zs with
  | nil =>
    obtain ⟨rfl,_⟩ := (run_ok_iff _ _ _ _).mp ok
    exact ⟨Nat.le_refl _,hp,rfl⟩
  | cons f fs ih =>
    obtain ⟨u,xs,ys,h,k,_⟩ := (bind_ok_iff (f s) (run fs) t zs).mp ok
    obtain ⟨hu,hc,he⟩ := localStep f (by simp) s u xs hp h
    obtain ⟨ht,hb,hr⟩ := ih (fun g hg => localStep g (List.mem_cons_of_mem f hg)) u ys hc k
    exact ⟨Nat.le_trans hu ht,hb,hr.trans he⟩

/- The tail succeeds before exit checks run. A returned remainder stays
   in the parent's custody. Only an explicit child may consume one here.
   Entry and transition charges belong in the scheduled actions. -/
inductive Tail (V Q D E : Type) where
  | exactEnd
  | giveBack
  | explicitChild (child : Step V Q D E)

def requireEnd (trailing : State V Q → D) : Step V Q D E := fun s =>
  if s.pos = s.cap then .ok s [] else .fail (trailing s) s.book []

def finish (trailing : State V Q → D) : Tail V Q D E → Step V Q D E
  | .exactEnd => requireEnd trailing
  | .giveBack => fun s => .ok s []
  | .explicitChild child => fun s => bind (child s) (requireEnd trailing)

theorem exact_tail (trailing : State V Q → D) (s t : State V Q) (zs : List E) :
    finish trailing .exactEnd s = .ok t zs ↔
      s.pos = s.cap ∧ t = s ∧ zs = [] := by
  simp only [finish, requireEnd]
  by_cases h : s.pos = s.cap
  · simp [h, eq_comm]
  · simp [h]

theorem explicit_tail (trailing : State V Q → D) (child : Step V Q D E)
    (s t : State V Q) (zs : List E) :
    finish trailing (.explicitChild child) s = .ok t zs ↔
      child s = .ok t zs ∧ t.pos = t.cap := by
  constructor
  · intro ok
    obtain ⟨u,xs,ys,h,k,join⟩ :=
      (bind_ok_iff (child s) (requireEnd trailing) t zs).mp ok
    obtain ⟨he,ht,hy⟩ := (exact_tail trailing u t ys).mp k
    subst t
    subst ys
    rw [join, List.append_nil]
    exact ⟨h,he⟩
  · rintro ⟨h,he⟩
    simp [finish,h,bind,requireEnd,he,prepend]

def scope (body : List (Step V Q D E)) (tail : Tail V Q D E)
    (trailing : State V Q → D) (checks : List (Step V Q D E)) : Step V Q D E :=
  run (body ++ (finish trailing tail :: checks))

theorem scope_ok (body : List (Step V Q D E)) (tail : Tail V Q D E)
    (trailing : State V Q → D) (checks : List (Step V Q D E))
    (s t : State V Q) (zs : List E) :
    scope body tail trailing checks s = .ok t zs ↔
      ∃ u xs ys, Path body s u xs ∧
        (∃ v as' bs, finish trailing tail u = .ok v as' ∧
          Path checks v t bs ∧ ys = as' ++ bs) ∧ zs = xs ++ ys := by
  simp only [scope, run_append, bind_ok_iff, run_ok_iff, Path]

theorem scope_failed_tail (body : List (Step V Q D E)) (tail : Tail V Q D E)
    (trailing : State V Q → D) (checks : List (Step V Q D E))
    (s t : State V Q) (d : D) (b : Q) (xs ys : List E)
    (ok : run body s = .ok t xs) (bad : finish trailing tail t = .fail d b ys) :
    scope body tail trailing checks s = .fail d b (xs ++ ys) := by
  rw [scope, run_append, ok]
  simp [bind, run, bad, prepend]

/- Unwind is private. No state component is published on failure. -/
def unwind (checkpoint : State V Q) : Result V Q D E → State V Q
  | .ok t _ => t
  | .fail _ b _ => {checkpoint with book := b}

theorem rollback (left right : List (Step V Q D E)) (f : Step V Q D E)
    (s u : State V Q) (d : D) (b : Q) (xs ys : List E)
    (path : Path left s u xs) (bad : f u = .fail d b ys) :
    let r := run (left ++ (f :: right)) s
    r = .fail d b (xs ++ ys) ∧ unwind s r = {s with book := b} := by
  have h := (first_failure (left ++ (f :: right)) s d b (xs ++ ys)).mpr
    ⟨left,f,right,u,xs,ys,rfl,path,bad,rfl⟩
  exact ⟨h,by simp [h,unwind]⟩

/- A concrete empty product still runs its checks. A staged change and
   both debits survive in the evidence. Only the debits survive unwind. -/
def stage : Step Nat Nat Nat Nat := fun s =>
  .ok {s with pos := s.pos + 1, staged := 9, book := s.book + 1} [1]

def deny : Step Nat Nat Nat Nat := fun s => .fail 7 (s.book + 1) [2]

theorem scope_controls :
    let s : State Nat Nat := ⟨0,1,0,0⟩
    let trail := fun (_ : State Nat Nat) => 8
    scope [] .exactEnd trail [deny] s = .fail 8 0 [] ∧
    scope [] .giveBack trail [deny] s = .fail 7 1 [2] ∧
    scope [stage] .exactEnd trail [deny,stage] s = .fail 7 2 [1,2] ∧
    unwind s (scope [stage] .exactEnd trail [deny] s) = {s with book := 2} := by
  exact ⟨rfl,rfl,rfl,rfl⟩

end Sequences
