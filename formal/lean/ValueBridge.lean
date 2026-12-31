import Envelope
import Counted

namespace ValueBridge
open Emission Octets ScalarOrder

/- §4.4.1. Fix an admitted adapter and one indexed occurrence.
   Checked always carries independent presence evidence. A closed
   input has no readback key. Zero in an admitted implicit slot
   represents omission. This layer begins after type validation. -/
inductive Slot where
  | checked (assignment : Option Nat)
  | shared (getter : Unit → Nat)
  | closed (extra : Option Nat)
  | implicitZero (getter : Nat)

inductive Fault where
  | shape | inactive | count | length | value | write
  deriving DecidableEq

def project : Slot → Except Fault (Option Nat)
  | .checked x => .ok x
  | .shared _ | .closed none | .implicitZero 0 => .ok none
  | .implicitZero (n+1) => .ok (some (n+1))
  | .closed (some _) => .error .shape

def agree (kind : Fault) (claim : Option Nat) : Except Fault (Option Nat) →
    Except Fault (Option Nat)
  | .error d => .error d
  | .ok none => if claim.isSome then .error .inactive else .ok none
  | .ok (some n) =>
    if claim = none ∨ claim = some n then .ok (some n) else .error kind

theorem active (d : Fault) (x : Option Nat) (m n : Nat) :
    agree d x (.ok (some m)) = .ok (some n) ↔
      m = n ∧ (x = none ∨ x = some m) := by
  rw [agree]
  by_cases right : x = none ∨ x = some m <;> simp [right]

theorem inactive (d : Fault) (x : Option Nat) :
    agree d x (.ok none) = .ok none ↔ x = none := by
  cases x <;> simp [agree]

theorem no_history (k : Fault) (m : Nat) :
    agree k none (.ok (some m)) = agree k (some m) (.ok (some m)) ∧
    (none : Option Nat) ≠ some m := by simp [agree]

theorem unobservable (implementation : Nat → Bool) :
    ¬ (implementation ((none : Option Nat).getD 0) = true ∧
       implementation ((some 0).getD 0) = false) := by
  rintro ⟨a,b⟩
  have h : true = false := a.symm.trans b
  contradiction

/- The measured subtree contains the active count field and the
   actual physical items. Count is either the cardinality or a
   case-bound code whose admitted physical cardinality must match.
   A general non-identity table is handled by MappedRun.send. -/
inductive Count where
  | identity
  | fixed (occurrences code : Nat)

def derive (rule : Count) (xs : List Plan) : Option Nat :=
  match rule with
  | .identity => some xs.length
  | .fixed k n => if xs.length = k then some n else none

def CountSpec (xs : List Plan) (n : Nat) : Count → Prop
  | .identity => n = xs.length
  | .fixed k code => xs.length = k ∧ n = code

theorem independent (rule : Count) (xs : List Plan) (n : Nat) :
    derive rule xs = some n ↔ CountSpec xs n rule := by
  cases rule with
  | identity => simp [derive,CountSpec,eq_comm]
  | fixed k code =>
    by_cases h : xs.length = k <;> simp [derive,CountSpec,h,eq_comm]

structure Site where
  outer : Envelope.Site
  order : Order
  width : Nat
  count : Count

def body (a : Site) (xs : List Plan) (n : Nat) : Plan :=
  .seq (.word a.order a.width n) (items xs)

def checkCount (a : Site) (xs : List Plan) (hint : Option Nat) : Option Nat :=
  (derive a.count xs).bind fun n =>
    if n < 2^a.width ∧ (hint = none ∨ hint = some n) then some n else none

theorem count_exact (a : Site) (xs : List Plan) (hint : Option Nat) (n : Nat) :
    checkCount a xs hint = some n ↔
      CountSpec xs n a.count ∧ n < 2^a.width ∧ (hint = none ∨ hint = some n) := by
  constructor
  · intro h
    obtain ⟨m,ready,test⟩ := Option.bind_eq_some_iff.mp h
    split at test
    · rename_i paid
      obtain rfl := Option.some.inj test
      exact ⟨(independent _ _ _).mp ready,paid⟩
    · contradiction
  · rintro ⟨c,ok⟩
    exact Option.bind_eq_some_iff.mpr ⟨n,(independent _ _ _).mpr c,if_pos ok⟩

def send (a : Site) (bs : Bytes) (p cap : Nat) (xs : List Plan)
    (countHint lengthHint : Option Nat) : Except Fault (Bytes × Nat) :=
  match checkCount a xs countHint with
  | none => .error .count
  | some n =>
    match Envelope.measure a.outer p cap (body a xs n) lengthHint with
    | none => .error .length
    | some len =>
      if len < 2^a.outer.width then
        let payload := body a xs n
        match emit (p+a.outer.width+(widths payload).sum)
            (.seq (.word a.outer.order a.outer.width len) payload) bs p with
        | none => .error .write
        | some z => .ok z
      else .error .length

