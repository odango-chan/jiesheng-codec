import OptionTrees
import Codebooks

namespace Dotted
open Vocabulary

/- A2-COMMON-001. Aggregate RHS values and dotted field assignments
   to a single resolved option. Walk only singular descriptor edges.
   Repeated fields remain ordered children of an aggregate. No
   overwrite at an occupied address, including false, zero and an
   explicitly supplied empty node. Check all alternatives together. -/
abbrev Children := List (Nat × Tree)

def find (i : Nat) : Children → Option Tree
  | [] => none
  | (j,x) :: xs => if i = j then some x else find i xs

def put (i : Nat) (v : Tree) : Children → Children
  | [] => [(i,v)]
  | (j,x) :: xs => if i = j then (i,v) :: xs else (j,x) :: put i v xs

theorem found (i : Nat) (v : Tree) (xs : Children) :
    find i (put i v xs) = some v := by
  induction xs with
  | nil => simp [find,put]
  | cons p xs ih =>
    obtain ⟨j,x⟩ := p
    by_cases h : i = j
    · subst j; simp [find,put]
    · simp [put,find,h,ih]

theorem other (i j : Nat) (v : Tree) (xs : Children) (h : j ≠ i) :
    find j (put i v xs) = find j xs := by
  induction xs with
  | nil => simp [find,put,h]
  | cons p xs ih =>
    obtain ⟨k,x⟩ := p
    by_cases he : i = k
    · subst k; simp [find,put,h]
    · simp [put,find,he,ih]

def children : Option Tree → Option Children
  | none => some []
  | some (.node xs) => some xs
  | some (.atom _) => none

def read : List Nat → Option Tree → Option Tree
  | [],t => t
  | i :: rest,t => (children t).bind fun xs => read rest (find i xs)

def insert : List Nat → Kind → Tree → Option Tree → Option Tree
  | [],_,v,none => some v
  | [],_,_,some _ => none
  | i :: rest,.obj r,v,t =>
    if (member r i).mode = .many then none else
      (children t).bind fun xs =>
        (insert rest (member r i).kind v (find i xs)).map fun x => Tree.node (put i x xs)
  | _ :: _,_,_,_ => none

inductive Separate : List Nat → List Nat → Prop
  | apart {i j xs ys} : i ≠ j → Separate (i :: xs) (j :: ys)
  | descend {i xs ys} : Separate xs ys → Separate (i :: xs) (i :: ys)

theorem inserted {path : List Nat} {k : Kind} {v out : Tree} {old : Option Tree}
    (h : insert path k v old = some out) :
    read path old = none ∧ read path (some out) = some v := by
  induction path generalizing k old out with
  | nil =>
    cases old with
    | some => simp [insert] at h
    | none =>
      have eq : v = out := Option.some.inj h
      subst out
      exact ⟨rfl,rfl⟩
  | cons i path ih =>
    cases k with
    | obj r =>
      rw [insert] at h
      split at h
      · contradiction
      · obtain ⟨xs,hx,hy⟩ := Option.bind_eq_some_iff.mp h
        obtain ⟨x,hg,rfl⟩ := (Codebooks.mapped _ _ _).mp hy
        have ok := ih hg
        simp only [read,hx]
        simp [children,found,ok.1,ok.2]
    | _ => simp [insert] at h

theorem unchanged {path query : List Nat} {k : Kind} {v out : Tree} {old : Option Tree}
    (h : insert path k v old = some out) (sep : Separate path query) :
    read query (some out) = read query old := by
  induction sep generalizing k old out with
  | @apart i j xs ys ne =>
    cases k with
    | obj r =>
      rw [insert] at h
      split at h
      · contradiction
      · obtain ⟨cs,hc,hy⟩ := Option.bind_eq_some_iff.mp h
        obtain ⟨x,_,rfl⟩ := (Codebooks.mapped _ _ _).mp hy
        simp only [read,hc]
        simp [children,other i j x cs (Ne.symm ne)]
    | _ => simp [insert] at h
  | @descend i xs ys _ ih =>
    cases k with
    | obj r =>
      rw [insert] at h
      split at h
      · contradiction
      · obtain ⟨cs,hc,hy⟩ := Option.bind_eq_some_iff.mp h
        obtain ⟨x,hg,rfl⟩ := (Codebooks.mapped _ _ _).mp hy
        simp only [read,hc]
        simp [children,found,ih hg]
    | _ => simp [insert] at h

