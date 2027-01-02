import FrameRules
import ListOptions
import TableKeys
import KeyConstants

namespace ChoiceSources
open Vocabulary Expressions

/- A2-COMMON-001/003. Inline CHOICE and table-key sources.
   Table identity and widths have already been resolved in the
   unique profile. Each arm supplies independent first-carrier
   evidence. Fold constant trees and check each selected arithmetic step.
   Dynamic values need runtime fit checks before matching,
   including OTHERWISE paths. -/
structure Params where
  offset : Option Nat
  width : Option Nat
  table : Option String
  keys : List Tree
  owned : Option Nat

def text : Tree → Option String
  | .atom (.name s) => if s = "" then none else some s
  | _ => none

def read (xs : List Child) :=
  (FrameRules.optional FrameRules.uint (values xs 1)).bind fun d =>
  (FrameRules.optional FrameRules.uint (values xs 2)).bind fun w =>
  (FrameRules.optional text (values xs 3)).bind fun tab =>
  (FrameRules.optional FrameRules.uint (values xs 5)).map
    (Params.mk d w tab (values xs 4))

theorem extraction (xs : List Child) (p : Params) :
    read xs = some p ↔
    FrameRules.optional FrameRules.uint (values xs 1) = some p.offset ∧
    FrameRules.optional FrameRules.uint (values xs 2) = some p.width ∧
    FrameRules.optional text (values xs 3) = some p.table ∧
    values xs 4 = p.keys ∧
    FrameRules.optional FrameRules.uint (values xs 5) = some p.owned := by
  simp only [read,Option.bind_eq_some_iff,Codebooks.mapped]
  constructor
  · rintro ⟨_,hd,_,hw,_,ht,_,ho,rfl⟩
    exact ⟨hd,hw,ht,rfl,ho⟩
  · rintro ⟨hd,hw,ht,hk,ho⟩
    exact ⟨_,hd,_,hw,_,ht,_,ho,by rw [hk]⟩

structure Arm where
  tag : Nat
  code : Option Nat
  first : Nat

def inlineOK (p : Params) (arms : List Arm) (w : Nat) :=
  p.width = some w ∧ p.table = none ∧ p.owned = none ∧ p.keys = [] ∧
  arms ≠ [] ∧ (arms.map Arm.tag).Nodup ∧ (arms.map Arm.code).Nodup ∧
  1 ≤ w ∧ w ≤ 64 ∧
    ∀ a ∈ arms, p.offset.getD 0 + w ≤ a.first ∧ ∃ k, a.code = some k ∧ k < 2^w

def armFits (p : Params) (w : Nat) (a : Arm) :=
  match a.code with
  | some k => decide (p.offset.getD 0 + w ≤ a.first ∧ k < 2^w)
  | none => false

theorem arm_exact (p : Params) (w : Nat) (a : Arm) :
    armFits p w a = true ↔
      p.offset.getD 0 + w ≤ a.first ∧ ∃ k, a.code = some k ∧ k < 2^w := by
  cases he : a.code <;> simp [armFits,he]

def inlineWidth (p : Params) (arms : List Arm) :=
  p.width.bind fun w =>
    if 1 ≤ w ∧ w ≤ 64 then
      if p.table.isNone && p.owned.isNone && p.keys.isEmpty && !arms.isEmpty &&
        decide (arms.map Arm.tag).Nodup && decide (arms.map Arm.code).Nodup &&
        arms.all (armFits p w) then some w else none
    else none

theorem inline_exact (p : Params) (arms : List Arm) (w : Nat) :
    inlineWidth p arms = some w ↔ inlineOK p arms w := by
  constructor
  · intro h
    rw [inlineWidth] at h
    obtain ⟨k,hk,he⟩ := Option.bind_eq_some_iff.mp h
    split at he
    · rename_i valid
      split at he
      · rename_i all
        have eq := Option.some.inj he
        subst k
        simp only [Bool.and_eq_true,List.all_eq_true,arm_exact,decide_eq_true_eq] at all
        obtain ⟨⟨⟨⟨⟨⟨tab,owned⟩,keys⟩,someArm⟩,tags⟩,codes⟩,every⟩ := all
        exact ⟨hk,by simpa using tab,by simpa using owned,by simpa using keys,
          by simpa using someArm,tags,codes,valid.1,valid.2,every⟩
      · contradiction
    · contradiction
  · rintro ⟨hw,ht,ho,hk,ha,hu,hc,hlo,hhi,he⟩
    have ok : arms.all (armFits p w) = true := by
      exact List.all_eq_true.mpr fun a h => (arm_exact _ _ _).mpr (he a h)
    simp [inlineWidth,hw,ht,ho,hk,ha,hu,hc,hlo,hhi]
    exact List.all_eq_true.mp ok

