import Counted
import Occurrences
import Catalogue

namespace Mapped
open Counted Occurrences

/- §§4.4.3, 4.7.2. Each operation receives its own finite mapping
   at one case and one site. A decode key is the observed code.
   An encode key is the selected logical and physical count pair.
   Only a selected list with completed occurrences is in scope. -/
structure Row where
  code : Nat
  logical : Nat
  physical : Nat
  deriving DecidableEq

structure Constraints where
  width : Nat
  logical : Interval
  physical : Interval
  projected : Interval

def valid (d : Constraints) (r : Row) : Bool :=
  decide (r.code < 2^d.width) && within d.logical r.logical && within d.physical r.physical

variable {K V : Type}

def resolve [DecidableEq K] (key : Row → K) (rows : List Row) (k : K) : Option Row :=
  (Catalogue.number key rows k).bind (Catalogue.row rows)

theorem resolve_iff [DecidableEq K] (key : Row → K) (rows : List Row)
    (unique : (rows.map key).Nodup) (k : K) (r : Row) :
    resolve key rows k = some r ↔ r ∈ rows ∧ key r = k := by
  constructor
  · intro h
    cases e : Catalogue.number key rows k with
    | none => simp [resolve,e] at h
    | some n =>
      obtain ⟨x,hx,hk⟩ := (Catalogue.number_exact key rows k n unique).mp e
      simp only [resolve,e,Option.bind_some,hx,Option.some.injEq] at h
      subst r
      cases n with
      | zero => simp [Catalogue.row] at hx
      | succ n =>
        have atIndex : rows[n]? = some x := hx
        exact ⟨List.mem_of_getElem? atIndex,hk⟩
  · rintro ⟨hm,rfl⟩
    obtain ⟨n,hn,hr,_⟩ := Catalogue.number_exists key rows r unique hm
    simp [resolve,hn,hr]

def outgoingKey (r : Row) := (r.logical,r.physical)

def send (d : Constraints) (rows : List Row) (logical : Nat) (items : List V)
    (claim : Option Nat) : Option Nat :=
  (resolve outgoingKey rows (logical,items.length)).bind fun r =>
    if valid d r ∧ within d.projected items.length ∧ (claim = none ∨ claim = some r.code)
    then some r.code else none

theorem sender (d : Constraints) (rows : List Row) (logical : Nat) (items : List V)
    (claim : Option Nat) (code : Nat) (hd : (rows.map outgoingKey).Nodup) :
    send d rows logical items claim = some code ↔
      ∃ r ∈ rows, r.logical = logical ∧ r.physical = items.length ∧
        valid d r = true ∧ within d.projected items.length = true ∧
        (claim = none ∨ claim = some code) ∧ r.code = code := by
  constructor
  · intro ok
    cases h : resolve outgoingKey rows (logical,items.length) with
    | none => simp [send,h] at ok
    | some r =>
      obtain ⟨hm,he⟩ := (resolve_iff _ _ hd _ _).mp h
      have hk := Prod.mk.inj he
      simp only [send,h,Option.bind_some] at ok
      split at ok
      · rename_i g
        have hc := Option.some.inj ok
        subst code
        exact ⟨r,hm,hk.1,hk.2,g.1,g.2.1,g.2.2,rfl⟩
      · contradiction
  · rintro ⟨r,hm,hl,hp,hv,hs,hc,rfl⟩
    have h := (resolve_iff outgoingKey rows hd (logical,items.length) r).mpr
      ⟨hm,by simp [outgoingKey,hl,hp]⟩
    simp [send,h,hv,hs,hc]

def contiguous : Nat → List (Item V) → Bool
  | _, [] => true
  | p, x :: xs => decide (p = x.start ∧ x.start ≤ x.stop) && contiguous x.stop xs

def receive (d : Constraints) (rows : List Row) (code logical cap suffix a start : Nat)
    (items : List (Item V)) : Option Nat :=
  (resolve Row.code rows code).bind fun r =>
    if valid d r = true ∧ r.logical = logical ∧ contiguous start items = true then
      (walk cap suffix a start r.physical (items.map (fun x => x.stop - x.start))).bind fun q =>
        if within d.projected (kept items).length then some q else none
    else none

theorem receiver (d : Constraints) (rows : List Row) (code logical cap suffix a start q : Nat)
    (items : List (Item V)) (hd : (rows.map Row.code).Nodup)
    (ok : receive d rows code logical cap suffix a start items = some q) :
    ∃ r ∈ rows, r.code = code ∧ r.logical = logical ∧ valid d r = true ∧
      contiguous start items = true ∧
      r.physical = (kept items).length + (excluded items).length ∧
      within d.projected (kept items).length = true ∧
      q = start + (items.map (fun x => x.stop - x.start)).sum ∧ q + suffix ≤ cap := by
  cases h : resolve Row.code rows code with
  | none => simp [receive,h] at ok
  | some r =>
    obtain ⟨hm,he⟩ := (resolve_iff _ _ hd _ _).mp h
    simp only [receive,h,Option.bind_some] at ok
    split at ok
    · rename_i hv
      cases k : walk cap suffix a start r.physical (items.map (fun x => x.stop - x.start)) with
      | none => simp [k] at ok
      | some z =>
        simp only [k,Option.bind_some] at ok
        split at ok
        · rename_i hs
          have e := Option.some.inj ok
          subst q
          obtain ⟨hn,_,hc,hq⟩ := (walk_exact _ _ _ _ _ _ _).mp k
          rw [List.length_map] at hn
          exact ⟨r,hm,he,hv.2.1,hv.1,hv.2.2,hn.symm.trans (physical_count items),hs,hq,by omega⟩
        · contradiction
    · contradiction

theorem mapped_controls :
    let d : Constraints := ⟨2,⟨0,7⟩,⟨0,3⟩,⟨1,1⟩⟩
    let rows : List Row := [⟨3,5,2⟩]
    let items : List (Item Nat) :=
      [⟨some 0,none,8,16,.keep 7⟩,⟨some 0,none,16,24,.skip 1 2⟩]
    receive d rows 3 5 32 8 8 8 items = some 24 ∧
    receive d rows 3 3 32 8 8 8 items = none ∧
    receive d rows 3 5 31 8 8 8 items = none ∧
    send d rows 5 [7] none = none := by decide

end Mapped
