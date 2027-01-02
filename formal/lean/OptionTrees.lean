import Vocabulary
import Imports

namespace OptionTrees
open Vocabulary OptionGroups Imports

/- A2-COMMON-001. A whole-option source view, with resolved symbols
   and extension numbers checked independently. Owner is interned
   across the descriptor closure. Nested repetition is checked inside
   Vocabulary.check, top-level repetition here. Site paths are
   provenance, never a means of avoiding singular collisions. -/
structure Value where
  number : Nat
  tree : Tree

abbrev Item := Bound Value
abbrev Request := Raw Value

def singletonKeys (xs : List Item) : List (Nat × Extension) :=
  (xs.filter fun a => decide ((extensionSpec a.key.extensionId).2.mode ≠ .many)).map
    fun a => (a.key.owner,a.key.extensionId)

def localRule : Extension → Tree → Bool
  | .sequence,.atom (.boolean true) => true
  | .sequence,_ => false
  | .delegate,.atom (.name s) => decide (s ≠ "")
  | .delegate,_ => false
  | _,_ => true

def well (fuel : Nat) (a : Item) :=
  let e := a.key.extensionId
  decide (a.value.number = (extensionSpec e).1) &&
    localRule e a.value.tree && check fuel (extensionSpec e).2.kind a.value.tree

def Formed (fuel : Nat) (a : Item) :=
  a.value.number = (extensionSpec a.key.extensionId).1 ∧
  localRule a.key.extensionId a.value.tree = true ∧
  Typed fuel (extensionSpec a.key.extensionId).2.kind a.value.tree

theorem well_exact (fuel : Nat) (a : Item) : well fuel a = true ↔ Formed fuel a := by
  simp [well,Formed,typed_exact,and_assoc]

def certify (g : Graph) (rank : Nat → Nat) (root fuel : Nat) (xs : List Request) :=
  if (verified g rank = true ∧ root ∈ g.files) ∧
     xs.all (fun x => reaches g (rank root) .closure root x.file) = true then
    (bindAll (symbols g rank) xs).bind fun ys =>
      if (singletonKeys ys).Nodup ∧ ys.all (well fuel) = true then some ys else none
  else none

def Valid (g : Graph) (rank : Nat → Nat) (root fuel : Nat) (xs : List Request)
    (ys : List Item) :=
  verified g rank = true ∧ root ∈ g.files ∧
  (∀ x ∈ xs, Route g .closure root x.file) ∧
  Binds (symbols g rank) xs ys ∧ (singletonKeys ys).Nodup ∧ ∀ y ∈ ys, Formed fuel y

theorem certified (g : Graph) (rank : Nat → Nat) (root fuel : Nat) (xs : List Request)
    (ys : List Item) : certify g rank root fuel xs = some ys ↔ Valid g rank root fuel xs ys := by
  unfold certify
  constructor
  · intro ok
    split at ok
    · rename_i active
      obtain ⟨⟨hv,hr⟩,reach⟩ := active
      have routes := List.all_eq_true.mp reach
      obtain ⟨zs,hz,h⟩ := Option.bind_eq_some_iff.mp ok
      split at h
      · rename_i good
        have eq := Option.some.inj h
        subst zs
        exact ⟨hv,hr,fun x hx => (route_exact hv .closure hr _).mp (routes x hx),
          (binding_exact _ _ _).mpr hz,good.1,
          fun y hy => (well_exact _ _).mp (List.all_eq_true.mp good.2 y hy)⟩
      · contradiction
    · contradiction
  · rintro ⟨hv,hr,reach,bound,ok⟩
    rw [if_pos ⟨⟨hv,hr⟩,List.all_eq_true.mpr (fun x hx =>
      (route_exact hv .closure hr _).mpr (reach x hx))⟩]
    exact Option.bind_eq_some_iff.mpr ⟨ys,(binding_exact _ _ _).mp bound,
      if_pos ⟨ok.1,List.all_eq_true.mpr (fun y hy => (well_exact _ _).mpr (ok.2 y hy))⟩⟩

theorem independent_rank {g : Graph} {r t : Nat → Nat} (ht : verified g t = true)
    {root fuel : Nat} {xs : List Request} {ys : List Item}
    (h : Valid g r root fuel xs ys) : Valid g t root fuel xs ys := by
  obtain ⟨hr,hroot,reach,bound,good⟩ := h
  refine ⟨ht,hroot,reach,?_,good⟩
  rw [binding_exact,← bindings_stable hr ht xs ?_]
  · exact (binding_exact _ _ _).mp bound
  · intro x hx
    exact (route_bound hr (reach x hx) hroot).1

theorem unique {g : Graph} {r t : Nat → Nat} {root n m : Nat}
    {xs : List Request} {ys zs : List Item}
    (a : Valid g r root n xs ys) (b : Valid g t root m xs zs) : ys = zs :=
  binding_unique (independent_rank b.1 a).2.2.2.1 b.2.2.2.1

theorem sites (s : Symbols) (xs : List Request) (ys : List Item) (h : Binds s xs ys) :
    ys.map (fun y => (y.file,y.location,y.key.owner,y.key.path,y.value.number)) =
    xs.map (fun x => (x.file,x.location,x.owner,x.path,x.value.number)) := by
  induction h with
  | nil => rfl
  | cons _ _ _ ih => simp only [List.map_cons,assign,ih]

theorem rejected_controls :
    let x : Request := ⟨4,1,7,.field,9,[0],⟨51002,.atom (.unsigned 1)⟩⟩
    (certify diamond id 4 2 [x]).isSome = true ∧
    (certify diamond id 4 2 [x,{x with spelling := 10,path := [3]}]).isSome = false ∧
    (certify diamond id 4 2 [{x with value := ⟨51004,.atom (.unsigned 1)⟩}]).isSome = false ∧
    (certify diamond id 4 2 [{x with value := ⟨51002,.atom (.boolean true)⟩}]).isSome = false ∧
    (certify diamond id 3 2 [x]).isSome = false := by decide

end OptionTrees
