import ChoiceSources

namespace RowOptions
open Expressions Vocabulary FrameRules

/- RC1 ordinary row fields, after structural descriptor checking.
   The raw tree retains source parameters, including omitted flags.
   Target existence and interface resolution belong to the owning
   message or Profile. This layer checks action applicability. -/
inductive Target where
  | member (tag : Nat)
  | entry (name : String)
  deriving DecidableEq

inductive Action where
  | value | empty | skip | deny | unsupported
  deriving DecidableEq

structure Row where
  id : String
  key : List Nat
  otherwiseFlag : Option Bool
  target : Option Target
  frame : Option Parameters
  kind : Option Action
  receive : Option Bool
  limit : Option Nat
  useFirst : Option Bool
  rangePath : Option String
  mask : List Nat
  priority : Option Nat
  checks : List String

def target : List Child → Option (Option Target)
  | [] => some none
  | [(4,.atom (.unsigned n))] => some (some (.member n))
  | [(5,t)] => (ChoiceSources.text t).map fun s => some (.entry s)
  | _ => none

def kind : Tree → Option Action
  | .atom (.code 0) => some .value
  | .atom (.code 1) => some .empty
  | .atom (.code 2) => some .skip
  | .atom (.code 3) => some .deny
  | .atom (.code 4) => some .unsupported
  | _ => none

def frame (a : Operands.Site) (n : Nat) : Tree → Option Parameters
  | .node xs => FrameRules.load a n xs
  | _ => none

def extractWith (boundary : Tree → Option Parameters) (xs : List Child) : Option Row := do
  let id ← ListOptions.once ChoiceSources.text (values xs 1)
  let key ← (values xs 2).mapM uint
  let fallback ← optional flag (values xs 3)
  let selected ← target (xs.filter fun x => decide (x.1 = 4 ∨ x.1 = 5))
  let bound ← optional boundary (values xs 6)
  let action ← optional kind (values xs 7)
  let incoming ← optional flag (values xs 8)
  let cap ← optional uint (values xs 9)
  let first ← optional flag (values xs 10)
  let path ← optional ChoiceSources.text (values xs 11)
  let mask ← (values xs 12).mapM uint
  let priority ← optional uint (values xs 13)
  let checks ← (values xs 14).mapM ChoiceSources.text
  return ⟨id,key,fallback,selected,bound,action,incoming,cap,first,path,mask,priority,checks⟩

def extract (a : Operands.Site) (n : Nat) (xs : List Child) :=
  extractWith (frame a n) xs

inductive Scope where
  | group (members : List Nat) (repeated : Bool)
  | dispatch
  deriving DecidableEq

structure Authority where
  scope : Scope
  restricted : Bool
  retainedKey : Bool

def repeated : Scope → Bool
  | .group _ r => r
  | .dispatch => false

def localGroup : Scope → Bool
  | .group _ _ => true
  | .dispatch => false

def resolves (s : Scope) (t : Option Target) :=
  match s,t with
  | .group members _, some (.member k) => decide (k ∈ members)
  | .dispatch,some (.entry name) => (TextLookup.absolute name.toList).isSome
  | _,_ => false

def policy (r : Row) :=
  r.limit.isSome || r.useFirst.isSome || r.rangePath.isSome || !r.checks.isEmpty

def action (r : Row) := r.kind.getD .value

def valid (a : Authority) (r : Row) :=
  match action r with
  | .value =>
    resolves a.scope r.target &&
    (if policy r then repeated a.scope &&
      (!r.useFirst.getD false || r.limit.isSome) && decide r.checks.Nodup else true)
  | .skip => repeated a.scope && r.frame.isSome && r.target.isNone && !policy r
  | .empty =>
    localGroup a.scope && a.retainedKey && r.target.isNone && r.frame.isNone && !policy r
  | .deny => r.target.isNone && r.frame.isNone && !policy r
  | .unsupported => a.restricted && r.target.isNone && r.frame.isNone && !policy r

