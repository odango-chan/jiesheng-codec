import SourceDecl

namespace Lexical
open SourceDecl Declarations

/- A2-COMMON-003. A root followed by a source-order call chain. The
   chain names actual singular message calls by their interned occurrence
   identities, independently of the spelling of the operand being read.
   It does not authorize crossing a sibling or indexing a repeated field. -/
def canEnter (s : Source) (active : List Nat) (f i : Nat) : Bool :=
  decide (i ∈ membersOf s f) &&
    (s.field ⟨i⟩).guards.all (fun g => decide (g ∈ active))

def stack (s : Source) (active : List Nat) (root : Nat) : List Nat → Option (List Nat)
  | [] => some [root]
  | i :: rest => do
    if canEnter s active root i then
      let child ← childOf (s.field ⟨i⟩).shape
      let inner ← stack s active child rest
      return inner ++ [root]
    else none

inductive Chain (s : Source) (active : List Nat) : Nat → List Nat → List Nat → Prop
  | root {f} : Chain s active f [] [f]
  | enter {f i child calls inner} :
      i ∈ membersOf s f → (∀ g ∈ (s.field ⟨i⟩).guards, g ∈ active) →
      (s.field ⟨i⟩).shape = .message child →
      Chain s active child.index calls inner → Chain s active f (i :: calls) (inner ++ [f])

theorem stack_exact (s : Source) (active : List Nat) (f : Nat) (calls fs : List Nat) :
    stack s active f calls = some fs ↔ Chain s active f calls fs := by
  constructor
  · induction calls generalizing f fs with
    | nil =>
      intro h
      have eq : [f] = fs := Option.some.inj h
      subst fs
      exact .root
    | cons i calls ih =>
      intro h
      by_cases hm : canEnter s active f i = true
      · cases he : (s.field ⟨i⟩).shape with
        | scalar => simp [stack,hm,he,childOf] at h
        | repeated => simp [stack,hm,he,childOf] at h
        | message child =>
          cases hs : stack s active child.index calls with
          | none => simp [stack,hm,he,childOf,hs] at h
          | some inner =>
            have eq : inner ++ [f] = fs := by simpa [stack,hm,he,childOf,hs] using h
            subst fs
            simp [canEnter,List.all_eq_true] at hm
            exact .enter hm.1 hm.2 he (ih _ _ hs)
      · simp [stack,hm] at h
  · intro h
    induction h with
    | root => rfl
    | enter hm hg he _ ih =>
      simp [stack,canEnter,hm,List.all_eq_true,he,childOf,ih]
      exact hg

theorem chain_depth {s : Source} {f : Nat} {active calls fs : List Nat}
    (h : Chain s active f calls fs) : fs.length = calls.length + 1 := by
  induction h with
  | root => rfl
  | enter _ _ _ _ ih => simp [ih]

/- REF demands a value of the exact expected scalar type. PRESENT
   consults a separate event for the activation decision. The event can
   precede the value, and does not demand that the value be present.
   Only the terminal lookup changes with that mode. -/
inductive Purpose where
  | value (expected : Nat)
  | present

structure Activation where
  event : Nat
  guards : List Nat

def finalSource (s : Source) (act : Nat → Activation) : Purpose → Source
  | .value _ => s
  | .present =>
    { s with field := fun i =>
      { s.field i with producer := (act i.index).event, guards := (act i.index).guards } }

def compatible (p : Purpose) (shape : Shape) : Bool :=
  match p,shape with
  | .present,_ => true
  | .value t,.scalar actual => t == actual
  | _,_ => false

structure Check where
  source : Source
  activation : Nat → Activation
  purpose : Purpose
  consumer : Use
  rank : Nat → Nat

def terminal (c : Check) := finalSource c.source c.activation c.purpose

def seek (c : Check) (f : Nat) : List Nat → Option Nat
  | [] => none
  | [k] => do
    let i ← step (environment (terminal c) c.consumer c.rank) f k
    if compatible c.purpose (c.source.field ⟨i⟩).shape then some i else none
  | k :: j :: ks => do
    let i ← step (environment c.source c.consumer c.rank) f k
    let child ← childOf (c.source.field ⟨i⟩).shape
    seek c child (j :: ks)

