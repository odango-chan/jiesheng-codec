import Expressions

namespace GuardRules
open Expressions Vocabulary

/- A2-COMMON-001/003, WHEN. Resolve each direction independently at
   its own consumer event. Dynamic authorization of non-field views
   remains explicit in Result.needs. A successful static check does
   not establish runtime truth, or runtime readiness of probes. -/
structure Context where
  send : Operands.Site
  receive : Operands.Site

inductive Host where
  | implicitScalar | explicitValue | repeated | realArm
  deriving DecidableEq

def observable : Host → Bool
  | .explicitValue | .repeated => true
  | _ => false

def condition (a : Operands.Site) (n : Nat) : List Tree → Option Result
  | [t] =>
    (analyze a n t).bind fun r =>
      if r.domain = .b then some r else none
  | _ => none

theorem condition_exact (a : Operands.Site) (n : Nat) (ts : List Tree) (r : Result) :
    condition a n ts = some r ↔
    ∃ t, ts = [t] ∧ analyze a n t = some r ∧ r.domain = .b := by
  cases ts with
  | nil => simp [condition]
  | cons t tail =>
    cases tail with
    | cons => simp [condition]
    | nil =>
      constructor
      · intro h
        rw [condition] at h
        obtain ⟨x,hx,he⟩ := Option.bind_eq_some_iff.mp h
        split at he
        · rename_i ok
          have eq := Option.some.inj he
          subst x
          exact ⟨t,rfl,hx,ok⟩
        · contradiction
      · rintro ⟨_,eq,hr,hb⟩
        cases eq
        simp [condition,hr,hb]

def prepare (c : Context) (host : Host) (n : Nat) (xs : List Child) :=
  if observable host = true ∧ check (n+1) (.obj .guard) (.node xs) = true then
    (condition c.send n (values xs 1)).bind fun s =>
      (condition c.receive n (values xs 2)).map (Prod.mk s)
  else none

theorem exact_guard (c : Context) (host : Host) (n : Nat) (xs : List Child) (s r : Result) :
    prepare c host n xs = some (s,r) ↔
    observable host = true ∧ Typed (n+1) (.obj .guard) (.node xs) ∧
    condition c.send n (values xs 1) = some s ∧
    condition c.receive n (values xs 2) = some r := by
  unfold prepare
  constructor
  · intro h
    split at h
    · rename_i ok
      obtain ⟨x,hx,hy⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨y,he,eq⟩ := (Codebooks.mapped _ _ _).mp hy
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj eq
      exact ⟨ok.1,(typed_exact _ _ _).mp ok.2,hx,he⟩
    · contradiction
  · rintro ⟨ho,ht,hs,hr⟩
    simp [ho,(typed_exact _ _ _).mpr ht,hs,hr]

theorem directional {c : Context} {host : Host} {n : Nat} {xs : List Child}
    {s r : Result} (ok : prepare c host n xs = some (s,r))
    (hs : (c.send.dict.map Prod.fst).Nodup) (hr : (c.receive.dict.map Prod.fst).Nodup) :
    s.domain = .b ∧ r.domain = .b ∧ Ready c.send s ∧ Ready c.receive r := by
  obtain ⟨_,_,a,b⟩ := (exact_guard _ _ _ _ _ _).mp ok
  obtain ⟨_,_,sa,st⟩ := (condition_exact _ _ _ _).mp a
  obtain ⟨_,_,ra,rt⟩ := (condition_exact _ _ _ _).mp b
  exact ⟨st,rt,(checked_tree _ _ _ _ hs sa).2,(checked_tree _ _ _ _ hr ra).2⟩

theorem guard_controls :
    let a := Operands.demo
    let c : Context := ⟨a,a⟩
    let send : Child := (1,.node [(5,.atom (.boolean false))])
    let receive : Child := (2,.node [(2,.atom (.name "child"))])
    let xs := [receive,send]
    (prepare c .explicitValue 3 xs).isSome = true ∧
    (prepare c .implicitScalar 3 xs).isSome = false ∧
    (prepare c .realArm 3 xs).isSome = false ∧
    (prepare c .repeated 3 [send]).isSome = false ∧
    (prepare c .repeated 3 [send,receive,send]).isSome = false ∧
    (prepare c .repeated 3 [(1,.node [(3,.atom (.unsigned 1))]),receive]).isSome = false ∧
    (prepare {c with receive := {a with consumer := ⟨[],0⟩}} .explicitValue 3 xs).isSome = false := by
  decide

end GuardRules