theorem value_only (a : Authority) (r : Row) (h : valid a r = true) :
    action r = .value ↔ r.target.isSome = true := by
  cases he : action r with
  | value =>
    simp only [valid,he,Bool.and_eq_true] at h
    have hr := h.1
    cases ht : r.target with
    | none => simp [ht,resolves] at hr
    | some => simp
  | _ =>
    cases ht : r.target <;> simp [valid,he,ht] at h ⊢

theorem empty_guard (a : Authority) (r : Row) (h : valid a r = true)
    (he : action r = .empty) :
    localGroup a.scope = true ∧ a.retainedKey = true ∧ r.target = none ∧
    r.frame = none ∧ policy r = false := by
  simpa [valid,he,and_assoc] using h

theorem skip_frame (a : Authority) (r : Row) (h : valid a r = true)
    (he : action r = .skip) :
    repeated a.scope = true ∧ r.frame.isSome = true ∧ r.target = none ∧ policy r = false := by
  simp only [valid,he,Bool.and_eq_true] at h
  exact ⟨h.1.1.1,h.1.1.2,by simpa using h.1.2,by simpa using h.2⟩

theorem first_limit (a : Authority) (r : Row) (h : valid a r = true)
    (hf : r.useFirst = some true) : repeated a.scope = true ∧ r.limit.isSome = true := by
  have hp : policy r = true := by simp [policy,hf]
  cases he : action r with
  | value =>
    simp only [valid,he,hp,if_true,Bool.and_eq_true] at h
    exact ⟨h.2.1.1,by simpa [hf] using h.2.1.2⟩
  | _ => simp [valid,he,hp] at h

def keyOK (widths : List Nat) (r : Row) :=
  if r.otherwiseFlag.getD false then
    r.key.isEmpty && r.mask.isEmpty && r.priority.isNone
  else (TableKeys.ordinary widths r.key r.mask).isSome

theorem fallback (widths : List Nat) (r : Row)
    (h : keyOK widths r = true) (he : r.otherwiseFlag = some true) :
    r.key = [] ∧ r.mask = [] ∧ r.priority = none := by
  simpa [keyOK,he,and_assoc] using h

def loadRow (a : Authority) (site : Operands.Site) (n : Nat)
    (widths : List Nat) (xs : List Child) :=
  if check (n+1) (.obj .decisionRow) (.node xs) then
    (extract site n xs).bind fun r =>
      if valid a r && keyOK widths r then some r else none
  else none

theorem row_exact (a : Authority) (site : Operands.Site) (n : Nat)
    (widths : List Nat) (xs : List Child) (r : Row) :
    loadRow a site n widths xs = some r ↔
    Typed (n+1) (.obj .decisionRow) (.node xs) ∧ extract site n xs = some r ∧
    valid a r = true ∧ keyOK widths r = true := by
  unfold loadRow
  constructor
  · intro h
    split at h
    · rename_i ok
      obtain ⟨x,hx,he⟩ := Option.bind_eq_some_iff.mp h
      split at he
      · rename_i good
        have eq := Option.some.inj he
        subst x
        rw [Bool.and_eq_true] at good
        exact ⟨(typed_exact _ _ _).mp ok,hx,good⟩
      · contradiction
    · contradiction
  · rintro ⟨ht,he,hv,hk⟩
    simp [(typed_exact _ _ _).mpr ht,he,hv,hk]

theorem row_controls :
    let a : Authority := ⟨.group [1] true,false,true⟩
    let site := Operands.demo
    let id : Child := (1,.atom (.name "x"))
    let key : Child := (2,.atom (.unsigned 0))
    let member : Child := (4,.atom (.unsigned 1))
    let empty : Child := (7,.atom (.code 1))
    let first : Child := (10,.atom (.boolean true))
    (loadRow a site 4 [3] [id,key,member]).isSome = true ∧
    (loadRow a site 4 [3] [id,key,empty]).isSome = true ∧
    (loadRow a site 4 [3] [id,key,member,empty]).isSome = false ∧
    (loadRow {a with retainedKey := false} site 4 [3] [id,key,empty]).isSome = false ∧
    (loadRow a site 4 [3] [id,key,member,first]).isSome = false ∧
    (loadRow a site 4 [3] [id,key,(7,.atom (.code 2))]).isSome = false := by decide

end RowOptions
