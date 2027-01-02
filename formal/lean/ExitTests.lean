import MatchInputs

namespace ExitTests
open Vocabulary Expressions MatchInputs

/- A2-COMMON-001/003, §4.3. Recover the comparison from an actual
   TEST_EXPR. Consume ordered ARGs regardless of the position of OP.
   This fragment admits ordinary Boolean expressions and positive
   MATCH caps compared to literal thresholds in either operand order,
   composed by short-circuit operators. Totality of the item predicate
   and equivalence of its visit streams are independent premises. -/
structure Context where
  schema : MatchPaths.Schema
  root : Nat
  source : Operands.Site
  depth : Nat

inductive HeadOf where
  | ordinary
  | compare (xs : List Child) (t : Threshold)
  | neg (x : Tree)
  | conj (x y : Tree)
  | disj (x y : Tree)
  | branch (x y z : Tree)

def patternOf : Head → List Tree → HeadOf
  | .op 0,[.node [(9,.node xs)],.node [(3,.atom (.unsigned m))]]
  | .op 0,[.node [(3,.atom (.unsigned m))],.node [(9,.node xs)]] => .compare xs (.equal m)
  | .op 1,[.node [(9,.node xs)],.node [(3,.atom (.unsigned m))]] => .compare xs (.below m)
  | .op 1,[.node [(3,.atom (.unsigned m))],.node [(9,.node xs)]] => .compare xs (.above m)
  | .op 2,[x,y] => .conj x y
  | .op 3,[x,y] => .disj x y
  | .op 4,[x] => .neg x
  | .op 10,[x,y,z] => .branch x y z
  | _,_ => .ordinary

def headOf : Tree → HeadOf
  | .node xs => patternOf (classify (xs.filter fun p => decide (p.1 ≠ 10))) (values xs 10)
  | _ => .ordinary

inductive Formula where
  | ordinary (t : Tree) (r : Result)
  | compare (xs : List Child) (t : Threshold) (m : Checked)
  | neg (x : Formula)
  | conj (x y : Formula)
  | disj (x y : Formula)
  | branch (x y z : Formula)

def valid (c : Context) : Formula → Prop
  | .ordinary t r => GuardRules.condition c.source c.depth [t] = some r
  | .compare xs t m => prepare c.schema c.root c.source c.depth t xs = some m
  | .neg x => valid c x
  | .conj x y | .disj x y => valid c x ∧ valid c y
  | .branch x y z => valid c x ∧ valid c y ∧ valid c z

def parse (c : Context) : Nat → Tree → Option Formula
  | 0,_ => none
  | n+1,t =>
    match headOf t with
    | .ordinary => (GuardRules.condition c.source c.depth [t]).map (.ordinary t)
    | .compare xs thr =>
      (prepare c.schema c.root c.source c.depth thr xs).map (.compare xs thr)
    | .neg x => (parse c n x).map .neg
    | .conj x y => (parse c n x).bind fun a => (parse c n y).map (.conj a)
    | .disj x y => (parse c n x).bind fun a => (parse c n y).map (.disj a)
    | .branch x y z => (parse c n x).bind fun a => (parse c n y).bind fun b =>
        (parse c n z).map (.branch a b)

theorem valid_parse (c : Context) (n : Nat) (t : Tree) (f : Formula)
    (h : parse c n t = some f) : valid c f := by
  induction n generalizing t f with
  | zero => simp [parse] at h
  | succ n ih =>
    rw [parse] at h
    cases e : headOf t <;> simp only [e] at h
    · obtain ⟨_,ok,rfl⟩ := (Codebooks.mapped _ _ _).mp h
      exact ok
    · obtain ⟨_,ok,rfl⟩ := (Codebooks.mapped _ _ _).mp h
      exact ok
    · obtain ⟨_,ok,rfl⟩ := (Codebooks.mapped _ _ _).mp h
      rw [valid]
      exact ih _ _ ok
    · simp only [Option.bind_eq_some_iff,Codebooks.mapped] at h
      obtain ⟨_,a,_,b,rfl⟩ := h
      exact ⟨ih _ _ a,ih _ _ b⟩
    · simp only [Option.bind_eq_some_iff,Codebooks.mapped] at h
      obtain ⟨_,a,_,b,rfl⟩ := h
      exact ⟨ih _ _ a,ih _ _ b⟩
    · simp only [Option.bind_eq_some_iff,Codebooks.mapped] at h
      obtain ⟨_,a,_,b,_,d,rfl⟩ := h
      exact ⟨ih _ _ a,ih _ _ b,ih _ _ d⟩

