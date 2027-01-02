import ExitInputs

namespace MatchInputs
open Vocabulary Expressions MatchPaths

/- A2-COMMON-003 and RV-03/04/05. Exit-only MATCH with a
   single threshold against an unsigned constant. This is the
   static fragment, before proving predicate totality and charging
   the visits. The predicate receives the reached item as its root.
   Ordinary expression checking rejects nested MATCH. -/
structure Parameter where
  path : String
  test : Tree
  cap : Nat
  empty : Option Bool

def read (xs : List Child) :=
  (ListOptions.once ExitInputs.name (values xs 1)).bind fun p =>
  (ListOptions.once some (values xs 2)).bind fun test =>
  (ListOptions.once FrameRules.uint (values xs 3)).bind fun cap =>
  (FrameRules.optional FrameRules.flag (values xs 4)).map (Parameter.mk p test cap)

theorem parameter_exact (xs : List Child) (p : Parameter) :
    read xs = some p ↔
    ListOptions.once ExitInputs.name (values xs 1) = some p.path ∧
    ListOptions.once some (values xs 2) = some p.test ∧
    ListOptions.once FrameRules.uint (values xs 3) = some p.cap ∧
    FrameRules.optional FrameRules.flag (values xs 4) = some p.empty := by
  simp only [read,Option.bind_eq_some_iff,Codebooks.mapped]
  constructor
  · rintro ⟨_,ha,_,hb,_,hc,_,hd,rfl⟩
    exact ⟨ha,hb,hc,hd⟩
  · rintro ⟨ha,hb,hc,hd⟩
    exact ⟨_,ha,_,hb,_,hc,_,hd,rfl⟩

inductive Threshold where
  | equal (m : Nat)
  | below (m : Nat)
  | above (m : Nat)
  deriving DecidableEq

def sufficient (cap : Nat) : Threshold → Bool
  | .equal m | .above m => decide (m < cap)
  | .below m => decide (m ≤ cap)

def holds (x : Nat) : Threshold → Prop
  | .equal m => x = m
  | .above m => m < x
  | .below m => x < m

theorem saturation_iff (cap : Nat) (t : Threshold) :
    sufficient cap t = true ↔ ∀ x, holds (min cap x) t ↔ holds x t := by
  cases t with
  | equal m =>
    simp only [sufficient,decide_eq_true_eq,holds]
    constructor
    · intro h x; omega
    · intro h; have a := h m; have b := h (m+1); omega
  | below m =>
    simp only [sufficient,decide_eq_true_eq,holds]
    constructor
    · intro h x; omega
    · intro h; have a := h m; omega
  | above m =>
    simp only [sufficient,decide_eq_true_eq,holds]
    constructor
    · intro h x; omega
    · intro h; have a := h (m+1); omega

structure Checked where
  parameter : Parameter
  edges : List Downward.Edge
  target : Nat
  result : Result

def relative (s : Schema) (a : Operands.Site) (f : Nat) :=
  {a with src := s.source, dict := s.words, root := f, calls := []}

def prepare (s : Schema) (root : Nat) (a : Operands.Site) (n : Nat) (t : Threshold)
    (xs : List Child) : Option Checked :=
  if check (n+1) (.obj .matchesAt) (.node xs) then
    (read xs).bind fun p =>
    if 0 < p.cap ∧ sufficient p.cap t = true then
      (fromText s (p.empty.getD false) root p.path).bind fun q =>
        (GuardRules.condition (relative s a q.2) n [p.test]).map (Checked.mk p q.1 q.2)
    else none
  else none

theorem admissible (s : Schema) (root : Nat) (a : Operands.Site) (n : Nat) (t : Threshold)
    (xs : List Child) (m : Checked) :
    prepare s root a n t xs = some m ↔
    Typed (n+1) (.obj .matchesAt) (.node xs) ∧ read xs = some m.parameter ∧
    0 < m.parameter.cap ∧ sufficient m.parameter.cap t = true ∧
    fromText s (m.parameter.empty.getD false) root m.parameter.path = some (m.edges,m.target) ∧
    GuardRules.condition (relative s a m.target) n [m.parameter.test] = some m.result := by
  unfold prepare
  constructor
  · intro h
    split at h
    · rename_i ok
      obtain ⟨p,hp,h⟩ := Option.bind_eq_some_iff.mp h
      split at h
      · rename_i safe
        obtain ⟨⟨es,f⟩,hs,h⟩ := Option.bind_eq_some_iff.mp h
        obtain ⟨r,hr,rfl⟩ := (Codebooks.mapped _ _ _).mp h
        exact ⟨(typed_exact _ _ _).mp ok,hp,safe.1,safe.2,hs,hr⟩
      · contradiction
    · contradiction
  · rintro ⟨ok,hp,lo,hi,hs,hr⟩
    simp [(typed_exact _ _ _).mpr ok,hp,lo,hi,hs,hr]

theorem safe_count {s : Schema} {root : Nat} {a : Operands.Site} {n : Nat} {t : Threshold}
    {xs : List Child} {m : Checked} (h : prepare s root a n t xs = some m) (x : Nat) :
    holds (min m.parameter.cap x) t ↔ holds x t :=
  (saturation_iff _ _).mp ((admissible _ _ _ _ _ _ _).mp h).2.2.2.1 x

theorem threshold_controls :
    let s : Schema := ⟨SourceDecl.exampleSource,[("items".toList,8)],
      fun _ => some 1,fun _ => true⟩
    let test : Child := (2,.node [(5,.atom (.boolean true))])
    let path : Child := (1,.atom (.name "items[]"))
    let cap : Child := (3,.atom (.unsigned 16))
    let load := prepare s 0 Operands.demo 4
    (load (.below 16) [path,test,cap]).isSome = true ∧
    (load (.equal 16) [path,test,cap]).isSome = false ∧
    (load (.above 15) [path,test,cap]).isSome = true ∧
    (load (.below 16) [path,cap]).isSome = false ∧
    (load (.below 16) [path,(2,.node [(9,.node [path,test,cap])]),cap]).isSome = false ∧
    sufficient 1 (.above 0) = true ∧ sufficient 15 (.below 16) = false := by decide

end MatchInputs