abbrev Fragment := List Nat × Tree

def combine (k : Kind) : List Fragment → Option Tree → Option Tree
  | [],t => t
  | (p,v) :: rest,t =>
    (insert p k v t).bind fun x => combine k rest (some x)

theorem survives (k : Kind) (xs : List Fragment) (old : Option Tree) (t : Tree)
    (path : List Nat) (h : combine k xs old = some t)
    (sep : ∀ x ∈ xs, Separate x.1 path) :
    read path (some t) = read path old := by
  induction xs generalizing old with
  | nil =>
    have eq : old = some t := h
    rw [eq]
  | cons x xs ih =>
    obtain ⟨p,v⟩ := x
    rw [combine] at h
    obtain ⟨y,hy,ht⟩ := Option.bind_eq_some_iff.mp h
    exact (ih _ ht (fun a ha => sep a (List.mem_cons_of_mem _ ha))).trans
      (unchanged hy (sep _ List.mem_cons_self))

theorem occupied (p : List Nat) (k : Kind) (v : Tree) (t : Option Tree) (old : Tree)
    (h : read p t = some old) : insert p k v t = none := by
  cases he : insert p k v t with
  | none => rfl
  | some y =>
    have hn := (inserted he).1
    rw [hn] at h
    contradiction

theorem collision (k : Kind) (p : List Nat) (a b : Tree) (old : Option Tree)
    (middle : List Fragment) (sep : ∀ x ∈ middle, Separate x.1 p) :
    combine k ((p,a) :: (middle ++ [(p,b)])) old = none := by
  rw [combine]
  cases h : insert p k a old with
  | none => rfl
  | some t =>
    have ht := (inserted h).2
    change combine k (middle ++ [(p,b)]) (some t) = none
    clear h
    induction middle generalizing t with
    | nil => simp [combine,occupied p k b _ a ht]
    | cons x xs ih =>
      obtain ⟨q,v⟩ := x
      rw [List.cons_append,combine]
      cases hi : insert q k v (some t) with
      | none => rfl
      | some y =>
        have kept := (unchanged hi (sep _ List.mem_cons_self)).trans ht
        apply ih <;> first | exact kept | exact fun x hx => sep x (List.mem_cons_of_mem _ hx)

def accepted (n : Nat) (e : OptionGroups.Extension) (xs : List Fragment) :=
  let k := (extensionSpec e).2.kind
  (combine k xs none).bind fun t => if check n k t then some t else none

theorem assembly (n : Nat) (e : OptionGroups.Extension) (xs : List Fragment) (t : Tree) :
    accepted n e xs = some t ↔
    combine (extensionSpec e).2.kind xs none = some t ∧
    Typed n (extensionSpec e).2.kind t := by
  dsimp only [accepted]
  constructor
  · intro h
    obtain ⟨y,hy,he⟩ := Option.bind_eq_some_iff.mp h
    split at he
    · rename_i ok
      have eq := Option.some.inj he
      subst y
      exact ⟨hy,(typed_exact _ _ _).mp ok⟩
    · contradiction
  · rintro ⟨h,ok⟩
    simp [h,(typed_exact _ _ _).mpr ok]

theorem dotted_controls :
    let z := Tree.atom (.unsigned 0)
    let f := Tree.atom (.boolean false)
    let minField : Fragment := ([1,2,1],z)
    (accepted 4 .octetString [minField,([1,2,2],z)]).isSome = true ∧
    (accepted 4 .octetString [minField,minField]).isSome = false ∧
    (accepted 4 .octetString [minField,([1,1],z)]).isSome = false ∧
    (accepted 4 .octetString [([1,1],z),([1,3],z)]).isSome = false ∧
    (accepted 4 .boolean [([],.node [(1,f)]),([1],f)]).isSome = false ∧
    (accepted 4 .boolean [([1],f)]).isSome = true := by decide

end Dotted
