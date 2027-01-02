import Declarations

namespace SourceDecl
open PlacementProof Declarations

/- A2-COMMON-003. Work in one fixed use-site expansion, direction and
   feasible branch. The tables below are indexed by interned identities.
   A frame lists field occurrences in source order. An occurrence retains
   its source location, event producing its completed value, and the
   activation facts required for a value read. Event ranks are independent
   of source order. Only the finite reachable part of each table is used. -/
structure FrameId where
  index : Nat

structure FieldId where
  index : Nat

inductive Shape where
  | scalar (typeId : Nat)
  | message (child : FrameId)
  | repeated (element : Nat)

structure Field where
  name : Nat
  location : List Nat
  shape : Shape
  guards : List Nat
  producer : Nat

structure Source where
  members : FrameId → List FieldId
  field : FieldId → Field

structure Use where
  active : List Nat
  event : Nat

def childOf : Shape → Option Nat
  | .message child => some child.index
  | _ => none

def binding (s : Source) (i : Nat) : Binding := ⟨(s.field ⟨i⟩).name, i⟩

def membersOf (s : Source) (f : Nat) := (s.members ⟨f⟩).map FieldId.index

def candidates (s : Source) (f k : Nat) :=
  (membersOf s f).filter fun i => (s.field ⟨i⟩).name == k

def readyAt (d : Field) (u : Use) (rank : Nat → Nat) : Bool :=
  decide (rank d.producer < rank u.event) &&
    d.guards.all (fun g => decide (g ∈ u.active))

def environment (s : Source) (u : Use) (rank : Nat → Nat) : Env where
  fields f := (membersOf s f).map (binding s)
  child i := childOf (s.field ⟨i⟩).shape
  ready i := readyAt (s.field ⟨i⟩) u rank

def Available (d : Field) (u : Use) (rank : Nat → Nat) : Prop :=
  rank d.producer < rank u.event ∧ ∀ g ∈ d.guards, g ∈ u.active

theorem ready_exact (d : Field) (u : Use) (r : Nat → Nat) :
    readyAt d u r = true ↔ Available d u r := by
  simp [readyAt, Available, List.all_eq_true]

theorem matches_exact (s : Source) (u : Use) (r : Nat → Nat) (f k : Nat) :
    scopeMatches k ((environment s u r).fields f) =
      (candidates s f k).map (binding s) := by
  unfold scopeMatches
  exact List.filter_map (p := fun b : Binding => b.name == k)
    (f := binding s) (l := membersOf s f)

theorem source_step (s : Source) (u : Use) (r : Nat → Nat) (f k i : Nat) :
    step (environment s u r) f k = some i ↔
      candidates s f k = [i] ∧ Available (s.field ⟨i⟩) u r := by
  have he := matches_exact s u r f k
  cases e : candidates s f k with
  | nil =>
    rw [e] at he
    rw [step, lookup_scope_missing _ _ he]
    simp
  | cons a rest =>
    rw [e] at he
    cases rest with
    | nil =>
      rw [unique_step _ _ _ (binding s a) he]
      change (if readyAt (s.field ⟨a⟩) u r then some a else none) = some i ↔
        [a] = [i] ∧ Available (s.field ⟨i⟩) u r
      by_cases eq : a = i
      · subst i
        simp [ready_exact]
      · split <;> simp [eq]
    | cons b bs =>
      rw [local_duplicate _ _ _ (binding s a) (binding s b) (bs.map (binding s)) he]
      simp

/- Unlike the derived environment, the judgment directly inspects
   declaration identities, scalar/list/message shape, and guard facts. -/
inductive Read (s : Source) (u : Use) (r : Nat → Nat) : Nat → List Nat → Nat → Prop
  | last {f k i} : candidates s f k = [i] →
      Available (s.field ⟨i⟩) u r → Read s u r f [k] i
  | next {f k i child ks j} : candidates s f k = [i] →
      Available (s.field ⟨i⟩) u r → (s.field ⟨i⟩).shape = .message child →
      Read s u r child.index ks j → Read s u r f (k :: ks) j

