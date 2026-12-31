import ListAuthor

namespace ListShape
open Vocabulary ListAuthor ListOptions Expressions

/- Distinct generated fields and the single selected stopping arm,
   including every number of COUNT_MAP rows. -/
abbrev tags := singular .sequenceOf
abbrev choices := arms .sequenceOf

theorem split_tags (xs ys : List Child) : tags (xs ++ ys) = tags xs ++ tags ys := by
  simp [tags,singular]

theorem split_choices (xs ys : List Child) : choices (xs ++ ys) = choices xs ++ choices ys := by
  simp [choices,arms]

theorem tag_range (i : Nat) (ts : List Tree) (small : ts.length ≤ 1) :
    (tags (block i ts)).Sublist [i] := by
  cases ts with
  | nil => exact List.nil_sublist _
  | cons t ts =>
    have eq : ts = [] := by simpa using small
    subst ts
    unfold tags singular
    rw [show (block i [t]).map Prod.fst = [i] from rfl,List.filter_cons]
    split
    · exact List.Sublist.refl _
    · exact List.nil_sublist _

theorem maps (ts : List Tree) : tags (block 8 ts) = [] := by
  induction ts with
  | nil => rfl
  | cons t ts ih =>
    change tags ([(8,t)] ++ block 8 ts) = []
    rw [split_tags,ih] <;> rfl

theorem single_size (s : Option Types.BoundRule) : (sizeTerms s).length ≤ 1 := by
  cases s with
  | none => decide
  | some b => cases b <;> exact Nat.le_refl 1

theorem single_option {α : Type} (v : Option α) (f : α → Tree) :
    (v.toList.map f).length ≤ 1 := by
  cases v <;> simp

theorem distinct (ns : Naming) (p : Policy) : (tags (render ns p)).Nodup := by
  have stopTag : (tags [signal ns p.mode]).Sublist [(signal ns p.mode).1] := by
    cases p.mode <;> exact List.Sublist.refl _
  have base := (tag_range 1 _ (single_size p.size)).append stopTag
  have c := base.append (tag_range 5 _ (single_option p.cap numberTerm))
  have b := c.append (tag_range 6 _ (single_option p.below numberTerm))
  have a := b.append (tag_range 7 _ (single_option p.allow flagTerm))
  have l := a.append (tag_range 9 _ (single_option p.logical (nameTerm ns)))
  simp only [render,split_tags,maps,List.append_nil]
  apply List.Nodup.sublist l
  cases p.mode with
  | counted => exact (by decide : [1,2,5,6,7,9].Nodup)
  | untilEnd => exact (by decide : [1,3,5,6,7,9].Nodup)
  | terminator => exact (by decide : [1,4,5,6,7,9].Nodup)

theorem neutral (i : Nat) (ts : List Tree) (h : ∀ t, choices [(i,t)] = []) :
    choices (block i ts) = [] := by
  induction ts with
  | nil => rfl
  | cons t ts ih =>
    change choices ([(i,t)] ++ block i ts) = []
    rw [split_choices,h,ih] <;> rfl

theorem single_arm (ns : Naming) (p : Policy) : (choices (render ns p)).length ≤ 1 := by
  simp only [render,split_choices,neutral 1 _ (fun _ => rfl),neutral 5 _ (fun _ => rfl),
    neutral 6 _ (fun _ => rfl),neutral 7 _ (fun _ => rfl),neutral 8 _ (fun _ => rfl),
    neutral 9 _ (fun _ => rfl),List.nil_append,List.append_nil]
  cases p.mode <;> exact Nat.le_refl 1

end ListShape
