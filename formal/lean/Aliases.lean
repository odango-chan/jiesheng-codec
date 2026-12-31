import ObjectRows

namespace Aliases
open Decision Inverse

/- A-F1. Alias classes and their representative are bound independently
   of the runtime payload. A class identity must include the meaning of
   the key, not just the target member. Evidence filtering precedes
   canonicalization. No payload test is available to this algorithm. -/
variable {K T : Type}

def UniqueAt (rs : List (Row K T)) (k : K) :=
  ∀ x ∈ rs, ∀ y ∈ rs, x.test k = true → y.test k = true → x = y

theorem permute {xs ys : List (Row K T)} (k : K) (p : xs.Perm ys)
    (u : UniqueAt xs k) : select k xs = select k ys := by
  have v : UniqueAt ys k :=
    fun x hx y hy => u x (p.mem_iff.mpr hx) y (p.mem_iff.mpr hy)
  cases h : select k xs with
  | none =>
    apply Eq.symm
    exact (miss _ _).mpr (fun x hx => (miss _ _).mp h x (p.mem_iff.mpr hx))
  | some r =>
    obtain ⟨hr,ok⟩ := (unordered _ _ u _).mp h
    exact ((unordered _ _ v _).mpr ⟨p.mem_iff.mp hr,ok⟩).symm

structure Policy (K : Type) where
  classId : K → Nat
  canonical : Nat → Option K

variable [DecidableEq K]

def resolve (a : Policy K) : List K → Option K
  | [] => none
  | [k] => some k
  | x :: y :: rest =>
    let keys := x :: y :: rest
    if keys.all (fun k => a.classId k == a.classId x) then
      (a.canonical (a.classId x)).filter (fun k => decide (k ∈ keys))
    else none

theorem several (a : Policy K) (x y k : K) (rest : List K) :
    resolve a (x :: y :: rest) = some k ↔
      k ∈ x :: y :: rest ∧ a.canonical (a.classId x) = some k ∧
      ∀ z ∈ x :: y :: rest, a.classId z = a.classId x := by
  rw [resolve]
  split
  · rename_i yes
    have all : ∀ z ∈ x :: y :: rest, a.classId z = a.classId x := by
      simpa only [List.all_eq_true,beq_iff_eq] using yes
    rw [and_iff_left all]
    cases a.canonical (a.classId x) with
    | none => simp
    | some j =>
      by_cases h : j ∈ x :: y :: rest
      · have hf : (some j).filter (fun z => decide (z ∈ x :: y :: rest)) = some j := by
          simp only [Option.filter,decide_eq_true_eq,if_pos h]
        rw [hf,Option.some.injEq]
        exact ⟨fun e => ⟨e ▸ h,e⟩,And.right⟩
      · have hf : (some j).filter (fun z => decide (z ∈ x :: y :: rest)) = none := by
          simp only [Option.filter,decide_eq_true_eq,if_neg h]
        rw [hf]
        constructor
        · intro he; contradiction
        · rintro ⟨mem,eq⟩
          obtain rfl := Option.some.inj eq
          contradiction
  · rename_i no
    constructor
    · intro he; contradiction
    · rintro ⟨_,_,all⟩
      exact False.elim (no (by simpa only [List.all_eq_true,beq_iff_eq] using all))

theorem selected (a : Policy K) (keys : List K) (k : K)
    (ok : resolve a keys = some k) :
    k ∈ keys ∧ ∀ z ∈ keys, a.classId z = a.classId k := by
  match keys with
  | [] => contradiction
  | [x] =>
    obtain rfl := Option.some.inj ok
    simp
  | x :: y :: rest =>
    obtain ⟨mem,_,all⟩ := (several _ _ _ _ _).mp ok
    exact ⟨mem,fun z hz => (all z hz).trans (all k mem).symm⟩

theorem same_meaning (a : Policy K) (keys : List K) (meaning : K → T)
    (typed : ∀ x ∈ keys, ∀ y ∈ keys, a.classId x = a.classId y → meaning x = meaning y)
    (k : K) (ok : resolve a keys = some k) :
    ∀ z ∈ keys, meaning z = meaning k := by
  obtain ⟨member,all⟩ := selected _ _ _ ok
  exact fun z hz => typed z hz k member (all z hz)

def attempt (a : Policy K) (t : Table K) (keys : List K) : Nat → Forward.Trace K
  | 0 => ⟨false,[],.inverseDenied⟩
  | n+1 =>
    match resolve a keys with
    | none => ⟨true,[],.invalid⟩
    | some k => Forward.forward t k true n

theorem recheck (a : Policy K) (t : Table K) (domain : List K)
    (request : Request K) (evidence : K → Bool) (k : K) (n left : Nat)
    (ok : resolve a (index t domain request evidence) = some k)
    (paid : (visits k t.rows).length + left = n) :
    let billed := attempt a t (index t domain request evidence) (n+1)
    billed.inversePaid = true ∧ billed.rows = visits k t.rows ∧
      evidence k = true ∧ ∃ e, Chosen t k e ∧ permits request k e = true ∧
      billed.result = .handoff k e left := by
  obtain ⟨_,ev,e,he,perm⟩ := (index_exact _ _ _ _ _).mp (selected _ _ _ ok).1
  simp only [attempt,ok]
  refine ⟨rfl,?_,ev,e,he,perm,(Forward.delivered _ _ _ _ _ _).mpr ⟨he,paid⟩⟩
  rw [Forward.forward_paid,List.take_of_length_le (by omega)]

theorem no_trial (a : Policy K) (t : Table K) (keys : List K)
    (k : K) (n site : Nat) (ok : resolve a keys = some k) :
    (attempt a t keys (n+1)).result = .denied site ↔
      (visits k t.rows)[n]? = some site := by
  simp only [attempt,ok,Forward.refused]

theorem controls :
    let distinct : Policy Nat := ⟨id,fun _ => some 3⟩
    let shared : Policy Nat := ⟨fun _ => 13,fun _ => some 5⟩
    resolve distinct [3,5] = none ∧ resolve shared [3,5] = some 5 ∧
      resolve shared [5,3] = some 5 ∧ resolve shared [3] = some 3 ∧
      resolve shared [3,7] = none ∧ resolve shared [] = none := by decide

end Aliases
