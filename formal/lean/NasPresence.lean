import NasReuse

namespace PlacementProof

/- A3-COMMON-007. NAS #152 e87ce8adf53550152b2f3858e69aecd599a373fd.
   Only the biconditional truth table applies to the wire send check.
   The old evaluator can mask an unknown left operand with a right
   operand. Do not import that evaluation order. -/
-- ConditionPresenceProof.lean (Git blob 8e1527e7ed24d0302e3aee7b30afbf26329b081f)
inductive PresenceRelation where
  | biconditional
  | necessaryOnly
  | sufficientOnly

def relationHolds
    (relation : PresenceRelation) (expr : Bool) (present : Bool) : Bool :=
  match relation with
  | PresenceRelation.biconditional => present == expr
  | PresenceRelation.necessaryOnly => (!present) || expr
  | PresenceRelation.sufficientOnly => (!expr) || present

/-- Presence checking fails closed when the condition expression is unknown. -/
def checkPresence
    (relation : PresenceRelation) (expr : Option Bool) (present : Bool) : Option Bool :=
  expr.map (fun value => relationHolds relation value present)

theorem check_presence_unknown
    (relation : PresenceRelation) (present : Bool) :
    checkPresence relation none present = none := rfl

theorem check_presence_biconditional_iff
    (expr present : Bool) :
    checkPresence PresenceRelation.biconditional (some expr) present = some true ↔
      present = expr := by
  cases expr <;> cases present <;> simp [checkPresence, relationHolds]

/- A2-COMMON-004 RA-P2 compares complete assignments only. These
   implications are metadata and never choose a wire operation. -/
theorem check_presence_necessary_only_absent
    (expr : Bool) :
    checkPresence PresenceRelation.necessaryOnly (some expr) false = some true := by
  cases expr <;> simp [checkPresence, relationHolds]

theorem check_presence_necessary_only_present_iff
    (expr : Bool) :
    checkPresence PresenceRelation.necessaryOnly (some expr) true = some true ↔
      expr = true := by
  cases expr <;> simp [checkPresence, relationHolds]

theorem check_presence_sufficient_only_true_iff
    (present : Bool) :
    checkPresence PresenceRelation.sufficientOnly (some true) present = some true ↔
      present = true := by
  cases present <;> simp [checkPresence, relationHolds]

theorem check_presence_sufficient_only_false_optional
    (present : Bool) :
    checkPresence PresenceRelation.sufficientOnly (some false) present = some true := by
  cases present <;> simp [checkPresence, relationHolds]

end PlacementProof
