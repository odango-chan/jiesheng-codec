import ObjectSets
import SetHeaders
import NativeFields
import Headers

namespace ProfileOptions
open Vocabulary Expressions

/- A2-COMMON-001/003. Profile in one complete descriptor closure.
   The caller enumerates all source options, including unused paths.
   A table definition is kept in full and rechecked at every use.
   ROOT searches only visible message declarations. -/
structure Table where
  name : String
  widths : List Nat
  source : List Child

def inspect (xs : List Child) : Option Table :=
  (ListOptions.once ChoiceSources.text (values xs 1)).bind fun name =>
  ((values xs 2).mapM FrameRules.uint).bind fun ws =>
    if ws ≠ [] ∧ (values xs 3).isEmpty = false ∧ ∀ w ∈ ws, 1 ≤ w ∧ w ≤ 64 then
      some ⟨name,ws,xs⟩
    else none

def tables : List Tree → Option (List Table)
  | [] => some []
  | .node xs :: rest =>
    (inspect xs).bind fun t => (tables rest).map (List.cons t)
  | _ => none

theorem ordered (ts : List Tree) (rs : List Table) (h : tables ts = some rs) :
    rs.map (fun t => Tree.node t.source) = ts := by
  induction ts generalizing rs with
  | nil =>
    have eq : [] = rs := Option.some.inj h
    subst rs; rfl
  | cons t ts ih =>
    cases t with
    | atom => simp [tables] at h
    | node xs =>
      rw [tables] at h
      obtain ⟨r,hr,h⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨rest,ht,rfl⟩ := (Codebooks.mapped _ _ _).mp h
      unfold inspect at hr
      obtain ⟨_,_,hr⟩ := Option.bind_eq_some_iff.mp hr
      obtain ⟨_,_,hr⟩ := Option.bind_eq_some_iff.mp hr
      split at hr
      · cases hr; simp only [List.map_cons,ih _ ht]
      · contradiction

def tableByName (ts : List Table) (name : String) :=
  if (ts.map Table.name).Nodup then Codebooks.findBy Table.name ts name else none

theorem table_exact (ts : List Table) (name : String) (r : Table) :
    tableByName ts name = some r ↔
    (ts.map Table.name).Nodup ∧ r ∈ ts ∧ r.name = name := by
  unfold tableByName
  split
  · rename_i ok
    rw [Codebooks.search _ _ _ _ ok]
    exact ⟨fun a => ⟨ok,a⟩,fun a => a.2⟩
  · rename_i bad
    exact ⟨by intro h; contradiction,fun h => False.elim (bad h.1)⟩

structure Context where
  graph : Imports.Graph
  packages : Nat → List Nat
  messages : List TextLookup.Decl
  entry : Operands.Site
  keys : List ObjectRows.Key

def internal : Need → Bool
  | .field _ => false
  | _ => true

def entryKey (a : Operands.Site) (n : Nat) (t : Tree) :=
  match analyze a n t with
  | none => false
  | some r => r.needs.all internal

def entryVisible (c : Context) (file : Nat) (r : RowOptions.Row) :=
  match r.target with
  | none => true
  | some (.member _) => false
  | some (.entry s) =>
    (TextLookup.typeName c.graph (ImportRanks.rank c.graph) file c.messages s.toList).isSome

def dispatch (c : Context) (n file : Nat) (restricted : Bool) (ts : List Table)
    (xs : List Child) : Option (ChoiceSources.KindOf × ObjectSets.Table) := do
  let p ← ChoiceSources.read xs
  let name ← p.table
  let t ← tableByName ts name
  let mode ← ChoiceSources.tableMode c.entry n name t.widths p []
  if p.keys.all (entryKey c.entry n) then
    let obj ← ObjectSets.table ⟨.dispatch,restricted,false⟩ c.entry n c.keys t.source
    if obj.source.all (fun r => r.priority.isNone && entryVisible c file r) then some (mode,obj) else none
  else none

inductive Entry where
  | root (d : TextLookup.Decl)
  | dispatch (mode : ChoiceSources.KindOf) (obj : ObjectSets.Table)

def entry (c : Context) (n file : Nat) (restricted : Bool) (ts : List Table) :
    List Tree → List Tree → Option Entry
  | [.atom (.name s)],[] =>
    (TextLookup.typeName c.graph (ImportRanks.rank c.graph) file c.messages s.toList).map .root
  | [],[.node xs] =>
    (dispatch c n file restricted ts xs).map fun p => .dispatch p.1 p.2
  | _,_ => none

structure Profile where
  file : Nat
  options : List Child
  restricted : Option Bool
  sets : List Table
  selected : Entry

def validate (c : Context) (file : Nat) (restricted : Bool) (t : Table) :=
  SetHeaders.admitted (entryVisible c file) restricted t.widths t.source

def extract (c : Context) (n file : Nat) (xs : List Child) :=
  (ListOptions.once ChoiceSources.text (values xs 1)).bind fun version =>
  if version = "RC1" ∧ c.packages file ≠ [] then
    (tables (values xs 4)).bind fun ts =>
    if (ts.map Table.name).Nodup then
      (FrameRules.optional FrameRules.flag (values xs 5)).bind fun limit =>
        if ts.all (validate c file (limit.getD false)) then
          (entry c n file (limit.getD false) ts (values xs 2) (values xs 3)).map
            (Profile.mk file xs limit ts)
        else none
    else none
  else none