def constantFits (w n : Nat) (t : Tree) := KeyConstants.fits w (KeyConstants.evaluate n t)

def keyInputs (a : Operands.Site) (n : Nat) : List Nat → List Tree → Bool
  | [],[] => true
  | w :: ws,t :: ts =>
    if 1 ≤ w ∧ w ≤ 64 then
      constantFits w n t && decide ((analyze a n t).map Result.domain = some Operands.Domain.u) &&
        keyInputs a n ws ts
    else false
  | _,_ => false

theorem key_resolution (a : Operands.Site) (n : Nat) (ws : List Nat) (ts : List Tree)
    (hd : (a.dict.map Prod.fst).Nodup) (h : keyInputs a n ws ts = true) :
    ws.length = ts.length ∧
    ∀ t ∈ ts, ∃ r, analyze a n t = some r ∧ r.domain = .u ∧ Ready a r := by
  induction ws generalizing ts with
  | nil => cases ts <;> simp [keyInputs] at h ⊢
  | cons w ws ih =>
    cases ts with
    | nil => simp [keyInputs] at h
    | cons t ts =>
      rw [keyInputs] at h
      split at h
      · simp only [Bool.and_eq_true,decide_eq_true_eq,Codebooks.mapped] at h
        obtain ⟨⟨_,r,hr,hdm⟩,ht⟩ := h
        obtain ⟨eq,all⟩ := ih ts ht
        rw [List.length_cons,List.length_cons,eq]
        refine ⟨rfl,?_⟩
        intro y hy
        rcases List.mem_cons.mp hy with he | he
        · subst y
          exact ⟨r,hr,hdm,(checked_tree _ _ _ _ hd hr).2⟩
        · exact all y he
      · contradiction

inductive KindOf where
  | owned (w : Nat)
  | externalKeys
  deriving DecidableEq

def tableMode (a : Operands.Site) (n : Nat) (name : String) (ws : List Nat)
    (p : Params) (arms : List Arm) :=
  if name ≠ "" ∧ p.table = some name ∧ p.offset = none ∧ p.width = none ∧
      ws ≠ [] ∧ ∀ arm ∈ arms, arm.code = none then
    match p.owned with
    | some w =>
      if 1 ≤ w ∧ w ≤ 64 ∧ ws = [w] ∧ p.keys.isEmpty = true then some (KindOf.owned w) else none
    | none => if keyInputs a n ws p.keys then some .externalKeys else none
  else none

theorem no_double_source (a : Operands.Site) (n : Nat) (s : String) (ws : List Nat)
    (p : Params) (arms : List Arm) (w : Nat)
    (hw : p.owned = some w) (hk : p.keys ≠ []) : tableMode a n s ws p arms = none := by
  simp [tableMode,hw,hk]

theorem static_key (a : Operands.Site) (n w : Nat) (ws : List Nat) (t : Tree) (ts : List Tree)
    (h : keyInputs a n (w :: ws) (t :: ts) = true) :
    KeyConstants.evaluate n t = .dynamic ∨
    ∃ v : Int, KeyConstants.evaluate n t = .integer false v ∧ 0 ≤ v ∧ v < 2^w := by
  rw [keyInputs] at h
  split at h
  · simp only [Bool.and_eq_true] at h
    exact (KeyConstants.bounded _ _ _).mp h.1.1
  · contradiction

theorem compound_controls :
    let one := KeyConstants.literal 1
    let add := KeyConstants.op 5 [one,one]
    (analyze Operands.demo 4 add).map Result.domain = some Operands.Domain.u ∧
    keyInputs Operands.demo 4 [1] [add] = false ∧
    keyInputs Operands.demo 4 [2] [add] = true := by decide

theorem case_controls :
    let p : Params := ⟨none,some 3,none,[],none⟩
    let arms : List Arm := [⟨9,some 0,8⟩,⟨2,some 7,3⟩]
    let t : Params := ⟨none,none,some "table",[],some 3⟩
    let a := Operands.demo
    inlineWidth p arms = some 3 ∧ inlineWidth {p with offset := some 1} arms = none ∧
    inlineWidth p (⟨1,some 0,8⟩ :: arms) = none ∧
    tableMode a 3 "table" [3] t arms = none ∧
    tableMode a 3 "table" [3] t [⟨9,none,8⟩] = some (.owned 3) ∧
    tableMode a 3 "table" [4] t [] = none ∧
    keyInputs a 3 [3] [.node [(3,.atom (.unsigned 8))]] = false ∧
    keyInputs a 3 [3] [.node [(3,.atom (.unsigned 0))]] = true := by decide

end ChoiceSources
