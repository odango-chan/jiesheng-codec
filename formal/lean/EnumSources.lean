import NativeFields

namespace EnumSources
open Types Vocabulary OptionTrees OptionGroups

/- A2-COMMON-001/002. PB numbers are independent of the explicitly
   assigned WIRE_VALUE. An omitted zero and an assigned zero differ.
   Member owner IDs are resolved in the descriptor closure. -/
structure Decl where
  owner : Nat
  members : List (Nat × Int)

structure Source where
  identity : Nat
  header : List Tree
  values : List (Int × List Tree)

def atOwner (ys : List Item) (id : Nat) (e : Extension) :=
  NativeFields.group e (ys.filter fun y => decide (y.key.owner = id))

def fields (d : Decl) (ys : List Item) : Source :=
  ⟨d.owner,atOwner ys d.owner .enumerated,
    d.members.map fun p => (p.2,atOwner ys p.1 .wireValue)⟩

def assignedValue (i : Int) (ts : List Tree) (tail : Option (List (Int × Nat))) :=
  match ts with
  | [.atom (.unsigned v)] => tail.map (List.cons (i,v))
  | _ => none

def assign : List (Int × List Tree) → Option (List (Int × Nat))
  | [] => some []
  | (i,ts) :: rest => assignedValue i ts (assign rest)

def value (p : Int × Nat) : Int × List Tree := (p.1,[.atom (.unsigned p.2)])

theorem assigned (xs : List (Int × List Tree)) (ys : List (Int × Nat)) :
    assign xs = some ys ↔ ys.map value = xs := by
  constructor
  · induction xs generalizing ys with
    | nil =>
      intro h
      have e : [] = ys := Option.some.inj h
      subst ys; rfl
    | cons x xs ih =>
      intro h
      obtain ⟨i,ts⟩ := x
      rw [assign] at h
      unfold assignedValue at h
      split at h
      · rename_i v he
        subst ts
        obtain ⟨tail,ht,rfl⟩ := (Codebooks.mapped _ _ _).mp h
        rw [List.map_cons,ih _ ht]
        rfl
      · contradiction
  · rintro rfl
    induction ys with
    | nil => rfl
    | cons p ps ih =>
      rw [List.map_cons,value,assign,assignedValue]
      rw [ih]
      rfl

def author (t : EnumTable) : Source :=
  ⟨t.identity,[.node [(1,.atom (.boolean t.rejectUnknown))]],t.rows.map value⟩

def read (w : Nat) (x : Source) : Option EnumTable :=
  match x.header with
  | [.node [(1,.atom (.boolean b))]] =>
    (assign x.values).bind fun rows =>
      let t : EnumTable := ⟨x.identity,b,rows⟩
      if legal (.enumeration t w) then some t else none
  | _ => none

theorem exact_enum (w : Nat) (x : Source) (t : EnumTable) :
    read w x = some t ↔ legal (.enumeration t w) = true ∧ author t = x := by
  constructor
  · intro h
    unfold read at h
    split at h
    · rename_i b he
      obtain ⟨rows,hr,h⟩ := Option.bind_eq_some_iff.mp h
      dsimp only at h
      split at h
      · rename_i good
        have eq := Option.some.inj h
        subst t
        exact ⟨good,by simp [author,(assigned _ _).mp hr,← he]⟩
      · contradiction
    · contradiction
  · rintro ⟨h,rfl⟩
    have a := (assigned (t.rows.map value) t.rows).mpr rfl
    simp [author,read,a,h]

def extract (d : Decl) (ys : List Item) (w : Nat) :=
  if (d.members.map Prod.fst).Nodup then read w (fields d ys) else none

theorem numbers (d : Decl) (ys : List Item) (w : Nat) (t : EnumTable)
    (h : extract d ys w = some t) :
    t.identity = d.owner ∧ t.rows.map Prod.fst = d.members.map Prod.snd ∧
    (d.members.map Prod.fst).Nodup ∧ legal (.enumeration t w) = true := by
  unfold extract at h
  split at h
  · rename_i ok
    obtain ⟨legalUse,eq⟩ := (exact_enum _ _ _).mp h
    have hv := congrArg Source.values eq
    have cols := congrArg (List.map Prod.fst) hv
    exact ⟨congrArg Source.identity eq,by simpa [author,fields,Function.comp_def,value] using cols,
      ok,legalUse⟩
  · contradiction

theorem enum_controls :
    let x : EnumTable := ⟨8,true,[(0,5),(1,0)]⟩
    read 3 (author x) = some x ∧
    read 2 (author x) = none ∧
    read 3 {author x with values := [(0,[.atom (.unsigned 5)]),(1,[])]} = none ∧
    read 3 (author {x with rejectUnknown := false}) = none ∧
    read 3 (author {x with rows := [(0,1),(1,1)]}) = none ∧
    read 3 (author {x with rows := [(1,0),(1,5)]}) = none := by decide

end EnumSources