theorem read_path {s : Source} {u : Use} {r : Nat → Nat} {f i : Nat} {ks : List Nat}
    (h : Read s u r f ks i) : Path (environment s u r) f ks i := by
  induction h with
  | last hc ha => exact .last ((source_step _ _ _ _ _ _).mpr ⟨hc,ha⟩)
  | next hc ha hm _ ih =>
    refine .more ((source_step _ _ _ _ _ _).mpr ⟨hc,ha⟩) ?_ ih
    simp [environment, hm, childOf]

theorem path_read {s : Source} {u : Use} {r : Nat → Nat} {f i : Nat} {ks : List Nat}
    (h : Path (environment s u r) f ks i) : Read s u r f ks i := by
  induction h with
  | last hs =>
    obtain ⟨hc,ha⟩ := (source_step _ _ _ _ _ _).mp hs
    exact .last hc ha
  | @more f k mid next ks out hs he _ ih =>
    obtain ⟨hc,ha⟩ := (source_step _ _ _ _ _ _).mp hs
    change childOf (s.field ⟨mid⟩).shape = some next at he
    cases hm : (s.field ⟨mid⟩).shape with
    | scalar => simp [hm, childOf] at he
    | repeated => simp [hm, childOf] at he
    | message child =>
      rw [hm] at he
      have eq : child.index = next := Option.some.inj he
      subst next
      exact .next hc ha hm ih

theorem resolve_source (s : Source) (u : Use) (r : Nat → Nat)
    (stack ks : List Nat) (up i : Nat) :
    resolve (environment s u r) stack up ks = some i ↔
      ∃ f, stack[up]? = some f ∧ Read s u r f ks i := by
  unfold resolve
  cases e : stack[up]? with
  | none => simp
  | some f =>
    simp only [Option.bind_some, Option.some.injEq]
    constructor
    · intro h
      exact ⟨f,rfl,path_read (path_complete _ _ _ _ h)⟩
    · rintro ⟨_, rfl, h⟩
      exact path_sound (read_path h)

theorem value_available {s : Source} {u : Use} {r : Nat → Nat} {f i : Nat}
    {ks : List Nat} (h : Read s u r f ks i) : Available (s.field ⟨i⟩) u r := by
  induction h with
  | last _ ha => exact ha
  | next _ _ _ _ ih => exact ih

/- Dependency edges are generated from actual successful reads. All
   consumers in this graph share a single rank certificate. -/
inductive Depends (s : Source) (r : Nat → Nat) : Nat → Nat → Prop
  | direct {u : Use} {stack ks : List Nat} {up i : Nat} :
      resolve (environment s u r) stack up ks = some i →
      Depends s r (s.field ⟨i⟩).producer u.event
  | trans {a b c} : Depends s r a b → Depends s r b c → Depends s r a c

theorem dependency_order {s : Source} {r : Nat → Nat} {a b : Nat}
    (h : Depends s r a b) : r a < r b := by
  induction h with
  | direct hr =>
    obtain ⟨_,_,hread⟩ := (resolve_source _ _ _ _ _ _ _).mp hr
    exact (value_available hread).1
  | trans _ _ hab hbc => exact Nat.lt_trans hab hbc

theorem no_cycle (s : Source) (r : Nat → Nat) (a : Nat) : ¬ Depends s r a a :=
  fun h => Nat.lt_irrefl _ (dependency_order h)

def exampleSource : Source where
  members f := if f.index = 0 then [⟨0⟩,⟨1⟩] else [⟨2⟩]
  field i :=
    match i.index with
    | 0 => ⟨7,[9],.message ⟨1⟩,[4],1⟩
    | 1 => ⟨8,[3],.repeated 1,[],1⟩
    | _ => ⟨9,[9,2],.scalar 3,[],0⟩

theorem scope_controls :
    let env := environment exampleSource ⟨[4],2⟩ id
    resolve env [0] 0 [7,9] = some 2 ∧
    resolve env [0] 0 [8,9] = none ∧
    resolve env [0,1] 0 [9] = none ∧
    resolve env [0,1] 1 [9] = some 2 ∧
    resolve (environment exampleSource ⟨[],2⟩ id) [0] 0 [7,9] = none ∧
    resolve (environment exampleSource ⟨[4],1⟩ id) [0] 0 [7,9] = none := by decide

end SourceDecl