theorem count_first (a : Site) (bs : Bytes) (p cap : Nat) (xs : List Plan)
    (countHint lengthHint : Option Nat) (bad : checkCount a xs countHint = none) :
    send a bs p cap xs countHint lengthHint = .error .count := by simp [send,bad]

theorem accepted (a : Site) (bs out : Bytes) (p cap q : Nat) (xs : List Plan)
    (ch lh : Option Nat) (hu : 0 < a.outer.scale) :
    send a bs p cap xs ch lh = .ok (out,q) ↔
      ∃ n, CountSpec xs n a.count ∧ n < 2^a.width ∧ (ch = none ∨ ch = some n) ∧
        Envelope.Enc a.outer p cap (body a xs n) lh bs out q := by
  constructor
  · intro ok
    unfold send at ok
    split at ok
    · contradiction
    · rename_i n hc
      obtain ⟨ct,fit,ag⟩ := (count_exact _ _ _ _).mp hc
      split at ok
      · contradiction
      · rename_i len hl
        split at ok
        · dsimp only at ok
          split at ok
          · contradiction
          · rename_i z hw
            obtain rfl := Except.ok.inj ok
            refine ⟨n,ct,fit,ag,(Envelope.write_exact _ _ _ _ _ _ _ _ hu).mp ?_⟩
            exact Option.bind_eq_some_iff.mpr ⟨len,hl,hw⟩
        · contradiction
  · rintro ⟨n,ct,fit,ag,enc⟩
    have hc := (count_exact _ _ _ _).mpr ⟨ct,fit,ag⟩
    have hw := (Envelope.write_exact _ _ _ _ _ _ _ _ hu).mpr enc
    obtain ⟨len,h,write⟩ := Option.bind_eq_some_iff.mp hw
    have valid := (measured ((faithful _ _ _ _ _ _).mp write)).1
    have hl : len < 2^a.outer.width := valid.1.2
    simp only [send,hc,h,if_pos hl]
    rw [write]

theorem span {a : Site} {bs out : Bytes} {p cap q : Nat} {xs : List Plan}
    {ch lh : Option Nat} (hu : 0 < a.outer.scale)
    (ok : send a bs p cap xs ch lh = .ok (out,q)) :
    q = p+a.outer.width+a.width+(xs.map fun x => (widths x).sum).sum ∧
    ∃ len, len ≤ a.outer.maximum ∧
      a.outer.included+(q-(p+a.outer.width)) = len*a.outer.scale ∧
      (lh = none ∨ lh = some len) := by
  obtain ⟨n,_,_,_,len,_,_,_,limit,_,eq,claim,_,h⟩ := (accepted _ _ _ _ _ _ _ _ _ hu).mp ok
  have last := (measured h).2.1
  simp only [body,widths,List.cons_append,List.nil_append,List.sum_cons,
    (count_width xs).1] at last
  exact ⟨by omega,len,limit,eq,claim⟩

def optional (a : Site) (bs : Bytes) (p cap : Nat) (selected : Bool)
    (xs : Option (List Plan)) (ch lh : Option Nat) : Except Fault (Bytes × Nat) :=
  match selected,xs with
  | false,none => if ch.isSome || lh.isSome then .error .inactive else .ok (bs,p)
  | true,some items' => send a bs p cap items' ch lh
  | _,_ => .error .shape

theorem absence (a : Site) (bs out : Bytes) (p cap q : Nat)
    (xs : Option (List Plan)) (ch lh : Option Nat) :
    optional a bs p cap false xs ch lh = .ok (out,q) ↔
      xs = none ∧ ch = none ∧ lh = none ∧ bs = out ∧ p = q := by
  cases xs <;> cases ch <;> cases lh <;> simp [optional]

def exampleSite : Site := ⟨Envelope.octet,⟨false,false⟩,8,.identity⟩

theorem controls :
    let a := exampleSite
    let bs := [9#8,9#8]
    let constant := {a with count := Count.fixed 0 7}
    project (.checked (some 0)) = .ok (some 0) ∧
    project (.shared (fun _ => 9)) = .ok none ∧ project (.closed (some 1)) = .error .shape ∧
    project (.implicitZero 0) = .ok none ∧
    optional a bs 0 16 false none (some 0) none = .error .inactive ∧
    optional a bs 0 16 true (some []) (some 0) (some 1) = .ok ([1#8,0#8],16) ∧
    send constant bs 0 16 [] none none = .ok ([1#8,7#8],16) ∧
    send a bs 0 16 [] (some 1) (some 2) = .error .count ∧
    send a bs 0 16 [] (some 0) (some 2) = .error .length := by
  exact ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

end ValueBridge
