import ExitTests

namespace CheckPlans
open ExitInputs Vocabulary

/- A2-COMMON-001/003. Compile each CHECK in each applicable
   direction, retaining its source rule. Key widths are the columns
   of the resolved repeated occurrence, supplied by its binding.
   They cannot be inferred by picking a column from a tuple. -/
structure Context where
  atExit : ExitTests.Context
  columns : Nat → List Nat

inductive Binding where
  | test (f : ExitTests.Formula)
  | exclusive (xs : List Operands.Binding)
  | ordered (kind : KindOf) (slot width a b : Nat) (projection : Projection)

def nonTest (c : Context) : Bound → Option Binding
  | .predicates _ => none
  | .exclusive xs => some (.exclusive xs)
  | .ordered k i a b p =>
    match c.columns i with
    | [w] => if 1 ≤ w ∧ w ≤ 64 then some (.ordered k i w a b p) else none
    | _ => none

theorem key_exact (c : Context) (k : KindOf) (i a b w : Nat) (p : Projection) :
    nonTest c (.ordered k i a b p) = some (.ordered k i w a b p) ↔
    c.columns i = [w] ∧ 1 ≤ w ∧ w ≤ 64 := by
  constructor
  · intro h
    rw [nonTest] at h
    split at h
    · rename_i v hv
      split at h
      · rename_i ok
        have eq : v = w := by simpa using h
        subst w
        exact ⟨hv,ok⟩
      · contradiction
    · contradiction
  · rintro ⟨h,ok⟩
    simp [nonTest,h,ok.1,ok.2]

def compile (c : Context) (sending : Bool) (r : Rule) :=
  if r.kind.getD .test = .test then
    match r.tests,r.slots,r.left,r.right,r.physical with
    | [t],[],none,none,none => (ExitTests.analyzeTest c.atExit t).map Binding.test
    | _,_,_,_,_ => none
  else
    (ExitInputs.bind c.atExit.source c.atExit.depth sending r).bind (nonTest c)

theorem non_predicate (c : Context) (m : Bound) (f : ExitTests.Formula) :
    nonTest c m ≠ some (.test f) := by
  cases m with
  | predicates | exclusive => simp [nonTest]
  | ordered =>
    rw [nonTest]
    split
    · split <;> simp
    · simp

theorem test_shape (c : Context) (sending : Bool) (r : Rule) (f : ExitTests.Formula)
    (h : compile c sending r = some (.test f)) :
    r.kind.getD .test = .test ∧ r.slots = [] ∧ r.left = none ∧ r.right = none ∧
    r.physical = none ∧ ∃ t, r.tests = [t] ∧ ExitTests.analyzeTest c.atExit t = some f := by
  unfold compile at h
  split at h
  · rename_i kindOK
    split at h
    · rename_i t ht hs hl hr hp
      obtain ⟨x,hx,e⟩ := (Codebooks.mapped _ _ _).mp h
      have eq : x = f := by injection e
      subst x
      exact ⟨kindOK,hs,hl,hr,hp,t,ht,hx⟩
    · contradiction
  · obtain ⟨m,_,bad⟩ := Option.bind_eq_some_iff.mp h
    exact False.elim (non_predicate c m f bad)

variable {α β : Type}

def annotate (f : α → Option β) : List α → Option (List (α × β))
  | [] => some []
  | x :: xs => (f x).bind fun y => (annotate f xs).map (List.cons (x,y))

theorem aligned (f : α → Option β) (xs : List α) (ys : List (α × β)) :
    annotate f xs = some ys ↔ ys.map Prod.fst = xs ∧ ∀ p ∈ ys, f p.1 = some p.2 := by
  constructor
  · induction xs generalizing ys with
    | nil =>
      intro h
      have e : [] = ys := Option.some.inj h
      simp [← e]
    | cons x xs ih =>
      intro h
      rw [annotate] at h
      obtain ⟨y,hy,h⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨zs,hz,rfl⟩ := (Codebooks.mapped _ _ _).mp h
      obtain ⟨eq,ok⟩ := ih zs hz
      exact ⟨by rw [List.map_cons,eq],List.forall_mem_cons.mpr ⟨hy,ok⟩⟩
  · rintro ⟨rfl,h⟩
    induction ys with
    | nil => rfl
    | cons p ps ih =>
      obtain ⟨hp,ht⟩ := List.forall_mem_cons.mp h
      simp [annotate,hp,ih ht]

abbrev Plan := List (Rule × Binding)

def build (c : Context) (sending : Bool) (ts : List Tree) :=
  (forDirection sending ts).bind (annotate (compile c sending))

theorem plan_exact (c : Context) (sending : Bool) (ts : List Tree) (p : Plan) :
    build c sending ts = some p ↔
    ∃ rs, readAll ts = some rs ∧ (rs.map Rule.id).Nodup ∧
      p.map Prod.fst = rs.filter (fun r => runs r sending) ∧
      ∀ x ∈ p, compile c sending x.1 = some x.2 := by
  simp only [build,Option.bind_eq_some_iff,ordered_checks,aligned]
  constructor
  · rintro ⟨_,⟨rs,h,d,rfl⟩,eq,ok⟩
    exact ⟨rs,h,d,eq,ok⟩
  · rintro ⟨rs,h,d,eq,ok⟩
    exact ⟨_,⟨rs,h,d,rfl⟩,eq,ok⟩

theorem check_preserved {ε : Type} (c : Context) (sending : Bool) (ts : List Tree)
    (p : Plan) (h : build c sending ts = some p)
    (r : Rule) (f : ExitTests.Formula) (m : (r,.test f) ∈ p) (a : ExitTests.Facts ε) :
    ExitTests.run a true f = ExitTests.run a false f := by
  obtain ⟨_,_,_,_,ok⟩ := (plan_exact _ _ _ _).mp h
  obtain ⟨_,_,_,_,_,t,_,ht⟩ := test_shape c sending r f (ok _ m)
  exact (ExitTests.accepted _ a t f ht).2

theorem check_controls :
    let c : Context := ⟨ExitTests.sample,fun _ => [3]⟩
    let r : Rule := ⟨"z",none,some .adjacent,[],["items"],some 0,some 1,none⟩
    let test := ExitTests.bin 1 (.node [(3,.atom (.unsigned 0))]) ExitTests.countLeaf
    let x : Tree := .node [(1,.atom (.name "x")),(4,test)]
    let y : Tree := .node [(1,.atom (.name "y")),(2,.atom (.code 1))]
    (build c false [x,y]).isSome = true ∧
    (build c true [x,y]).isSome = false ∧
    (build c false [x,x]).isSome = false ∧
    (compile c true r).isSome = true ∧
    (compile {c with columns := fun _ => [3,3]} true r).isSome = false := by decide

end CheckPlans
