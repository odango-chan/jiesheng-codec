import FrameRules
import Scalars
import GroupMask

namespace LayoutRules
open Expressions FrameRules Vocabulary Types

/- A2-COMMON-001. LAYOUT on ordinary native fields. Ordered groups
   below are slices of the enclosing message declaration list. Later
   execution must maintain the checked positions and assemble once. -/
structure Options where
  little : Option Bool
  lsb : Option Bool
  group : Option Nat
  atBit : Option Nat
  deriving DecidableEq

def read (xs : List Child) :=
  (optional flag (values xs 1)).bind fun a =>
  (optional flag (values xs 2)).bind fun b =>
  (optional uint (values xs 3)).bind fun w =>
  (optional uint (values xs 4)).map (Options.mk a b w)

theorem read_exact (xs : List Child) (o : Options) :
    read xs = some o ↔
    optional flag (values xs 1) = some o.little ∧ optional flag (values xs 2) = some o.lsb ∧
    optional uint (values xs 3) = some o.group ∧ optional uint (values xs 4) = some o.atBit := by
  simp only [read,Option.bind_eq_some_iff,Codebooks.mapped]
  constructor
  · rintro ⟨_,ha,_,hb,_,hw,_,hi,rfl⟩
    exact ⟨ha,hb,hw,hi⟩
  · rintro ⟨ha,hb,hw,hi⟩
    exact ⟨_,ha,_,hb,_,hw,_,hi,rfl⟩

def order (o : Options) : ScalarOrder.Order :=
  ⟨o.little.getD false,o.lsb.getD false⟩

def allowed (e : Element) (o : Options) :=
  match (spell e).bits with
  | none => o.little.isNone && o.lsb.isNone && o.group.isNone
  | some w => ScalarOrder.allowed (order o) w &&
    match o.group with
    | none => true
    | some g => decide (1 ≤ g ∧ g ≤ 64)

def compatible (e : Element) (o : Options) (pos : Nat) :=
  allowed e o && decide (o.atBit = none ∨ o.atBit = some pos)

theorem endian (e : Element) (o : Options) (w : Nat) (h : allowed e o = true)
    (hw : (spell e).bits = some w) (hl : o.little = some true) : w % 8 = 0 := by
  simp [allowed,hw,ScalarOrder.allowed,order,hl] at h
  exact h.1

theorem restore (o : Options) (xs : List Bool) :
    ScalarOrder.receive (order o) (ScalarOrder.transmit (order o) xs) = xs :=
  (ScalarOrder.inverse _ _).1

structure Slot where
  id : Nat
  element : Element
  options : Options
  single : Bool
  guarded : Bool
  framed : Bool
  dependencies : List Nat

def size (s : Slot) := (spell s.element).bits.getD 0

def valid (ids : List Nat) (s : Slot) :=
  legal s.element && Scalars.isScalar s.element && s.single && !s.guarded && !s.framed &&
  s.dependencies.all (fun i => decide (i ∉ ids))

def positions : Nat → List Slot → Bool
  | _,[] => true
  | p,x :: xs => compatible x.element x.options p && positions (p+size x) xs

def group (p : Nat) (x : Slot) (xs : List Slot) :=
  let slots := x :: xs
  let ids := slots.map Slot.id
  let total := (slots.map size).sum
  decide (ids.Nodup ∧ x.options.group = some total ∧ 1 ≤ total ∧ total ≤ 64) &&
    xs.all (fun s => s.options.group.isNone) &&
    slots.all (valid ids) && positions p slots

theorem unguarded (p : Nat) (x : Slot) (xs : List Slot) (h : group p x xs = true)
    (s : Slot) (hs : s ∈ x :: xs) :
    legal s.element = true ∧ Scalars.isScalar s.element = true ∧ s.single = true ∧
    s.guarded = false ∧ s.framed = false ∧
    ∀ target ∈ s.dependencies, target ∉ (x :: xs).map Slot.id := by
  simp only [group,Bool.and_eq_true,List.all_eq_true] at h
  have ok := h.1.2 s hs
  simpa [valid,List.all_eq_true,and_assoc] using ok

theorem at_position (p : Nat) (before : List Slot) (s : Slot) (after : List Slot)
    (h : positions p (before ++ s :: after) = true) :
    s.options.atBit = none ∨ s.options.atBit = some (p + (before.map size).sum) := by
  induction before generalizing p with
  | nil =>
    simp only [List.nil_append,positions,Bool.and_eq_true] at h
    have ok := h.1
    simp only [compatible,Bool.and_eq_true,decide_eq_true_eq] at ok
    exact ok.2
  | cons x xs ih =>
    simp only [List.cons_append,positions,Bool.and_eq_true] at h
    simpa [Nat.add_assoc] using ih _ h.2

theorem coverage (p : Nat) (x : Slot) (xs : List Slot) (h : group p x xs = true)
    (parts : GroupMask.Parts) (same : parts.map List.length = (x :: xs).map size) :
    x.options.group = some parts.flatten.length ∧
    PlacementProof.checkContiguous p (GroupMask.ranges p parts) =
      some (p + parts.flatten.length) := by
  simp only [group,Bool.and_eq_true,decide_eq_true_eq] at h
  refine ⟨?_,GroupMask.layout p parts⟩
  rw [h.1.1.1.2.1,← same]
  have length : (parts.map List.length).sum = parts.flatten.length := by
    clear same
    induction parts with
    | nil => rfl
    | cons a rest ih =>
      change a.length + (rest.map List.length).sum = (a ++ rest.flatten).length
      rw [List.length_append,ih]
  rw [length]

theorem layout_controls :
    let o : Options := ⟨none,none,none,none⟩
    let a : Slot := ⟨9,.unsigned 32 3 none,{o with group := some 8},true,false,false,[]⟩
    let b : Slot := ⟨2,.unsigned 32 5 none,{o with atBit := some 3},true,false,false,[]⟩
    group 0 a [b] = true ∧
    group 1 a [b] = false ∧
    group 0 a [{b with element := .unsigned 32 4 none}] = false ∧
    group 0 a [{b with guarded := true}] = false ∧
    group 0 a [{b with dependencies := [9]}] = false ∧
    allowed a.element {o with little := some true} = false ∧
    allowed (.octets none) {o with lsb := some true} = false := by decide

end LayoutRules
