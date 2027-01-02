import GuardRules
import ListOptions
import MatchPaths
import Relations

namespace ExitInputs
open Vocabulary Expressions

/- A2-COMMON-001/003. CHECK at a C2 exit. Each invocation supplies
   the appropriate completed source projection. Presence slots use
   activation events, and sequence checks require the actual repeated
   field. Binding a list never infers a scalar key or observes items. -/
inductive Phase where
  | both | send | receive
  deriving DecidableEq

inductive KindOf where
  | test | atMostOne | adjacent | followed
  deriving DecidableEq

def phase : Tree → Option Phase
  | .atom (.code 0) => some .both
  | .atom (.code 1) => some .send
  | .atom (.code 2) => some .receive
  | _ => none

def kind : Tree → Option KindOf
  | .atom (.code 0) => some .test
  | .atom (.code 1) => some .atMostOne
  | .atom (.code 2) => some .adjacent
  | .atom (.code 3) => some .followed
  | _ => none

def name : Tree → Option String
  | .atom (.name s) => if s = "" then none else some s
  | _ => none

structure Rule where
  id : String
  phase : Option Phase
  kind : Option KindOf
  tests : List Tree
  slots : List String
  left : Option Nat
  right : Option Nat
  physical : Option Bool

def read (xs : List Child) : Option Rule := do
  let id ← ListOptions.once name (values xs 1)
  let direction ← FrameRules.optional phase (values xs 2)
  let mode ← FrameRules.optional kind (values xs 3)
  let slots ← (values xs 5).mapM name
  let a ← FrameRules.optional FrameRules.uint (values xs 6)
  let b ← FrameRules.optional FrameRules.uint (values xs 7)
  let useRaw ← FrameRules.optional FrameRules.flag (values xs 8)
  return ⟨id,direction,mode,values xs 4,slots,a,b,useRaw⟩

def runs (r : Rule) (sending : Bool) :=
  match r.phase.getD .both with
  | .both => true
  | .send => sending
  | .receive => !sending

def bindings (a : Operands.Site) : List String → Option (List Operands.Binding)
  | [] => some []
  | x :: xs =>
    (Operands.bind a x.toList true).bind fun y => (bindings a xs).map (List.cons y)

theorem prerequisites (a : Operands.Site) (xs : List String) (ys : List Operands.Binding)
    (hd : (a.dict.map Prod.fst).Nodup) (h : bindings a xs = some ys) :
    xs.length = ys.length ∧
    ∀ b ∈ ys, b.activation = true ∧ a.rank b.event < a.rank a.consumer.event := by
  induction xs generalizing ys with
  | nil =>
    have he : [] = ys := Option.some.inj h
    simp [← he]
  | cons x xs ih =>
    rw [bindings] at h
    obtain ⟨b,hb,hr⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨tail,ht,rfl⟩ := (Codebooks.mapped _ _ _).mp hr
    obtain ⟨eq,all⟩ := ih _ ht
    have hp := Operands.producer _ _ _ _ hd hb
    rw [List.length_cons,List.length_cons,eq,List.forall_mem_cons]
    exact ⟨rfl,⟨hp.2.1,hp.1⟩,all⟩

def presence (a : Operands.Site) (xs : List String) :=
  (bindings a xs).bind fun ys =>
    if 2 ≤ ys.length ∧ (ys.map Operands.Binding.occurrence).Nodup then some ys else none

theorem exclusive (a : Operands.Site) (xs : List String) (ys : List Operands.Binding)
    (h : presence a xs = some ys) (activation : Nat → Bool) :
    2 ≤ ys.length ∧ (ys.map Operands.Binding.occurrence).Nodup ∧
    let states := ys.map fun b => activation b.occurrence
    states.Pairwise (fun x y => ¬ (x = true ∧ y = true)) ↔ states.count true ≤ 1 := by
  rw [presence] at h
  obtain ⟨rs,_,h⟩ := Option.bind_eq_some_iff.mp h
  split at h
  · rename_i good
    have he := Option.some.inj h
    subst rs
    exact ⟨good.1,good.2,Relations.at_most_one _⟩
  · contradiction

def listSlot (a : Operands.Site) (s : String) :=
  (Operands.descend a s.toList).bind fun i =>
    match (a.src.field ⟨i⟩).shape with
    | .repeated _ => some i
    | _ => none

inductive Projection where
  | emitted | effective | framed
  deriving DecidableEq

def project (r : Rule) (sending : Bool) :=
  if sending then Projection.emitted else if r.physical.getD false then .framed else .effective

inductive Bound where
  | predicates (r : Result)
  | exclusive (ys : List Operands.Binding)
  | ordered (mode : KindOf) (listId a b : Nat) (projection : Projection)

def bind (a : Operands.Site) (n : Nat) (sending : Bool) (r : Rule) : Option Bound :=
  let mode := r.kind.getD .test
  match mode,r.tests,r.slots,r.left,r.right,r.physical with
  | .test,ts,[],none,none,none => (GuardRules.condition a n ts).map .predicates
  | .atMostOne,[],xs,none,none,none => (presence a xs).map .exclusive
  | .adjacent,[],[s],some x,some y,_ | .followed,[],[s],some x,some y,_ =>
    if x = y then none else
      (listSlot a s).map fun i => .ordered mode i x y (project r sending)
  | _,_,_,_,_,_ => none

def readAll : List Tree → Option (List Rule)
  | [] => some []
  | .node xs :: rest =>
    (read xs).bind fun x => (readAll rest).map (List.cons x)
  | _ => none

def forDirection (sending : Bool) (ts : List Tree) :=
  (readAll ts).bind fun rs =>
    if (rs.map Rule.id).Nodup then some (rs.filter fun r => runs r sending) else none

theorem ordered_checks (sending : Bool) (ts : List Tree) (xs : List Rule) :
    forDirection sending ts = some xs ↔
    ∃ rs, readAll ts = some rs ∧ (rs.map Rule.id).Nodup ∧
      xs = rs.filter fun r => runs r sending := by
  unfold forDirection
  constructor
  · intro h
    obtain ⟨rs,hr,he⟩ := Option.bind_eq_some_iff.mp h
    split at he
    · rename_i ok
      exact ⟨rs,hr,ok,(Option.some.inj he).symm⟩
    · contradiction
  · rintro ⟨rs,hr,ok,rfl⟩
    simp [hr,ok]

theorem phase_controls :
    let x : Tree := .node [(1,.atom (.name "x"))]
    let y : Tree := .node [(1,.atom (.name "y")),(2,.atom (.code 1))]
    let r : Rule := ⟨"z",none,some .followed,[],["items"],some 0,some 1,some true⟩
    let a := Operands.demo
    (forDirection false [x,y]).map (List.map Rule.id) = some ["x"] ∧
    (forDirection true [x,y]).map (List.map Rule.id) = some ["x","y"] ∧
    (forDirection false [y,y]).isSome = false ∧
    (presence a ["child","child"]).isSome = false ∧
    (presence a ["child","items"]).isSome = true ∧
    (bind a 3 false r).isSome = true ∧
    (bind a 3 false {r with left := some 1}).isSome = false ∧
    project r false = .framed ∧ project r true = .emitted := by decide

end ExitInputs
