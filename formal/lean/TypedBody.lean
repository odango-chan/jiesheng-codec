import Receivers

namespace TypedBody
open Receivers Sequences Budget

/- §4.7.1 and §6.3. Refine the local-body interface with a finite
   sequence of actual checks. A field check reads its own bits, a
   remainder check uses the returned cursor, and an exit checks the
   number of already accepted fields at the exact end. The source
   table is independent of the wire and cannot supply a verdict.
   The outer framing action and the fresh-coverage cost are supplied
   by the admitted use. -/
abbrev Bits := List Bool

inductive Check where
  | field (width : Nat) (domain : List Bits)
  | endRequired
  | cardinality (low high : Nat)

structure Row where
  source : Nat
  reason : Nat
  code : Nat
  test : Check

def kind : Check → Location
  | .field _ _ => .fieldStart
  | .endRequired => .unconsumed
  | .cardinality _ _ => .atExit

def width : Check → Nat
  | .field w _ => w
  | _ => 0

structure Context where
  owner : Stamp
  wire : Bits
  fresh : Nat → Nat → Nat

def label (c : Context) (r : Row) : LocalEvent :=
  ⟨c.owner,r.source,r.reason,kind r.test⟩

def safe (c : Context) (p : Nat) (r : Row) : Bool :=
  decide (c.owner.body ≤ p ∧ p ≤ c.owner.stop ∧ c.owner.stop ≤ c.wire.length) &&
    match r.test with
    | .field n _ => decide (0 < n ∧ n ≤ c.owner.stop-p)
    | .endRequired => true
    | .cardinality _ _ => decide (p = c.owner.stop)

def charge (c : Context) (p : Nat) (r : Row) : Prefixes.Event :=
  let w := width r.test
  ⟨p,zero,zero,⟨fun d => match d with
    | .input => if w = 0 then 0 else c.fresh p w
    | .steps => w+1
    | _ => 0,zero⟩⟩

def bits (c : Context) (p w : Nat) := (c.wire.drop p).take w

def passes (c : Context) (p : Nat) (prior : List Bits) : Check → Bool
  | .field n domain => decide (bits c p n ∈ domain)
  | .endRequired => decide (p = c.owner.stop)
  | .cardinality lo hi => decide (lo ≤ prior.length ∧ prior.length ≤ hi)

def push (c : Context) (p : Nat) (prior : List Bits) : Check → List Bits
  | .field n _ => prior ++ [bits c p n]
  | _ => prior

abbrev Body (A : Type) := Funding.Program (Nat × List Bits × A) BodyFault

variable {A : Type}

def run (c : Context) (facts : A) : List Row → Nat → List Bits → Body A
  | [], p, prior => .accept (p,prior,facts)
  | r :: rs, p, prior =>
    if safe c p r then
      .pay (charge c p r) fun _ =>
        if passes c p prior r.test then
          run c facts rs (p+width r.test) (push c p prior r.test)
        else .reject (.localSyntax (label c r) (.child p r.code))
    else .reject (.terminal (.invalidBoundary p))

def Violated (c : Context) (p : Nat) (prior : List Bits) : Check → Prop
  | .field n domain => (c.wire.drop p).take n ∉ domain
  | .endRequired => p < c.owner.stop
  | .cardinality lo hi => prior.length < lo ∨ hi < prior.length

theorem violated_iff (c : Context) (p : Nat) (prior : List Bits) (r : Row)
    (ready : safe c p r = true) :
    passes c p prior r.test = false ↔ Violated c p prior r.test := by
  cases h : r.test <;> simp [safe,h] at ready <;> simp [passes,Violated,bits] <;> omega

/- Independent first-failed-row witness. No earlier check can be
   silently skipped. The last event must pay for the failed check. -/
inductive First (c : Context) : List Row → Nat → List Bits →
    LocalEvent → Error → List Prefixes.Event → Prop where
  | stop {r rs p prior} :
      safe c p r = true → Violated c p prior r.test →
      First c (r :: rs) p prior (label c r) (.child p r.code) [charge c p r]
  | next {r rs p prior e d es} :
      safe c p r = true → ¬ Violated c p prior r.test →
      First c rs (p+width r.test) (push c p prior r.test) e d es →
      First c (r :: rs) p prior e d (charge c p r :: es)

