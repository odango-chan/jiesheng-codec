import Headers
import ExitInputs

namespace MessageSlots
open Vocabulary

/- A2-COMMON-001/003. Recover source positions from PB fields.
   A real group contributes one position in the enclosing sequence.
   A synthetic group is a property of a single presence slot. Preserve
   tag and source identity separately, and never order fields by tag. -/
inductive Role where
  | plain | optional (group : Nat) | arm (group : Nat)
  deriving DecidableEq

structure Field where
  id : Nat
  tag : Nat
  name : Names.Word
  role : Role
  deriving DecidableEq

structure Choice where
  group : Nat
  arms : List Field
  deriving DecidableEq

abbrev Slot := Headers.Component Field Choice

def individual (f : Field) : Bool :=
  match f.role with
  | .arm _ => false
  | _ => true

def flatten : Slot → List Field
  | .field f => [f]
  | .choice g => g.arms

def owner : Slot → List Nat
  | .field f =>
    match f.role with
    | .optional g => [g]
    | _ => []
  | .choice c => [c.group]

def valid : Slot → Bool
  | .field f => individual f
  | .choice c => !c.arms.isEmpty && c.arms.all fun f => decide (f.role = .arm c.group)

def next (f : Field) (tail : List Slot) : List Slot :=
  match f.role with
  | .arm g =>
    match tail with
    | .choice c :: rest =>
      if c.group = g then .choice ⟨g,f :: c.arms⟩ :: rest
      else .choice ⟨g,[f]⟩ :: tail
    | _ => .choice ⟨g,[f]⟩ :: tail
  | _ => .field f :: tail

def collect : List Field → List Slot
  | [] => []
  | f :: fs => next f (collect fs)

theorem reconstruct (fs : List Field) : (collect fs).flatMap flatten = fs := by
  induction fs with
  | nil => rfl
  | cons f fs ih =>
    rw [collect]
    have keep : ∀ xs, (next f xs).flatMap flatten = f :: xs.flatMap flatten := by
      intro xs
      cases he : f.role with
      | arm g =>
        cases xs with
        | nil => simp [next,he,flatten]
        | cons x xs =>
          cases x with
          | field => simp [next,he,flatten]
          | choice c =>
            by_cases h : c.group = g <;> simp [next,he,h,flatten]
      | _ => simp [next,he,flatten]
    rw [keep,ih]

def ready (fs : List Field) (gs : List Nat) :=
  let slots := collect fs
  let ids := slots.flatMap owner
  decide ((fs.map Field.id).Nodup ∧ (fs.map Field.tag).Nodup ∧ (fs.map Field.name).Nodup) &&
  fs.all (fun f => Names.nameOK f.name) &&
  slots.all valid && decide (ids.Nodup ∧ gs.Nodup) &&
  ids.all (fun i => decide (i ∈ gs)) && gs.all (fun g => decide (g ∈ ids))

theorem groups (fs : List Field) (gs : List Nat) (h : ready fs gs = true) :
    ((collect fs).flatMap owner).Nodup ∧ gs.Nodup ∧
    ∀ i, i ∈ (collect fs).flatMap owner ↔ i ∈ gs := by
  simp only [ready,Bool.and_eq_true,List.all_eq_true,decide_eq_true_eq] at h
  exact ⟨h.1.1.2.1,h.1.1.2.2,fun i => ⟨h.1.2 i,h.2 i⟩⟩

theorem homogeneous (fs : List Field) (gs : List Nat) (h : ready fs gs = true)
    (g : Choice) (hg : Headers.Component.choice g ∈ collect fs) :
    g.arms ≠ [] ∧ ∀ f ∈ g.arms, f.role = .arm g.group := by
  simp only [ready,Bool.and_eq_true,List.all_eq_true] at h
  have ok := h.1.1.1.2 _ hg
  simpa [valid,List.all_eq_true] using ok

def groupIds (xs : List Slot) :=
  xs.flatMap fun s => match s with
  | .field _ => []
  | .choice c => [c.group]

def paired (required chosen : List Nat) :=
  decide chosen.Nodup && required.all (fun i => decide (i ∈ chosen)) &&
    chosen.all (fun i => decide (i ∈ required))

theorem paired_exact (required chosen : List Nat) :
    paired required chosen = true ↔ chosen.Nodup ∧ ∀ i, i ∈ required ↔ i ∈ chosen := by
  simp only [paired,Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true]
  constructor
  · rintro ⟨⟨hd,ha⟩,hb⟩
    exact ⟨hd,fun i => ⟨ha i,hb i⟩⟩
  · rintro ⟨hd,h⟩
    exact ⟨⟨hd,fun i => (h i).mp⟩,fun i => (h i).mpr⟩

def body (fs : List Field) (groups choices : List Nat)
    (sequence : Option Bool) (checks : List Tree) :=
  if ready fs groups = true ∧ paired (groupIds (collect fs)) choices = true then
    Headers.read ⟨sequence,collect fs,checks⟩
  else none

theorem body_exact (fs : List Field) (groups choices : List Nat)
    (sequence : Option Bool) (checks : List Tree) (b : Headers.Body Field Choice Tree) :
    body fs groups choices sequence checks = some b ↔
    ready fs groups = true ∧ paired (groupIds (collect fs)) choices = true ∧
    Headers.write b = ⟨sequence,collect fs,checks⟩ := by
  unfold body
  split
  · rename_i ok
    rw [Headers.message_exact]
    exact ⟨fun h => ⟨ok.1,ok.2,h⟩,fun h => h.2.2⟩
  · rename_i bad
    constructor
    · intro h; contradiction
    · intro h; exact False.elim (bad ⟨h.1,h.2.1⟩)

theorem grouping_controls :
    let a : Field := ⟨1,9,"left".toList,.arm 7⟩
    let b : Field := ⟨2,2,"right".toList,.arm 7⟩
    let c : Field := ⟨3,3,"flag".toList,.optional 8⟩
    collect [a,b,c] = [.choice ⟨7,[a,b]⟩,.field c] ∧
    (body [a,b,c] [7,8] [7] (some true) []).isSome = true ∧
    (body [a,b,c] [7,8] [7,8] (some true) []).isSome = false ∧
    (body [a,b] [7] [7] none []).isSome = true ∧
    (body [a,c,b] [7,8] [7] (some true) []).isSome = false ∧
    (body [a,b] [7] [] (some true) []).isSome = false := by decide

end MessageSlots
