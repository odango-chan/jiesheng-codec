import C2Origin
import Receivers
import ExitOwners

namespace ReplayGate
open Budget C2Evidence CallWire

/- §§4.3, 4.7.1. The caller has selected this occurrence and checked
   its outer frame. The registered mapping fixes its full identity.
   A skip records the complete occurrence, restoring entry facts and
   all value and wire state. The attempted body already paid for its
   own rollback. One evidence step and new physical coverage are due. -/
structure Permit where
  site : Located.Site
  message : Nat
  path : List (Nat × Nat)
  policy : Receivers.Policy
  field : Nat
  ordinal : Nat
  header : Receivers.Header
  event : Receivers.LocalEvent
  code : Nat

def matchesFault (i p : Nat) : Dynamic.Fault → Bool
  | .invalidCondition j q => decide (i = j ∧ p = q)
  | _ => false

theorem exact_error (i p : Nat) (d : Dynamic.Fault)
    (h : matchesFault i p d = true) : d = .invalidCondition i p := by
  cases d <;> simp [matchesFault] at h
  obtain ⟨rfl,rfl⟩ := h
  rfl

def select (a : Permit) (sending : Bool) (d : CallStack.Diagnostic)
    (e : Detail) : Option Nat :=
  match e with
  | .done (.error (.violation i w _)) =>
    match w.pos with
    | none => none
    | some p =>
      if sending = false ∧ d.message = a.message ∧ d.path = a.path ∧ i = a.site ∧
          matchesFault i.owner p d.cause = true then
        Receivers.permission a.policy a.ordinal a.field a.header a.event (.child p a.code)
      else none
  | _ => none

theorem licensed (a : Permit) (sending : Bool) (d : CallStack.Diagnostic)
    (e : Detail) (rule : Nat) (ok : select a sending d e = some rule) :
    sending = false ∧ d.message = a.message ∧ d.path = a.path ∧
      ∃ w pair p, e = .done (.error (.violation a.site w pair)) ∧ w.pos = some p ∧
        d.cause = .invalidCondition a.site.owner p ∧
        ExitOwners.disposition sending a.site a.event.reason e =
          some (.localSyntax a.event.reason (.violation a.site w pair)) ∧
        Receivers.Authorized a.policy a.ordinal a.field a.header a.event (.child p a.code) rule := by
  cases e with
  | refused => simp [select] at ok
  | done out =>
    cases out with
    | ok => simp [select] at ok
    | error err =>
      cases err with
      | child | missing => simp [select] at ok
      | violation i w pair =>
        cases pos : w.pos with
        | none => simp [select,pos] at ok
        | some p =>
          simp only [select,pos] at ok
          split at ok <;> try contradiction
          rename_i frame
          obtain ⟨send,msg,path,rfl,cause⟩ := frame
          refine ⟨send,msg,path,w,pair,p,rfl,pos,exact_error _ _ _ cause,?_,
            Receivers.syntax_only _ _ _ _ _ _ _ ok⟩
          exact (ExitOwners.permission _ _ _ _ _).mpr ⟨send,rfl,w,pair,rfl⟩

def hit (a : Permit) (s : StateAt) : Coverage.Hit :=
  ⟨.input,s.pos,a.header.stop-s.pos,1,0,0⟩

def carried (s : StateAt) (b : Book) (hs : Hits) : Coverage.Ledger :=
  ⟨b,(Coverage.finish (entry s).book hs).seen⟩

def restore (a : Permit) (s : StateAt) (b : Coverage.Ledger) : StateAt :=
  ⟨a.header.stop,s.cap,{s.staged with effects := (s.staged.effects.1,b.seen)},b.book⟩

def skipped (a : Permit) (s : StateAt) (r : Nat) : Occurrences.Item (List Value) :=
  ⟨some a.field,a.header.key,s.pos,a.header.stop,.skip r a.event.reason⟩

inductive Outcome where
  | terminal (r : Output)
  | omitted (next : StateAt) (item : Occurrences.Item (List Value)) (evidence : Detail)

def pay (lim : Vector) (a : Permit) (s : StateAt)
    (b : Book) (xs : Log) (hs : Hits) (e : Detail) (r : Nat) : Outcome :=
  let old := carried s b hs
  let h := hit a s
  match scan lim b (Coverage.demand old h) order with
  | some dim =>
    let i := {a.site with pos := some s.pos}
    .terminal (.fail (CallStack.freeze s (.denied s.pos dim)) b xs hs (some (.refused i dim)))
  | none => .omitted (restore a s (Coverage.pay old h)) (skipped a s r) e

def handle (lim : Vector) (a : Permit) (sending : Bool) (s : StateAt) (out : Output) : Outcome :=
  match out with
  | .fail d b xs hs (some e) =>
    if s.pos < a.header.stop ∧ a.header.stop ≤ s.cap ∧
        a.header.stop ≤ s.staged.effects.1.data.length*8 then
      match select a sending d e with
      | some r => pay lim a s b xs hs e r
      | none => .terminal out
    else .terminal out
  | _ => .terminal out

theorem omission (lim : Vector) (a : Permit) (sending : Bool) (s : StateAt)
    (out : Output) (t : StateAt) (x : Occurrences.Item (List Value)) (e : Detail) :
    handle lim a sending s out = .omitted t x e ↔
      ∃ d b xs hs r, out = .fail d b xs hs (some e) ∧
      (s.pos < a.header.stop ∧ a.header.stop ≤ s.cap ∧
        a.header.stop ≤ s.staged.effects.1.data.length*8) ∧
      select a sending d e = some r ∧
      scan lim b (Coverage.demand (carried s b hs) (hit a s)) order = none ∧
      t = restore a s (Coverage.pay (carried s b hs) (hit a s)) ∧ x = skipped a s r := by
  constructor
  · intro ok
    cases out with
    | ok => contradiction
    | fail d b xs hs note =>
      cases note with
      | none => contradiction
      | some z =>
        rw [handle] at ok
        split at ok <;> try contradiction
        rename_i fit
        cases h : select a sending d z with
        | none => rw [h] at ok; contradiction
        | some r =>
          simp only [h,pay] at ok
          split at ok <;> try contradiction
          rename_i paid
          obtain ⟨rfl,rfl,rfl⟩ := Outcome.omitted.inj ok
          exact ⟨d,b,xs,hs,r,rfl,fit,h,paid,rfl,rfl⟩
  · rintro ⟨d,b,xs,hs,r,rfl,fit,h,paid,rfl,rfl⟩
    simp [handle,fit,h,pay,paid]

theorem accounting (a : Permit) (s : StateAt) (b : Book) (hs : Hits) :
    let old := carried s b hs
    let t := restore a s (Coverage.pay old (hit a s))
    t.pos = a.header.stop ∧ t.cap = s.cap ∧ t.staged.facts = s.staged.facts ∧
    t.staged.children = s.staged.children ∧ t.staged.effects.1 = s.staged.effects.1 ∧
    t.book.current .steps = b.current .steps + 1 ∧
    t.book.current .input = b.current .input + (Coverage.fresh old (hit a s)).length ∧
    ∀ i, t.staged.effects.2 .input i = true ↔
      old.seen .input i = true ∨ Coverage.touches (hit a s) .input i :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,fun _ => Coverage.paid_seen _ _ _ _⟩

end ReplayGate
