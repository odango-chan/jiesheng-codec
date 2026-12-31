import Names
import Imports

namespace TextLookup
open Names Codebooks

/- A2-COMMON-003. Intern the case-sensitive source spelling. Distinct
   uses of the same token can still bind different field occurrences.
   A dictionary is local to the fixed descriptor identity. -/
abbrev Dictionary := List (Word × Nat)

def intern (d : Dictionary) : List Word → Option (List Nat)
  | [] => some []
  | x :: xs => do
    let y ← findBy Prod.fst d x
    let ys ← intern d xs
    return y.2 :: ys

inductive Tokens (d : Dictionary) : List Word → List Nat → Prop
  | nil : Tokens d [] []
  | more {x y xs ys} : (x,y) ∈ d → Tokens d xs ys → Tokens d (x :: xs) (y :: ys)

theorem tokenized (d : Dictionary) (xs : List Word) (ys : List Nat)
    (hd : (d.map Prod.fst).Nodup) : intern d xs = some ys ↔ Tokens d xs ys := by
  constructor
  · induction xs generalizing ys with
    | nil =>
      intro h
      have he : [] = ys := Option.some.inj h
      subst ys
      exact .nil
    | cons x xs ih =>
      intro h
      obtain ⟨⟨s,y⟩,hy,ht⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨hm,he⟩ := (search _ _ _ _ hd).mp hy
      change s = x at he
      subst s
      obtain ⟨tail,hz,eq⟩ := Option.bind_eq_some_iff.mp ht
      have same : y :: tail = ys := Option.some.inj eq
      subst ys
      exact .more hm (ih tail hz)
  · intro h
    induction h with
    | nil => rfl
    | @more x y xs ys hm _ ih =>
      have he : findBy Prod.fst d x = some (x,y) := (search _ _ _ _ hd).mpr ⟨hm,rfl⟩
      simp [intern,he,ih]

theorem names_reflected {d : Dictionary} {xs zs : List Word} {ys : List Nat}
    (hd : (d.map Prod.snd).Nodup) (a : Tokens d xs ys) (b : Tokens d zs ys) : xs = zs := by
  induction a generalizing zs with
  | nil => cases b; rfl
  | @more x y xs ys hm _ ih =>
    cases b with
    | @more z _ _ _ hn ht =>
      have he : (x,y) = (z,y) := Catalogue.injective_on_rows _ _ _ _ hd hm hn rfl
      have hx := (Prod.mk.inj he).1
      exact congr (congrArg List.cons hx) (ih ht)

def pathRead (d : Dictionary) (c : Lexical.Check) (root : Nat)
    (calls : List Nat) (s : Word) :=
  (parse s).bind fun p => (intern d (p.names.1 :: p.names.2)).bind fun ks =>
    Lexical.lookup c root calls p.up ks

theorem read_exact (d : Dictionary) (c : Lexical.Check) (root : Nat)
    (calls : List Nat) (s : Word) (i : Nat) (hd : (d.map Prod.fst).Nodup) :
    pathRead d c root calls s = some i ↔
    ∃ p : Path, (safe p.names = true ∧ render p = s) ∧
    ∃ ks, Tokens d (p.names.1 :: p.names.2) ks ∧
    ∃ fs, Lexical.Chain c.source c.consumer.active root calls fs ∧
    ∃ f, fs[p.up]? = some f ∧ Lexical.Typed c f ks i := by
  simp only [pathRead,Option.bind_eq_some_iff,exact_spelling,tokenized _ _ _ hd,
    Lexical.lookup_exact]

/- Absolute type names have a leading dot, no ancestor prefix, and
   resolve by complete spelling and visibility from this file. -/
structure Decl where
  file : Nat
  qualified : Parts
  identity : Nat
  deriving DecidableEq

def visible (g : Imports.Graph) (rank : Nat → Nat) (f : Nat) (ds : List Decl) :=
  ds.filter fun d => Imports.reaches g (rank f) .visible f d.file

def absolute (s : Word) : Option Parts :=
  match s with
  | '.' :: cs => if safe (dots cs) then some (dots cs) else none
  | _ => none

theorem rooted (s : Word) (p : Parts) :
    absolute s = some p ↔ safe p = true ∧ s = '.' :: join p.1 p.2 := by
  constructor
  · intro h
    cases s with
    | nil => simp [absolute] at h
    | cons c cs =>
      by_cases he : c = '.'
      · subst c
        change (if safe (dots cs) then some (dots cs) else none) = some p at h
        split at h
        · rename_i ok
          have eq := Option.some.inj h
          subst p
          exact ⟨ok,by rw [restore]⟩
        · contradiction
      · simp [absolute,he] at h
  · rintro ⟨ok,rfl⟩
    have good : nameOK p.1 = true ∧ p.2.all nameOK = true := by
      simpa only [safe,Bool.and_eq_true] using ok
    simp [absolute,split_names _ _ good.1 good.2,ok]

def typeName (g : Imports.Graph) (rank : Nat → Nat) (f : Nat) (ds : List Decl) (s : Word) :=
  let available := visible g rank f ds
  if (available.map Decl.qualified).Nodup then
    (absolute s).bind (findBy Decl.qualified available)
  else none

theorem type_exact {g : Imports.Graph} {rank : Nat → Nat} {f : Nat}
    (hv : Imports.verified g rank = true) (hf : f ∈ g.files)
    (ds : List Decl) (s : Word) (d : Decl) :
    typeName g rank f ds s = some d ↔
    ((visible g rank f ds).map Decl.qualified).Nodup ∧ d ∈ ds ∧
    Imports.Route g .visible f d.file ∧ safe d.qualified = true ∧
    s = '.' :: join d.qualified.1 d.qualified.2 := by
  dsimp only [typeName]
  split
  · rename_i hd
    simp only [Option.bind_eq_some_iff,rooted,search _ _ _ _ hd,hd,true_and]
    have hm : d ∈ visible g rank f ds ↔ d ∈ ds ∧ Imports.Route g .visible f d.file := by
      simp only [visible,List.mem_filter,Imports.route_exact hv .visible hf]
    constructor
    · rintro ⟨p,hp,hvis,rfl⟩
      exact ⟨(hm.mp hvis).1,(hm.mp hvis).2,hp⟩
    · rintro ⟨hmem,hroute,ok⟩
      exact ⟨_,ok,hm.mpr ⟨hmem,hroute⟩,rfl⟩
  · rename_i bad
    simp [bad]

theorem reference_controls :
    let d : Dictionary := [("child".toList,7),("value".toList,9)]
    let c := Lexical.demo (.value 3)
    let t : Decl := ⟨1,("M".toList,[]),1⟩
    pathRead d c 0 [0] "value".toList = some 2 ∧
    pathRead d c 0 [0] "Value".toList = none ∧
    pathRead d c 0 [0] "../value".toList = none ∧
    typeName Imports.diamond id 4 [t] ".M".toList = some t ∧
    typeName Imports.diamond id 4 [t] "M".toList = none ∧
    typeName Imports.diamond id 4 [t,t] ".M".toList = none ∧
    typeName Imports.diamond id 4 [{t with file := 0}] ".M".toList = none := by decide

end TextLookup
