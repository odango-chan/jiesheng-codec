import NasPresence

namespace Relations
open PlacementProof

/- A2-COMMON-004, #28 RA-P2. Compare metadata on complete assignments,
   independently of a wire schedule. A path includes its enclosing
   member and occurrence identities. The two option levels distinguish
   a missing observation, an observed absence and a present value. -/
abbrev Path := List (Nat × Nat)
abbrev Values := Path → Option (Option Nat)

inductive Test where
  | present (path : Path)
  | equal (path : Path) (n : Nat)

def value (v : Values) : Test → Option Bool
  | .present p => (v p).map Option.isSome
  | .equal p n => (v p).map (fun x => decide (x = some n))

def both (a b : Option Bool) : Option Bool := do
  let x ← a
  let y ← b
  return x && y

def holds (v : Values) : List Test → Option Bool
  | [] => some true
  | t :: ts => both (value v t) (holds v ts)

theorem regroup (a b c : Option Bool) : both (both a b) c = both a (both b c) := by
  cases a <;> cases b <;> cases c <;> simp [both,Bool.and_assoc]

theorem restore (v : Values) (visible omitted : List Test) :
    holds v (visible ++ omitted) = both (holds v visible) (holds v omitted) := by
  induction visible with
  | nil => cases h : holds v omitted <;> simp [holds,both,h]
  | cons a xs ih => simp only [List.cons_append,holds,ih,regroup]

def mask : PresenceRelation → Nat
  | .necessaryOnly => 13
  | .sufficientOnly => 11
  | .biconditional => 9

def cell (r : PresenceRelation) (c p : Bool) :=
  (mask r).testBit ((if c then 2 else 0) + if p then 1 else 0)

theorem cell_exact (r : PresenceRelation) (c p : Bool) :
    cell r c p = true ↔ checkPresence r (some c) p = some true := by
  cases r with
  | necessaryOnly =>
    cases p with
    | false => rw [check_presence_necessary_only_absent]; cases c <;> decide
    | true => rw [check_presence_necessary_only_present_iff]; cases c <;> decide
  | sufficientOnly =>
    cases c with
    | false => rw [check_presence_sufficient_only_false_optional]; cases p <;> decide
    | true => rw [check_presence_sufficient_only_true_iff]; cases p <;> decide
  | biconditional =>
    rw [check_presence_biconditional_iff]
    cases c <;> cases p <;> decide

structure Rule where
  relation : PresenceRelation
  target : Path
  visible : List Test
  omitted : List Test

def accepts (v : Values) (r : Rule) : Prop :=
  ∃ x, v r.target = some x ∧
    checkPresence r.relation (holds v (r.visible ++ r.omitted)) x.isSome = some true

def indexed (v : Values) (r : Rule) : Option Bool := do
  let x ← v r.target
  let c ← both (holds v r.visible) (holds v r.omitted)
  return cell r.relation c x.isSome

theorem row_exact (v : Values) (r : Rule) :
    indexed v r = some true ↔ accepts v r := by
  unfold accepts
  rw [restore]
  cases ht : v r.target with
  | none => simp [indexed,ht]
  | some x =>
    cases hc : both (holds v r.visible) (holds v r.omitted) with
    | none => simp [indexed,ht,hc,check_presence_unknown]
    | some c => simp [indexed,ht,hc,cell_exact]

theorem all_assignments (v : Values) (rules : List Rule) :
    (∀ r ∈ rules, accepts v r) ↔ (∀ r ∈ rules, indexed v r = some true) := by
  simp only [row_exact]

theorem at_most_one (xs : List Bool) :
    xs.Pairwise (fun a b => ¬ (a = true ∧ b = true)) ↔ xs.count true ≤ 1 := by
  induction xs with
  | nil => simp
  | cons a xs ih =>
    rw [List.pairwise_cons,ih]
    cases a with
    | false => simp
    | true =>
      rw [List.count_cons_self]
      constructor
      · rintro ⟨hp,_⟩
        have hz := List.count_eq_zero_of_not_mem (a := true) (l := xs)
          (fun hm => hp true hm ⟨rfl,rfl⟩)
        omega
      · intro h
        have hn := (List.count_eq_zero (a := true) (l := xs)).mp (by omega)
        refine ⟨?_,by omega⟩
        rintro b hb ⟨_,rfl⟩
        exact hn hb

theorem relation_controls :
    let v : Values := fun k => if k = [] then some none else some (some 0)
    let r : Rule := ⟨.necessaryOnly,[],[.present [(1,0)]],[.equal [(2,0)] 0]⟩
    indexed v r = some true ∧ indexed v {r with relation := .biconditional} = some false ∧
    indexed (fun _ => none) r = none ∧
    value v (.equal [] 0) = some false ∧ value v (.equal [(2,0)] 0) = some true ∧
    [false,false,false].count true ≤ 1 ∧ ¬ [true,false,true].count true ≤ 1 := by decide

end Relations
