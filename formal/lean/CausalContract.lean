import Publication
import Evidence

namespace CausalContract

/- A3-COMMON-014 parent-facing contracts for one guarded causal
   context and one direction. The first packages successful execution
   of a certified finite schedule: every guard completes within the
   reserved fuel, outputs are published once, every read refers to a
   known or earlier output, and the output graph is acyclic. The second
   packages uniqueness and stability of the decision obtained from the
   actually read facts. -/
theorem schedule_contract (xs : List Causal.Rule) (seen : List Guards.Fact)
    (s : Guards.Store) (fuel : Nat)
    (valid : Causal.check seen xs = true) (ready : Causal.Ready s seen)
    (enough : Causal.reserve xs ≤ fuel) :
    (Causal.execute s fuel xs).length = xs.length ∧
    Causal.Completed (Causal.execute s fuel xs) ∧
    Publication.Ordered seen xs ∧
    (∀ a, ¬ Publication.EdgePath xs a a) ∧
    (∀ pre x post env k,
      xs = pre ++ x :: post →
      k ∈ (Guards.run env x.guard fuel).reads →
      Publication.rank seen xs k < pre.length + 1) := by
  obtain ⟨hlen,hcomp⟩ := Causal.schedule_progress xs seen s fuel valid ready enough
  refine ⟨hlen,hcomp,(Publication.ordered_exact seen xs).mp valid,
    Publication.acyclic valid,?_⟩
  intro pre x post env k eq read
  have hvalid : Causal.check seen (pre ++ x :: post) = true := by
    simpa [eq] using valid
  have h := Publication.guard_read_before seen pre post x env fuel k hvalid read
  simpa [eq] using h

theorem decision_contract {α : Type}
    (rows : List (Decision.Row Bool α)) (e : Guards.Guard)
    (s t : Guards.Store) (fuel : Nat)
    (same : ∀ k ∈ (Guards.run s e fuel).reads, s k = t k) :
    Causal.decideRows rows (Guards.run s e fuel) =
      Causal.decideRows rows (Guards.run t e fuel) ∧
    (∀ a b : Bool, ∀ r u : Decision.Row Bool α,
      (Guards.run s e fuel).result = .ok a →
      (Guards.run t e fuel).result = .ok b →
      Decision.Effective a rows r → Decision.Effective b rows u → r = u) := by
  constructor
  · exact Causal.equal_prefix rows e s t fuel same
  · intro a b r u ha hb hr hu
    exact Causal.unique_target same ha hb hr hu

theorem stable_decision_contract {α : Type}
    (rows : List (Decision.Row Bool α)) (e : Guards.Guard)
    (s t : Guards.Store) (n : Nat)
    (growth : Evidence.Extends s t)
    (settled : ¬ Evidence.Unresolved (Guards.run s e n))
    (b : Bool) (hs : (Guards.run s e n).result = .ok b)
    (r u : Decision.Row Bool α)
    (hr : Decision.Effective b rows r) (hu : Decision.Effective b rows u) :
    Causal.decideRows rows (Guards.run t e n) =
      Causal.decideRows rows (Guards.run s e n) ∧ r = u := by
  have st := Evidence.stable e n growth settled
  have same : ∀ k ∈ (Guards.run s e n).reads, s k = t k := by
    intro k hk
    have hns : s k ≠ .pending := by
      intro hp
      exact settled ⟨k,Evidence.demanded_pending s e n k hp hk⟩
    have ht := growth k hns
    exact ht.symm
  have htResult : (Guards.run t e n).result = .ok b := by
    rw [st]
    exact hs
  exact ⟨Evidence.decision_stable rows e n growth settled,
    Causal.unique_target same hs htResult hr hu⟩

end CausalContract
