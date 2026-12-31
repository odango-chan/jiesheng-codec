import Causal

namespace Evidence
open Guards

/- A3-COMMON-007/014. A completion may supply missing internal
   observations. It cannot change absence, an observed default, or
   an established contradiction. No assumption about the unread
   suffix is needed beyond this preservation of acquired evidence. -/
def Extends (s t : Store) : Prop := ∀ k, s k ≠ .pending → t k = s k

def Unresolved (r : Report) := ∃ k, r.result = .fail (.unavailable k)

theorem demanded_pending (s : Store) (e : Guard) (n : Nat) (k : Fact)
    (pending : s k = .pending) (visited : k ∈ (run s e n).reads) :
    (run s e n).result = .fail (.unavailable k) := by
  induction e generalizing n with
  | literal => simp [run] at visited
  | ask q =>
    cases n with
    | zero => simp [run] at visited
    | succ n =>
      have he : k = q := by simpa [run] using visited
      subst q
      simp [run,pending,observe]
  | branch t a b it ia ib =>
    cases ho : (run s t n).result with
    | fail err =>
      have hv : k ∈ (run s t n).reads := by simpa [run,thenDo,ho] using visited
      have eq := it n hv
      rw [ho] at eq
      simpa [run,thenDo,ho] using eq
    | ok v =>
      have no : k ∉ (run s t n).reads := by
        intro hv
        have bad := it n hv
        rw [ho] at bad
        contradiction
      cases v with
      | true =>
        simp [run,thenDo,ho,no] at visited
        simpa [run,thenDo,ho] using ia _ visited
      | false =>
        simp [run,thenDo,ho,no] at visited
        simpa [run,thenDo,ho] using ib _ visited

theorem stable {s t : Store} (e : Guard) (n : Nat) (extendsStore : Extends s t)
    (settled : ¬ Unresolved (run s e n)) : run t e n = run s e n := by
  symm
  apply replay
  intro k hk
  exact (extendsStore k (fun h => settled ⟨k,demanded_pending _ _ _ _ h hk⟩)).symm

theorem incompatible_actions {s a b : Store} (e : Guard) (n : Nat)
    (ha : Extends s a) (hb : Extends s b)
    (diff : (run a e n).result ≠ (run b e n).result) :
    Unresolved (run s e n) := by
  by_cases h : Unresolved (run s e n)
  · exact h
  · exact False.elim (diff (congrArg Report.result
      ((stable e n ha h).trans (stable e n hb h).symm)))

/- A conservative branch join carries exactly those non-pending
   observations common to both arms. Occurrence paths are part of k. -/
def common (a b : Store) : Store := fun k => if a k = b k then a k else .pending

theorem join_exact (a b : Store) (k : Fact) (v : Knowledge) (hv : v ≠ .pending) :
    common a b k = v ↔ a k = v ∧ b k = v := by
  unfold common
  split
  · rename_i h
    simp [h]
  · rename_i h
    exact iff_of_false (Ne.symm hv) (fun p => h (p.1.trans p.2.symm))

theorem join_extends (a b : Store) :
    Extends (common a b) a ∧ Extends (common a b) b := by
  constructor
  · intro k hk
    exact ((join_exact a b k (common a b k) hk).mp rfl).1
  · intro k hk
    exact ((join_exact a b k (common a b k) hk).mp rfl).2

theorem join_replay (a b : Store) (e : Guard) (fuel : Nat)
    (settled : ¬ Unresolved (run (common a b) e fuel)) :
    run a e fuel = run b e fuel :=
  (stable _ _ (join_extends a b).1 settled).trans (stable _ _ (join_extends a b).2 settled).symm

theorem decision_stable {α : Type} (rows : List (Decision.Row Bool α))
    {s t : Store} (e : Guard) (n : Nat) (growth : Extends s t)
    (settled : ¬ Unresolved (run s e n)) :
    Causal.decideRows rows (run t e n) = Causal.decideRows rows (run s e n) :=
  congrArg _ (stable _ _ growth settled)

theorem prior_instance (s : Store) (e : Guard) (n : Nat) (k : Fact) (b : Bool)
    (fresh : ∀ q ∈ declared e, q.path ≠ k.path) :
    run (Causal.publish s k b) e n = run s e n := by
  apply noninterference
  intro q hq
  have hn : q ≠ k := fun he => fresh q hq (congrArg Fact.path he)
  simp [Causal.publish,hn]

theorem evidence_controls :
    let s : Store := fun _ => .pending
    let a := Causal.publish s probe true
    let b := Causal.publish s probe false
    common a b probe = .pending ∧
    run (common a b) (.ask probe) 1 = ⟨.fail (.unavailable probe),0,[probe]⟩ ∧
    run (common a b) (either (.literal true) (.ask probe)) 1 =
      ⟨.ok true,1,[]⟩ ∧
    run a (.ask probe) 1 ≠ run b (.ask probe) 1 := by decide

end Evidence
