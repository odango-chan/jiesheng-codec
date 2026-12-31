import Expansion

namespace Associations
open Expansion

/- Historical #28 A2-COMMON-004. Factoring and source inference are
   different operations. A common optional marker retains omission.
   Inferring an actual discriminator requires a unique common read. -/
structure Read where
  site : Address
  occurrence : List (Nat × Nat)
  space : Nat
  direction : Bool
  slice : Option (Nat × Nat)
  producer : Nat
  deriving DecidableEq

structure Predicate where
  operand : Read
  codes : List Nat
  clause : Origin
  deriving DecidableEq

structure Arm (α : Type) where
  member : Nat
  tests : List Predicate
  provenance : Origin
  action : α
  deriving DecidableEq

variable {α : Type}

def factor : List (Option Read × Arm α) → Option (Option Read × List (Arm α))
  | [] => none
  | (s,a) :: xs =>
    if xs.all (fun p => decide (p.1 = s)) then some (s,a :: xs.map Prod.snd)
    else none

theorem restore_pairs (s : Option Read) (xs : List (Option Read × Arm α))
    (h : ∀ p ∈ xs, p.1 = s) :
    (xs.map Prod.snd).map (fun a => (s,a)) = xs := by
  induction xs with
  | nil => rfl
  | cons p ps ih =>
    rcases p with ⟨t,a⟩
    have ht : t = s := h _ List.mem_cons_self
    subst t
    rw [List.map_cons,List.map_cons,ih (fun p hp => h p (List.mem_cons_of_mem _ hp))]

theorem factoring (xs : List (Option Read × Arm α)) (s : Option Read) (ys : List (Arm α))
    (h : factor xs = some (s,ys)) : ys.map (fun a => (s,a)) = xs := by
  cases xs with
  | nil => simp [factor] at h
  | cons x xs =>
    obtain ⟨t,a⟩ := x
    by_cases he : ∀ p ∈ xs, p.1 = t
    · have ok : xs.all (fun p => decide (p.1 = t)) = true := by
        simpa [List.all_eq_true] using he
      simp only [factor,ok,if_true,Option.some.injEq,Prod.mk.injEq] at h
      obtain ⟨rfl,rfl⟩ := h
      rw [List.map_cons,restore_pairs _ _ he]
    · have bad : ¬ xs.all (fun p => decide (p.1 = t)) = true := by
        simpa only [List.all_eq_true,decide_eq_true_eq] using he
      rw [factor,if_neg bad] at h
      contradiction

def reads (a : Arm α) := a.tests.map Predicate.operand

def intersection : List (Arm α) → List Read
  | [] => []
  | a :: rest =>
    (reads a).filter fun k => rest.all fun b => decide (k ∈ reads b)

theorem intersection_exact (a : Arm α) (rest : List (Arm α)) (k : Read) :
    k ∈ intersection (a :: rest) ↔ ∀ b ∈ a :: rest, k ∈ reads b := by
  simp [intersection,List.all_eq_true]

def inferRead (xs : List (Arm α)) : Option Read :=
  match intersection xs with
  | [] => none
  | k :: ks => if ks.all (fun x => decide (x = k)) then some k else none

theorem common_exact (a : Arm α) (rest : List (Arm α)) (k : Read) :
    inferRead (a :: rest) = some k ↔
      (∀ b ∈ a :: rest, k ∈ reads b) ∧
      ∀ x, (∀ b ∈ a :: rest, x ∈ reads b) → x = k := by
  simp only [← intersection_exact]
  unfold inferRead
  cases intersection (a :: rest) with
  | nil => simp
  | cons y ys =>
    change (if ys.all (fun x => decide (x = y)) then some y else none) = some k ↔ _
    constructor
    · intro h
      split at h
      · rename_i all
        have eq := Option.some.inj h
        subst k
        refine ⟨List.mem_cons_self,?_⟩
        intro x hx
        rcases List.mem_cons.mp hx with he | he
        · exact he
        · exact of_decide_eq_true (List.all_eq_true.mp all x he)
      · contradiction
    · rintro ⟨_,hu⟩
      have eq : y = k := hu _ List.mem_cons_self
      subst k
      have all : ys.all (fun x => decide (x = y)) = true := by
        apply List.all_eq_true.mpr
        intro x hx
        exact decide_eq_true (hu x (List.mem_cons_of_mem _ hx))
      rw [if_pos all]

