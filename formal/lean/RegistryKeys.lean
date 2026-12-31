import Codebooks

namespace RegistryKeys
open Catalogue

/- Historical #28 §§12.36–37 BK-P1/RG-P1 only. K normalizes
   delegation and layout IDs. The G extension supplies its independent
   kind prefixes. Check each complete block in ASCII order and retain
   the version, full original row and both readiness states. The
   identity theorem does not assume normalized names are injective. -/
abbrev Word := List Char

inductive Kind where
  | delegation | layout | additional (tag : Word)
  deriving DecidableEq

def ascii (c : Char) :=
  decide (('A' ≤ c ∧ c ≤ 'Z') ∨ ('0' ≤ c ∧ c ≤ '9') ∨ c = '_' ∨ c = '-')

def proper : Word → Bool
  | 'R' :: '-' :: c :: cs => ascii c && cs.all ascii
  | _ => false

def before : Word → Word → Bool
  | [],[] => false
  | [],_ :: _ => true
  | _ :: _,[] => false
  | x :: xs,y :: ys => if x = y then before xs ys else decide (x < y)

structure Rule where
  original : Word
  kind : Kind
  target : Nat
  boundary : Nat
  ready : Bool
  deriving DecidableEq

def symbol (r : Rule) : Word :=
  let suffix := r.original.drop 2
  match r.kind with
  | .delegation => trialName true suffix
  | .layout => trialName false suffix
  | .additional tag => tag ++ '_' :: suffix.map (fun c => if c = '-' then '_' else c)

def additional : Kind → Bool
  | .additional _ => true
  | _ => false

def ordered (rs : List Rule) := rs.Pairwise fun x y => before (symbol x) (symbol y) = true

structure Registry where
  version : Nat
  base : List Rule
  extra : List Rule

def rows (g : Registry) := g.base ++ g.extra

def checked (g : Registry) :=
  (rows g).all (fun r => proper r.original) &&
  g.base.all (fun r => !(additional r.kind)) && g.extra.all (fun r => additional r.kind) &&
  decide (((rows g).map Rule.original).Nodup ∧ ((rows g).map symbol).Nodup ∧
    (g.base.map symbol).Nodup ∧
    (g.base.Pairwise fun x y => before (symbol x) (symbol y) = true) ∧
    (g.extra.Pairwise fun x y => before (symbol x) (symbol y) = true))

theorem distinct (g : Registry) (h : checked g = true) :
    ((rows g).map Rule.original).Nodup ∧ ((rows g).map symbol).Nodup ∧
    (g.base.map symbol).Nodup ∧ ordered g.base ∧ ordered g.extra := by
  simp only [checked,Bool.and_eq_true,decide_eq_true_eq] at h
  exact h.2

theorem injective (g : Registry) (h : checked g = true) (r s : Rule)
    (hr : r ∈ rows g) (hs : s ∈ rows g) (eq : symbol r = symbol s) : r = s :=
  injective_on_rows _ _ _ _ (distinct g h).2.1 hr hs eq

theorem base_stable (g : Registry) (h : checked g = true) (r : Rule) (hr : r ∈ g.base) :
    number symbol (rows g) (symbol r) = number symbol g.base (symbol r) :=
  block_stable _ _ _ _ (distinct g h).2.2.1 (distinct g h).2.1 hr

structure Key where
  version : Nat
  ordinal : Nat
  name : Word
  kind : Kind
  deriving DecidableEq

def encode (g : Registry) (r : Rule) :=
  (number symbol (rows g) (symbol r)).map fun n => Key.mk g.version n (symbol r) r.kind

def resolve (g : Registry) (k : Key) :=
  if checked g then
    (row (rows g) k.ordinal).bind fun r =>
      if k.version = g.version ∧ k.name = symbol r ∧ k.kind = r.kind then some r else none
  else none

theorem roundtrip (g : Registry) (k : Key) (r : Rule) :
    resolve g k = some r ↔ checked g = true ∧ r ∈ rows g ∧ encode g r = some k := by
  constructor
  · intro h
    unfold resolve at h
    split at h
    · rename_i valid
      obtain ⟨s,hs,he⟩ := Option.bind_eq_some_iff.mp h
      split at he
      · rename_i fields
        have eq := Option.some.inj he
        subst s
        have hr : r ∈ rows g := by
          cases hnum : k.ordinal with
          | zero => simp [hnum,row] at hs
          | succ n =>
            rw [hnum] at hs
            exact List.mem_of_getElem? (i := n) hs
        have ordinal := (inverse _ _ _ _ (distinct g valid).2.1 hr).mpr hs
        refine ⟨valid,hr,?_⟩
        rw [encode,ordinal]
        change some (Key.mk g.version k.ordinal (symbol r) r.kind) = some k
        rw [← fields.1,← fields.2.1,← fields.2.2]
      · contradiction
    · contradiction
  · rintro ⟨valid,hr,hk⟩
    obtain ⟨n,hn,rfl⟩ := (Codebooks.mapped _ _ _).mp hk
    have exactRow := (inverse _ _ _ _ (distinct g valid).2.1 hr).mp hn
    simp [resolve,valid,exactRow]

theorem legal_key (g : Registry) (r : Rule) (h : checked g = true) (hr : r ∈ rows g) :
    ∃ k : Key, 0 < k.ordinal ∧ encode g r = some k ∧ resolve g k = some r := by
  obtain ⟨n,hn,_,positive⟩ := number_exists _ _ _ (distinct g h).2.1 hr
  let k : Key := ⟨g.version,n,symbol r,r.kind⟩
  have he : encode g r = some k := by simp [encode,hn,k]
  exact ⟨k,positive,he,(roundtrip _ _ _).mpr ⟨h,hr,he⟩⟩

theorem trial_controls :
    let d : Rule := ⟨"R-DELEGATED-A-B".toList,.delegation,1,8,false⟩
    let l : Rule := ⟨"R-ABC".toList,.layout,2,8,true⟩
    let g : Registry := ⟨8,[d,l],[]⟩
    let k : Key := ⟨8,1,"D_A_B".toList,.delegation⟩
    resolve g k = some d ∧ resolve g {k with version := 7} = none ∧
    resolve g {k with kind := .layout} = none ∧ resolve g {k with ordinal := 2} = none ∧
    resolve g {k with ordinal := 0} = none ∧ checked {g with base := [l,d]} = false ∧
    checked {g with base := [d,{d with original := "R-A_B".toList}]} = false ∧
    proper "R-a".toList = false ∧ proper "R-".toList = false := by decide

end RegistryKeys
