import Derivation
import Envelope

namespace UseSites
open Derivation

/- IH-P3, FD-P2 and ES-P3. An exact rule lookup has one version,
   occurrence, direction, role, owner, region and unit. Reusing an
   endpoint with different inputs requires rebuilding the judgment.
   An explicit suppression blocks inheritance at that use only. -/
inductive Source where
  | inheritSize
  | overrideSize (n : Nat)
  | suppress
  deriving DecidableEq

structure Use where
  key : Key
  source : Source
  origin : Expansion.Origin
  deriving DecidableEq

def choose (a : Use) (r : Rule) : Option Nat :=
  match a.source with
  | .suppress => none
  | .overrideSize n => some n
  | .inheritSize => r.fixed

structure Evidence where
  useSite : Use
  owner : Expansion.Origin
  child : Nat
  selection : Nat
  size : Option Nat
  deriving DecidableEq

def select (a : Use) (rules : List Rule) : Option Evidence :=
  match hits rules a.key with
  | [r] => some ⟨a,r.owner,r.child,r.selection,choose a r⟩
  | _ => none

theorem local_only (a : Use) (left right : List Rule) (r : Rule)
    (other : r.key ≠ a.key) :
    select a (left ++ r :: right) = select a (left ++ right) := by
  simp [select,hits,other]

theorem revalidate (a b : Use) (left right : List Rule) (old : Evidence)
    (first : select a left = some old) (change : a ≠ b) :
    select b right ≠ some old := by
  intro next
  have own : ∀ u rs e, select u rs = some e → e.useSite = u := by
    intro u rs e valid
    unfold select at valid
    split at valid
    · obtain rfl := Option.some.inj valid
      rfl
    · contradiction
  exact change ((own _ _ _ first).symm.trans (own _ _ _ next))

theorem suppression (a : Use) (rules : List Rule) (r : Rule)
    (only : hits rules a.key = [r]) (n : Nat) (old : r.fixed = some n) :
    (select {a with source := .suppress} rules).map Evidence.size = some none ∧
    (select {a with source := .inheritSize} rules).map Evidence.size = some (some n) := by
  simp [select,only,choose,old]

def bound (e : Evidence) (p cap : Nat) : Option Nat :=
  e.size.bind fun n => Frames.decodeEnd p 0 0 (scale e.useSite.key.unit) n cap

theorem exact_scope (e : Evidence) (p cap q : Nat) :
    bound e p cap = some q ↔
      ∃ n, e.size = some n ∧ 0 < scale e.useSite.key.unit ∧
        p + n*scale e.useSite.key.unit ≤ cap ∧ q = p + n*scale e.useSite.key.unit := by
  rw [bound,Option.bind_eq_some_iff]
  simp only [exact_window]

theorem shared_unit (e : Evidence) (p cap q : Nat) (n : Nat) (found : e.size = some n)
    (inside : p ≤ q ∧ q ≤ cap) (pos : 0 < scale e.useSite.key.unit) :
    bound e p cap = some q ↔
      Frames.measure 0 (q-p) (scale e.useSite.key.unit) = some n := by
  rw [bound,found,Option.bind_some,exact_window,Frames.measure_exact _ _ _ _ pos]
  omega

end UseSites