/- Reverse lookup by fully qualified target. Retain every predicate
   in order, including non-primary operands. No first-wins policy. -/
structure Binding where
  target : Read
  clauses : List Predicate

def recover (table : List Binding) (target : Read) : Option (List Predicate) :=
  match table.filter (fun b => decide (b.target = target)) with
  | [b] => some b.clauses
  | _ => none

theorem recovery_exact (table : List Binding) (target : Read) (ps : List Predicate) :
    recover table target = some ps ↔
    ∃ b, table.filter (fun x => decide (x.target = target)) = [b] ∧ b.clauses = ps := by
  unfold recover
  cases table.filter (fun x => decide (x.target = target)) with
  | nil => simp
  | cons b rest => cases rest <;> simp

/- A singleton comparison is justified by a single recovered code
   (including zero). Contradiction, absence and delayed knowledge
   remain separate, even on an unselected alternative. -/
inductive Datum (α : Type) where
  | known (x : α)
  | absent
  | pending
  | contradiction (code : Nat)
  deriving DecidableEq

def compareWith (test : Nat → Bool) : Datum Nat → Datum Bool
  | .known n => .known (test n)
  | .absent => .absent
  | .pending => .pending
  | .contradiction i => .contradiction i

def lookup (s : Read → Datum Nat) (p : Predicate) :=
  compareWith (fun n => decide (n ∈ p.codes)) (s p.operand)

def specialize (s : Read → Datum Nat) (p : Predicate) :=
  match p.codes with
  | [v] => compareWith (fun n => n == v) (s p.operand)
  | _ => lookup s p

theorem singleton_exact (s : Read → Datum Nat) (p : Predicate) :
    specialize s p = lookup s p := by
  cases h : p.codes with
  | nil => simp [specialize,h]
  | cons v vs =>
    cases vs with
    | cons => simp [specialize,h]
    | nil =>
      have eq : (fun n : Nat => n == v) = (fun n : Nat => decide (n ∈ [v])) := by
        funext n
        apply Bool.eq_iff_iff.mpr
        simp
      simp only [specialize,h,lookup,eq]

def evaluate (f : Predicate → Datum Bool) : List Predicate → Datum Bool
  | [] => .known true
  | p :: ps =>
    match f p with
    | .known true => evaluate f ps
    | r => r

theorem all_predicates (s : Read → Datum Nat) (ps : List Predicate) :
    evaluate (specialize s) ps = evaluate (lookup s) ps :=
  congrArg (fun f => evaluate f ps) (funext (singleton_exact s))

def source : Read := ⟨⟨1,2,3,4⟩,[(4,0)],1,false,some (0,8),2⟩

theorem association_controls :
    let p : Predicate := ⟨source,[0],⟨1,[2]⟩⟩
    let a : Arm Nat := ⟨9,[p],⟨1,[3]⟩,7⟩
    let b : Arm Nat := ⟨2,[{p with codes := [1]}],⟨1,[4]⟩,0⟩
    inferRead [a,b] = some source ∧
    inferRead [a,{b with tests := [{p with operand := {source with producer := 3}}]}] = none ∧
    factor [(none,a),(some source,b)] = none ∧
    recover [⟨source,[p]⟩,⟨source,[p]⟩] source = none ∧
    specialize (fun _ => .known 0) p = .known true ∧
    specialize (fun _ => .absent) p = .absent := by decide

end Associations
