import Declarations

namespace OptionGroups
open Declarations

/- A2-COMMON-001. The 18 explicit extensions in the RC1 fixture.
   Raw values are already typed. Each source leaf retains its origin and
   its owner (interned across the whole import closure). Path contains
   member numbers and enclosing repeated occurrence identities. Aggregate
   and dotted assignments to a common leaf have the same logical key. -/
inductive Host where
  | file | message | field | group | enumeration | enumValue
  deriving DecidableEq

inductive Extension where
  | profile | sequence | check | bits | boolean | integer | bitString
  | octetString | sequenceOf | caseCode | frame | whenGuard | deriveValue
  | layout | delegate | choice | enumerated | wireValue
  deriving DecidableEq

def host : Extension → Host
  | .profile => .file
  | .sequence | .check => .message
  | .choice => .group
  | .enumerated => .enumeration
  | .wireValue => .enumValue
  | .bits | .boolean | .integer | .bitString | .octetString | .sequenceOf
  | .caseCode | .frame | .whenGuard | .deriveValue | .layout | .delegate => .field

structure Key where
  owner : Nat
  extensionId : Extension
  path : List Nat
  deriving DecidableEq

structure Raw (α : Type) where
  file : Nat
  location : Nat
  owner : Nat
  target : Host
  spelling : Nat
  path : List Nat
  value : α

structure Bound (α : Type) where
  file : Nat
  location : Nat
  key : Key
  value : α

/- Fixed import visibility per file and exact name token. Zero candidates
   is unknown, and a non-singleton may never select a first winner. -/
abbrev Symbols := Nat → Nat → List Extension

variable {α : Type}

def assign (x : Raw α) (e : Extension) : Bound α :=
  ⟨x.file, x.location, ⟨x.owner, e, x.path⟩, x.value⟩

def bindOne (s : Symbols) (x : Raw α) : Option (Bound α) :=
  match s x.file x.spelling with
  | [e] => if x.target = host e then some (assign x e) else none
  | _ => none

def bindAll (s : Symbols) : List (Raw α) → Option (List (Bound α))
  | [] => some []
  | x :: xs => do
    let y ← bindOne s x
    let ys ← bindAll s xs
    return y :: ys

inductive Binds (s : Symbols) : List (Raw α) → List (Bound α) → Prop
  | nil : Binds s [] []
  | cons {x : Raw α} {e xs ys} :
      s x.file x.spelling = [e] → x.target = host e →
      Binds s xs ys → Binds s (x :: xs) (assign x e :: ys)

theorem binding_exact (s : Symbols) (xs : List (Raw α)) (ys : List (Bound α)) :
    Binds s xs ys ↔ bindAll s xs = some ys := by
  constructor
  · intro h
    induction h with
    | nil => rfl
    | cons hn hh _ ih => simp [bindAll, bindOne, hn, hh, ih]
  · induction xs generalizing ys with
    | nil =>
      intro h
      have eq : [] = ys := Option.some.inj h
      subst ys
      exact .nil
    | cons x xs ih =>
      intro h
      cases hn : s x.file x.spelling with
      | nil => simp [bindAll, bindOne, hn] at h
      | cons e es =>
        cases es with
        | cons => simp [bindAll, bindOne, hn] at h
        | nil =>
          by_cases hh : x.target = host e
          · cases ht : bindAll s xs with
            | none => simp [bindAll, bindOne, hn, hh, ht] at h
            | some zs =>
              have eq : assign x e :: zs = ys := by
                simpa [bindAll, bindOne, hn, hh, ht] using h
              subst ys
              exact .cons hn hh (ih zs ht)
          · simp [bindAll, bindOne, hn, hh] at h

theorem binding_unique {s : Symbols} {xs : List (Raw α)} {ys zs : List (Bound α)}
    (hy : Binds s xs ys) (hz : Binds s xs zs) : ys = zs :=
  Option.some.inj (((binding_exact _ _ _).mp hy).symm.trans ((binding_exact _ _ _).mp hz))

theorem binding_exists (s : Symbols) (xs : List (Raw α)) :
    (∃ ys, Binds s xs ys) ↔
      ∀ x ∈ xs, ∃ e, s x.file x.spelling = [e] ∧ x.target = host e := by
  constructor
  · rintro ⟨ys,h⟩
    induction h with
    | nil => simp
    | cons hn hh _ ih =>
      intro a ha
      rcases List.mem_cons.mp ha with h | h
      · subst a
        exact ⟨_,hn,hh⟩
      · exact ih a h
  · induction xs with
    | nil => exact fun _ => ⟨[],.nil⟩
    | cons x xs ih =>
      intro h
      obtain ⟨e,hn,hh⟩ := h x (by simp)
      obtain ⟨ys,hy⟩ := ih (fun a ha => h a (List.mem_cons_of_mem _ ha))
      exact ⟨_, .cons hn hh hy⟩

