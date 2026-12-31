import MessageRules
import EnumSources

namespace SchemaOwners
open OptionGroups OptionTrees Imports

/- A2-COMMON-001/003. Tie every bound option to the declaring PB
   object in the selected import closure. File and host are checked
   in addition to the interned owner. No unknown declaration can pass
   by being silently dropped from a local filter. -/
structure Message where
  file : Nat
  qualified : Names.Parts
  schema : MessageRules.Schema

def declaration (m : Message) : TextLookup.Decl := ⟨m.file,m.qualified,m.schema.id⟩

structure Enumeration where
  file : Nat
  decl : EnumSources.Decl

structure Source where
  graph : Graph
  root : Nat
  fileOwner : Nat → Nat
  messages : List Message
  enums : List Enumeration

structure Claim where
  owner : Nat
  file : Nat
  target : Host
  deriving DecidableEq

def fileSet (s : Source) :=
  s.graph.files.filter (reaches s.graph (ImportRanks.rank s.graph s.root) .closure s.root)

def body (m : Message) : List Claim :=
  ⟨m.schema.id,m.file,.message⟩ ::
    ((m.schema.groups.map fun i => ⟨i,m.file,.group⟩) ++
    (m.schema.fields.map fun f => ⟨f.id,m.file,.field⟩))

def enumeration (e : Enumeration) : List Claim :=
  ⟨e.decl.owner,e.file,.enumeration⟩ ::
    e.decl.members.map fun p => ⟨p.1,e.file,.enumValue⟩

def claims (s : Source) : List Claim :=
  ((fileSet s).map fun f => ⟨s.fileOwner f,f,.file⟩) ++
  s.messages.flatMap body ++ s.enums.flatMap enumeration

def expected (y : Item) : Claim := ⟨y.key.owner,y.file,host y.key.extensionId⟩

def closed (s : Source) (ys : List Item) :=
  decide (((claims s).map Claim.owner).Nodup ∧
    (s.messages.map Message.qualified).Nodup) &&
  (claims s).all (fun c => decide (c.file ∈ fileSet s)) &&
  ys.all (fun y => decide (expected y ∈ claims s))

theorem files (s : Source) (verifiedGraph : verified s.graph (ImportRanks.rank s.graph) = true)
    (root : s.root ∈ s.graph.files) (f : Nat) :
    f ∈ fileSet s ↔ f ∈ s.graph.files ∧ Route s.graph .closure s.root f := by
  rw [fileSet,List.mem_filter,route_exact verifiedGraph .closure root]

theorem scope (s : Source) (ys : List Item) :
    closed s ys = true ↔ ((claims s).map Claim.owner).Nodup ∧
      (s.messages.map Message.qualified).Nodup ∧
      (∀ c ∈ claims s, c.file ∈ fileSet s) ∧ ∀ y ∈ ys, expected y ∈ claims s := by
  simp only [closed,Bool.and_eq_true,List.all_eq_true,decide_eq_true_eq,and_assoc]

def find (s : Source) (id : Nat) := Codebooks.findBy Claim.owner (claims s) id

theorem located {s : Source} {ys : List Item} (h : closed s ys = true) (y : Item) (m : y ∈ ys) :
    find s y.key.owner = some (expected y) := by
  obtain ⟨d,_,_,every⟩ := (scope _ _).mp h
  exact (Codebooks.search _ _ _ _ d).mpr ⟨every _ m,rfl⟩

theorem compatible {s : Source} {ys : List Item} (h : closed s ys = true)
    (x y : Item) (hx : x ∈ ys) (hy : y ∈ ys) (owner : x.key.owner = y.key.owner) :
    x.file = y.file ∧ host x.key.extensionId = host y.key.extensionId := by
  have left := located h x hx
  rw [owner] at left
  have eq := Option.some.inj (left.symm.trans (located h y hy))
  exact ⟨congrArg Claim.file eq,congrArg Claim.target eq⟩

theorem closed_field {s : Source} {ys : List Item} (h : closed s ys = true)
    (y : Item) (hy : y ∈ ys) (field : host y.key.extensionId = .field) :
    ∃ m ∈ s.messages, m.file = y.file ∧ ∃ f ∈ m.schema.fields, f.id = y.key.owner := by
  have mem := ((scope _ _).mp h).2.2.2 y hy
  simp only [claims,List.mem_append,List.mem_flatMap,body,enumeration,
    List.mem_cons,List.mem_map,expected,field,Claim.mk.injEq] at mem
  rcases mem with (file | message) | en
  · obtain ⟨_,_,_,_,bad⟩ := file
    contradiction
  · obtain ⟨m,hm,tag | group | item⟩ := message
    · exact False.elim (by cases tag.2.2)
    · obtain ⟨_,_,_,_,bad⟩ := group
      contradiction
    · obtain ⟨f,hf,id,loc,_⟩ := item
      exact ⟨m,hm,loc,f,hf,id⟩
  · obtain ⟨_,_,tag | member⟩ := en
    · exact False.elim (by cases tag.2.2)
    · obtain ⟨_,_,_,_,bad⟩ := member
      contradiction

end SchemaOwners