theorem first_iff (c : Context) (a : A) (rs : List Row) (p : Nat) (prior : List Bits)
    (e : LocalEvent) (d : Error) (es : List Prefixes.Event) :
    Funding.reference (run c a rs p prior) = (es,.error (.localSyntax e d)) ↔
      First c rs p prior e d es := by
  constructor
  · intro bad
    induction rs generalizing p prior es with
    | nil => simp [run,Funding.reference] at bad
    | cons r rs ih =>
      cases ready : safe c p r with
      | false => simp [run,ready,Funding.reference] at bad
      | true =>
        cases test : passes c p prior r.test with
        | false =>
          simp [run,ready,test,Funding.reference] at bad
          obtain ⟨rfl,rfl,rfl⟩ := bad
          exact .stop ready ((violated_iff _ _ _ _ ready).mp test)
        | true =>
          simp only [run,if_pos ready,Funding.reference,if_pos test,Prod.mk.injEq] at bad
          obtain ⟨rfl,result⟩ := bad
          apply First.next ready
          · intro wrong
            have no := (violated_iff _ _ _ _ ready).mpr wrong
            rw [test] at no
            contradiction
          · apply ih
            rw [← result] <;> rfl
  · intro h
    induction h with
    | stop ready wrong =>
      have test := (violated_iff _ _ _ _ ready).mpr wrong
      simp [run,ready,test,Funding.reference]
    | next ready valid _ ih =>
      have test := mt (violated_iff _ _ _ _ ready).mp valid
      have yes := Bool.eq_true_of_not_eq_false test
      simp [run,ready,yes,Funding.reference,ih]

theorem origin (c : Context) (rs : List Row) (p : Nat) (prior : List Bits)
    (e : LocalEvent) (d : Error) (es : List Prefixes.Event)
    (hit : First c rs p prior e d es) :
    ∃ (r : Row) (q : Nat) (before : List Bits) (earlier : List Prefixes.Event),
      r ∈ rs ∧ p ≤ q ∧ q + width r.test ≤ c.owner.stop ∧ c.owner.stop ≤ c.wire.length ∧
      safe c q r = true ∧ Violated c q before r.test ∧
      e = label c r ∧ d = .child q r.code ∧ es = earlier ++ [charge c q r] := by
  induction hit with
  | @stop r rs p prior ready wrong =>
    have bounds : p + width r.test ≤ c.owner.stop ∧ c.owner.stop ≤ c.wire.length := by
      cases h : r.test <;> simp [safe,h] at ready <;> simp [width] <;> omega
    exact ⟨r,p,prior,[],by simp,Nat.le_refl _,bounds.1,bounds.2,ready,wrong,rfl,rfl,rfl⟩
  | @next r rs p prior e d es _ _ _ ih =>
    obtain ⟨bad,q,before,earlier,mem,lo,hi,fit,ready,wrong,ev,cause,tail⟩ := ih
    exact ⟨bad,q,before,charge c p r :: earlier,List.mem_cons_of_mem _ mem,by omega,hi,
      fit,ready,wrong,ev,cause,by rw [tail] <;> rfl⟩

structure Descriptor (A : Type) where
  policy : Policy
  frame : Bits → Nat → Nat → Nat → A → Program Header
  inspect : Nat → Nat → Header → Prefixes.Event
  table : Nat → List Row
  fresh : Nat → Nat → Nat
  evidence : Nat → Occurrences.Item (List Bits) → Prefixes.Event
  zeroCode : Nat

def context (r : Descriptor A) (wire : Bits) (i f : Nat) (h : Header) : Context :=
  ⟨stamp r.policy i f h,wire.take h.stop,r.fresh⟩

def receiver (r : Descriptor A) (wire : Bits) : Site (List Bits) A where
  policy := r.policy
  header i p cap facts := r.frame (wire.take cap) i p cap facts
  inspect := r.inspect
  body i f h facts := run (context r wire i f h) facts (r.table f) h.body []
  evidence := r.evidence
  zeroCode := r.zeroCode

/- On a real selected body, recovering a local syntax failure entails
   a reached, paid failed check in the registered table. -/