def analyzeTest (c : Context) (t : Tree) :=
  if check c.depth (.obj .expr) t then parse c c.depth t else none

def test : Threshold → Nat → Bool
  | .equal m,x => decide (x = m)
  | .below m,x => decide (x < m)
  | .above m,x => decide (m < x)

theorem reflects (t : Threshold) (x : Nat) : test t x = true ↔ holds x t := by
  cases t <;> simp [test,holds]

structure Facts (ε : Type) where
  ordinary : Tree → Result → Except ε Bool
  count : Checked → Except ε Nat

def run {ε : Type} (a : Facts ε) (capped : Bool) : Formula → Except ε Bool
  | .ordinary t r => a.ordinary t r
  | .compare _ t m => do
    let x ← a.count m
    return test t (if capped then min m.parameter.cap x else x)
  | .neg x => do return !(← run a capped x)
  | .conj x y => do if ← run a capped x then run a capped y else return false
  | .disj x y => do if ← run a capped x then return true else run a capped y
  | .branch x y z => do if ← run a capped x then run a capped y else run a capped z

theorem preserves {ε : Type} (c : Context) (a : Facts ε) (f : Formula)
    (h : valid c f) : run a true f = run a false f := by
  induction f with
  | ordinary => rfl
  | compare xs t m =>
    have ok : prepare c.schema c.root c.source c.depth t xs = some m := h
    have eq (x : Nat) : test t (min m.parameter.cap x) = test t x := by
      have aux : ∀ l r : Bool, (l = true ↔ r = true) → l = r := by decide
      apply aux
      rw [reflects,reflects]
      exact safe_count ok x
    simp [run,eq]
  | neg x ih => rw [run,run,ih h]
  | conj x y ix iy => rw [run,run,ix h.1,iy h.2]
  | disj x y ix iy => rw [run,run,ix h.1,iy h.2]
  | branch x y z ix iy iz => rw [run,run,ix h.1,iy h.2.1,iz h.2.2]

theorem accepted {ε : Type} (c : Context) (a : Facts ε) (t : Tree) (f : Formula)
    (h : analyzeTest c t = some f) :
    Typed c.depth (.obj .expr) t ∧ run a true f = run a false f := by
  unfold analyzeTest at h
  split at h
  · rename_i ok
    exact ⟨(typed_exact _ _ _).mp ok,preserves _ _ _ (valid_parse _ _ _ _ h)⟩
  · contradiction

def sample : Context :=
  ⟨⟨SourceDecl.exampleSource,[("items".toList,8)],fun _ => some 1,fun _ => true⟩,
    0,Operands.demo,8⟩

def countLeaf : Tree :=
  .node [(9,.node [(1,.atom (.name "items[]")),(2,.node [(5,.atom (.boolean true))]),
    (3,.atom (.unsigned 1))])]

def bin (op : Nat) (l r : Tree) : Tree :=
  .node [(10,l),(6,.atom (.code op)),(10,r)]

theorem expression_controls :
    let zero : Tree := .node [(3,.atom (.unsigned 0))]
    let one : Tree := .node [(3,.atom (.unsigned 1))]
    let existsAny := bin 1 zero countLeaf
    let empty := bin 1 countLeaf one
    let good := analyzeTest sample
    (good (bin 3 existsAny empty)).isSome = true ∧
    (good (bin 2 (bin 0 zero countLeaf) existsAny)).isSome = true ∧
    (good (bin 0 countLeaf one)).isSome = false ∧
    (good (bin 2 (bin 1 one countLeaf) empty)).isSome = false ∧
    (good countLeaf).isSome = false := by decide

end ExitTests
