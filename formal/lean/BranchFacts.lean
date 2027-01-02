import GuardOrigins

namespace BranchFacts
open Vocabulary Expressions

/- Propagate a known true test only on a branch where it ran and
   established that result. A negative test only adds a positive
   fact for an explicit NOT. Unknown is never a negative result. -/
def positive (value : Bool) (t : Tree) : List Tree :=
  if value then [t] else
    match t with
    | .node cs =>
      match classify (cs.filter fun p => decide (p.1 ≠ 10)),values cs 10 with
      | .op 4,[x] => [x]
      | _,_ => []
    | _ => []

def NotRule (truth : Tree → Option Bool) :=
  ∀ cs x, classify (cs.filter fun p => decide (p.1 ≠ 10)) = .op 4 →
    values cs 10 = [x] → truth (.node cs) = some false → truth x = some true

theorem justified (truth : Tree → Option Bool) (neg : NotRule truth)
    (t : Tree) (value : Bool) (known : truth t = some value)
    (x : Tree) (h : x ∈ positive value t) : truth x = some true := by
  cases value with
  | true =>
    have eq : x = t := List.mem_singleton.mp h
    subst x
    exact known
  | false =>
    cases t with
    | atom => contradiction
    | node cs =>
      simp only [positive,Bool.false_eq_true,if_false] at h
      split at h
      · rename_i y op args
        have eq : x = y := List.mem_singleton.mp h
        subst x
        exact neg cs y op args known
      · contradiction

abbrev Permit := List Tree → Operands.Binding → Bool

def valid (gate : Permit) (a : Operands.Site) : Nat → List Tree → Tree → Bool
  | 0,_,_ => false
  | _+1,_,.atom _ => false
  | n+1,facts,.node cs =>
    let args := values cs 10
    let check := valid gate a n
    match classify (cs.filter fun p => decide (p.1 ≠ 10)) with
    | .invalid => false
    | .term p =>
      match leaf p with
      | none => false
      | some (.ref word act) => (Operands.bind a word act).any (gate facts)
      | some _ => true
    | .op op =>
      match op,args with
      | 2,[l,r] => check facts l && check (positive true l ++ facts) r
      | 3,[l,r] => check facts l && check (positive false l ++ facts) r
      | 10,[c,l,r] => check facts c && check (positive true c ++ facts) l &&
          check (positive false c ++ facts) r
      | _,_ => args.all (check facts)

def grant (gate : Permit) (under : List Tree) : Permit :=
  fun extra => gate (extra ++ under)

theorem control :
    let permission : Permit := fun facts b =>
      b.activation || facts.any (GuardOrigins.asserted b.spelling)
    let test : Tree := .node [(2,.atom (.name "child.value"))]
    let ref : Tree := .node [(1,.atom (.name "child.value"))]
    let zero : Tree := .node [(4,.atom (.signed 0))]
    let branch := fun x y => Tree.node [(6,.atom (.code 10)),(10,test),(10,x),(10,y)]
    valid permission Operands.demo 4 [] (branch ref zero) = true ∧
    valid permission Operands.demo 4 [] (branch zero ref) = false := by decide

end BranchFacts
