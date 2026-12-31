import Expressions
import Frames

namespace FrameRules
open Vocabulary Expressions

/- A2-COMMON-001/003. FRAME option after descriptor checking.
   Keep the original presence of every parameter. The static rule
   below intentionally covers REST without any unit override.
   Dynamic envelopes and authorization of receive loss are separate
   obligations. LENGTH expressions remain executable syntax. -/
inductive Scale where
  | octets | bits
  deriving DecidableEq

inductive Source where
  | fixed (length : Nat)
  | takePrefix (bits : Nat)
  | length (formula : Tree)
  | rest

structure Parameters where
  source : Source
  unit : Option Scale
  included : Option Nat
  reserve : Option Nat
  ignore : Option Bool

def width (p : Parameters) : Nat :=
  match p.unit.getD .octets with
  | .octets => 8
  | .bits => 1

def optional {α : Type} (f : Tree → Option α) : List Tree → Option (Option α)
  | [] => some none
  | [x] => (f x).map some
  | _ => none

def uint : Tree → Option Nat
  | .atom (.unsigned n) => some n
  | _ => none

def flag : Tree → Option Bool
  | .atom (.boolean v) => some v
  | _ => none

def unit : Tree → Option Scale
  | .atom (.code 0) => some .octets
  | .atom (.code 1) => some .bits
  | _ => none

def source : List Child → Option Source
  | [(1,.atom (.unsigned n))] => some (.fixed n)
  | [(2,.atom (.unsigned w))] => some (.takePrefix w)
  | [(3,t)] => some (.length t)
  | [(4,.atom (.boolean true))] => some .rest
  | _ => none

def extract (xs : List Child) :=
  (source (xs.filter fun x => decide (x.1 ≤ 4))).bind fun s =>
  (optional unit (values xs 5)).bind fun u =>
  (optional uint (values xs 6)).bind fun i =>
  (optional uint (values xs 7)).bind fun k =>
  (optional flag (values xs 8)).map (Parameters.mk s u i k)

theorem presence (xs : List Child) (p : Parameters) :
    extract xs = some p ↔
      source (xs.filter fun x => decide (x.1 ≤ 4)) = some p.source ∧
      optional unit (values xs 5) = some p.unit ∧
      optional uint (values xs 6) = some p.included ∧
      optional uint (values xs 7) = some p.reserve ∧
      optional flag (values xs 8) = some p.ignore := by
  simp only [extract,Option.bind_eq_some_iff,Codebooks.mapped]
  constructor
  · rintro ⟨_,hs,_,hu,_,hi,_,hk,_,hb,rfl⟩
    exact ⟨hs,hu,hi,hk,hb⟩
  · rintro ⟨hs,hu,hi,hk,hb⟩
    exact ⟨_,hs,_,hu,_,hi,_,hk,_,hb,rfl⟩

def applicable (a : Operands.Site) (n : Nat) (p : Parameters) :=
  match p.source with
  | .rest => p.included.isNone && p.unit.isNone
  | .fixed _ => p.reserve.isNone
  | .takePrefix w => p.reserve.isNone && decide (1 ≤ w ∧ w ≤ 64)
  | .length t =>
    p.reserve.isNone && decide ((analyze a n t).map Result.domain = some Operands.Domain.u)

def load (a : Operands.Site) (n : Nat) (xs : List Child) :=
  if check n (.obj .frame) (.node xs) then
    (extract xs).bind fun p => if applicable a n p then some p else none
  else none

theorem load_exact (a : Operands.Site) (n : Nat) (xs : List Child) (p : Parameters) :
    load a n xs = some p ↔
    Typed n (.obj .frame) (.node xs) ∧ extract xs = some p ∧ applicable a n p = true := by
  unfold load
  constructor
  · intro h
    split at h
    · rename_i ok
      obtain ⟨y,hy,he⟩ := Option.bind_eq_some_iff.mp h
      split at he
      · rename_i good
        have eq := Option.some.inj he
        subst y
        exact ⟨(typed_exact _ _ _).mp ok,hy,good⟩
      · contradiction
    · contradiction
  · rintro ⟨ok,he,ha⟩
    simp [(typed_exact _ _ _).mpr ok,he,ha]

theorem length_input {a : Operands.Site} {n : Nat} {xs : List Child} {p : Parameters}
    (h : load a n xs = some p) {t : Tree} (ht : p.source = .length t)
    (hd : (a.dict.map Prod.fst).Nodup) :
    p.reserve = none ∧ ∃ r, analyze a n t = some r ∧ r.domain = .u ∧ Ready a r := by
  have ok := ((load_exact _ _ _ _).mp h).2.2
  simp only [applicable,ht,Bool.and_eq_true,decide_eq_true_eq,Codebooks.mapped] at ok
  obtain ⟨hn,r,hr,he⟩ := ok
  exact ⟨by simpa using hn,r,hr,he,(checked_tree _ _ _ _ hd hr).2⟩

theorem scale_positive (p : Parameters) : 0 < width p := by
  unfold width
  cases p.unit.getD .octets <;> decide

theorem span (p : Parameters) (atBit prior body len cap : Nat)
    (off : p.included.getD 0 ≤ prior) (within : prior ≤ atBit) :
    Frames.decodeEnd atBit prior (p.included.getD 0) (width p) len cap = some (atBit+body) ↔
    atBit+body ≤ cap ∧ Frames.measure (p.included.getD 0) body (width p) = some len :=
  Frames.length_bridge _ _ _ _ _ _ _ off within (scale_positive p)

def tailEnd (start cap protectedBits : Nat) (reserve : Option Nat) : Option Nat :=
  if reserve.getD 0 = protectedBits ∧ protectedBits ≤ cap ∧ start ≤ cap - protectedBits then
    some (cap - protectedBits)
  else none

theorem tail_exact (start cap protectedBits q : Nat) (reserve : Option Nat) :
    tailEnd start cap protectedBits reserve = some q ↔
    reserve.getD 0 = protectedBits ∧ start ≤ q ∧ q + protectedBits = cap := by
  unfold tailEnd
  split <;> simp <;> omega

theorem frame_controls :
    let a := Operands.demo
    let fixed : Child := (1,.atom (.unsigned 0))
    let rest : Child := (4,.atom (.boolean true))
    let z : Child := (6,.atom (.unsigned 0))
    (load a 4 [fixed]).map width = some 8 ∧
    (load a 4 [fixed,z]).map Parameters.included = some (some 0) ∧
    (load a 4 [fixed]).map Parameters.included = some none ∧
    (load a 4 [rest,z]).isSome = false ∧
    (load a 4 [rest,fixed]).isSome = false ∧
    (load a 4 [(2,.atom (.unsigned 65))]).isSome = false ∧
    (load a 4 [(4,.atom (.boolean false))]).isSome = false ∧
    (load a 4 [(3,.node [(1,.atom (.name "child.value"))])]).isSome = false ∧
    tailEnd 10 20 4 (some 4) = some 16 ∧ tailEnd 10 20 4 none = none := by decide

end FrameRules
