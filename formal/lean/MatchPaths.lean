import Downward
import InstanceReads

namespace MatchPaths
open Names SourceDecl

/- A2-COMMON-003. CHECK MATCH has a distinct downward path grammar.
   A repeated step visits the projection, never an integer index.
   Only declared optional collections can authorize absent-as-empty.
   Parent frame binding and lexical slot traversal remain separate. -/
structure Schema where
  source : Source
  words : TextLookup.Dictionary
  childFrame : Nat → Option Nat
  optionalCollection : Nat → Bool

def parseStep (s : Word) : Word × Bool :=
  match s.reverse with
  | ']' :: '[' :: tail => (tail.reverse,true)
  | _ => (s,false)

def link (s : Schema) (repeated : Bool) (i : Nat) : Option Nat :=
  match repeated,(s.source.field ⟨i⟩).shape with
  | false,.message f => some f.index
  | true,.repeated e => s.childFrame e
  | _,_ => none

def resolve (s : Schema) (f : Nat) (w : Word) :=
  let p := parseStep w
  if nameOK p.1 then
    (Codebooks.findBy Prod.fst s.words p.1).bind fun t =>
      match candidates s.source f t.2 with
      | [i] => (link s p.2 i).map (Prod.mk i)
      | _ => none
  else none

def Step (s : Schema) (f : Nat) (w : Word) (i target : Nat) :=
  let p := parseStep w
  nameOK p.1 = true ∧ ∃ k, (p.1,k) ∈ s.words ∧ candidates s.source f k = [i] ∧
    link s p.2 i = some target

theorem step_exact (s : Schema) (f : Nat) (w : Word) (i target : Nat)
    (hd : (s.words.map Prod.fst).Nodup) :
    resolve s f w = some (i,target) ↔ Step s f w i target := by
  dsimp only [resolve,Step]
  constructor
  · intro h
    split at h
    · rename_i ok
      obtain ⟨⟨x,k⟩,hx,hg⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨hm,he⟩ := (Codebooks.search _ _ _ _ hd).mp hx
      change x = (parseStep w).1 at he
      subst x
      split at hg
      · rename_i a ha
        obtain ⟨t,hl,eq⟩ := (Codebooks.mapped _ _ _).mp hg
        obtain ⟨rfl,rfl⟩ := Prod.mk.inj eq
        exact ⟨ok,k,hm,ha,hl⟩
      · contradiction
    · contradiction
  · rintro ⟨ok,k,hm,hc,hl⟩
    have name : Codebooks.findBy Prod.fst s.words (parseStep w).1 = some ((parseStep w).1,k) :=
      (Codebooks.search _ _ _ _ hd).mpr ⟨hm,rfl⟩
    simp [ok,name,hc,hl]

def edge (s : Schema) (allow : Bool) (w : Word) (i : Nat) : Downward.Edge :=
  ⟨i,(parseStep w).2,allow && s.optionalCollection i⟩

def build (s : Schema) (allow : Bool) (f : Nat) : List Word → Option (List Downward.Edge × Nat)
  | [] => some ([],f)
  | w :: ws =>
    (resolve s f w).bind fun p =>
      (build s allow p.2 ws).map fun tail => (edge s allow w p.1 :: tail.1,tail.2)

inductive Route (s : Schema) (allow : Bool) :
    Nat → List Word → List Downward.Edge → Nat → Prop
  | here {f} : Route s allow f [] [] f
  | next {f w i g ws es target} : Step s f w i g → Route s allow g ws es target →
      Route s allow f (w :: ws) (edge s allow w i :: es) target

theorem path_exact (s : Schema) (allow : Bool) (f : Nat) (ws : List Word)
    (es : List Downward.Edge) (target : Nat) (hd : (s.words.map Prod.fst).Nodup) :
    build s allow f ws = some (es,target) ↔ Route s allow f ws es target := by
  constructor
  · induction ws generalizing f es with
    | nil =>
      intro h
      have he : ([],f) = (es,target) := Option.some.inj h
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj he
      exact .here
    | cons w ws ih =>
      intro h
      rw [build] at h
      obtain ⟨⟨i,g⟩,hp,hr⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨⟨tail,t⟩,ht,eq⟩ := (Codebooks.mapped _ _ _).mp hr
      have same : (edge s allow w i :: tail,t) = (es,target) := eq
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj same
      exact .next ((step_exact _ _ _ _ _ hd).mp hp) (ih _ _ ht)
  · intro h
    induction h with
    | here => rfl
    | next hs _ ih =>
      simp [build,(step_exact _ _ _ _ _ hd).mpr hs,ih]

theorem absent_evidence {s : Schema} {allow : Bool} {f target : Nat} {ws : List Word}
    {es : List Downward.Edge} (h : Route s allow f ws es target)
    (e : Downward.Edge) (he : e ∈ es) (yes : e.absentEmpty = true) :
    allow = true ∧ s.optionalCollection e.field = true := by
  induction h with
  | here => cases he
  | next _ _ ih =>
    rcases List.mem_cons.mp he with eq | hm
    · subst e
      simpa only [edge,Bool.and_eq_true] using yes
    · exact ih hm

def fromText (s : Schema) (allow : Bool) (f : Nat) (w : String) :=
  let p := dots w.toList
  build s allow f (p.1 :: p.2)

theorem downward_controls :
    let s : Schema := ⟨exampleSource,[("item".toList,8),("child".toList,7)],
      fun _ => some 1,fun i => i == 1⟩
    (fromText s true 0 "item[]").isSome = true ∧
    (fromText s true 0 "item").isSome = false ∧
    (fromText s true 0 "item[0]").isSome = false ∧
    (fromText s true 0 "child[]").isSome = false ∧
    (fromText s true 0 "child").isSome = true ∧
    (fromText s true 0 "../child").isSome = false ∧
    (fromText s true 0 "").isSome = false := by decide

end MatchPaths
