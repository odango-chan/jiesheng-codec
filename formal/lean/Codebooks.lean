import Types
import Catalogue

namespace Codebooks
open Types Catalogue

/- A2-COMMON-004, #28 BT-P1. A one-bit default needs a wire
   binding or a checked allocation, plus both distinct codes.
   The two ports are named explicitly. Keep their polarity. -/
inductive Evidence where
  | hostOnly | wire | allocated
  deriving DecidableEq

structure BoolMap where
  zeroPort : Nat
  onePort : Nat
  reason : Evidence
  deriving DecidableEq

def binary (m : BoolMap) :=
  decide (m.reason ≠ .hostOnly ∧ m.zeroPort < 2 ∧ m.onePort < 2 ∧ m.zeroPort ≠ m.onePort)

def inferBool (m : BoolMap) (opts : FieldOptions) : Option (BoolMap × Element) :=
  if binary m && decide (opts.carrier = .boolean ∧ opts.bits = none) then
    (interpret {opts with bits := some 1}).map (fun e => (m,e))
  else none

theorem polarity (m : BoolMap) :
    binary m = true ↔ m.reason ≠ .hostOnly ∧
      (m.zeroPort = 0 ∧ m.onePort = 1 ∨ m.zeroPort = 1 ∧ m.onePort = 0) := by
  simp only [binary,decide_eq_true_eq]
  constructor <;> rintro ⟨hr,h⟩ <;> exact ⟨hr,by omega⟩

theorem mapped {α β : Type} (f : α → β) (a : Option α) (b : β) :
    a.map f = some b ↔ ∃ x, a = some x ∧ f x = b := by
  cases a <;> simp

theorem boolean_exact (m : BoolMap) (opts : FieldOptions) (b : Option (Option Bool)) :
    inferBool m opts = some (m,.boolean b) ↔
      binary m = true ∧ opts = {carrier := .boolean, boolean := b} := by
  cases opts with
  | mk c w v i s o =>
    by_cases h : binary m = true ∧ c = .boolean ∧ w = none
    · obtain ⟨hm,rfl,rfl⟩ := h
      simp [inferBool,hm,mapped,interpretation_exact,legal,spell]
      <;> simp [eq_comm]
    · have no : ¬ (binary m && decide (c = .boolean ∧ w = none)) = true := by
        simpa only [Bool.and_eq_true,decide_eq_true_eq] using h
      rw [inferBool,if_neg no]
      constructor
      · intro hy; contradiction
      · rintro ⟨hy,he⟩
        cases he
        exact False.elim (h ⟨hy,rfl,rfl⟩)

/- Bidirectional search is based on the named PB number and the
   independent wire code. Neither coordinate is a row offset. -/
variable {α β : Type} [DecidableEq β]

def findBy (key : α → β) (xs : List α) (b : β) :=
  (number key xs b).bind (row xs)

theorem search (key : α → β) (xs : List α) (b : β) (x : α)
    (hd : (xs.map key).Nodup) : findBy key xs b = some x ↔ x ∈ xs ∧ key x = b := by
  constructor
  · intro h
    obtain ⟨i,hi,hr⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨y,hy,hkey⟩ := (number_exact _ _ _ _ hd).mp hi
    have eq : y = x := Option.some.inj (hy.symm.trans hr)
    subst y
    refine ⟨?_,hkey⟩
    cases i with
    | zero => simp [row] at hr
    | succ i =>
      change xs[i]? = some x at hr
      exact List.mem_of_getElem? hr
  · rintro ⟨hx,rfl⟩
    obtain ⟨i,hi,hr,_⟩ := number_exists key xs x hd hx
    exact Option.bind_eq_some_iff.mpr ⟨i,hi,hr⟩

theorem reordered (key : α → β) (xs ys : List α) (b : β)
    (hd : (xs.map key).Nodup) (hp : xs.Perm ys) : findBy key xs b = findBy key ys b := by
  have hd' := (hp.map key).nodup_iff.mp hd
  have hs : ∀ x, findBy key xs b = some x ↔ findBy key ys b = some x := fun x => by
    rw [search _ _ _ _ hd,search _ _ _ _ hd',hp.mem_iff]
  cases hx : findBy key xs b with
  | some x => exact ((hs x).mp hx).symm
  | none =>
    cases hy : findBy key ys b with
    | none => rfl
    | some x => exact hx.symm.trans ((hs x).mpr hy)

def enc (t : EnumTable) (p : Int) := (findBy Prod.fst t.rows p).map Prod.snd
def dec (t : EnumTable) (k : Nat) := (findBy Prod.snd t.rows k).map Prod.fst

theorem table_exact (t : EnumTable) (w : Nat) (p : Int) (k : Nat)
    (h : legal (.enumeration t w) = true) :
    (enc t p = some k ↔ (p,k) ∈ t.rows) ∧
    (dec t k = some p ↔ (p,k) ∈ t.rows) ∧
    ((p,k) ∈ t.rows → k < 2^w) := by
  simp only [legal,codesFit,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true] at h
  obtain ⟨_,⟨_,_,hp,hk⟩,fit⟩ := h
  refine ⟨?_,?_,fun hm => (fit _ hm).2.2⟩
  · simp only [enc,mapped,search _ _ _ _ hp]
    constructor
    · rintro ⟨⟨n,c⟩,⟨hm,rfl⟩,rfl⟩
      exact hm
    · intro hm; exact ⟨(p,k),⟨hm,rfl⟩,rfl⟩
  · simp only [dec,mapped,search _ _ _ _ hk]
    constructor
    · rintro ⟨⟨n,c⟩,⟨hm,rfl⟩,rfl⟩
      exact hm
    · intro hm; exact ⟨(p,k),⟨hm,rfl⟩,rfl⟩

theorem host_exact (opts : FieldOptions) (t : EnumTable) (w : Nat) (p : Int) (k : Nat)
    (h : interpret opts = some (.enumeration t w)) :
    opts.carrier = .enumeration t ∧ opts.bits = some w ∧
    (enc t p = some k ↔ dec t k = some p) := by
  obtain ⟨ok,rfl⟩ := (interpretation_exact _ _).mp h
  have hr := table_exact t w p k ok
  exact ⟨rfl,rfl,hr.1.trans hr.2.1.symm⟩

theorem floor_is_not_width :
    let t : EnumTable := ⟨1,true,[(0,0),(1,2)]⟩
    legal (.enumeration t 1) = false ∧ legal (.enumeration t 2) = true ∧
    legal (.enumeration t 8) = true ∧
    interpret {carrier := .enumeration t} = none ∧
    enc t 1 = some 2 ∧ dec t 1 = none ∧ dec t 0 = some 0 ∧
    inferBool ⟨0,1,.hostOnly⟩ {carrier := .boolean} = none ∧
    inferBool ⟨1,1,.wire⟩ {carrier := .boolean} = none := by decide

end Codebooks
