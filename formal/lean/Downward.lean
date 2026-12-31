import Projection

namespace Downward

/- One finite MATCH projection. The value type V identifies an instance
   in the completed owner tree. Access is fixed by resolved field IDs.
   On send each occurrence is a proposed Keep. On receive use the
   effective projection, retaining its original physical ordinal. -/
inductive Slot (V : Type) where
  | unavailable
  | absent
  | single (v : V)
  | many (items : List (Occurrences.Item V))

structure Edge where
  field : Nat
  repeated : Bool
  absentEmpty : Bool

abbrev Path := List (Nat × Option Nat)

variable {V : Type}

def select (path : Path) (e : Edge) : Slot V → Option (List (Path × V))
  | .unavailable => none
  | .absent => if e.absentEmpty then some [] else none
  | .single v => if e.repeated then none else some [(path ++ [(e.field,none)],v)]
  | .many items =>
    if e.repeated then some ((Projection.project e.field 0 items).map fun z =>
      (path ++ [(e.field,some z.1)],z.2))
    else none

theorem lifted_index (path : Path) (e : Edge) (items : List (Occurrences.Item V))
    (ys : List (Path × V)) (ok : select path e (.many items) = some ys)
    (p : Path) (v : V) :
    (p,v) ∈ ys ↔ ∃ i x, items[i]? = some x ∧ x.field = some e.field ∧
      x.action = .keep v ∧ p = path ++ [(e.field,some i)] := by
  rw [select] at ok
  split at ok
  · have eq := Option.some.inj ok
    subst ys
    constructor
    · intro h
      obtain ⟨⟨j,y⟩,mem,same⟩ := List.mem_map.mp h
      obtain ⟨i,x,hx,idx,hf,ha⟩ := (Projection.original_index _ _ _ _ _).mp mem
      simp at idx same
      subst j
      exact ⟨i,x,hx,hf,by rw [ha,same.2],same.1.symm⟩
    · rintro ⟨i,x,hx,hf,ha,rfl⟩
      exact List.mem_map.mpr ⟨(i,v),(Projection.original_index _ _ _ _ _).mpr
        ⟨i,x,hx,by simp,hf,ha⟩,rfl⟩
  · contradiction

def gather (f : Path × V → Option (List (Path × V))) :
    List (Path × V) → Option (List (Path × V))
  | [] => some []
  | x :: xs =>
    (f x).bind fun first => (gather f xs).map fun rest => first ++ rest

theorem gather_append (f : Path × V → Option (List (Path × V)))
    (a b : List (Path × V)) :
    gather f (a ++ b) =
      (gather f a).bind fun first => (gather f b).map fun rest => first ++ rest := by
  induction a with
  | nil => simp [gather]
  | cons x xs ih =>
    rw [List.cons_append,gather,ih,gather]
    cases f x <;> cases gather f xs <;> cases gather f b <;> simp [List.append_assoc]

theorem fail_closed (f : Path × V → Option (List (Path × V)))
    (xs : List (Path × V)) : gather f xs = none ↔ ∃ x ∈ xs, f x = none := by
  induction xs with
  | nil => simp [gather]
  | cons x xs ih => cases h : f x <;> simp [gather,h,ih]

def walk (slots : V → Nat → Slot V) :
    List Edge → Path × V → Option (List (Path × V))
  | [], x => some [x]
  | e :: rest, x =>
    (select x.1 e (slots x.2 e.field)).bind (gather (walk slots rest))

theorem unknown (slots : V → Nat → Slot V) (e : Edge) (rest : List Edge)
    (p : Path) (v : V) (missing : slots v e.field = .unavailable) :
    walk slots (e :: rest) (p,v) = none := by
  simp [walk,missing,select]

theorem absence (slots : V → Nat → Slot V) (e : Edge) (rest : List Edge)
    (p : Path) (v : V) (absent : slots v e.field = .absent) :
    walk slots (e :: rest) (p,v) = if e.absentEmpty then some [] else none := by
  cases h : e.absentEmpty <;> simp [walk,absent,select,h,gather]

theorem subtree_error (slots : V → Nat → Slot V) (e : Edge) (rest : List Edge)
    (x : Path × V) (nodes : List (Path × V))
    (ready : select x.1 e (slots x.2 e.field) = some nodes) :
    walk slots (e :: rest) x = none ↔ ∃ y ∈ nodes, walk slots rest y = none := by
  rw [walk,ready,Option.bind_some,fail_closed]

def guardedZero (selected : Bool) (rate : Option Nat) : Option Bool :=
  if selected then rate.map (fun m => m == 0) else some false

theorem scaled (scale magnitude : Nat) (positive : 0 < scale) :
    guardedZero true (some magnitude) = some true ↔ magnitude * scale = 0 := by
  simp [guardedZero,Nat.mul_eq_zero,Nat.ne_of_gt positive]

theorem inactive (rate : Option Nat) :
    guardedZero false rate = some false ∧ guardedZero true none = none := ⟨rfl,rfl⟩

end Downward
