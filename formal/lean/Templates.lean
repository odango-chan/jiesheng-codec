import Expansion

namespace Templates
open Expansion

/- A2-COMMON-004, #28 IH-P2, PB-P1, FD-P1 and SY-P2. The historical
   authoring surfaces are alternatives with distinct pinned imports.
   The model starts after field typing, before extension merging. -/
inductive Role where
  | mandatory | conditional | optional
  deriving DecidableEq

inductive Form where
  | v | t | tv | lv | tlv | lvE | tlvE
  deriving DecidableEq

structure Parameters where
  identifier : Option Nat
  lower : Option Nat
  upper : Option Nat
  enabled : Option Bool
  deriving DecidableEq

inductive Payload where
  | bare
  | component (p : Parameters)
  | inner (r : Role) (p : Parameters)
  | framed (r : Role) (f : Form) (p : Parameters)
  deriving DecidableEq

inductive Branch where
  | inner | outer (f : Form)
  deriving DecidableEq

inductive Surface where
  | empty
  | direct (p : Parameters)
  | aggregate (r : Role) (f : Option Form) (p : Parameters)
  | typedArm (r : Role) (b : Branch) (p : Parameters)
  | split (tag : Option (Role × Branch)) (p : Parameters)
  deriving DecidableEq

def pack (r : Role) (p : Parameters) : Branch → Payload
  | .inner => .inner r p
  | .outer f => .framed r f p

def recover : Surface → Payload
  | .empty => .bare
  | .direct p | .split none p => .component p
  | .aggregate r none p => .inner r p
  | .aggregate r (some f) p => .framed r f p
  | .typedArm r b p | .split (some (r,b)) p => pack r p b

def spell : Payload → Surface × Surface × Surface
  | .bare => (.empty,.empty,.empty)
  | .component p => (.direct p,.direct p,.split none p)
  | .inner r p => (.aggregate r none p,.typedArm r .inner p,.split (some (r,.inner)) p)
  | .framed r f p =>
      (.aggregate r (some f) p,.typedArm r (.outer f) p,.split (some (r,.outer f)) p)

theorem surfaces (p : Payload) :
    recover (spell p).1 = p ∧ recover (spell p).2.1 = p ∧ recover (spell p).2.2 = p := by
  cases p <;> exact ⟨rfl,rfl,rfl⟩

theorem marker_distinct (r : Role) (p : Parameters) :
    recover (.typedArm r .inner p) ≠ recover .empty ∧
    recover (.split (some (r,.inner)) p) ≠ recover (.split none p) :=
  ⟨by intro h; cases h,by intro h; cases h⟩

structure Signature where
  version : Nat
  owner : Nat
  member : Nat
  name : Nat
  label : Nat
  qualifiedType : Nat
  realGroup : Option Nat
  deriving DecidableEq

structure Template where
  expected : Signature
  source : Origin
  value : Payload
  deriving DecidableEq

structure Slot where
  signature : Signature
  source : Origin
  assignment : Option (Origin × Payload)
  deriving DecidableEq

/- A selected header supplies one whole assignment per slot. An
   existing writer conflicts even when it would supply the same value.
   Slots outside the exact header continue without a second expansion. -/
def applyHeader : List Template → List Slot → Option (List Slot)
  | [], xs => some xs
  | _ :: _, [] => none
  | t :: ts, x :: xs =>
    if x.signature = t.expected ∧ x.assignment = none then
      (applyHeader ts xs).map (List.cons {x with assignment := some (t.source,t.value)})
    else none

inductive Instantiates : List Template → List Slot → List Slot → Prop
  | rest {xs} : Instantiates [] xs xs
  | item {t ts src xs ys} : Instantiates ts xs ys →
      Instantiates (t :: ts) (⟨t.expected,src,none⟩ :: xs)
        (⟨t.expected,src,some (t.source,t.value)⟩ :: ys)

theorem header_exact (ts : List Template) (xs ys : List Slot) :
    applyHeader ts xs = some ys ↔ Instantiates ts xs ys := by
  constructor
  · induction ts generalizing xs ys with
    | nil =>
      intro h
      obtain rfl : xs = ys := Option.some.inj h
      exact .rest
    | cons t ts ih =>
      cases xs with
      | nil => simp [applyHeader]
      | cons x xs =>
        obtain ⟨sig,src,existing⟩ := x
        intro h
        by_cases ok : sig = t.expected ∧ existing = none
        · obtain ⟨rfl,rfl⟩ := ok
          cases e : applyHeader ts xs with
          | none => simp [applyHeader,e] at h
          | some zs =>
            have eq : (⟨t.expected,src,some (t.source,t.value)⟩ : Slot) :: zs = ys := by
              simpa [applyHeader,e] using h
            subst ys
            exact .item (ih _ _ e)
        · rw [applyHeader,if_neg ok] at h
          contradiction
  · intro h
    induction h with
    | rest => rfl
    | item _ ih => simp [applyHeader,ih]

theorem signature_order {ts : List Template} {xs ys : List Slot}
    (h : applyHeader ts xs = some ys) :
    ys.map Slot.signature = xs.map Slot.signature ∧
    ys.map Slot.source = xs.map Slot.source ∧ ys.length = xs.length := by
  have hi := (header_exact _ _ _).mp h
  clear h
  induction hi with
  | rest => exact ⟨rfl,rfl,rfl⟩
  | item _ ih => simp [ih.1,ih.2.1,ih.2.2]

theorem once {t : Template} {ts : List Template} {xs ys : List Slot}
    (h : applyHeader (t :: ts) xs = some ys) : applyHeader (t :: ts) ys = none := by
  cases (header_exact _ _ _).mp h with
  | item => simp [applyHeader]

theorem no_template_guess (ts : List Template) (x : Slot) (xs : List Slot) (t : Template)
    (wrong : x.signature ≠ t.expected ∨ x.assignment ≠ none) :
    applyHeader (t :: ts) (x :: xs) = none := by
  rw [applyHeader]
  apply if_neg
  exact fun h => wrong.elim (fun no => no h.1) (fun no => no h.2)

theorem template_controls :
    let p : Parameters := ⟨some 0,some 0,none,some false⟩
    let sig : Signature := ⟨1,5,9,7,0,1,none⟩
    let t : Template := ⟨sig,⟨1,[1]⟩,.framed .optional .tv p⟩
    let x : Slot := ⟨sig,⟨2,[9]⟩,none⟩
    let y : Slot := ⟨{sig with member := 10},⟨2,[10]⟩,none⟩
    applyHeader [t] [x,y] = some [{x with assignment := some (t.source,t.value)},y] ∧
    applyHeader [t] [{x with signature := {sig with member := 2}}] = none ∧
    applyHeader [t] [] = none ∧
    recover (.split (some (.optional,.outer .tv)) p) = .framed .optional .tv p := by decide

end Templates
