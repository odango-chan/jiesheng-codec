import OperatorTypes
import Vocabulary

namespace Expressions
open Operands Vocabulary

/- A2-COMMON-001/003. Static dependencies of ordinary expressions.
   This phase follows descriptor checking. It sees one source use and
   one direction at a time. MATCH is handled at exit, never accepted
   here as an ordinary expression. Probe and remaining-length leaves
   retain their separate evidence requirements for the scheduler. -/
inductive Need where
  | field (item : Binding)
  | probe (offset width : Nat)
  | remaining
  deriving DecidableEq

structure Result where
  domain : Domain
  needs : List Need
  deriving DecidableEq

inductive Leaf where
  | ref (path : List Char) (activation : Bool)
  | constant (t : Domain)
  | probe (offset width : Nat)
  | remaining

abbrev Child := Nat × Tree

def values (xs : List Child) (i : Nat) :=
  (xs.filter (fun p => decide (p.1 = i))).map Prod.snd

def probe (xs : List Child) : Option Leaf :=
  match values xs 1,values xs 2 with
  | [],[.atom (.unsigned w)] => some (.probe 0 w)
  | [.atom (.unsigned k)],[.atom (.unsigned w)] => some (.probe k w)
  | _,_ => none

def leaf : Child → Option Leaf
  | (1,.atom (.name s)) => some (.ref s.toList false)
  | (2,.atom (.name s)) => some (.ref s.toList true)
  | (3,.atom (.unsigned _)) => some (.constant .u)
  | (4,.atom (.signed _)) => some (.constant .s)
  | (5,.atom (.boolean _)) => some (.constant .b)
  | (7,.node xs) => probe xs
  | (8,.atom (.boolean true)) => some .remaining
  | _ => none

def resolve (a : Site) : Leaf → Option Result
  | .constant t => some ⟨t,[]⟩
  | .ref path act => (Operands.bind a path act).map fun b => ⟨b.domain,[.field b]⟩
  | .probe k w =>
    if 1 ≤ w ∧ w ≤ 64 then some ⟨.u,[.probe k w]⟩ else none
  | .remaining => some ⟨.u,[.remaining]⟩

def collect (f : Tree → Option Result) : List Tree → Option (List Result)
  | [] => some []
  | t :: ts => (f t).bind fun r => (collect f ts).map (List.cons r)

def applyOp (op : Nat) (args : List Result) :=
  (OperatorTypes.infer op (args.map Result.domain)).map fun t =>
    Result.mk t (args.flatMap Result.needs)

inductive Head where
  | op (code : Nat)
  | term (field : Child)
  | invalid

def classify : List Child → Head
  | [(6,.atom (.code op))] => .op op
  | [p] => .term p
  | _ => .invalid

def combine (a : Site) (f : Tree → Option Result) (args : List Tree) : Head → Option Result
  | .op op => (collect f args).bind (applyOp op)
  | .term p => if args.isEmpty then (leaf p).bind (resolve a) else none
  | .invalid => none

def infer (a : Site) : Nat → Tree → Option Result
  | 0,_ => none
  | _+1,.atom _ => none
  | n+1,.node xs =>
    combine a (infer a n) (values xs 10) (classify (xs.filter fun p => decide (p.1 ≠ 10)))

def analyze (a : Site) (n : Nat) (t : Tree) :=
  if check n (.obj .expr) t then infer a n t else none

def Ready (a : Site) (r : Result) :=
  ∀ b, Need.field b ∈ r.needs → a.rank b.event < a.rank a.consumer.event

theorem leaf_ready (a : Site) (l : Leaf) (r : Result)
    (hd : (a.dict.map Prod.fst).Nodup) (h : resolve a l = some r) : Ready a r := by
  cases l with
  | ref path act =>
    obtain ⟨b,hb,rfl⟩ := (Codebooks.mapped _ _ _).mp h
    intro x hx
    have eq : x = b := by simpa using hx
    subst x
    exact (producer _ _ _ _ hd hb).1
  | probe =>
    rw [resolve] at h
    split at h
    · cases h; simp [Ready]
    · contradiction
  | constant => cases h; simp [Ready]
  | remaining => cases h; simp [Ready]