inductive Typed (c : Check) : Nat → List Nat → Nat → Prop
  | last {f k i} : candidates (terminal c) f k = [i] →
      Available ((terminal c).field ⟨i⟩) c.consumer c.rank →
      compatible c.purpose (c.source.field ⟨i⟩).shape = true →
      Typed c f [k] i
  | more {f k i child ks out} : candidates c.source f k = [i] →
      Available (c.source.field ⟨i⟩) c.consumer c.rank →
      (c.source.field ⟨i⟩).shape = .message child →
      Typed c child.index ks out → Typed c f (k :: ks) out

theorem seek_exact (c : Check) (f : Nat) (ks : List Nat) (i : Nat) :
    seek c f ks = some i ↔ Typed c f ks i := by
  constructor
  · induction ks generalizing f with
    | nil => simp [seek]
    | cons k ks ih =>
      intro h
      cases ks with
      | nil =>
        cases e : step (environment (terminal c) c.consumer c.rank) f k with
        | none => simp [seek,e] at h
        | some a =>
          by_cases ht : compatible c.purpose (c.source.field ⟨a⟩).shape = true
          · have eq : a = i := by simpa [seek,e,ht] using h
            subst i
            obtain ⟨hc,ha⟩ := (source_step _ _ _ _ _ _).mp e
            exact .last hc ha ht
          · simp [seek,e,ht] at h
      | cons j rest =>
        cases e : step (environment c.source c.consumer c.rank) f k with
        | none => simp [seek,e] at h
        | some a =>
          cases ht : (c.source.field ⟨a⟩).shape with
          | scalar => simp [seek,e,ht,childOf] at h
          | repeated => simp [seek,e,ht,childOf] at h
          | message child =>
            obtain ⟨hc,ha⟩ := (source_step _ _ _ _ _ _).mp e
            apply Typed.more hc ha ht
            apply ih
            simpa [seek,e,ht,childOf] using h
  · intro h
    induction h with
    | last hc ha ht => simp [seek,(source_step _ _ _ _ _ _).mpr ⟨hc,ha⟩,ht]
    | @more f k a child ks out hc ha hm _ ih =>
      cases ks with
      | nil => simp [seek] at ih
      | cons => simp [seek,(source_step _ _ _ _ _ _).mpr ⟨hc,ha⟩,hm,childOf,ih]

def lookup (c : Check) (root : Nat) (calls : List Nat) (up : Nat) (ks : List Nat) :=
  (stack c.source c.consumer.active root calls).bind fun fs => fs[up]?.bind fun f => seek c f ks

theorem lookup_exact (c : Check) (root : Nat) (calls : List Nat) (up : Nat)
    (ks : List Nat) (i : Nat) :
    lookup c root calls up ks = some i ↔
    ∃ fs, Chain c.source c.consumer.active root calls fs ∧ ∃ f, fs[up]? = some f ∧ Typed c f ks i := by
  simp only [lookup, Option.bind_eq_some_iff, stack_exact, seek_exact]

theorem type_and_event {c : Check} {f i : Nat} {ks : List Nat}
    (h : Typed c f ks i) :
    compatible c.purpose (c.source.field ⟨i⟩).shape = true ∧
      c.rank ((terminal c).field ⟨i⟩).producer < c.rank c.consumer.event := by
  induction h with
  | last _ ha ht => exact ⟨ht,ha.1⟩
  | more _ _ _ _ ih => exact ih

def demo (p : Purpose) : Check := ⟨exampleSource,fun _ => ⟨0,[]⟩,p,⟨[4],1⟩,id⟩

theorem typed_controls :
    lookup (demo (.value 3)) 0 [0] 0 [9] = some 2 ∧
    lookup (demo (.value 4)) 0 [0] 0 [9] = none ∧
    lookup (demo .present) 0 [0] 1 [7] = some 0 ∧
    lookup (demo .present) 0 [0] 0 [7] = none ∧
    lookup (demo .present) 0 [1] 0 [9] = none ∧
    lookup (demo .present) 0 [] 0 [7,9] = none := by decide

end Lexical
