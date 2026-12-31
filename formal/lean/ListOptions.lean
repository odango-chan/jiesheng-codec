import FrameRules
import Mapped
import PrimitiveOptions

namespace ListOptions
open Vocabulary Expressions FrameRules Mapped

/- A2-COMMON-001/003, SEQUENCE_OF. Parse tag order independently
   of MAP order. The mapping validator operates on one symmetric
   domain with a fixed code width. Other directional subsets must
   be validated independently. -/
def once {α : Type} (f : Tree → Option α) : List Tree → Option α
  | [x] => f x
  | _ => none

def row (xs : List Child) :=
  (once uint (values xs 1)).bind fun code =>
  (once uint (values xs 2)).bind fun physical =>
  (once uint (values xs 3)).map fun logical =>
    Row.mk code logical physical

theorem row_exact (xs : List Child) (r : Row) :
    row xs = some r ↔
    once uint (values xs 1) = some r.code ∧
    once uint (values xs 2) = some r.physical ∧
    once uint (values xs 3) = some r.logical := by
  simp only [row,Option.bind_eq_some_iff,Codebooks.mapped]
  constructor
  · rintro ⟨_,hc,_,hp,_,hl,rfl⟩
    exact ⟨hc,hp,hl⟩
  · rintro ⟨hc,hp,hl⟩
    exact ⟨_,hc,_,hp,_,hl,rfl⟩

def rows : List Tree → Option (List Row)
  | [] => some []
  | .node xs :: rest => (row xs).bind fun y => (rows rest).map (List.cons y)
  | _ => none

def completeMap (bits : Nat) (hasLogical : Bool) (rs : List Row) :=
  decide ((rs.map Row.code).Nodup ∧ (rs.map outgoingKey).Nodup) &&
  rs.all (fun r => decide (r.code < 2^bits ∧ (r.logical ≠ r.physical → hasLogical = true)))

theorem inverse (bits : Nat) (logical : Bool) (rs : List Row) (r : Row)
    (h : completeMap bits logical rs = true) :
    (Mapped.resolve Row.code rs r.code = some r ↔
      Mapped.resolve outgoingKey rs (r.logical,r.physical) = some r) ∧
    (r ∈ rs → r.code < 2^bits ∧ (r.logical ≠ r.physical → logical = true)) := by
  simp only [completeMap,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true] at h
  refine ⟨?_,h.2 r⟩
  rw [resolve_iff _ _ h.1.1,resolve_iff _ _ h.1.2]
  simp [outgoingKey]

def unsignedWidth (a : Operands.Site) (b : Operands.Binding) :=
  match (a.src.field ⟨b.occurrence⟩).shape with
  | .scalar i =>
    match a.types i with
    | some (.unsigned _ w _) => some w
    | _ => none
  | _ => none

def unsigned (a : Operands.Site) (s : String) :=
  (Operands.bind a s.toList false).bind fun b =>
    (unsignedWidth a b).map fun w => (b,w)

theorem earlier {a : Operands.Site} {s : String} {b : Operands.Binding} {w : Nat}
    (hd : (a.dict.map Prod.fst).Nodup) (h : unsigned a s = some (b,w)) :
    a.rank b.event < a.rank a.consumer.event ∧ b.activation = false ∧
    unsignedWidth a b = some w := by
  obtain ⟨x,hx,he⟩ := Option.bind_eq_some_iff.mp h
  obtain ⟨y,hy,eq⟩ := (Codebooks.mapped _ _ _).mp he
  obtain ⟨rfl,rfl⟩ := Prod.mk.inj eq
  have ready := Operands.producer _ _ _ _ hd hx
  exact ⟨ready.1,ready.2.1,hy⟩

inductive Count where
  | fixed (n : Nat)
  | takePrefix (bits : Nat)
  | viaField (b : Operands.Binding) (bits : Nat)
  deriving DecidableEq

def count (a : Operands.Site) : Tree → Option Count
  | .node [(1,.atom (.unsigned w))] =>
    if 1 ≤ w ∧ w ≤ 64 then some (.takePrefix w) else none
  | .node [(2,.atom (.unsigned n))] => some (.fixed n)
  | .node [(3,.atom (.name s))] => (unsigned a s).map fun p => .viaField p.1 p.2
  | _ => none

structure Sentinel where
  width : Nat
  value : Nat
  parent : Option Bool
  deriving DecidableEq

def marker (xs : List Child) :=
  (once uint (values xs 1)).bind fun w =>
  (once uint (values xs 2)).bind fun v =>
  (optional flag (values xs 3)).map fun p => Sentinel.mk w v p

inductive Stop where
  | counted (c : Count)
  | untilEnd
  | terminator (s : Sentinel)
  deriving DecidableEq

