import Operands

namespace OperatorTypes
open Operands

/- A2-COMMON-001/003. RC1 Expr.Op ordinal, ordered argument
   domains and promoted result. No coercion between u64 and s64.
   This is the static rule. A successful type check need not imply
   successful arithmetic or a particular dynamic short circuit. -/
def infer (op : Nat) (xs : List Domain) : Option Domain :=
  match op,xs with
  | 0,[a,rhs] => if a = rhs then some .b else none
  | 1,[a,rhs] => if a = rhs ∧ a ≠ .b then some .b else none
  | 2,[.b,.b] | 3,[.b,.b] | 4,[.b] => some .b
  | 5,[a,rhs] | 6,[a,rhs] | 7,[a,rhs] | 8,[a,rhs] =>
    if a = rhs ∧ a ≠ .b then some a else none
  | 9,[.u,.u] => some .u
  | 10,[.b,a,rhs] => if a = rhs then some a else none
  | _,_ => none

inductive Signature : Nat → List Domain → Domain → Prop
  | eq (t : Domain) : Signature 0 [t,t] .b
  | lt (t : Domain) : t ≠ .b → Signature 1 [t,t] .b
  | both : Signature 2 [.b,.b] .b
  | either : Signature 3 [.b,.b] .b
  | neg : Signature 4 [.b] .b
  | integer (op : Nat) (t : Domain) : op ∈ [5,6,7,8] → t ≠ .b → Signature op [t,t] t
  | mask : Signature 9 [.u,.u] .u
  | branch (t : Domain) : Signature 10 [.b,t,t] t

theorem complete {op : Nat} {xs : List Domain} {t : Domain}
    (h : Signature op xs t) : infer op xs = some t := by
  cases h with
  | eq => simp [infer]
  | lt _ ok => simp [infer,ok]
  | integer op t ho ok =>
    simp at ho
    rcases ho with rfl | rfl | rfl | rfl <;> simp [infer,ok]
  | branch => simp [infer]
  | _ => rfl

theorem sound {op : Nat} {xs : List Domain} {t : Domain}
    (h : infer op xs = some t) : Signature op xs t := by
  unfold infer at h
  split at h
  all_goals
    first
    | contradiction
    | (cases h; exact .both)
    | (cases h; exact .either)
    | (cases h; exact .neg)
    | (cases h; exact .mask)
    | split at h
  all_goals
    first
    | contradiction
    | (rename_i he; cases h; cases he; exact .eq _)
    | (rename_i he; cases h; cases he; exact .branch _)
    | (rename_i he; cases h; obtain ⟨rfl,ok⟩ := he; exact .lt _ ok)
    | (rename_i he; cases h; obtain ⟨rfl,ok⟩ := he; exact .integer _ _ (by decide) ok)

theorem unique {op : Nat} {xs : List Domain} {a rhs : Domain}
    (ha : Signature op xs a) (hb : Signature op xs rhs) : a = rhs :=
  Option.some.inj ((complete ha).symm.trans (complete hb))

theorem operator_controls :
    infer 0 [.u,.s] = none ∧ infer 1 [.b,.b] = none ∧ infer 4 [.b,.b] = none ∧
    infer 5 [.s,.s] = some .s ∧ infer 9 [.s,.s] = none ∧
    infer 10 [.b,.b,.u] = none ∧ infer 10 [.b,.u,.u] = some .u ∧
    infer 11 [] = none := by decide

end OperatorTypes
