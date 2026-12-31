import ObjectSets

namespace SetHeaders
open RowOptions Vocabulary Expressions

/- A2-001. Check definition-level requirements for every SET even
   when no occurrence references it. FRAME LENGTH references and
   local member identity require an actual use. They are checked by
   the subsequent ObjectSets.table call under the use's authority.
   Overlap is checked symbolically, independently of example keys. -/
def compatible : List ObjectRows.Test → List ObjectRows.Test → Bool
  | [],[] => true
  | x :: xs,y :: ys =>
    decide ((((x.code ^^^ y.code) &&& x.mask) &&& y.mask) = 0) && compatible xs ys
  | _,_ => false

theorem overlap (xs ys : List ObjectRows.Test) (k : ObjectRows.Key)
    (hx : ObjectRows.matchesKey xs k) (hy : ObjectRows.matchesKey ys k) :
    compatible xs ys = true := by
  induction xs generalizing ys k with
  | nil =>
    cases k with
    | cons => exact False.elim hx
    | nil =>
      cases ys with
      | nil => rfl
      | cons => exact False.elim hy
  | cons x xs ih =>
    cases k with
    | nil => exact False.elim hx
    | cons z zs =>
      cases ys with
      | nil => exact False.elim hy
      | cons y ys =>
        rw [ObjectRows.matchesKey] at hx
        rw [ObjectRows.matchesKey] at hy
        rw [compatible,Bool.and_eq_true,decide_eq_true_eq]
        exact ⟨MaskMatch.necessary _ _ _ hx.1 hy.1,ih ys zs hx.2 hy.2⟩

def apart : List (List ObjectRows.Test) → Bool
  | [] => true
  | x :: xs => xs.all (fun y => !(compatible x y)) && apart xs

theorem disjoint (ts : List (List ObjectRows.Test)) (h : apart ts = true) :
    ts.Pairwise (fun a b => ∀ k, ObjectRows.matchesKey a k → ¬ ObjectRows.matchesKey b k) := by
  induction ts with
  | nil => exact .nil
  | cons x xs ih =>
    simp only [apart,Bool.and_eq_true,List.all_eq_true] at h
    refine List.pairwise_cons.mpr ⟨?_,ih h.2⟩
    intro y hy k a b
    have bad := h.1 y hy
    rw [overlap _ _ _ a b] at bad
    contradiction

def framing : Tree → Option FrameRules.Parameters
  | .atom _ => none
  | .node xs =>
    (FrameRules.extract xs).bind fun p =>
      let ok := match p.source with
        | .rest => p.included.isNone && p.unit.isNone
        | .takePrefix w => p.reserve.isNone && decide (1 ≤ w ∧ w ≤ 64)
        | _ => p.reserve.isNone
      if ok then some p else none

def rows : List Tree → Option (List Row)
  | [] => some []
  | .node xs :: ts =>
    (extractWith framing xs).bind fun r => (rows ts).map (List.cons r)
  | _ => none

def problems (widths : List Nat) (rs : List Row) :=
  if rs.all (fun r => r.priority.isSome) then !(decide (rs.map ObjectSets.rank).Nodup)
  else if rs.all (fun r => r.priority.isNone) then
    match ObjectSets.tests widths rs with
    | some tests => !(apart tests)
    | none => true
  else true

def member : Row → Option Nat
  | r => match r.target with
    | some (.member tag) => some tag
    | _ => none

def validRows (visible : Row → Bool) (restricted : Bool) (widths : List Nat)
    (rs : List Row) :=
  let localMode := rs.filterMap member
  let auth : Authority := if localMode.isEmpty then ⟨.dispatch,restricted,false⟩
    else ⟨.group localMode true,restricted,true⟩
  decide ((rs.map Row.id).Nodup ∧ (ObjectSets.fallbackRows rs).length ≤ 1) &&
    rs.any (fun r => decide (action r = .value)) &&
    rs.all (fun r => valid auth r && keyOK widths r &&
      (!localMode.isEmpty || (visible r && r.priority.isNone))) &&
    !(problems widths (ObjectSets.ordinary rs))

def admitted (visible : Row → Bool) (restricted : Bool) (widths : List Nat)
    (xs : List Child) :=
  match rows (values xs 3) with
  | some rs => validRows visible restricted widths rs
  | none => false

theorem required (visible : Row → Bool) (restricted : Bool) (widths : List Nat)
    (xs : List Child) (h : admitted visible restricted widths xs = true) :
    ∃ rs, rows (values xs 3) = some rs ∧ (rs.map Row.id).Nodup ∧
      (ObjectSets.fallbackRows rs).length ≤ 1 ∧
      (∃ r ∈ rs, action r = .value) ∧ ∀ r ∈ rs, keyOK widths r = true := by
  unfold admitted at h
  split at h
  · rename_i rs hr
    simp only [validRows,Bool.and_eq_true,List.any_eq_true,List.all_eq_true,
      decide_eq_true_eq] at h
    exact ⟨rs,hr,h.1.1.1.1,h.1.1.1.2,h.1.1.2,fun r hr' => (h.1.2 r hr').1.2⟩
  · contradiction

end SetHeaders