theorem authorized (r : Descriptor A) (wire : Bits) (lim : Vector) (i f : Nat)
    (s t : State (Store (List Bits) A) Book) (xs : List Dynamic.Event)
    (h : Header) (e : LocalEvent) (d : Error)
    (frame : (Funding.reference ((receiver r wire).header i s.pos s.cap s.staged.facts)).2 = .ok h)
    (chosen : classify r.policy s.pos h s.staged.committed = .select f)
    (bad : (Funding.reference ((receiver r wire).body i f h s.staged.facts)).2 =
      .error (.localSyntax e d))
    (ok : runOne lim (receiver r wire) i s = .ok t xs) :
    ∃ rule, Authorized r.policy i f h e d rule ∧
      let x := omission s h f rule e.reason
      let path := (Funding.reference ((receiver r wire).body i f h s.staged.facts)).1
      First (context r wire i f h) (r.table f) h.body [] e d path ∧
      (∀ k, Prefixes.required s.book (localCost (receiver r wire) s i f h x) k ≤ lim k) ∧
      t.staged.facts = s.staged.facts ∧ t.pos = h.stop ∧
      t.staged.committed = s.staged.committed ++ [x] := by
  obtain ⟨_,x,⟨index,g,hg,fit,_⟩,_,_⟩ := (admitted _ _ _ _ _ _).mp ok
  have same := Except.ok.inj (hg.symm.trans frame)
  subst g
  have source : First (context r wire i f h) (r.table f) h.body [] e d
      (Funding.reference ((receiver r wire).body i f h s.staged.facts)).1 := by
    apply (first_iff _ s.staged.facts _ _ _ _ _ _).mp
    change Funding.reference ((receiver r wire).body i f h s.staged.facts) = _
    rw [← bad]
  cases allow : permission r.policy i f h e d with
  | none =>
    exact False.elim ((no_catch lim (receiver r wire) i f s h e d index frame fit chosen bad
      (Or.inl allow)).1 t xs ok)
  | some rule =>
    have positive : s.pos < h.stop := by
      apply Nat.lt_of_not_ge
      intro small
      exact (no_catch lim (receiver r wire) i f s h e d index frame fit chosen bad
        (Or.inr small)).1 t xs ok
    obtain ⟨paid,rfl,_⟩ := (resumes_iff lim (receiver r wire) i f s t h e d rule xs
      index frame fit chosen bad allow positive).mp ok
    exact ⟨rule,syntax_only _ _ _ _ _ _ _ allow,source,paid,rfl,rfl,rfl⟩

/- A selected Skip is forced to supply the failed-check evidence.
   No external diagnostic, reason or offset is assumed. -/
theorem actual_source (r : Descriptor A) (wire : Bits) (lim : Vector) (i f : Nat)
    (s t : State (Store (List Bits) A) Book) (xs : List Dynamic.Event)
    (h : Header) (rule reason : Nat) (x : Occurrences.Item (List Bits))
    (frame : (Funding.reference ((receiver r wire).header i s.pos s.cap s.staged.facts)).2 = .ok h)
    (chosen : classify r.policy s.pos h s.staged.committed = .select f)
    (ok : runOne lim (receiver r wire) i s = .ok t xs)
    (last : t.staged.committed = s.staged.committed ++ [x])
    (skipped : x.action = .skip rule reason) :
    ∃ (e : LocalEvent) (d : Error), e.reason = reason ∧ Authorized r.policy i f h e d rule ∧
      First (context r wire i f h) (r.table f) h.body [] e d
        (Funding.reference ((receiver r wire).body i f h s.staged.facts)).1 ∧
      (∀ k, Prefixes.required s.book (localCost (receiver r wire) s i f h x) k ≤ lim k) ∧
      t.staged.facts = s.staged.facts ∧ t.pos = h.stop := by
  obtain ⟨_,receipt,⟨index,g,hg,fit,eff⟩,state,_⟩ := (admitted _ _ _ _ _ _).mp ok
  have same := Except.ok.inj (hg.symm.trans frame)
  subst g
  change Effect (receiver r wire) i s.pos h s.staged.facts
    (classify r.policy s.pos h s.staged.committed) receipt at eff
  rw [chosen] at eff
  cases eff with
  | accept good =>
    rw [state] at last
    simp [update] at last
    subst x
    contradiction
  | @recover _ e d id bad allow pos =>
    obtain ⟨paid,ret,_⟩ := (resumes_iff lim (receiver r wire) i f s t h e d id xs
      index frame fit chosen bad allow pos).mp ok
    rw [ret] at last
    simp at last
    subst x
    obtain ⟨rfl,rfl⟩ := Occurrences.Decision.skip.inj skipped
    have src := authorized r wire lim i f s t xs h e d frame chosen bad ok
    obtain ⟨_,_,proof,_,facts,stop,_⟩ := src
    exact ⟨e,d,rfl,syntax_only _ _ _ _ _ _ _ allow,proof,paid,facts,stop⟩

end TypedBody