theorem aliases_agree (s : Symbols) (xs : List (Raw α)) (rename : Nat → Nat → Nat)
    (h : ∀ x ∈ xs, s x.file (rename x.file x.spelling) = s x.file x.spelling) :
    bindAll s (xs.map fun x => {x with spelling := rename x.file x.spelling}) =
      bindAll s xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    have head := h x (by simp)
    have tail := ih (fun a ha => h a (List.mem_cons_of_mem _ ha))
    simp only [List.map_cons, bindAll, tail, bindOne, head, assign]

def values (k : Key) (xs : List (Bound α)) : List α :=
  (xs.filter fun x => decide (x.key = k)).map Bound.value

theorem values_append (k : Key) (xs ys : List (Bound α)) :
    values k (xs ++ ys) = values k xs ++ values k ys := by
  simp [values]

theorem values_hit {k : Key} {x : Bound α} (h : x.key = k) (xs : List (Bound α)) :
    values k (x :: xs) = x.value :: values k xs := by
  simp [values, h]

theorem values_miss {k : Key} {x : Bound α} (h : x.key ≠ k) (xs : List (Bound α)) :
    values k (x :: xs) = values k xs := by
  simp [values, h]

/- Use values directly for ordered repeated leaves such as CHECK.
   The following operation is only for a non-repeated leaf with a
   language-supplied default, or none if omission contributes no rule. -/
def readOne (s : Symbols) (xs : List (Raw α)) (k : Key) (d : Option α) :=
  (bindAll s xs).bind fun ys => slot d (values k ys)

theorem meaning_exact (s : Symbols) (xs : List (Raw α)) (k : Key) (d y : Option α) :
    readOne s xs k d = some y ↔ ∃ ys, Binds s xs ys ∧ Meaning d (values k ys) y := by
  simp only [readOne, Option.bind_eq_some_iff, binding_exact, interpretation_exact]

theorem cardinality (xs : List α) (d : Option α) :
    (∃ y, Meaning d xs y) ↔ xs.length ≤ 1 := by
  cases xs with
  | nil => exact iff_of_true ⟨_,.absent⟩ (by simp)
  | cons x xs =>
    cases xs with
    | nil => exact iff_of_true ⟨_,.given x⟩ (by simp)
    | cons y ys =>
      exact iff_of_false (duplicate_rejected d x y ys) (by simp)

theorem collision {s : Symbols} {xs : List (Raw α)} {k : Key} {a b : Bound α}
    {before middle after : List (Bound α)}
    (h : Binds s xs (before ++ a :: (middle ++ b :: after)))
    (ha : a.key = k) (hb : b.key = k) (d : Option α) :
    readOne s xs k d = none := by
  cases he : readOne s xs k d with
  | none => rfl
  | some y =>
    obtain ⟨ys,hys,hy⟩ := (meaning_exact _ _ _ _ _).mp he
    have eq := binding_unique hys h
    subst ys
    have short := (cardinality _ d).mp ⟨_,hy⟩
    rw [values_append, values_hit ha, values_append, values_hit hb] at short
    simp only [List.length_append, List.length_cons] at short
    omega

def demoNames : Symbols := fun _ n =>
  match n with
  | 0 | 1 => [.boolean]
  | 2 => [.sequence]
  | 3 => [.bits,.boolean]
  | _ => []

theorem grouping_controls :
    let leaf : Raw Bool := ⟨1,10,8,.field,0,[1],false⟩
    let k : Key := ⟨8,.boolean,[1]⟩
    readOne demoNames [leaf] k none = some (some false) ∧
    readOne demoNames [] k (none : Option Bool) = some none ∧
    readOne demoNames [leaf, {leaf with owner := 9}] k none = some (some false) ∧
    readOne demoNames [leaf, {leaf with location := 12, spelling := 1}] k none = none ∧
    readOne demoNames [{leaf with spelling := 2}] k none = none ∧
    readOne demoNames [{leaf with spelling := 3}] k none = none ∧
    readOne demoNames [{leaf with spelling := 4}] k none = none := by decide

end OptionGroups
