import Expansion
import Frames

namespace Derivation
open Expansion

/- A2-COMMON-004. U1 NI-P2, NI-P7 and #28 SC-P2. Fixed extent
   specialization. Each key names an actual versioned use, not just the
   referenced type. Item units apply only to an independently certified
   positive fixed stride. Logical bits exclude object-store padding. -/
inductive UnitOf where
  | bits | octets | items (stride : Nat)
  deriving DecidableEq

def scale : UnitOf → Nat
  | .bits => 1
  | .octets => 8
  | .items w => w

structure Key where
  address : Address
  region : Nat
  occurrence : List Nat
  unit : UnitOf
  sending : Bool
  deriving DecidableEq

structure Rule where
  key : Key
  owner : Origin
  fixed : Option Nat
  child : Nat
  selection : Nat
  deriving DecidableEq

structure Call where
  key : Key
  useSource : Origin
  authority : Origin
  child : Nat
  selection : Nat
  start : Nat
  endPos : Nat
  deriving DecidableEq

def hits (rules : List Rule) (k : Key) := rules.filter (fun r => decide (r.key = k))

/- The replacement never inspects the old layout or a previous width. -/
def deriveCall (rules : List Rule) (k : Key) (site : Origin) (p cap : Nat) : Option Call :=
  match hits rules k with
  | [r] => do
    let n ← r.fixed
    let q ← Frames.decodeEnd p 0 0 (scale k.unit) n cap
    return ⟨k,site,r.owner,r.child,r.selection,p,q⟩
  | _ => none

/- The old call uses its explicit extent. The independent owner must
   justify the same amount in the same unit at the exact occurrence. -/
inductive Explicit (rules : List Rule) (k : Key) (site : Origin)
    (p cap width : Nat) : Call → Prop
  | fixed {r n} : hits rules k = [r] → r.fixed = some n →
      0 < scale k.unit → width = n * scale k.unit → p + width ≤ cap →
      Explicit rules k site p cap width ⟨k,site,r.owner,r.child,r.selection,p,p+width⟩

theorem exact_window (p cap stride n q : Nat) :
    Frames.decodeEnd p 0 0 stride n cap = some q ↔
      0 < stride ∧ p+n*stride ≤ cap ∧ q = p+n*stride := by
  by_cases h : 0 < stride
  · rw [Frames.boundary_exact _ _ _ _ _ _ _ h]
    simp
    omega
  · simp [Frames.decodeEnd,h]

theorem erase_extent (rules : List Rule) (k : Key) (site : Origin)
    (p cap width : Nat) (c : Call) :
    Explicit rules k site p cap width c ↔
      deriveCall rules k site p cap = some c ∧ c.endPos = p + width := by
  constructor
  · intro h
    cases h with
    | @fixed r n hr hn hs hw hb =>
      subst width
      have endOk := (exact_window _ _ _ _ _).mpr ⟨hs,hb,rfl⟩
      simp [deriveCall,hr,hn,endOk]
  · rintro ⟨h,hq⟩
    cases hr : hits rules k with
    | nil => simp [deriveCall,hr] at h
    | cons r more =>
      cases more with
      | cons => simp [deriveCall,hr] at h
      | nil =>
        cases hn : r.fixed with
        | none => simp [deriveCall,hr,hn] at h
        | some n =>
          cases he : Frames.decodeEnd p 0 0 (scale k.unit) n cap with
          | none => simp [deriveCall,hr,hn,he] at h
          | some q =>
            obtain ⟨hs,hb,eq⟩ := (exact_window _ _ _ _ _).mp he
            have hc : (⟨k,site,r.owner,r.child,r.selection,p,q⟩ : Call) = c := by
              simpa [deriveCall,hr,hn,he] using h
            subst c
            change q = p + width at hq
            subst q
            have hw : width = n * scale k.unit := by omega
            subst width
            exact .fixed hr hn hs rfl hb

theorem measure_agrees {rules : List Rule} {k : Key} {site : Origin}
    {p cap width : Nat} {c : Call} (h : Explicit rules k site p cap width c) :
    ∃ r n, hits rules k = [r] ∧ r.fixed = some n ∧
      Frames.measure 0 width (scale k.unit) = some n := by
  cases h with
  | @fixed r n hr hn hs hw _ =>
    exact ⟨r,n,hr,hn,(Frames.measure_exact _ _ _ _ hs).mpr (by simpa using hw)⟩

theorem unique_inference {rules : List Rule} {k : Key} {site : Origin}
    {p cap a b : Nat} {x y : Call}
    (hx : Explicit rules k site p cap a x) (hy : Explicit rules k site p cap b y) :
    x = y ∧ a = b := by
  obtain ⟨left,ha⟩ := (erase_extent _ _ _ _ _ _ _).mp hx
  obtain ⟨right,hb⟩ := (erase_extent _ _ _ _ _ _ _).mp hy
  have eq := Option.some.inj (left.symm.trans right)
  subst y
  exact ⟨rfl,by omega⟩

theorem mismatch {rules : List Rule} {k : Key} {site : Origin}
    {p cap a : Nat} {x : Call} (h : Explicit rules k site p cap a x) (b : Nat)
    (diff : a ≠ b) : ¬ ∃ y, Explicit rules k site p cap b y := by
  rintro ⟨y,hy⟩
  exact diff (unique_inference h hy).2

def sample : Key := ⟨⟨1,3,2,5⟩,9,[1],.bits,true⟩

theorem derivation_controls :
    let src : Origin := ⟨2,[4]⟩
    let r : Rule := ⟨sample,⟨1,[2]⟩,some 3,6,0⟩
    deriveCall [r] sample src 1 4 = some ⟨sample,src,r.owner,6,0,1,4⟩ ∧
    deriveCall [r] sample src 1 3 = none ∧
    deriveCall [r,r] sample src 1 32 = none ∧
    deriveCall [r] {sample with unit := .octets} src 1 32 = none ∧
    deriveCall [{r with fixed := none}] sample src 1 32 = none ∧
    deriveCall [{r with fixed := some 0}] sample src 1 1 =
      some ⟨sample,src,r.owner,6,0,1,1⟩ := by decide

end Derivation
