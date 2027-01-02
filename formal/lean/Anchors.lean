import Types

namespace Anchors

/- A2-COMMON-004, #28 BT-P1/P2. Historical opt-in static packing.
   Fix a region and an allocation direction. The low cursor encodes
   octet base + number of low bits already used. It becomes unavailable
   after an explicit crossing. Coordinates are logical MSB-first bits.
   Presence and runtime availability do not participate in allocation. -/
inductive Direction where
  | high | low

structure Anchor where
  octet : Nat
  msb : Option Nat

structure Field where
  identity : Nat
  width : Nat
  anchor : Option Anchor

def absolute (a : Anchor) :=
  let m := a.msb.getD 8
  if 1 ≤ a.octet ∧ 1 ≤ m ∧ m ≤ 8 then some ((a.octet-1)*8 + (8-m)) else none

def predict : Direction → Option Nat → Nat → Option Nat
  | _,none,_ => none
  | .high,some p,_ => some p
  | .low,some p,w =>
    if p%8 + w ≤ 8 then some (p/8*8 + (8-(p%8+w))) else none

def advance : Direction → Nat → Nat → Option Nat
  | .high,s,w => some (s+w)
  | .low,s,w =>
    if w ≤ 8-s%8 then some (s/8*8 + (8-s%8)) else none

def locate (m : Direction) (p : Option Nat) (f : Field) :=
  match f.anchor with
  | some a => absolute a
  | none => predict m p f.width

structure Segment where
  identity : Nat
  start : Nat
  width : Nat
  deriving DecidableEq

def assign (m : Direction) (p : Option Nat) : List Field → Option (List Segment)
  | [] => some []
  | f :: rest => do
    let s ← locate m p f
    let xs ← assign m (advance m s f.width) rest
    return ⟨f.identity,s,f.width⟩ :: xs

def thin (m : Direction) (p : Option Nat) : List Field → List Field
  | [] => []
  | f :: rest =>
    match locate m p f with
    | none => f :: rest
    | some s =>
      let g := if predict m p f.width = some s then {f with anchor := none} else f
      g :: thin m (advance m s f.width) rest

theorem reset (m : Direction) (p q : Option Nat) (f : Field) (a : Anchor)
    (h : f.anchor = some a) (rest : List Field) :
    assign m p (f :: rest) = assign m q (f :: rest) := by
  simp [assign,locate,h]

theorem explicit_zero (n : Nat) : absolute ⟨n,some 0⟩ = none := by
  simp [absolute]

theorem ordered_preservation (m : Direction) (p : Option Nat) (xs : List Field) :
    assign m p (thin m p xs) = assign m p xs := by
  induction xs generalizing p with
  | nil => rfl
  | cons f rest ih =>
    cases h : locate m p f with
    | none => simp [thin,h]
    | some s =>
      by_cases e : predict m p f.width = some s
      · have he : locate m p {f with anchor := none} = some s := e
        simp [thin,h,e,assign,he,ih]
      · simp [thin,h,e,assign,ih]

def bits (s : Segment) := (List.range s.width).map (fun i => s.start+i)

theorem bits_exact (s : Segment) (p : Nat) :
    p ∈ bits s ↔ s.start ≤ p ∧ p < s.start + s.width := by
  simp only [bits,List.mem_map,List.mem_range]
  constructor
  · rintro ⟨i,hi,he⟩
    omega
  · intro h
    exact ⟨p - s.start,by omega,by omega⟩

def materialize (m : Direction) (limit : Nat) (reserved : List Nat) (xs : List Field) :=
  (assign m (some 0) xs).bind fun ss =>
    if ss.all (fun s => decide (0 < s.width ∧ s.start+s.width ≤ limit)) &&
      decide (reserved ++ ss.flatMap bits).Nodup then
        some (ss.map fun s => (s.identity,bits s))
    else none

theorem same_masks (m : Direction) (limit : Nat) (reserved : List Nat) (xs : List Field) :
    materialize m limit reserved (thin m (some 0) xs) = materialize m limit reserved xs := by
  unfold materialize
  rw [ordered_preservation]

theorem low_crossing (s w : Nat) (h : 8 - s%8 < w)
    (f : Field) (hx : f.anchor = none) (rest : List Field) :
    assign .low (advance .low s w) (f :: rest) = none := by
  simp [advance,Nat.not_le_of_gt h,assign,locate,hx,predict]

theorem packing_controls :
    let a : Field := ⟨9,3,none⟩
    let b : Field := ⟨2,5,none⟩
    let crossing : Field := ⟨1,5,some ⟨1,some 3⟩⟩
    materialize .low 8 [] [a,b] = some [(9,[5,6,7]),(2,[0,1,2,3,4])] ∧
    materialize .high 8 [] [a,b] = some [(9,[0,1,2]),(2,[3,4,5,6,7])] ∧
    materialize .low 8 [7] [a,b] = none ∧
    materialize .low 24 [] [crossing,b] = none ∧
    materialize .low 24 [] [crossing,{b with anchor := some ⟨3,none⟩}] =
      some [(1,[5,6,7,8,9]),(2,[16,17,18,19,20])] := by decide

end Anchors
