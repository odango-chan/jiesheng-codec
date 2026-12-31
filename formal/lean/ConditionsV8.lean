import Associations
import Codebooks

namespace ConditionsV8
open Expansion

/- A2-COMMON-004. The closure fixes one MODULE registry. Owner and
   member are interned absolute descriptor identities. Both directions
   keep the full ordered expression and its own source. An applicability
   note survives normalization but never authorizes a wire read. -/
structure Target where
  owner : Nat
  member : Nat
  deriving DecidableEq

inductive Direction where
  | both | send | receive
  deriving DecidableEq

inductive Content where
  | note (citation : Origin)
  | executable (tests : List Associations.Predicate)
  deriving DecidableEq

structure Row where
  target : Target
  direction : Option Direction
  rule : Nat
  source : Origin
  body : Content
  deriving DecidableEq

structure Registry where
  version : Nat
  moduleSource : Origin
  rows : List Row
  deriving DecidableEq

def includes (send : Bool) : Option Direction → Bool
  | some .both => true
  | some .send => send
  | some .receive => !send
  | none => false

def applicable (xs : List Row) (send : Bool) :=
  xs.filter fun r => includes send r.direction

def unique : List Row → Option (Option Row)
  | [] => some none
  | [r] => some (some r)
  | _ => none

theorem unique_exact (xs : List Row) (r : Option Row) :
    unique xs = some r ↔ xs = r.toList := by
  cases xs with
  | nil => cases r <;> simp [unique]
  | cons x xs => cases xs <;> cases r <;> simp [unique]

def authority (xs : List Row) : Option Nat := xs.head?.map Row.rule

def matching (xs : List Row) (id : Option Nat) :=
  (id.isNone || decide (id = authority xs)) &&
  xs.all fun r => r.direction.isSome && decide (some r.rule = authority xs)

structure Pair where
  tx : Option Row
  rx : Option Row
  deriving DecidableEq

def rowsAt (g : Registry) (t : Target) :=
  g.rows.filter fun r => decide (r.target = t)

def bind (g : Registry) (t : Target) (id : Option Nat) :=
  let xs := rowsAt g t
  if decide (g.version = 8) && matching xs id then
    (unique (applicable xs true)).bind fun tx =>
    (unique (applicable xs false)).map (Pair.mk tx)
  else none

def Valid (g : Registry) (t : Target) (id : Option Nat) (p : Pair) :=
  let xs := rowsAt g t
  g.version = 8 ∧ (id = none ∨ id = authority xs) ∧
  (∀ r ∈ xs, r.direction.isSome = true ∧ some r.rule = authority xs) ∧
  applicable xs true = p.tx.toList ∧ applicable xs false = p.rx.toList

theorem exact_binding (g : Registry) (t : Target) (id : Option Nat) (p : Pair) :
    bind g t id = some p ↔ Valid g t id p := by
  have hm (xs : List Row) : matching xs id = true ↔
      (id = none ∨ id = authority xs) ∧
      ∀ r ∈ xs, r.direction.isSome = true ∧ some r.rule = authority xs := by
    simp [matching,List.all_eq_true]
  unfold bind
  dsimp only
  constructor
  · intro h
    split at h
    · rename_i ok
      simp only [Bool.and_eq_true,decide_eq_true_eq,hm] at ok
      obtain ⟨a,ha,h⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨b,hb,rfl⟩ := (Codebooks.mapped _ _ _).mp h
      exact ⟨ok.1,ok.2.1,ok.2.2,(unique_exact _ _).mp ha,(unique_exact _ _).mp hb⟩
    · contradiction
  · rintro ⟨ver,agrees,scope,tx,rx⟩
    have matchID := (hm (rowsAt g t)).mpr ⟨agrees,scope⟩
    have a := (unique_exact _ _).mpr tx
    have b := (unique_exact _ _).mpr rx
    simp [ver,matchID,a,b]

def select (send : Bool) (p : Pair) := if send then p.tx else p.rx

theorem directional {g : Registry} {t : Target} {id : Option Nat} {p : Pair}
    (h : bind g t id = some p) (send : Bool) (r : Row) :
    select send p = some r ↔
    r ∈ g.rows ∧ r.target = t ∧ includes send r.direction = true := by
  obtain ⟨_,_,_,tx,rx⟩ := (exact_binding _ _ _ _).mp h
  have eq : applicable (rowsAt g t) send = (select send p).toList := by
    cases send
    · exact rx
    · exact tx
  have sides : r ∈ applicable (rowsAt g t) send ↔
      r ∈ g.rows ∧ r.target = t ∧ includes send r.direction = true := by
    simp [applicable,rowsAt,and_comm]
  rw [← sides,eq]
  cases select send p <;> simp [eq_comm]

theorem one_rule {g : Registry} {t : Target} {id : Option Nat} {p : Pair}
    (h : bind g t id = some p) {a b : Row} (tx : p.tx = some a) (rx : p.rx = some b) :
    a.rule = b.rule := by
  obtain ⟨_,_,ids,_,_⟩ := (exact_binding _ _ _ _).mp h
  have member (r : Row) (send : Bool) (picked : select send p = some r) :
      r ∈ rowsAt g t := by
    obtain ⟨found,owner,_⟩ := (directional h send r).mp picked
    exact List.mem_filter.mpr ⟨found,decide_eq_true owner⟩
  exact Option.some.inj ((ids a (member a true tx)).2.trans (ids b (member b false rx)).2.symm)

def wire (send : Bool) (p : Pair) :=
  (select send p).bind fun r =>
    match r.body with
    | .note _ => none
    | .executable tests => some tests

theorem metadata {g : Registry} {t : Target} {id : Option Nat} {p : Pair}
    (h : bind g t id = some p) (send : Bool) (r : Row)
    (m : r ∈ g.rows) (owner : r.target = t) (runs : includes send r.direction = true)
    (source : Origin) (note : r.body = .note source) : wire send p = none := by
  have picked := (directional h send r).mpr ⟨m,owner,runs⟩
  simp [wire,picked,note]

theorem controls :
    let t : Target := ⟨7,2⟩
    let s : Origin := ⟨1,[2]⟩
    let r : Row := ⟨t,some .both,0,s,.note s⟩
    let a := {r with direction := some .send}
    let b := {r with direction := some .receive, body := .executable []}
    let run := fun xs => bind ⟨8,s,xs⟩ t none
    run [] = some ⟨none,none⟩ ∧
    run [a,b] = some ⟨some a,some b⟩ ∧
    run [r,a] = none ∧ run [r,b] = none ∧ run [a,a] = none ∧
    run [{a with direction := none}] = none ∧
    run [a,{b with rule := 1}] = none ∧
    bind ⟨8,s,[r]⟩ t (some 1) = none ∧
    bind ⟨7,s,[r]⟩ t none = none ∧
    bind ⟨8,s,[r]⟩ ⟨8,2⟩ (some 0) = none ∧
    bind ⟨8,s,[r]⟩ t (some 0) = some ⟨some r,some r⟩ := by decide

end ConditionsV8