def stop (a : Operands.Site) : List Child → Option Stop
  | [(2,t)] => (count a t).map .counted
  | [(3,.atom (.boolean true))] => some .untilEnd
  | [(4,.node xs)] => (marker xs).map .terminator
  | _ => none

structure Policy where
  mode : Stop
  size : Option Types.BoundRule
  cap : Option Nat
  below : Option Nat
  allow : Option Bool
  mapping : List Row
  logical : Option (Operands.Binding × Nat)
  deriving DecidableEq

def logicalRef (a : Operands.Site) : Tree → Option (Operands.Binding × Nat)
  | .atom (.name s) => unsigned a s
  | _ => none

def extractList (a : Operands.Site) (xs : List Child) : Option Policy := do
  let st ← stop a (xs.filter fun x => decide (2 ≤ x.1 ∧ x.1 ≤ 4))
  let size ← PrimitiveOptions.unpackSize (.node (xs.filter fun x => decide (x.1 = 1)))
  let cap ← optional uint (values xs 5)
  let below ← optional uint (values xs 6)
  let allow ← optional flag (values xs 7)
  let mapping ← rows (values xs 8)
  let logical ← optional (logicalRef a) (values xs 9)
  return ⟨st,size,cap,below,allow,mapping,logical⟩

def codeBits : Count → Nat
  | .fixed _ => 64
  | .takePrefix w | .viaField _ w => w

def progress (minimum : Nat) (p : Policy) :=
  decide (0 < minimum) || match p.mode with
    | .counted _ => p.allow.getD false
    | _ => false

def legal (minimum : Nat) (p : Policy) :=
  Types.sizeOK p.size && progress minimum p &&
    match p.mode with
    | .counted c =>
      p.below.isNone && completeMap (codeBits c) p.logical.isSome p.mapping
    | .untilEnd =>
      p.mapping.isEmpty && p.logical.isNone &&
      match p.below with
      | none => true
      | some t => decide (0 < t ∧ t ≤ minimum)
    | .terminator s =>
      p.mapping.isEmpty && p.logical.isNone && p.cap.isSome && p.below.isNone &&
      if 1 ≤ s.width ∧ s.width ≤ 64 then decide (s.value < 2^s.width) else false

def loadList (a : Operands.Site) (n minimum : Nat) (xs : List Child) :=
  if check n (.obj .sequenceOf) (.node xs) then
    (extractList a xs).bind fun p => if legal minimum p then some p else none
  else none

theorem list_exact (a : Operands.Site) (n minimum : Nat) (xs : List Child) (p : Policy) :
    loadList a n minimum xs = some p ↔
    Typed n (.obj .sequenceOf) (.node xs) ∧ extractList a xs = some p ∧ legal minimum p = true := by
  unfold loadList
  constructor
  · intro h
    split at h
    · rename_i ok
      obtain ⟨x,hx,eq⟩ := Option.bind_eq_some_iff.mp h
      split at eq
      · rename_i good
        have same := Option.some.inj eq
        subst x
        exact ⟨(typed_exact _ _ _).mp ok,hx,good⟩
      · contradiction
    · contradiction
  · rintro ⟨h,hx,hp⟩
    simp [(typed_exact _ _ _).mpr h,hx,hp]

theorem empty_step (p : Policy) (h : legal 0 p = true) :
    ∃ c, p.mode = .counted c ∧ p.allow = some true := by
  have hg : progress 0 p = true := by
    simp only [legal,Bool.and_eq_true] at h
    exact h.1.2
  cases he : p.mode with
  | counted c =>
    refine ⟨c,rfl,?_⟩
    cases ha : p.allow <;> simp [progress,he,ha] at hg ⊢
    exact hg
  | _ => simp [progress,he] at hg

theorem list_controls :
    let a := Operands.demo
    let stopEnd : Child := (3,.atom (.boolean true))
    let countZero : Child := (2,.node [(2,.atom (.unsigned 0))])
    let allow : Child := (7,.atom (.boolean true))
    let markerZero : Child := (4,.node [(1,.atom (.unsigned 1)),(2,.atom (.unsigned 0))])
    (loadList a 4 1 [stopEnd,countZero]).isSome = false ∧
    (loadList a 4 0 [stopEnd,allow]).isSome = false ∧
    (loadList a 4 0 [countZero,allow]).isSome = true ∧
    (loadList a 4 8 [stopEnd,(6,.atom (.unsigned 9))]).isSome = false ∧
    (loadList a 4 8 [markerZero]).isSome = false ∧
    (loadList a 4 8 [markerZero,(5,.atom (.unsigned 0))]).isSome = true ∧
    completeMap 8 false [⟨0,1,2⟩] = false ∧
    completeMap 8 true [⟨0,1,2⟩,⟨1,1,2⟩] = false := by decide

end ListOptions
