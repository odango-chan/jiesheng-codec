import Causal

namespace Publication
open Guards Causal

/- A3-COMMON-007/014. Given one scheduled sequence in one direction,
   derive event ranks rather than assume them. Time zero is reserved for
   the acquire set at entry. An index outside the sequence is never
   accepted as a producer, regardless of the rank function there. -/
def outputs (xs : List Rule) := xs.map Rule.output

def Ordered (known : List Fact) (xs : List Rule) : Prop :=
  ∀ pre x post, xs = pre ++ x :: post →
    x.output ∉ known ∧ x.output ∉ outputs pre ∧
      ∀ k ∈ declared x.guard, k ∈ known ∨ k ∈ outputs pre

theorem check_append (known : List Fact) (left right : List Rule) :
    check known (left ++ right) = true ↔
      check known left = true ∧ check ((outputs left).reverse ++ known) right = true := by
  induction left generalizing known with
  | nil => simp [check,outputs]
  | cons x xs ih =>
    simp only [List.cons_append,check,Bool.and_eq_true,ih,outputs,List.map_cons,
      List.reverse_cons,List.append_assoc,List.singleton_append,and_assoc]

theorem ordered_exact (known : List Fact) (xs : List Rule) :
    check known xs = true ↔ Ordered known xs := by
  constructor
  · intro valid pre x post eq
    subst xs
    have h := ((check_append _ _ _).mp valid).2
    simp [check,List.all_eq_true] at h
    obtain ⟨⟨h1,h2⟩,hk,_⟩ := h
    exact ⟨h2,h1,fun k hm => (hk k hm).symm⟩
  · induction xs generalizing known with
    | nil => exact fun _ => rfl
    | cons x xs ih =>
      intro h
      obtain ⟨hf,_,hs⟩ := h [] x xs rfl
      have hreads : ∀ k ∈ declared x.guard, k ∈ known := by
        intro k hk
        exact (hs k hk).resolve_right (by simp [outputs])
      have tail : Ordered (x.output :: known) xs := by
        intro pre a post he
        obtain ⟨h1,h2,h3⟩ := h (x :: pre) a post (by simp [he])
        have fresh : a.output ≠ x.output ∧ a.output ∉ outputs pre := by
          simpa [outputs] using h2
        refine ⟨by simp [fresh.1,h1],fresh.2,?_⟩
        intro k hk
        rcases h3 k hk with him | him
        · exact .inl (List.mem_cons_of_mem _ him)
        · rcases List.mem_cons.mp him with eq | hm
          · exact .inl (List.mem_cons.mpr (.inl eq))
          · exact .inr hm
      simp only [check,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true]
      exact ⟨hf,fun k hk => hreads k hk,ih _ tail⟩

def rank (known : List Fact) (xs : List Rule) (k : Fact) :=
  if k ∈ known then 0 else (outputs xs).idxOf k + 1

theorem output_rank (known : List Fact) (pre post : List Rule) (x : Rule)
    (h : Ordered known (pre ++ x :: post)) :
    rank known (pre ++ x :: post) x.output = pre.length + 1 := by
  obtain ⟨hk,ho,_⟩ := h pre x post rfl
  unfold rank
  rw [if_neg hk]
  have order : outputs (pre ++ x :: post) = outputs pre ++ x.output :: outputs post := by
    simp [outputs]
  rw [order,List.idxOf_append,if_neg ho,List.idxOf_cons_self]
  simp [outputs]

theorem dependency_before (known : List Fact) (pre post : List Rule) (x : Rule) (k : Fact)
    (h : Ordered known (pre ++ x :: post)) (hk : k ∈ declared x.guard) :
    rank known (pre ++ x :: post) k < rank known (pre ++ x :: post) x.output := by
  rw [output_rank _ _ _ _ h]
  unfold rank
  split
  · omega
  · rename_i notKnown
    have earlier := ((h pre x post rfl).2.2 k hk).resolve_left notKnown
    have order : outputs (pre ++ x :: post) = outputs pre ++ x.output :: outputs post := by
      simp [outputs]
    rw [order,List.idxOf_append,if_pos earlier]
    have bound := List.idxOf_lt_length_of_mem earlier
    have size : (outputs pre).length = pre.length := by simp [outputs]
    omega

inductive EdgePath (xs : List Rule) : Fact → Fact → Prop
  | edge {pre x post k} : xs = pre ++ x :: post → k ∈ declared x.guard →
      EdgePath xs k x.output
  | trans {a b c} : EdgePath xs a b → EdgePath xs b c → EdgePath xs a c

theorem strict_path {known : List Fact} {xs : List Rule} {a b : Fact}
    (valid : check known xs = true) (h : EdgePath xs a b) :
    rank known xs a < rank known xs b := by
  induction h with
  | edge he hk =>
    subst xs
    exact dependency_before _ _ _ _ _ ((ordered_exact _ _).mp valid) hk
  | trans _ _ ih it => exact Nat.lt_trans ih it

theorem acyclic {known : List Fact} {xs : List Rule}
    (h : check known xs = true) (a : Fact) : ¬ EdgePath xs a a :=
  fun cycle => Nat.lt_irrefl _ (strict_path h cycle)

theorem guard_read_before (known : List Fact) (pre post : List Rule) (x : Rule)
    (env : Store) (fuel : Nat) (k : Fact)
    (h : check known (pre ++ x :: post) = true)
    (read : k ∈ (run env x.guard fuel).reads) :
    rank known (pre ++ x :: post) k < pre.length + 1 := by
  have order := (ordered_exact _ _).mp h
  have before := dependency_before _ _ _ _ _ order (declared_only _ _ _ _ read)
  rwa [output_rank _ _ _ _ order] at before

end Publication
