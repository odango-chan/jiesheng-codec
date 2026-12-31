import EndLoop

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
      simp at test
      simp [run,ready,test,Funding.reference,ih]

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

/- Two possible inputs that agree through the available physical cap
   are observationally identical on both success and failure. -/
theorem clipped (u v : Bits) (q e : Nat) (same : u.take q = v.take q) (le : e ≤ q) :
    u.take e = v.take e := by
  have eq := congrArg (List.take e) same
  rw [List.take_take,List.take_take] at eq
  first
  | exact (by rw [show min e q = e by omega] at eq; exact eq)
  | exact (by rw [show min q e = e by omega] at eq; exact eq)

theorem request_equal (r : Descriptor A) (u v : Bits) (i p q : Nat)
    (o : Store (List Bits) A) (same : u.take q = v.take q) :
    request (receiver r u) i p q o = request (receiver r v) i p q o := by
  unfold request
  split
  · change follow (r.frame (u.take q) i p q o.facts) _ =
      follow (r.frame (v.take q) i p q o.facts) _
    rw [same]
    congr 1
    funext response
    cases response with
    | error => rfl
    | ok h =>
      by_cases fit : p ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ q
      · have sub := clipped u v q h.stop same fit.2.2
        simp only [examine,if_pos fit]
        have disp : ∀ route, dispatch (receiver r u) i p h o.facts route =
            dispatch (receiver r v) i p h o.facts route := by
          intro route
          cases route with
          | reject => rfl
          | skip => rfl
          | select f =>
            have equal : context r u i f h = context r v i f h := by simp [context,sub]
            change follow (run (context r u i f h) o.facts (r.table f) h.body []) _ =
              follow (run (context r v i f h) o.facts (r.table f) h.body []) _
            rw [equal] <;> rfl
        rw [disp] <;> rfl
      · simp [examine,fit]
  · rfl

theorem item_equal (r : Descriptor A) (lim : Vector) (u v : Bits) (i : Nat)
    (s : State (Store (List Bits) A) Book) (same : u.take s.cap = v.take s.cap) :
    runOne lim (receiver r u) i s = runOne lim (receiver r v) i s := by
  simp only [runOne,request_equal r u v i s.pos s.cap s.staged same]

theorem count_equal (r : Descriptor A) (lim : Vector) (u v : Bits) (suffix a n i : Nat)
    (s : State (Store (List Bits) A) Book) (same : u.take s.cap = v.take s.cap) :
    Dynamic.counted lim suffix a (runOne lim (receiver r u)) n i s =
      Dynamic.counted lim suffix a (runOne lim (receiver r v)) n i s := by
  induction n generalizing i s with
  | zero => rfl
  | succ n ih =>
    rw [Dynamic.counted,Dynamic.counted]
    cases bound : Counted.ceiling s.pos s.cap suffix n a with
    | none => rfl
    | some q =>
      have sub : q ≤ s.cap := by
        have fit := (Counted.ceiling_exact _ _ _ _ _ _).mp bound
        omega
      have call := item_equal r lim u v i (Dynamic.narrow s (.instanceAt i s.pos) q)
        (clipped u v s.cap q same sub)
      have eq : Dynamic.invoke lim (.instanceAt i s.pos) q a false
          (runOne lim (receiver r u) i) s =
          Dynamic.invoke lim (.instanceAt i s.pos) q a false
          (runOne lim (receiver r v) i) s := by simp only [Dynamic.invoke,call]
      simp only [eq]
      cases first : Dynamic.invoke lim (.instanceAt i s.pos) q a false
          (runOne lim (receiver r v) i) s with
      | fail => rfl
      | ok t xs =>
        have cap := (Dynamic.invoke_bound _ _ _ _ _ _ _ _ _ first).2.2.2.1
        simp only [Sequences.bind,ih (i+1) t (by rw [cap]; exact same)]

theorem end_equal (r : Descriptor A) (lim : Vector) (u v : Bits) (plan : EndLoop.Plan)
    (k i : Nat) (s : EndLoop.Cursor (List Bits) A) (same : u.take s.cap = v.take s.cap) :
    EndLoop.runEnd lim plan (receiver r u) k i s =
      EndLoop.runEnd lim plan (receiver r v) k i s := by
  unfold EndLoop.runEnd
  induction k generalizing i s with
  | zero => rfl
  | succ k ih =>
    rw [Exhaustion.loop,Exhaustion.loop]
    by_cases finalStep : s.cap - s.pos < (EndLoop.rule lim plan).minimum
    · simp only [if_pos finalStep]
    · have call := item_equal r lim u v i
        (EndLoop.unwrap (Dynamic.narrow s (.instanceAt i s.pos) s.cap)) same
      have eq : EndLoop.attempt lim plan (receiver r u) i s =
          EndLoop.attempt lim plan (receiver r v) i s := by
        simp only [EndLoop.attempt,Dynamic.invoke,EndLoop.inside,call]
      simp only [if_neg finalStep,eq]
      cases first : EndLoop.attempt lim plan (receiver r v) i s with
      | fail => rfl
      | ok t xs =>
        have cap := (EndLoop.advanced _ _ _ _ _ _ _ first).2.2.1
        simp only [Sequences.bind,ih (i+1) t (by rw [cap]; exact same)]

/- One actual field is read in three bits. The same check either
   accepts or rejects at its own start. A cut before bit three fails
   containment without charging or constructing a local diagnostic. -/
theorem source_controls :
    let field : Row := ⟨41,7,123,.field 3 [[true,false,true]]⟩
    let own := stamp samplePolicy 0 2 {sampleHeader with stop := 3}
    let c : Context := ⟨own,[true,false,true],fun _ _ => 1⟩
    let bad := {c with wire := [true,false,false]}
    let cut := {c with wire := [true,false]}
    Funding.reference (run c 0 [field] 0 []) = ([charge c 0 field],.ok (3,[c.wire],0)) ∧
    Funding.reference (run bad 0 [field] 0 []) =
      ([charge bad 0 field],.error (.localSyntax (label bad field) (.child 0 123))) ∧
    Funding.reference (run cut 0 [field] 0 []) = ([],.error (.terminal (.invalidBoundary 0))) :=
  ⟨rfl,rfl,rfl⟩

end TypedBody