theorem op_exact (op : Nat) (args : List Result) (r : Result) :
    applyOp op args = some r ↔
    OperatorTypes.Signature op (args.map Result.domain) r.domain ∧
    r.needs = args.flatMap Result.needs := by
  constructor
  · intro h
    obtain ⟨_,ht,rfl⟩ := (Codebooks.mapped _ _ _).mp h
    exact ⟨OperatorTypes.sound ht,rfl⟩
  · rintro ⟨hs,hn⟩
    unfold applyOp
    rw [OperatorTypes.complete hs,← hn]
    rfl

theorem collect_ready (a : Site) (f : Tree → Option Result)
    (good : ∀ t r, f t = some r → Ready a r) (ts : List Tree) (xs : List Result)
    (h : collect f ts = some xs) : ∀ x ∈ xs, Ready a x := by
  induction ts generalizing xs with
  | nil =>
    have eq : [] = xs := Option.some.inj h
    simp [← eq]
  | cons t ts ih =>
    rw [collect] at h
    obtain ⟨r,hr,ht⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨rs,hs,rfl⟩ := (Codebooks.mapped _ _ _).mp ht
    intro x hx
    rcases List.mem_cons.mp hx with he | hm
    · subst x; exact good t r hr
    · exact ih rs hs x hm

theorem combined (a : Site) (hd : (a.dict.map Prod.fst).Nodup) (f : Tree → Option Result)
    (good : ∀ t r, f t = some r → Ready a r) (ts : List Tree) (op : Head) (r : Result)
    (h : combine a f ts op = some r) : Ready a r := by
  cases op with
  | invalid => simp [combine] at h
  | term =>
    rw [combine] at h
    split at h
    · obtain ⟨l,_,hl⟩ := Option.bind_eq_some_iff.mp h
      exact leaf_ready a l r hd hl
    · contradiction
  | op code =>
    rw [combine] at h
    obtain ⟨args,ha,hb⟩ := Option.bind_eq_some_iff.mp h
    intro b hm
    rw [((op_exact _ _ _).mp hb).2] at hm
    obtain ⟨x,hx,hy⟩ := List.mem_flatMap.mp hm
    exact collect_ready a f good ts args ha x hx b hy

theorem static_dependencies (a : Site) (n : Nat) (t : Tree) (r : Result)
    (hd : (a.dict.map Prod.fst).Nodup) (h : infer a n t = some r) : Ready a r := by
  induction n generalizing t r with
  | zero => simp [infer] at h
  | succ n ih =>
    cases t with
    | atom => simp [infer] at h
    | node xs =>
      rw [infer] at h
      exact combined a hd _ ih _ _ r h

theorem checked_tree (a : Site) (n : Nat) (t : Tree) (r : Result)
    (hd : (a.dict.map Prod.fst).Nodup) (h : analyze a n t = some r) :
    Typed n (.obj .expr) t ∧ Ready a r := by
  unfold analyze at h
  split at h
  · rename_i ok
    exact ⟨(typed_exact _ _ _).mp ok,static_dependencies a n t r hd h⟩
  · contradiction

theorem expression_controls :
    let x : Tree := .node [(1,.atom (.name "child.value"))]
    let y : Tree := .node [(4,.atom (.signed 0))]
    let z : Tree := .node [(3,.atom (.unsigned 0))]
    let eq : Child := (6,.atom (.code 0))
    analyze demo 3 (.node [eq,(10,x),(10,y)]) =
      some ⟨.b,[.field ⟨2,[9,2],false,0,.s,"child.value".toList⟩]⟩ ∧
    analyze demo 3 (.node [eq,(10,x),(10,z)]) = none ∧
    analyze demo 3 (.node [(7,.node [(2,.atom (.unsigned 3))])]) =
      some ⟨.u,[.probe 0 3]⟩ ∧
    analyze demo 3 (.node [(8,.atom (.boolean false))]) = none ∧
    analyze demo 3 (.node [(3,.atom (.unsigned 0)),(10,y)]) = none ∧
    analyze demo 3 (.node [(9,.node [])]) = none := by decide

end Expressions
