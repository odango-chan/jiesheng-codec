import ReadOrder

namespace ReadingRank
open MessageSlots ReadOrder

/- All levels share one lexicographic order. A read from an earlier
   completed sibling precedes the consumer even in deep subtrees.
   The tails represent arbitrary subsequent descent on either side.
   No externally supplied event number occurs in this order. -/
def earlierThan : List Nat → List Nat → Prop
  | x :: xs,y :: ys => x < y ∨ (x = y ∧ earlierThan xs ys)
  | _,_ => False

theorem irreflexive (xs : List Nat) : ¬ earlierThan xs xs := by
  induction xs with
  | nil => simp [earlierThan]
  | cons x xs ih => simp [earlierThan,ih]

theorem transitive (xs ys zs : List Nat) (h : earlierThan xs ys) (k : earlierThan ys zs) :
    earlierThan xs zs := by
  induction xs generalizing ys zs with
  | nil => contradiction
  | cons x xs ih =>
    cases ys with
    | nil => contradiction
    | cons y ys =>
      cases zs with
      | nil => contradiction
      | cons z zs =>
        rw [earlierThan] at h k ⊢
        rcases h with before | ⟨rfl,rest⟩
        · rcases k with next | ⟨rfl,_⟩
          · exact .inl (Nat.lt_trans before next)
          · exact .inl before
        · rcases k with next | ⟨rfl,tail⟩
          · exact .inl next
          · exact .inr ⟨rfl,ih _ _ rest tail⟩

theorem different (pre left right : List Nat) (x y : Nat) (h : x < y) :
    earlierThan (pre ++ x :: left) (pre ++ y :: right) := by
  induction pre with
  | nil => exact Or.inl h
  | cons n ns ih => exact Or.inr ⟨rfl,ih⟩

inductive Dependency : List Nat → List Nat → Prop where
  | read {m : MessageRules.Schema} {fromId useId x y : Nat} {pre left right : List Nat} :
    before m fromId (some useId) = true → index m fromId = some x → index m useId = some y →
    Dependency (pre ++ x :: left) (pre ++ y :: right)
  | chain {i j k} : Dependency i j → Dependency j k → Dependency i k

theorem strict {i j : List Nat} (h : Dependency i j) : earlierThan i j := by
  induction h with
  | read ok hx hy =>
    obtain ⟨_,_,ha,hb,lt⟩ := earlier _ _ _ ok
    have x := Option.some.inj (ha.symm.trans hx)
    have y := Option.some.inj (hb.symm.trans hy)
    exact different _ _ _ _ _ (by omega)
  | chain _ _ a b => exact transitive _ _ _ a b

theorem no_cycle (i : List Nat) : ¬ Dependency i i := fun h => irreflexive _ (strict h)

theorem direct (m : MessageRules.Schema) (cut : Nat) (name : Names.Word)
    (ok : entry m (some cut) name = true) (pre left right : List Nat) :
    ∃ f x y, Codebooks.findBy Field.name m.fields name = some f ∧
      index m (ReadOrder.owner f) = some x ∧ index m cut = some y ∧
      Dependency (pre ++ x :: left) (pre ++ y :: right) := by
  cases h : Codebooks.findBy Field.name m.fields name with
  | none => simp [entry,h] at ok
  | some f =>
    rw [entry,h] at ok
    have good : before m (ReadOrder.owner f) (some cut) = true := ok
    obtain ⟨x,y,hx,hy,_⟩ := earlier _ _ _ good
    exact ⟨f,x,y,rfl,hx,hy,.read good hx hy⟩

end ReadingRank
