import Associations
import Codebooks
import Ranges

namespace Objects
open Associations Expansion Codebooks Ranges

/- Historical #28 OC-P2 and UB-P3 in one resolved group, scope,
   version and direction. This is the unique known-key subset.
   Unknown keys have no row here. Complements and skip admission are
   separate checks. Scope, slice and producer are part of Read. -/
inductive Action where
  | decode (typeId : Nat)
  | reject (reason : Nat)
  | retain (cap : Nat)
  | skip (extent : Nat)
  deriving DecidableEq

structure Payload where
  tests : List Predicate
  bound : Option Nat
  quota : Option Nat
  raw : Option Bool
  action : Action
  origin : Origin
  deriving DecidableEq

abbrev Live := Row Payload

structure Legacy where
  row : Live
  kind : Option Nat
  deriving DecidableEq

def recoverCode (key : Read) (tests : List Predicate) : Option Nat :=
  match tests.filter (fun p => decide (p.operand = key)) with
  | [⟨_,[v],_⟩] => some v
  | _ => none

theorem code_exact (key : Read) (tests : List Predicate) (v : Nat) :
    recoverCode key tests = some v ↔
    ∃ s, tests.filter (fun p => decide (p.operand = key)) = [⟨key,[v],s⟩] := by
  unfold recoverCode
  generalize he : tests.filter (fun p => decide (p.operand = key)) = ps
  cases ps with
  | nil => simp
  | cons p ps =>
    have hm : p ∈ tests.filter (fun q => decide (q.operand = key)) := by
      rw [he]; exact List.mem_cons_self
    have hk := of_decide_eq_true (List.mem_filter.mp hm).2
    obtain ⟨x,vs,s⟩ := p
    change x = key at hk
    subst x
    cases ps with
    | cons => simp
    | nil =>
      cases vs with
      | nil => simp
      | cons u us => cases us <;> simp

/- Keep the whole guard, including predicates on other operands.
   A candidate key is an index, never a replacement for all tests. -/
def instantiate (key : Read) (tag : Nat) (p : Payload) :=
  (recoverCode key p.tests).map fun k => (⟨tag,k,p⟩ : Live)

theorem preserved (key : Read) (tag : Nat) (p : Payload) (x : Live)
    (facts : Read → Datum Nat) (h : instantiate key tag p = some x) :
    x.tag = tag ∧ x.payload = p ∧
    evaluate (specialize facts) x.payload.tests = evaluate (lookup facts) p.tests ∧
    ∃ s, p.tests.filter (fun q => decide (q.operand = key)) = [⟨key,[x.code],s⟩] := by
  obtain ⟨k,hk,rfl⟩ := (mapped _ _ _).mp h
  exact ⟨rfl,rfl,all_predicates _ _,(code_exact key p.tests k).mp hk⟩

theorem enum_code (t : Types.EnumTable) (w : Nat)
    (ok : Types.legal (.enumeration t w) = true) (p q : Int) (k j : Nat)
    (hp : enc t p = some k) (hq : enc t q = some j) :
    p = q ↔ k = j := by
  constructor
  · intro h; subst p
    exact Option.some.inj (hp.symm.trans hq)
  · intro h; subst k
    have a := table_exact t w p j ok
    have b := table_exact t w q j ok
    exact Option.some.inj (((a.2.1.mpr (a.1.mp hp)).symm).trans (b.2.1.mpr (b.1.mp hq)))

def choose (xs : List Live) (k : Nat) (facts : Read → Datum Nat) :=
  (findBy Row.code xs k).map fun x => (x,evaluate (specialize facts) x.payload.tests)

theorem picked (xs : List Live) (k : Nat) (facts : Read → Datum Nat)
    (x : Live) (b : Datum Bool) (hd : (xs.map Row.code).Nodup) :
    choose xs k facts = some (x,b) ↔
    x ∈ xs ∧ x.code = k ∧ evaluate (lookup facts) x.payload.tests = b := by
  rw [choose,mapped]
  constructor
  · rintro ⟨y,hy,he⟩
    obtain ⟨rfl,rfl⟩ := Prod.mk.inj he
    obtain ⟨hm,hk⟩ := (search _ _ _ _ hd).mp hy
    exact ⟨hm,hk,(all_predicates _ _).symm⟩
  · rintro ⟨hm,hk,rfl⟩
    exact ⟨x,(search _ _ _ _ hd).mpr ⟨hm,hk⟩,congrArg (Prod.mk x) (all_predicates _ _)⟩

theorem known_partition (xs : List Live) (known : List Nat)
    (hd : (xs.map Row.code).Nodup) (coverage : (xs.map Row.code).Perm known) (k : Nat) :
    k ∈ known ↔ ∃ x, x ∈ xs ∧ x.code = k ∧
      ∀ y ∈ xs, y.code = k → y = x := by
  rw [← coverage.mem_iff,List.mem_map]
  constructor
  · rintro ⟨x,hx,rfl⟩
    refine ⟨x,hx,rfl,?_⟩
    intro y hy he
    exact Catalogue.injective_on_rows _ _ y x hd hy hx he
  · rintro ⟨x,hx,hk,_⟩
    exact ⟨x,hx,hk⟩

theorem erase_reorder (old : List Legacy) (newRows : List Live)
    (k : Nat) (facts : Read → Datum Nat)
    (hd : ((old.map Legacy.row).map Row.code).Nodup)
    (hp : (old.map Legacy.row).Perm newRows) :
    choose (old.map Legacy.row) k facts = choose newRows k facts := by
  unfold choose
  rw [reordered _ _ _ _ hd hp]

/- Export joins a separate side table on the resolved group-local
   member. A missing kind can deny this export only. -/
def restoreKind (mandatory : Bool) (kinds : Nat → Option Nat) (x : Live) :=
  if mandatory = true ∧ kinds x.tag = none then none else some (Legacy.mk x (kinds x.tag))

theorem export_exact (mandatory : Bool) (kinds : Nat → Option Nat) (old : Legacy)
    (hk : kinds old.row.tag = old.kind) :
    restoreKind mandatory kinds old.row = some old ↔ mandatory = false ∨ old.kind ≠ none := by
  obtain ⟨x,k⟩ := old
  change kinds x.tag = k at hk
  cases mandatory <;> cases k <;> simp [restoreKind,hk]

theorem object_controls :
    let p : Predicate := ⟨source,[0],⟨1,[2]⟩⟩
    let a : Payload := ⟨[p],some 0,none,some false,.reject 2,⟨1,[4]⟩⟩
    let x : Live := ⟨7,0,a⟩
    instantiate source 7 a = some x ∧
    recoverCode source [p,p] = none ∧
    recoverCode {source with direction := true} [p] = none ∧
    choose [x] 0 (fun _ => .pending) = some (x,.pending) ∧
    choose [x] 1 (fun _ => .known 0) = none ∧
    restoreKind true (fun _ => none) x = none ∧
    restoreKind true (fun _ => some 0) x = some ⟨x,some 0⟩ := by decide

end Objects