theorem identity (c : Context) (n file : Nat) (xs : List Child) (p : Profile)
    (h : extract c n file xs = some p) :
    p.file = file ∧ p.options = xs ∧ c.packages file ≠ [] ∧
    ListOptions.once ChoiceSources.text (values xs 1) = some "RC1" ∧
    (p.sets.map Table.name).Nodup ∧ p.sets.map (fun t => Tree.node t.source) = values xs 4 ∧
    FrameRules.optional FrameRules.flag (values xs 5) = some p.restricted ∧
    entry c n file (p.restricted.getD false) p.sets (values xs 2) (values xs 3) = some p.selected ∧
    ∀ t ∈ p.sets, validate c file (p.restricted.getD false) t = true := by
  unfold extract at h
  obtain ⟨v,hv,h⟩ := Option.bind_eq_some_iff.mp h
  split at h
  · rename_i ok
    obtain ⟨ts,ht,h⟩ := Option.bind_eq_some_iff.mp h
    split at h
    · rename_i distinct
      obtain ⟨b,hb,h⟩ := Option.bind_eq_some_iff.mp h
      split at h
      · rename_i valid
        obtain ⟨y,hy,rfl⟩ := (Codebooks.mapped _ _ _).mp h
        rw [ok.1] at hv
        exact ⟨rfl,rfl,ok.2,hv,distinct,ordered _ _ ht,hb,hy,List.all_eq_true.mp valid⟩
      · contradiction
    · contradiction
  · contradiction

def select (c : Context) (n : Nat) (xs : List OptionTrees.Item) :=
  match xs.filter (fun x => decide (x.key.extensionId = .profile)) with
  | [x] =>
    match x.value.tree with
    | .node cs => extract c n x.file cs
    | _ => none
  | _ => none

def load (c : Context) (root n : Nat) (xs : List OptionTrees.Request) :=
  (OptionTrees.certify c.graph (ImportRanks.rank c.graph) root n xs).bind (select c n)

theorem unique_profile (c : Context) (root n : Nat) (xs : List OptionTrees.Request) (p : Profile)
    (h : load c root n xs = some p) :
    ∃ ys, OptionTrees.Valid c.graph (ImportRanks.rank c.graph) root n xs ys ∧
      ∃ x, ys.filter (fun y => decide (y.key.extensionId = .profile)) = [x] ∧
        x.file = p.file ∧ x.value.tree = .node p.options := by
  unfold load at h
  obtain ⟨ys,hv,h⟩ := Option.bind_eq_some_iff.mp h
  refine ⟨ys,(OptionTrees.certified _ _ _ _ _ _).mp hv,?_⟩
  unfold select at h
  split at h
  · rename_i x hx
    split at h
    · rename_i cs hc
      have hi := identity _ _ _ _ _ h
      exact ⟨x,hx,hi.1.symm,by rw [hi.2.1,hc]⟩
    · contradiction
  · contradiction

theorem profile_controls :
    let c : Context := ⟨Imports.diamond,fun _ => [1],[⟨1,("M".toList,[]),7⟩],Operands.demo,[]⟩
    let v : Child := (1,.atom (.name "RC1"))
    let r : Child := (2,.atom (.name ".M"))
    let f : Child := (5,.atom (.boolean false))
    (extract c 4 4 [v,r]).map Profile.restricted = some none ∧
    (extract c 4 4 [v,r,f]).map Profile.restricted = some (some false) ∧
    (extract c 4 4 [v,r,(3,.node [])]).isSome = false ∧
    (extract c 4 4 [v,(2,.atom (.name "M"))]).isSome = false ∧
    (extract c 4 4 [(1,.atom (.name "RC2")),r]).isSome = false ∧
    (extract {c with packages := fun _ => []} 4 4 [v,r]).isSome = false := by decide

theorem unused_set :
    let c : Context := ⟨Imports.diamond,fun _ => [1],[⟨1,("M".toList,[]),7⟩],Operands.demo,[]⟩
    let v : Child := (1,.atom (.name "RC1"))
    let r : Child := (2,.atom (.name ".M"))
    let x : Child := (3,.node [(1,.atom (.name "X")),(2,.atom (.unsigned 0)),
      (4,.atom (.unsigned 1))])
    let y : Child := (3,.node [(1,.atom (.name "Y")),(2,.atom (.unsigned 0)),
      (4,.atom (.unsigned 2))])
    let t := fun rs => (4,Vocabulary.Tree.node
      ([(1,.atom (.name "set")),(2,.atom (.unsigned 1))] ++ rs))
    (extract c 6 4 [v,r,t [x]]).isSome = true ∧
    (extract c 6 4 [v,r,t [(3,.node [])]]).isSome = false ∧
    (extract c 6 4 [v,r,t [x,x]]).isSome = false ∧
    (extract c 6 4 [v,r,t [x,y]]).isSome = false := by decide

end ProfileOptions
