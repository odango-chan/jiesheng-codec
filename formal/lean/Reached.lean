import MatchEval

namespace Reached
open Verdict Located MatchInputs

/- §4.3.2. Pair each staged instance with its own start, including
   distinct occurrences of equal values. A repeated step obtains
   this information from the original ledger, before filtering. -/
variable {V : Type}

abbrev Point (V : Type) := V × Nat

structure Input (V : Type) where
  model : MatchEval.Model V
  start : Nat
  singular : V → Nat → Nat

def liftItem (x : Occurrences.Item V) : Occurrences.Item (Point V) :=
  ⟨x.field,x.key,x.start,x.stop,match x.action with
    | .keep v => .keep (v,x.start)
    | .skip r c => .skip r c⟩

def slot (a : Input V) (x : Point V) (f : Nat) : Downward.Slot (Point V) :=
  match a.model.slots x.1 f with
  | .unavailable => .unavailable
  | .absent => .absent
  | .single y => .single (y,a.singular x.1 f)
  | .many xs => .many (xs.map liftItem)

def point (s : Site) (path : Downward.Path) (start : Nat) :=
  {MatchReach.location s path with pos := some start}

def points (a : Input V) (m : Checked) : Check (List (Site × V)) :=
  seq (MatchReach.project a.model.owner (slot a) m.edges ([],a.model.root,a.start)) fun xs =>
    .stop (.ok (xs.map fun x => (point a.model.owner x.1 x.2.2,x.2.1)))

theorem physical (f i : Nat) (xs : List (Occurrences.Item V)) (v : V) (pos : Nat) :
    (i,v,pos) ∈ Projection.project f 0 (xs.map liftItem) ↔
      ∃ x, xs[i]? = some x ∧ x.field = some f ∧ x.action = .keep v ∧ pos = x.start := by
  rw [Projection.original_index]
  constructor
  · rintro ⟨n,x,h,eq,field,act⟩
    simp only [Nat.zero_add] at eq
    subst i
    rw [List.getElem?_map] at h
    obtain ⟨y,hy,rfl⟩ := Option.map_eq_some_iff.mp h
    cases ev : y.action with
    | skip => simp [liftItem,ev] at act
    | keep w =>
      simp [liftItem,ev] at act
      exact ⟨y,hy,field,by rw [ev,act.1],act.2.symm⟩
  · rintro ⟨x,h,field,act,rfl⟩
    exact ⟨i,liftItem x,by simp [h],by simp,field,by simp [liftItem,act]⟩

theorem extraction (a : Input V) (m : Checked) :
    (result (points a m)).toOption =
      (Downward.walk (slot a) m.edges ([],a.model.root,a.start)).map
        (fun xs => xs.map fun x => (point a.model.owner x.1 x.2.2,x.2.1)) := by
  rw [points,(sequence _ _).1,← MatchReach.extraction a.model.owner]
  cases result (MatchReach.project a.model.owner (slot a) m.edges ([],a.model.root,a.start)) <;> rfl

/- The reference interpretation is supplied independently, e.g. by
   typed scalar and guarded-branch semantics. It does not contain any
   executable Check, budget action, or bounded witness list. -/
structure Spec (V : Type) where
  ordinary : Vocabulary.Tree → Expressions.Result → Except Fault Bool
  predicate : Checked → Site → V → Except Fault Bool

def Correct (a : Input V) (spec : Spec V) :=
  (∀ t r, result (a.model.ordinary t r) = spec.ordinary t r) ∧
  (∀ m i x, result (a.model.predicate m i x) = spec.predicate m i x)

def hits (spec : Spec V) (m : Checked) : List (Site × V) → Except Fault (List Site)
  | [] => .ok []
  | (i,x) :: xs =>
    (spec.predicate m i x).bind fun b =>
      (hits spec m xs).bind fun ys => .ok (if b then i :: ys else ys)

theorem predicate (a : Input V) (spec : Spec V) (ok : Correct a spec)
    (m : Checked) (xs : List (Site × V)) :
    MatchEval.allHits (a.model.predicate m) xs = hits spec m xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    obtain ⟨i,v⟩ := x
    rw [MatchEval.allHits,hits,ok.2,ih]

def witnesses (a : Input V) (m : Checked) : Check (List Site) :=
  seq (points a m) (Aggregate.collect m.parameter.cap (a.model.predicate m) [])

def reference (a : Input V) (spec : Spec V) (m : Checked) :=
  (result (points a m)).bind (hits spec m)

theorem retained (a : Input V) (spec : Spec V) (ok : Correct a spec) (m : Checked) :
    result (witnesses a m) =
      (reference a spec m).bind (fun ps => .ok (ps.take m.parameter.cap)) := by
  rw [witnesses,(sequence _ _).1,reference]
  cases result (points a m) with
  | error => rfl
  | ok xs =>
    have h := MatchEval.first_paths (a.model.predicate m) m.parameter.cap xs []
    rw [predicate a spec ok] at h
    simpa only [List.take_nil,List.nil_append,Except.bind] using h

end Reached
