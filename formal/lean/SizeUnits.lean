import Derivation
import Declarations

namespace SizeUnits
open Derivation

/- A2-COMMON-004, #28 SC-P2 and QM-P2. After element validation,
   retain only size-relevant evidence. The packed object profile uses
   minimal storage with zero spare bits. A counted sequence uses the
   actual list of element widths, each required to match the stride. -/
inductive Shape where
  | packed (logical storageOctets spare padValue : Nat)
  | bytes (octets : Nat)
  | sequenceOf (stride : Nat) (widths : List Nat)

def unitOf : Shape → UnitOf
  | .packed _ _ _ _ => .bits
  | .bytes _ => .octets
  | .sequenceOf w _ => .items w

def amount : Shape → Nat
  | .packed n _ _ _ | .bytes n => n
  | .sequenceOf _ xs => xs.length

def span : Shape → Nat
  | .packed n _ _ _ => n
  | .bytes n => n*8
  | .sequenceOf _ xs => xs.sum

def checked : Shape → Bool
  | .packed n m k v => decide (n+k = m*8 ∧ k < 8 ∧ v = 0)
  | .bytes _ => true
  | .sequenceOf w xs => decide (0 < w) && xs.all fun x => decide (x = w)

theorem elements (w : Nat) (xs : List Nat) (h : ∀ x ∈ xs, x = w) :
    xs.sum = xs.length * w := by
  induction xs with
  | nil => simp
  | cons x xs ih =>
    have hx := h x List.mem_cons_self
    have ht := ih (fun i hi => h i (List.mem_cons_of_mem _ hi))
    rw [List.sum_cons,List.length_cons,hx,ht,Nat.succ_mul,Nat.add_comm]

theorem measured (x : Shape) (ok : checked x = true) :
    0 < scale (unitOf x) ∧ span x = amount x * scale (unitOf x) := by
  cases x with
  | packed => simp [scale,unitOf,span,amount]
  | bytes => exact ⟨Nat.zero_lt_succ 7,rfl⟩
  | sequenceOf w xs =>
    simp only [checked,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true] at ok
    exact ⟨ok.1,elements w xs ok.2⟩

theorem unique_padding (n m k v m' k' v' : Nat)
    (a : checked (.packed n m k v) = true) (b : checked (.packed n m' k' v') = true) :
    m = m' ∧ k = k' ∧ v = v' := by
  simp only [checked,decide_eq_true_eq] at a b
  omega

structure Bounds where
  unit : UnitOf
  lo : Nat
  hi : Nat

def accepts (u : UnitOf) (n : Nat) (a b : Bounds) : Bool :=
  if a.unit = u ∧ b.unit = u then
    match Declarations.narrow a.lo a.hi b.lo b.hi with
    | none => false
    | some (i,j) => decide (i ≤ n ∧ n ≤ j)
  else false

def admitted (x : Shape) (a : Bounds) :=
  a.unit = unitOf x ∧ a.lo ≤ amount x ∧ amount x ≤ a.hi

theorem intersection (x : Shape) (a b : Bounds) :
    accepts (unitOf x) (amount x) a b = true ↔ admitted x a ∧ admitted x b := by
  have exactBounds := Declarations.constraint_intersection a.lo a.hi b.lo b.hi (amount x)
  by_cases h : a.unit = unitOf x ∧ b.unit = unitOf x
  · rw [accepts,if_pos h]
    simp only [admitted,h.1,h.2,true_and,← exactBounds]
    cases Declarations.narrow a.lo a.hi b.lo b.hi with
    | none => simp
    | some p => cases p <;> simp [and_assoc]
  · rw [accepts,if_neg h]
    exact ⟨by intro he; contradiction, fun he => False.elim (h ⟨he.1.1,he.2.1⟩)⟩

def finish (x : Shape) (a b : Bounds) (p cap : Nat) :=
  if checked x && accepts (unitOf x) (amount x) a b then
    Frames.decodeEnd p 0 0 (scale (unitOf x)) (amount x) cap
  else none

theorem exact_set (x : Shape) (a b : Bounds) (p cap q : Nat) :
    finish x a b p cap = some q ↔
    checked x = true ∧ admitted x a ∧ admitted x b ∧
    p + span x ≤ cap ∧ q = p + span x := by
  unfold finish
  split
  · rename_i ok
    simp only [Bool.and_eq_true,intersection] at ok
    obtain ⟨hs,hw⟩ := measured x ok.1
    simp only [exact_window,hw,ok.1,ok.2.1,ok.2.2,hs,true_and]
  · rename_i bad
    simp only [Bool.and_eq_true,intersection] at bad
    constructor
    · intro h; contradiction
    · rintro ⟨ok,ha,hb,_⟩
      exact False.elim (bad ⟨ok,ha,hb⟩)

theorem amount_recovered (x : Shape) (a b : Bounds) (p cap q : Nat)
    (h : finish x a b p cap = some q) :
    Frames.measure 0 (q-p) (scale a.unit) = some (amount x) := by
  obtain ⟨ok,ha,_,_,rfl⟩ := (exact_set _ _ _ _ _ _).mp h
  obtain ⟨hs,hw⟩ := measured x ok
  rw [ha.1,Frames.measure_exact _ _ _ _ hs]
  simp [hw]

theorem extent_controls :
    let bits : Bounds := ⟨.bits,0,64⟩
    let two : Bounds := ⟨.items 16,2,2⟩
    finish (.packed 11 2 5 0) bits bits 1 12 = some 12 ∧
    finish (.packed 11 2 5 1) bits bits 1 12 = none ∧
    finish (.packed 0 0 0 0) bits bits 8 8 = some 8 ∧
    finish (.sequenceOf 16 [16,16]) two two 0 32 = some 32 ∧
    finish (.sequenceOf 16 [16,16]) two two 0 31 = none ∧
    finish (.sequenceOf 16 [8,24]) two two 0 32 = none ∧
    checked (.sequenceOf 0 []) = false ∧
    accepts (.items 8) 2 ⟨.octets,2,2⟩ ⟨.items 8,2,2⟩ = false := by decide

end SizeUnits
