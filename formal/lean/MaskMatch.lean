import Aliases

namespace MaskMatch
open ObjectRows

/- §4.5.1. Values are already masked. This is an unrestricted word
   criterion. Reachability of the full tuple is a separate test below. -/
def normalized (t : Test) := (t.code &&& t.mask) = t.code

def overlap (a b : Test) := (((a.code ^^^ b.code) &&& a.mask) &&& b.mask) = 0

theorem necessary (a b : Test) (x : Nat)
    (hx : (x &&& a.mask) = a.code) (hy : (x &&& b.mask) = b.code) :
    overlap a b := by
  unfold overlap
  rw [← hx,← hy]
  apply Nat.eq_of_testBit_eq
  intro i
  simp only [Nat.testBit_and,Nat.testBit_xor,Nat.zero_testBit]
  cases x.testBit i <;> cases a.mask.testBit i <;> cases b.mask.testBit i <;> decide

theorem common (a b : Test) (ha : normalized a) (hb : normalized b)
    (ok : overlap a b) : ((a.code ||| b.code) &&& a.mask) = a.code := by
  apply Nat.eq_of_testBit_eq
  intro i
  have x := congrArg (fun n : Nat => n.testBit i) ha
  have y := congrArg (fun n : Nat => n.testBit i) hb
  have z := congrArg (fun n : Nat => n.testBit i) ok
  simp only [Nat.testBit_and,Nat.testBit_or,Nat.testBit_xor,Nat.zero_testBit] at x y z ⊢
  cases ea : a.code.testBit i <;> cases eb : b.code.testBit i <;>
    cases ma : a.mask.testBit i <;> cases mb : b.mask.testBit i <;>
    simp [ea,eb,ma,mb] at *

theorem intersection (a b : Test) (ha : normalized a) (hb : normalized b) :
    (∃ x : Nat, (x &&& a.mask) = a.code ∧ (x &&& b.mask) = b.code) ↔ overlap a b := by
  constructor
  · rintro ⟨x,h,k⟩
    exact necessary a b x h k
  · intro h
    have swapped : overlap b a := by
      unfold overlap at *
      rw [Nat.xor_comm,Nat.and_assoc,Nat.and_comm b.mask,← Nat.and_assoc]
      exact h
    refine ⟨a.code ||| b.code,common _ _ ha hb h,?_⟩
    rw [Nat.or_comm]
    exact common _ _ hb ha swapped

def collisions (keys : List Key) (a b : List Test) :=
  keys.filter fun k => tuple a k && tuple b k

theorem on_domain (keys : List Key) (a b : List Test) (k : Key) :
    k ∈ collisions keys a b ↔ k ∈ keys ∧ matchesKey a k ∧ matchesKey b k := by
  simp only [collisions,List.mem_filter,Bool.and_eq_true,tuple_exact]

theorem disjoint (keys : List Key) (a b : List Test) :
    collisions keys a b = [] ↔ ∀ k ∈ keys, matchesKey a k → ¬ matchesKey b k := by
  simp only [List.eq_nil_iff_forall_not_mem,on_domain,not_and]

theorem controls :
    let a : Test := ⟨2,2⟩
    let b : Test := ⟨1,1⟩
    overlap a b ∧ collisions [[0],[1],[2]] [a] [b] = [] ∧
    collisions [[0],[1],[2],[3]] [a] [b] = [[3]] ∧
    collisions [[3,0],[3,1]] [a,⟨1,1⟩] [b,⟨0,1⟩] = [] := by
  exact ⟨rfl,rfl,rfl,rfl⟩

end MaskMatch
