import Dynamic
import Funding
import Recovery
import Projection

namespace Receivers
open Sequences Occurrences Budget

/- §§4.7.1, 6.3 and 7. Fix a single enclosing instance, available
   input and external responses. Each admission table is scoped to
   that use. Its registered decoders receive just the checked subframe.
   They report either a value and actual return or a typed local fault.
   Framing is independent of body acceptance. Local reasons identify a
   source site as well as an event, never an entire error class. -/
abbrev Error := Dynamic.Fault
abbrev Program (X : Type) := Funding.Program X Error
abbrev Store (V A : Type) := Recovery.Outer V A

structure Header where
  key : Option Nat
  body : Nat
  stop : Nat
  mandatory : Option Error

inductive Route where
  | select (field : Nat)
  | skip (field : Option Nat) (rule reason : Nat)
  | reject (cause : Error)

/- The path identifies the enclosing instance in this direction.
   The active key and exact subframe distinguish aliased calls. -/
structure Stamp where
  path : List Nat
  index : Nat
  field : Nat
  key : Option Nat
  body : Nat
  stop : Nat
  deriving DecidableEq

inductive Location where
  | fieldStart
  | unconsumed
  | atExit
  deriving DecidableEq

structure LocalEvent where
  issued : Stamp
  source : Nat
  reason : Nat
  location : Location

inductive BodyFault where
  | terminal (detail : Error)
  | localSyntax (event : LocalEvent) (detail : Error)

structure Signature where
  field : Nat
  source : Nat
  reason : Nat
  code : Nat
  location : Location
  deriving DecidableEq

/- An unknown entry may be mapped to a registered fallback slot,
   rejected, or ignored. Ignoring it must never advance a known rank. -/
inductive Miss where
  | fallback (field : Nat)
  | ignore (rule reason : Nat)
  | reject (cause : Error)

def unrecognized : Miss → Route
  | .fallback f => .select f
  | .ignore rule reason => .skip none rule reason
  | .reject d => .reject d

structure Policy where
  path : List Nat
  known : Option Nat → Option Nat
  unknown : Nat → Option Nat → Miss
  limit : Nat → Nat
  excess : Nat → Option (Nat × Nat)
  excessCode : Nat → Nat
  localRules : List (Signature × Nat)

def stamp (policy : Policy) (i f : Nat) (h : Header) : Stamp :=
  ⟨policy.path,i,f,h.key,h.body,h.stop⟩

def signature (f : Nat) (e : LocalEvent) (code : Nat) : Signature :=
  ⟨f,e.source,e.reason,code,e.location⟩

def lookup (key : Signature) : List (Signature × Nat) → Option Nat
  | [] => none
  | (other,id) :: rows => if key = other then some id else lookup key rows

theorem listed (key : Signature) (id : Nat) (rows : List (Signature × Nat))
    (hit : lookup key rows = some id) : (key,id) ∈ rows := by
  induction rows with
  | nil => contradiction
  | cons row rows ih =>
    obtain ⟨other,k⟩ := row
    rw [lookup] at hit
    split at hit
    · rename_i same
      subst other
      obtain rfl := Option.some.inj hit
      simp
    · exact List.mem_cons_of_mem _ (ih hit)

/- Only a registered exit diagnostic may name the exclusive end.
   Child sites still justify the precise offending field start or
   first unconsumed bit. System errors never enter the syntax table. -/
def located (h : Header) (kind : Location) (pos : Nat) : Bool :=
  match kind with
  | .atExit => decide (pos = h.stop)
  | _ => decide (h.body ≤ pos ∧ pos < h.stop)

def permission (policy : Policy) (i f : Nat) (h : Header) (e : LocalEvent) :
    Error → Option Nat
  | .child pos code =>
    if e.issued = stamp policy i f h ∧ located h e.location pos = true then
      lookup (signature f e code) policy.localRules
    else none
  | _ => none

def Authorized (policy : Policy) (i f : Nat) (h : Header) (e : LocalEvent)
    (d : Error) (rule : Nat) : Prop :=
  e.issued = stamp policy i f h ∧ ∃ pos code, d = .child pos code ∧
    ((h.body ≤ pos ∧ pos < h.stop ∧ e.location ≠ .atExit) ∨
      (pos = h.stop ∧ e.location = .atExit)) ∧
    (signature f e code,rule) ∈ policy.localRules

theorem syntax_only (policy : Policy) (i f : Nat) (h : Header) (e : LocalEvent)
    (d : Error) (rule : Nat) (ok : permission policy i f h e d = some rule) :
    Authorized policy i f h e d rule := by
  cases d <;> rw [permission] at ok <;> try contradiction
  rename_i pos code
  split at ok
  · rename_i guardOk
    refine ⟨guardOk.1,pos,code,rfl,?_,listed _ _ _ ok⟩
    have place := guardOk.2
    cases loc : e.location <;> simp [located,loc] at place ⊢ <;> exact place
  · contradiction

variable {V A X Y D : Type}

def classify (policy : Policy) (p : Nat) (h : Header) (xs : List (Item V)) : Route :=
  match h.mandatory with
  | some d => .reject d
  | none =>
    let route := match policy.known h.key with
      | some f => Route.select f
      | none => unrecognized (policy.unknown p h.key)
    match route with
    | .select f =>
      if rank f xs ≤ policy.limit f then .select f
      else match policy.excess f with
        | some (rule,reason) => .skip (some f) rule reason
        | none => .reject (.child p (policy.excessCode f))
    | other => other

theorem known (policy : Policy) (p f : Nat) (h : Header) (xs : List (Item V))
    (clear : h.mandatory = none) (alias : policy.known h.key = some f) :
    classify policy p h xs = .select f ↔ (framed f xs).length < policy.limit f := by
  by_cases bound : rank f xs ≤ policy.limit f
  · simp [classify,clear,alias,bound] <;> unfold rank at bound <;> omega
  · have full : ¬ (framed f xs).length < policy.limit f := by
      unfold rank at bound
      omega
    cases act : policy.excess f with
    | none => simp [classify,clear,alias,bound,act,full]
    | some pair =>
      obtain ⟨rule,reason⟩ := pair
      simp [classify,clear,alias,bound,act,full]

theorem no_promotion (policy : Policy) (p f : Nat) (h : Header) (xs : List (Item V))
    (x : Item V) (clear : h.mandatory = none) (alias : policy.known h.key = some f)
    (slot : x.field = some f) (full : policy.limit f ≤ rank f xs) :
    classify policy p h (xs ++ [x]) ≠ .select f := by
  intro picked
  have room := (known _ _ _ _ _ clear alias).mp picked
  have count := next_rank f xs x slot
  unfold rank at count full
  omega

/- Branch only on logical returns. In particular a refusal cannot be
   passed into a recovery handler. -/
def follow (prog : Funding.Program X D) (k : Except D X → Program Y) : Program Y :=
  match prog with
  | .accept x => k (.ok x)
  | .reject d => k (.error d)
  | .pay e next => .pay e (fun u => follow (next u) k)

theorem follow_ref (prog : Funding.Program X D) (k : Except D X → Program Y) :
    Funding.reference (follow prog k) =
      let t := Funding.reference prog
      let rest := Funding.reference (k t.2)
      (t.1 ++ rest.1, rest.2) := by
  induction prog with
  | accept => rfl
  | reject => rfl
  | pay e next ih => simp only [follow,Funding.reference,ih,List.cons_append]

theorem retains (prog : Funding.Program X D) (lim : Vector) (b : Book) :
    Transaction.Keeps b (Funding.actual lim b prog).1 := by
  induction prog generalizing b with
  | accept => exact Transaction.stable _
  | reject => exact Transaction.stable _
  | pay e next ih =>
    obtain ⟨released,paid⟩ := Transaction.preserve b e
    rw [Funding.actual]
    cases Budget.scan lim (Prefixes.release b e) e.demand order with
    | some => exact released
    | none => exact Transaction.chain paid (ih () (Prefixes.next b e))

structure Receipt (V A : Type) where
  item : Item V
  facts : A

structure Site (V A : Type) where
  policy : Policy
  header : Nat → Nat → Nat → A → Program Header
  inspect : Nat → Nat → Header → Prefixes.Event
  body : Nat → Nat → Header → A →
    Funding.Program (Nat × V × A) BodyFault
  evidence : Nat → Item V → Prefixes.Event
  zeroCode : Nat

def record (site : Site V A) (i : Nat) (x : Item V) (facts : A) :
    Program (Receipt V A) :=
  .pay (site.evidence i x) (fun _ => .accept ⟨x,facts⟩)

def skip (site : Site V A) (i p : Nat) (h : Header) (f : Option Nat)
    (rule reason : Nat) (a : A) : Program (Receipt V A) :=
  if p < h.stop then record site i ⟨f,h.key,p,h.stop,.skip rule reason⟩ a
  else .reject (.child p site.zeroCode)

def afterBody (site : Site V A) (i p f : Nat) (h : Header) (a : A) :
    Except BodyFault (Nat × V × A) → Program (Receipt V A)
  | .ok (q,v,b) =>
    if q = h.stop then record site i ⟨some f,h.key,p,q,.keep v⟩ b
    else .reject (.trailing q)
  | .error (.terminal d) => .reject d
  | .error (.localSyntax reason d) =>
    match permission site.policy i f h reason d with
    | none => .reject d
    | some rule =>
      if p < h.stop then skip site i p h (some f) rule reason.reason a else .reject d

def dispatch (site : Site V A) (i p : Nat) (h : Header) (a : A) :
    Route → Program (Receipt V A)
  | .reject d => .reject d
  | .skip f rule reason => skip site i p h f rule reason a
  | .select f => follow (site.body i f h a) (afterBody site i p f h a)

def examine (site : Site V A) (i p q : Nat) (o : Store V A) :
    Except Error Header → Program (Receipt V A)
  | .error d => .reject d
  | .ok h =>
    if p ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ q then
      .pay (site.inspect i p h) fun _ =>
        dispatch site i p h o.facts (classify site.policy p h o.committed)
    else .reject (.invalidBoundary p)

def request (site : Site V A) (i p q : Nat) (o : Store V A) : Program (Receipt V A) :=
  if i = o.committed.length then
    follow (site.header i p q o.facts) (examine site i p q o)
  else .reject (.invariant p)

theorem mandatory (site : Site V A) (i p : Nat) (o : Store V A) (h : Header) (d : Error)
    (forced : h.mandatory = some d) :
    dispatch site i p h o.facts (classify site.policy p h o.committed) = .reject d := by
  simp [classify,forced,dispatch]

theorem unknown_skip (site : Site V A) (i p : Nat) (o : Store V A) (h : Header)
    (rule reason : Nat) (clear : h.mandatory = none) (miss : site.policy.known h.key = none)
    (permit : site.policy.unknown p h.key = .ignore rule reason)
    (positive : p < h.stop) :
    dispatch site i p h o.facts (classify site.policy p h o.committed) =
      record site i ⟨none,h.key,p,h.stop,.skip rule reason⟩ o.facts := by
  simp [classify,clear,miss,permit,unrecognized,dispatch,skip,positive]

theorem unknown_no_rank (site : Site V A) (i p f : Nat) (o : Store V A) (h : Header)
    (rule reason : Nat) (clear : h.mandatory = none) (miss : site.policy.known h.key = none)
    (permit : site.policy.unknown p h.key = .ignore rule reason) (positive : p < h.stop)
    (r : Receipt V A)
    (ok : (Funding.reference (dispatch site i p h o.facts
      (classify site.policy p h o.committed))).2 = .ok r) :
    rank f (o.committed ++ [r.item]) = rank f o.committed ∧ r.facts = o.facts ∧
    kept (o.committed ++ [r.item]) = kept o.committed := by
  rw [unknown_skip site i p o h rule reason clear miss permit positive] at ok
  simp [record,Funding.reference] at ok
  subst r
  simp [rank,framed,kept_append,kept]

theorem fallback (site : Site V A) (i p f : Nat) (o : Store V A) (h : Header)
    (clear : h.mandatory = none) (miss : site.policy.known h.key = none)
    (slot : site.policy.unknown p h.key = .fallback f)
    (room : rank f o.committed ≤ site.policy.limit f) :
    dispatch site i p h o.facts (classify site.policy p h o.committed) =
      follow (site.body i f h o.facts) (afterBody site i p f h o.facts) := by
  simp [classify,clear,miss,slot,unrecognized,room,dispatch]

theorem strict_unknown (site : Site V A) (i p : Nat) (o : Store V A)
    (h : Header) (d : Error) (clear : h.mandatory = none)
    (miss : site.policy.known h.key = none) (reject : site.policy.unknown p h.key = .reject d) :
    dispatch site i p h o.facts (classify site.policy p h o.committed) = .reject d := by
  simp [classify,clear,miss,reject,unrecognized,dispatch]

theorem terminal (site : Site V A) (i p f : Nat) (h : Header) (a : A) (d : Error)
    (bad : (Funding.reference (site.body i f h a)).2 = .error (.terminal d)) :
    Funding.reference (dispatch site i p h a (.select f)) =
      ((Funding.reference (site.body i f h a)).1,.error d) := by
  simp [dispatch,follow_ref,bad,afterBody,Funding.reference]

theorem local_recovery (site : Site V A) (i p f : Nat) (h : Header) (a : A) (d : Error)
    (reason : LocalEvent)
    (bad : (Funding.reference (site.body i f h a)).2 = .error (.localSyntax reason d))
    (r : Receipt V A) (recover :
      (Funding.reference (dispatch site i p h a (.select f))).2 = .ok r) :
    ∃ rule, Authorized site.policy i f h reason d rule ∧ p < h.stop ∧
      r.item = ⟨some f,h.key,p,h.stop,.skip rule reason.reason⟩ ∧ r.facts = a ∧
      (Funding.reference (dispatch site i p h a (.select f))).1 =
        (Funding.reference (site.body i f h a)).1 ++ [site.evidence i r.item] := by
  cases hit : permission site.policy i f h reason d with
  | none => simp [dispatch,follow_ref,bad,afterBody,hit,Funding.reference] at recover
  | some rule =>
    by_cases pos : p < h.stop
    · have eq : (⟨⟨some f,h.key,p,h.stop,.skip rule reason.reason⟩,a⟩ : Receipt V A) = r := by
        simpa [dispatch,follow_ref,bad,afterBody,hit,pos,skip,record,Funding.reference] using recover
      subst r
      refine ⟨rule,syntax_only _ _ _ _ _ _ _ hit,pos,rfl,rfl,?_⟩
      simp [dispatch,follow_ref,bad,afterBody,hit,pos,skip,record,Funding.reference]
    · simp [dispatch,follow_ref,bad,afterBody,hit,pos,Funding.reference] at recover

theorem body_kept (site : Site V A) (i p f : Nat) (h : Header) (a facts : A) (v : V)
    (ok : (Funding.reference (site.body i f h a)).2 = .ok (h.stop,v,facts)) :
    let x : Item V := ⟨some f,h.key,p,h.stop,.keep v⟩
    Funding.reference (dispatch site i p h a (.select f)) =
      ((Funding.reference (site.body i f h a)).1 ++ [site.evidence i x], .ok ⟨x,facts⟩) := by
  simp [dispatch,follow_ref,ok,afterBody,record,Funding.reference]

def update (s : State (Store V A) Book) (b : Book) (r : Receipt V A) :
    State (Store V A) Book :=
  ⟨r.item.stop,s.cap,⟨s.staged.committed ++ [r.item],r.facts⟩,b⟩

/- The ledger keeps all charges on a rejected body or evidence record.
   The private detailed schedule is recovered from first_refusal. -/
def runOne (lim : Vector) (site : Site V A) (i : Nat) :
    Dynamic.Action (Store V A) := fun s =>
  let plan := request site i s.pos s.cap s.staged
  match Funding.actual lim s.book plan with
  | (b,.refused p d) => .fail (.denied p d) b []
  | (b,.result (.error d)) => .fail d b []
  | (b,.result (.ok r)) =>
    if r.item.start = s.pos ∧ s.pos ≤ r.item.stop ∧ r.item.stop ≤ s.cap then
      .ok (update s b r) []
    else .fail (.invariant s.pos) b []

theorem successful (lim : Vector) (site : Site V A) (i : Nat)
    (s t : State (Store V A) Book) (xs : List Dynamic.Event) :
    runOne lim site i s = .ok t xs ↔
      let plan := request site i s.pos s.cap s.staged
      ∃ b r, Funding.actual lim s.book plan = (b,.result (.ok r)) ∧
        (r.item.start = s.pos ∧ s.pos ≤ r.item.stop ∧ r.item.stop ≤ s.cap) ∧
        t = update s b r ∧ xs = [] := by
  constructor
  · intro ok
    simp only [runOne] at ok
    split at ok
    · contradiction
    · contradiction
    · rename_i b r paid
      split at ok
      · rename_i fit
        obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
        exact ⟨b,r,paid,fit,rfl,rfl⟩
      · contradiction
  · rintro ⟨b,r,paid,fit,rfl,rfl⟩
    simp only [runOne,paid,if_pos fit]

theorem item_sound (lim : Vector) (site : Site V A) (i : Nat) :
    Transaction.Sound (runOne lim site i) := by
  constructor
  · intro s t xs _ ok
    obtain ⟨_,_,_,fit,rfl,_⟩ := (successful _ _ _ _ _ _).mp ok
    exact ⟨fit.2.1,fit.2.2,rfl⟩
  · intro s
    have paid := retains (request site i s.pos s.cap s.staged) lim s.book
    simp only [runOne]
    split
    · rename_i eq
      rw [eq] at paid
      exact paid
    · rename_i eq
      rw [eq] at paid
      exact paid
    · rename_i eq
      rw [eq] at paid
      split <;> exact paid

theorem denied (lim : Vector) (site : Site V A) (i : Nat) (s : State (Store V A) Book)
    (b : Book) (p : Nat) (d : Dim)
    (bad : Funding.actual lim s.book (request site i s.pos s.cap s.staged) = (b,.refused p d)) :
    runOne lim site i s = .fail (.denied p d) b [] ∧
    unwind s (runOne lim site i s) = {s with book := b} ∧ Transaction.Keeps s.book b ∧
    ∃ first e rest, (Funding.reference (request site i s.pos s.cap s.staged)).1 =
      first ++ e :: rest ∧ (∀ k, Prefixes.required s.book first k ≤ lim k) ∧
      b = Prefixes.release (Prefixes.finish s.book first) e ∧ e.site = p ∧
      Budget.scan lim b e.demand order = some d := by
  have keep := retains (request site i s.pos s.cap s.staged) lim s.book
  rw [bad] at keep
  have h : runOne lim site i s = .fail (.denied p d) b [] := by simp only [runOne,bad]
  exact ⟨h,by rw [h]; rfl,keep,(Funding.first_refusal _ _ _ _ _ _).mp bad⟩

/- A logical transition enumerates the three permitted effects. There
   is no success constructor for a mandatory rejection, a failed check
   without a matching local rule, or a wrong body end. -/
inductive Effect (site : Site V A) (i p : Nat) (h : Header) (a : A) :
    Route → Receipt V A → Prop where
  | bypass {f rule reason} : p < h.stop →
      Effect site i p h a (.skip f rule reason) ⟨⟨f,h.key,p,h.stop,.skip rule reason⟩,a⟩
  | accept {f v b} :
      (Funding.reference (site.body i f h a)).2 = .ok (h.stop,v,b) →
      Effect site i p h a (.select f) ⟨⟨some f,h.key,p,h.stop,.keep v⟩,b⟩
  | recover {f reason d rule} :
      (Funding.reference (site.body i f h a)).2 = .error (.localSyntax reason d) →
      permission site.policy i f h reason d = some rule → p < h.stop →
      Effect site i p h a (.select f) ⟨⟨some f,h.key,p,h.stop,.skip rule reason.reason⟩,a⟩

theorem effect_iff (site : Site V A) (i p : Nat) (h : Header) (a : A)
    (route : Route) (r : Receipt V A) :
    (Funding.reference (dispatch site i p h a route)).2 = .ok r ↔
      Effect site i p h a route r := by
  constructor
  · intro ok
    cases route with
    | reject => contradiction
    | skip f rule reason =>
      by_cases hp : p < h.stop
      · simp [dispatch,skip,hp,record,Funding.reference] at ok
        subst r
        exact .bypass hp
      · simp [dispatch,skip,hp,Funding.reference] at ok
    | select f =>
      cases result : (Funding.reference (site.body i f h a)).2 with
      | ok out =>
        obtain ⟨q,v,b⟩ := out
        by_cases endOk : q = h.stop
        · subst q
          rw [body_kept _ _ _ _ _ _ _ _ result] at ok
          obtain rfl := Except.ok.inj ok
          exact .accept result
        · simp [dispatch,follow_ref,result,afterBody,endOk,Funding.reference] at ok
      | error fault =>
        cases fault with
        | terminal d =>
          rw [terminal _ _ _ _ _ _ _ result] at ok
          contradiction
        | localSyntax reason d =>
          cases hit : permission site.policy i f h reason d with
          | none => simp [dispatch,follow_ref,result,afterBody,hit,Funding.reference] at ok
          | some rule =>
            by_cases hp : p < h.stop
            · simp [dispatch,follow_ref,result,afterBody,hp,skip,record,hit,Funding.reference] at ok
              subst r
              exact .recover result hit hp
            · simp [dispatch,follow_ref,result,afterBody,hp,hit,Funding.reference] at ok
  · intro hstep
    cases hstep with
    | bypass hp => simp [dispatch,skip,hp,record,Funding.reference]
    | accept result => rw [body_kept _ _ _ _ _ _ _ _ result]
    | recover result hit hp =>
      simp [dispatch,follow_ref,result,afterBody,hp,skip,record,hit,Funding.reference]

def Transition (site : Site V A) (i p q : Nat) (o : Store V A) (r : Receipt V A) : Prop :=
  i = o.committed.length ∧ ∃ h,
    (Funding.reference (site.header i p q o.facts)).2 = .ok h ∧
    (p ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ q) ∧
    Effect site i p h o.facts (classify site.policy p h o.committed) r

theorem transition_iff (site : Site V A) (i p q : Nat) (o : Store V A) (r : Receipt V A) :
    (Funding.reference (request site i p q o)).2 = .ok r ↔ Transition site i p q o r := by
  constructor
  · intro ok
    unfold request at ok
    split at ok
    · rename_i index
      rw [follow_ref] at ok
      cases e : (Funding.reference (site.header i p q o.facts)).2 with
      | error d => simp [e,examine,Funding.reference] at ok
      | ok h =>
        by_cases fit : p ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ q
        · refine ⟨index,h,e,fit,(effect_iff _ _ _ _ _ _ _).mp ?_⟩
          simpa only [e,examine,if_pos fit,Funding.reference] using ok
        · simp [e,examine,fit,Funding.reference] at ok
    · contradiction
  · rintro ⟨index,h,e,fit,eff⟩
    simp only [request,if_pos index,follow_ref,e,examine,if_pos fit,Funding.reference]
    exact (effect_iff _ _ _ _ _ _ _).mpr eff

theorem transition_span (site : Site V A) (i p q : Nat) (o : Store V A) (r : Receipt V A)
    (ok : Transition site i p q o r) :
    r.item.start = p ∧ p ≤ r.item.stop ∧ r.item.stop ≤ q := by
  obtain ⟨_,h,_,⟨hb,he,hq⟩,eff⟩ := ok
  generalize classify site.policy p h o.committed = route at eff
  cases eff <;> exact ⟨rfl,Nat.le_trans hb he,hq⟩

theorem admitted (lim : Vector) (site : Site V A) (i : Nat)
    (s t : State (Store V A) Book) (xs : List Dynamic.Event) :
    runOne lim site i s = .ok t xs ↔
      let cost := (Funding.reference (request site i s.pos s.cap s.staged)).1
      (∀ d, Prefixes.required s.book cost d ≤ lim d) ∧
      ∃ r, Transition site i s.pos s.cap s.staged r ∧
        t = update s (Prefixes.finish s.book cost) r ∧ xs = [] := by
  rw [successful]
  constructor
  · rintro ⟨b,r,paid,_,ht,hx⟩
    obtain ⟨fits,rfl,result⟩ := (Funding.result_iff _ _ _ _ _).mp paid
    exact ⟨fits,r,(transition_iff _ _ _ _ _ _).mp result,ht,hx⟩
  · rintro ⟨fits,r,eff,ht,hx⟩
    refine ⟨_,r,?_,transition_span _ _ _ _ _ _ eff,ht,hx⟩
    exact (Funding.result_iff _ _ _ _ _).mpr
      ⟨fits,rfl,(transition_iff _ _ _ _ _ _).mpr eff⟩

/- History is indexed by the absolute position, real parent instance,
   completion count, and full physical ledger before filtering. -/
inductive History (site : Site V A) :
    Nat → Nat → Store V A → List Nat → Nat → Store V A → List (Item V) →
      List Dynamic.Event → Prop where
  | done {i p o} : History site i p o [] p o [] []
  | step {i p q o w ws z t items events} {r : Receipt V A} :
      Transition site i p q o r → r.item.stop = p+w →
      History site (i+1) r.item.stop ⟨o.committed ++ [r.item],r.facts⟩ ws z t items events →
      History site i p o (w :: ws) z t (r.item :: items) (.instanceAt i p :: events)

theorem from_calls (lim : Vector) (site : Site V A) (suffix a : Nat) (ws : List Nat)
    (i : Nat) (s t : State (Store V A) Book) (xs : List Dynamic.Event)
    (calls : Dynamic.Calls lim suffix a (runOne lim site) ws i s t xs) :
    ∃ items, History site i s.pos s.staged ws t.pos t.staged items xs := by
  induction ws generalizing i s xs with
  | nil =>
    rw [Dynamic.Calls] at calls
    obtain ⟨rfl,rfl⟩ := calls
    exact ⟨[],.done⟩
  | cons w ws ih =>
    rw [Dynamic.Calls] at calls
    obtain ⟨q,u,ys,zs,_,_,call,pos,_,rest,rfl⟩ := calls
    obtain ⟨_,r,transition,rfl,rfl⟩ := (admitted _ _ _ _ _ _).mp call
    obtain ⟨items,hist⟩ := ih (i+1) _ zs rest
    exact ⟨r.item :: items,.step transition pos hist⟩

theorem physical (site : Site V A) (i p z : Nat) (o t : Store V A)
    (ws : List Nat) (items : List (Item V)) (xs : List Dynamic.Event)
    (hist : History site i p o ws z t items xs) :
    items.length = ws.length ∧ t.committed = o.committed ++ items ∧
      xs = (indexed i items).map (fun x => .instanceAt x.1 x.2.start) := by
  induction hist with
  | done => simp [indexed]
  | step trans _ _ ih =>
    have start := (transition_span _ _ _ _ _ _ trans).1
    obtain ⟨count,committed,trace⟩ := ih
    simp [count,committed,indexed,trace,start]

theorem counted (lim : Vector) (site : Site V A) (suffix a n : Nat)
    (s t : State (Store V A) Book) (xs : List Dynamic.Event)
    (fresh : s.staged.committed = [])
    (ok : Dynamic.counted lim suffix a (runOne lim site) n 0 s = .ok t xs) :
    let entries := t.staged.committed
    entries.length = n ∧ n = (kept entries).length + (excluded entries).length ∧
    s.book.current .instances + n ≤ t.book.current .instances ∧
    xs = (indexed 0 entries).map (fun x => .instanceAt x.1 x.2.start) ∧
    ∃ ws, (∀ w ∈ ws, a ≤ w) ∧ s.pos + ws.sum + suffix ≤ s.cap ∧
      History site 0 s.pos s.staged ws t.pos t.staged entries xs := by
  obtain ⟨ws,len,low,fit,calls⟩ := (Dynamic.paid_path _ _ _ _ _ _ _ _ _).mp ok
  obtain ⟨items,hist⟩ := from_calls _ _ _ _ _ _ _ _ _ calls
  obtain ⟨count,committed,trace⟩ := physical _ _ _ _ _ _ _ _ _ hist
  rw [fresh,List.nil_append] at committed
  subst items
  have size := count.trans len
  exact ⟨size,size.symm.trans (physical_count _),
    Dynamic.instance_debits _ _ _ _ (item_sound lim site) _ _ _ _ _ ok,
    trace,ws,low,fit,hist⟩

theorem abort_count (lim : Vector) (site : Site V A) (suffix a n : Nat)
    (s : State (Store V A) Book) (d : Error) (b : Book) (xs : List Dynamic.Event)
    (bad : Dynamic.counted lim suffix a (runOne lim site) n 0 s = .fail d b xs) :
    let result := Dynamic.counted lim suffix a (runOne lim site) n 0 s
    Transaction.publish result = .error d ∧ unwind s result = {s with book := b} ∧
      Transaction.Keeps s.book b := by
  have keep := (Dynamic.counted_sound lim suffix a _ (item_sound lim site) n 0).2 s
  rw [bad] at keep
  rw [bad]
  exact ⟨rfl,rfl,keep⟩

/- Controllers emit only their own attempt events. The full child
   accounting trace is verified by result_iff and first_refusal. -/
theorem failed_attempt (lim : Vector) (site : Site V A) (i q a : Nat)
    (s : State (Store V A) Book) (d : Error) (b : Book) (xs : List Dynamic.Event)
    (bad : Dynamic.invoke lim (.instanceAt i s.pos) q a false (runOne lim site i) s =
      .fail d b xs) :
    (xs = [] ∧ b = s.book) ∨
      (xs = [.instanceAt i s.pos] ∧
        ((∃ dim, d = .denied s.pos dim ∧ b = s.book) ∨
          s.book.current .instances + 1 ≤ b.current .instances)) := by
  have keep := (item_sound lim site i).2 (Dynamic.narrow s (.instanceAt i s.pos) q)
  unfold Dynamic.invoke at bad
  split at bad
  · split at bad
    · rename_i dim denial
      obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
      exact Or.inr ⟨rfl,Or.inl ⟨dim,rfl,rfl⟩⟩
    · split at bad
      · rename_i err next ys call
        obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
        rw [call] at keep
        have empty : ys = [] := by
          simp only [runOne] at call
          split at call
          · exact (Result.fail.inj call).2.2.symm
          · exact (Result.fail.inj call).2.2.symm
          · split at call
            · contradiction
            · exact (Result.fail.inj call).2.2.symm
        subst ys
        exact Or.inr ⟨rfl,Or.inr ((keep .instances).1 rfl)⟩
      · rename_i u ys call
        rw [call] at keep
        obtain ⟨_,_,_,_,rfl⟩ := (admitted _ _ _ _ _ _).mp call
        split at bad
        · simp at bad
        · obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
          exact Or.inr ⟨rfl,Or.inr ((keep .instances).1 rfl)⟩
  · obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
    exact Or.inl ⟨rfl,rfl⟩

/- Failure prefix indexed by the actual remaining count and entry
   state. Each successful paid call hands its own result to the next
   constructor. The last paid call may itself have failed. -/
def Issued (lim : Vector) (suffix a n i : Nat) (s : State (Store V A) Book) (q : Nat) : Prop :=
  Counted.ceiling s.pos s.cap suffix n a = some q ∧
  (s.pos ≤ q ∧ q ≤ s.cap ∧ a ≤ q-s.pos) ∧
  ∀ d, need s.book (Dynamic.fee (.instanceAt i s.pos)) d ≤ lim d

inductive PaidPrefix (lim : Vector) (site : Site V A) (suffix a : Nat) :
    Nat → Nat → State (Store V A) Book → List Dynamic.Event → Book → Prop where
  | done {n i s} : PaidPrefix lim site suffix a n i s [] s.book
  | failed {n i s q d b} :
      Issued lim suffix a n i s q →
      Dynamic.invoke lim (.instanceAt i s.pos) q a false (runOne lim site i) s =
        .fail d b [.instanceAt i s.pos] →
      PaidPrefix lim site suffix a (n+1) i s [.instanceAt i s.pos] b
  | next {n i s q u xs b} :
      Issued lim suffix a n i s q →
      Dynamic.invoke lim (.instanceAt i s.pos) q a false (runOne lim site i) s =
        .ok u [.instanceAt i s.pos] →
      PaidPrefix lim site suffix a n (i+1) u xs b →
      PaidPrefix lim site suffix a (n+1) i s (.instanceAt i s.pos :: xs) b

theorem locate_paid (lim : Vector) (site : Site V A) (suffix a n i : Nat)
    (s : State (Store V A) Book) (paid : List Dynamic.Event) (b : Book)
    (hist : PaidPrefix lim site suffix a n i s paid b) (j : Nat) (e : Dynamic.Event)
    (atIndex : paid[j]? = some e) :
    ∃ (u : State (Store V A) Book) (q : Nat),
      e = .instanceAt (i+j) u.pos ∧ Issued lim suffix a (n-(j+1)) (i+j) u q := by
  induction hist generalizing j with
  | done => simp at atIndex
  | @failed n i s q d b issued _ =>
    cases j with
    | zero =>
      have eq : Dynamic.Event.instanceAt i s.pos = e := Option.some.inj atIndex
      exact ⟨s,q,eq.symm,by rw [show n+1-(0+1) = n by omega]; exact issued⟩
    | succ => simp at atIndex
  | @next n i s q u xs b issued _ _ ih =>
    cases j with
    | zero =>
      have eq : Dynamic.Event.instanceAt i s.pos = e := Option.some.inj atIndex
      exact ⟨s,q,eq.symm,by rw [show n+1-(0+1) = n by omega]; exact issued⟩
    | succ j =>
      rw [show i+(j+1) = i+1+j by omega,show n+1-(j+1+1) = n-(j+1) by omega]
      exact ih j atIndex

theorem charged_failure (lim : Vector) (site : Site V A) (suffix a n i q : Nat)
    (s : State (Store V A) Book) (d : Error) (b : Book)
    (ceiling : Counted.ceiling s.pos s.cap suffix n a = some q)
    (bad : Dynamic.invoke lim (.instanceAt i s.pos) q a false (runOne lim site i) s =
      .fail d b [.instanceAt i s.pos])
    (paid : s.book.current .instances + 1 ≤ b.current .instances) :
    Issued lim suffix a n i s q := by
  unfold Dynamic.invoke at bad
  split at bad
  · rename_i fit
    split at bad
    · have same := (Result.fail.inj bad).2.1
      rw [same] at paid
      omega
    · rename_i granted
      exact ⟨ceiling,fit,(grant _ _ _).mp granted⟩
  · simp at bad

theorem failed_count (lim : Vector) (site : Site V A) (suffix a n i : Nat)
    (s : State (Store V A) Book) (d : Error) (b : Book) (xs : List Dynamic.Event)
    (bad : Dynamic.counted lim suffix a (runOne lim site) n i s = .fail d b xs) :
    xs.length ≤ n ∧
      ∃ paid pending : List Dynamic.Event, xs = paid ++ pending ∧
        PaidPrefix lim site suffix a n i s paid b ∧
        s.book.current .instances + paid.length ≤ b.current .instances ∧
        (pending = [] ∨ ∃ p dim, pending = [.instanceAt (i+paid.length) p] ∧
          d = .denied p dim) := by
  induction n generalizing i s xs with
  | zero =>
    rw [Dynamic.counted] at bad
    split at bad
    · contradiction
    · obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
      exact ⟨Nat.le_refl _,[],[],rfl,.done,Nat.le_refl _,Or.inl rfl⟩
  | succ n ih =>
    rw [Dynamic.counted] at bad
    split at bad
    · obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
      exact ⟨Nat.zero_le _,[],[],rfl,.done,Nat.le_refl _,Or.inl rfl⟩
    · rename_i q eq
      cases first : Dynamic.invoke lim (.instanceAt i s.pos) q a false (runOne lim site i) s with
      | fail err next ys =>
        rw [first] at bad
        obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
        rcases failed_attempt _ _ _ _ _ _ _ _ _ first with ⟨rfl,rfl⟩ | ⟨rfl,h⟩
        · exact ⟨Nat.zero_le _,[],[],rfl,.done,Nat.le_refl _,Or.inl rfl⟩
        · rcases h with ⟨dim,denied,rfl⟩ | paid
          · exact ⟨Nat.succ_le_succ (Nat.zero_le _),[],[.instanceAt i s.pos],rfl,.done,Nat.le_refl _,
              Or.inr ⟨_,dim,rfl,denied⟩⟩
          · exact ⟨Nat.succ_le_succ (Nat.zero_le _),[.instanceAt i s.pos],[],rfl,
              .failed (charged_failure _ _ _ _ _ _ _ _ _ _ eq first paid) first,paid,Or.inl rfl⟩
      | ok u ys =>
        rw [first] at bad
        obtain ⟨fit,bill,v,as',call,_,_,rfl,rfl⟩ := (Dynamic.granted _ _ _ _ _ _ _ _ _).mp first
        have keep := ((item_sound lim site i).2 (Dynamic.narrow s (.instanceAt i s.pos) q)
          .instances).1 rfl
        rw [call] at keep
        change s.book.current .instances + 1 ≤ v.book.current .instances at keep
        obtain ⟨_,_,_,_,rfl⟩ := (admitted _ _ _ _ _ _).mp call
        simp only [Sequences.bind] at bad
        cases next : Dynamic.counted lim suffix a (runOne lim site) n (i+1)
            {v with cap := s.cap} with
        | ok => rw [next] at bad; contradiction
        | fail err last zs =>
          rw [next] at bad
          obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
          obtain ⟨len,paid,pending,rfl,hist,debit,unpaid⟩ := ih (i+1) _ zs next
          change v.book.current .instances + paid.length ≤ _ at debit
          refine ⟨Nat.succ_le_succ len,.instanceAt i s.pos :: paid,pending,rfl,
            .next ⟨eq,fit,bill⟩ first hist,by rw [List.length_cons]; omega,?_⟩
          rw [List.length_cons,show i + (paid.length+1) = i+1+paid.length by omega]
          exact unpaid

theorem outside_rejected (site : Site V A) (i p f : Nat) (h : Header) (a : A)
    (event : LocalEvent) (pos code : Nat) (bad : h.stop < pos)
    (fault : (Funding.reference (site.body i f h a)).2 =
      .error (.localSyntax event (.child pos code))) :
    Funding.reference (dispatch site i p h a (.select f)) =
      ((Funding.reference (site.body i f h a)).1,.error (.child pos code)) := by
  have none : permission site.policy i f h event (.child pos code) = Option.none := by
    cases e : permission site.policy i f h event (.child pos code) with
    | none => rfl
    | some rule =>
      obtain ⟨_,u,c,eq,loc,_⟩ := syntax_only _ _ _ _ _ _ _ e
      obtain ⟨rfl,rfl⟩ := Dynamic.Fault.child.inj eq
      omega
  simp [dispatch,follow_ref,fault,afterBody,none,Funding.reference]

/- A paid inspection followed by a precisely identified event. The
   frame and rule table are fixed independently of the reported cause. -/
def sampleHeader : Header := ⟨some 1,0,8,none⟩

def samplePolicy : Policy where
  path := [5]
  known _ := some 2
  unknown p _ := .reject (.child p 11)
  limit _ := 1
  excess _ := none
  excessCode _ := 12
  localRules := [(⟨2,41,7,123,.fieldStart⟩,13),(⟨2,43,7,124,.atExit⟩,14)]

def sampleEvent : LocalEvent :=
  ⟨stamp samplePolicy 0 2 sampleHeader,41,7,.fieldStart⟩

def sampleSite (e : LocalEvent) (pos code : Nat) : Site Nat Nat where
  policy := samplePolicy
  header _ _ _ _ := .accept sampleHeader
  inspect _ p _ := ⟨p,zero,zero,Dynamic.fee (.boundary p)⟩
  body _ _ _ _ := .reject (.localSyntax e (.child pos code))
  evidence _ x := ⟨x.start,zero,zero,Dynamic.fee (.boundary x.start)⟩
  zeroCode := 15

theorem scoped_controls :
    let check := permission samplePolicy 0 2 sampleHeader
    let stale := {sampleEvent with issued := {sampleEvent.issued with index := 1}}
    let atEnd := {sampleEvent with source := 43, location := Location.atExit}
    check sampleEvent (.child 99 123) = none ∧
    check sampleEvent (.child 8 123) = none ∧
    check sampleEvent (.child 0 99) = none ∧
    check {sampleEvent with source := 42} (.child 0 123) = none ∧
    check stale (.child 0 123) = none ∧
    check {sampleEvent with issued := {sampleEvent.issued with key := some 2}}
      (.child 0 123) = none ∧
    check sampleEvent (.denied 0 .steps) = none ∧
    check sampleEvent (.child 0 123) = some 13 ∧
    check atEnd (.child 8 124) = some 14 ∧
    check atEnd (.child 7 124) = none := by decide

theorem outside_control :
    let s : State (Store Nat Nat) Book := ⟨0,8,⟨[],0⟩,initial⟩
    let run := runOne (fun _ => 2) (sampleSite sampleEvent 99 123) 0 s
    Transaction.publish run = .error (.child 99 123) ∧
      (Transaction.spent run).current .steps = 1 ∧ (unwind s run).staged = s.staged :=
  ⟨rfl,rfl,rfl⟩

theorem recovered_control :
    let s : State (Store Nat Nat) Book := ⟨0,8,⟨[],17⟩,initial⟩
    let site := sampleSite sampleEvent 0 123
    let pass := runOne (fun _ => 2) site 0 s
    let short := runOne (fun _ => 1) site 0 s
    let skipped : Item Nat := ⟨some 2,some 1,0,8,.skip 13 7⟩
    Transaction.publish pass = .ok (8,⟨[skipped],17⟩) ∧
    (Transaction.spent pass).current .steps = 2 ∧
    Transaction.publish short = .error (.denied 0 .steps) ∧
    (Transaction.spent short).current .steps = 1 ∧ (unwind s short).staged = s.staged :=
  ⟨rfl,rfl,rfl,rfl,rfl⟩

/- NI-P13/18. The sibling observes the pre-body facts, the exact
   frame end, one outer disposition and the charge of the complete
   prefix. Nested body effects have no other export at this point. -/
def omission (s : State (Store V A) Book) (h : Header) (f rule reason : Nat) : Item V :=
  ⟨some f,h.key,s.pos,h.stop,.skip rule reason⟩

def localCost (site : Site V A) (s : State (Store V A) Book)
    (i f : Nat) (h : Header) (x : Item V) : List Prefixes.Event :=
  (Funding.reference (site.header i s.pos s.cap s.staged.facts)).1 ++
    site.inspect i s.pos h :: ((Funding.reference (site.body i f h s.staged.facts)).1 ++
      [site.evidence i x])

theorem resumes_iff (lim : Vector) (site : Site V A) (i f : Nat)
    (s t : State (Store V A) Book) (h : Header) (event : LocalEvent)
    (d : Error) (rule : Nat) (xs : List Dynamic.Event)
    (index : i = s.staged.committed.length)
    (framed : (Funding.reference (site.header i s.pos s.cap s.staged.facts)).2 = .ok h)
    (fit : s.pos ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ s.cap)
    (selected : classify site.policy s.pos h s.staged.committed = .select f)
    (bad : (Funding.reference (site.body i f h s.staged.facts)).2 =
      .error (.localSyntax event d))
    (allow : permission site.policy i f h event d = some rule) (positive : s.pos < h.stop) :
    runOne lim site i s = .ok t xs ↔
      let x := omission s h f rule event.reason
      let bill := localCost site s i f h x
      (∀ k, Prefixes.required s.book bill k ≤ lim k) ∧
      t = ⟨h.stop,s.cap,⟨s.staged.committed ++ [x],s.staged.facts⟩,
        Prefixes.finish s.book bill⟩ ∧ xs = [] := by
  let x := omission s h f rule event.reason
  let bill := localCost site s i f h x
  have ref : Funding.reference (request site i s.pos s.cap s.staged) =
      (bill,.ok ⟨x,s.staged.facts⟩) := by
    simp only [request,if_pos index,follow_ref,framed,examine,if_pos fit,
      Funding.reference,selected,dispatch,bad,afterBody,allow,if_pos positive,skip,record] <;> rfl
  rw [successful]
  constructor
  · rintro ⟨b,r,pay,_,ret,ev⟩
    have ok := (Funding.result_iff _ _ _ _ _).mp pay
    rw [ref] at ok
    obtain ⟨funded,book,result⟩ := ok
    have eq : (⟨x,s.staged.facts⟩ : Receipt V A) = r := Except.ok.inj result
    rw [← book,← eq] at ret
    exact ⟨funded,ret,ev⟩
  · rintro ⟨funded,ret,ev⟩
    refine ⟨Prefixes.finish s.book bill,⟨x,s.staged.facts⟩,?_,
      ⟨rfl,Nat.le_of_lt positive,fit.2.2⟩,ret,ev⟩
    rw [Funding.result_iff,ref]
    exact ⟨funded,rfl,rfl⟩

theorem no_catch (lim : Vector) (site : Site V A) (i f : Nat)
    (s : State (Store V A) Book) (h : Header) (event : LocalEvent) (d : Error)
    (index : i = s.staged.committed.length)
    (framed : (Funding.reference (site.header i s.pos s.cap s.staged.facts)).2 = .ok h)
    (fit : s.pos ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ s.cap)
    (selected : classify site.policy s.pos h s.staged.committed = .select f)
    (bad : (Funding.reference (site.body i f h s.staged.facts)).2 =
      .error (.localSyntax event d))
    (reject : permission site.policy i f h event d = none ∨ h.stop ≤ s.pos) :
    (∀ t xs, runOne lim site i s ≠ .ok t xs) ∧
    let plan := request site i s.pos s.cap s.staged
    (∀ k, Prefixes.required s.book (Funding.reference plan).1 k ≤ lim k) →
      runOne lim site i s = .fail d (Prefixes.finish s.book (Funding.reference plan).1) [] := by
  have ref : (Funding.reference (request site i s.pos s.cap s.staged)).2 = .error d := by
    simp only [request,if_pos index,follow_ref,framed,examine,if_pos fit,
      Funding.reference,selected,dispatch,bad,afterBody]
    cases allow : permission site.policy i f h event d with
    | none => rfl
    | some rule =>
      have small := reject.resolve_left (by simp [allow])
      simp [Nat.not_lt.mpr small,Funding.reference]
  obtain ⟨closed,rejects⟩ := Funding.rejection _ s.book d ref lim
  constructor
  · intro t xs ok
    obtain ⟨b,r,pay,_⟩ := (successful _ _ _ _ _ _).mp ok
    exact closed b r pay
  · dsimp only
    intro enough
    simp only [runOne,rejects enough]

/- RX-P3. Induct over committed history, keeping the full raw prefix
   for ranking and the stable subsequence for every value projection. -/
theorem selected_rank (policy : Policy) (p f : Nat) (h : Header) (xs : List (Item V))
    (picked : classify policy p h xs = .select f) : rank f xs ≤ policy.limit f := by
  let test := fun g =>
    if rank g xs ≤ policy.limit g then Route.select g
    else match policy.excess g with
      | some (rule,reason) => Route.skip (some g) rule reason
      | none => Route.reject (.child p (policy.excessCode g))
  have enough : ∀ g, test g = .select f → rank f xs ≤ policy.limit f := by
    intro g eq
    unfold test at eq
    split at eq
    · rename_i room
      obtain rfl := Route.select.inj eq
      exact room
    · split at eq <;> contradiction
  cases blocked : h.mandatory with
  | some => simp [classify,blocked] at picked
  | none =>
    cases hit : policy.known h.key with
    | some g =>
      exact enough g (by simpa only [classify,blocked,hit] using picked)
    | none =>
      cases k : policy.unknown p h.key with
      | fallback g =>
        exact enough g (by simpa only [classify,blocked,hit,k,unrecognized] using picked)
      | ignore => simp [classify,blocked,hit,k,unrecognized] at picked
      | reject => simp [classify,blocked,hit,k,unrecognized] at picked

theorem keep_has_room (site : Site V A) (i p q f : Nat) (o : Store V A) (r : Receipt V A)
    (v : V) (trans : Transition site i p q o r)
    (slot : r.item.field = some f) (value : r.item.action = .keep v) :
    rank f o.committed ≤ site.policy.limit f := by
  obtain ⟨_,h,_,_,eff⟩ := trans
  generalize chosen : classify site.policy p h o.committed = route at eff
  cases eff with
  | bypass => contradiction
  | recover => contradiction
  | accept _ =>
    obtain rfl := Option.some.inj slot
    exact selected_rank _ _ _ _ _ chosen

def Ranked (policy : Policy) (xs : List (Item V)) : Prop :=
  ∀ f, kept (framed f xs) = first (policy.limit f) f xs

theorem ranked_step (site : Site V A) (i p q : Nat) (o : Store V A) (r : Receipt V A)
    (trans : Transition site i p q o r) (inv : Ranked site.policy o.committed) :
    Ranked site.policy (o.committed ++ [r.item]) := by
  intro f
  by_cases full : site.policy.limit f < rank f o.committed
  · rw [stable,no_replacement _ _ _ _ full,inv f]
    by_cases matchSlot : r.item.field = some f
    · cases action : r.item.action with
      | keep v =>
        exact False.elim (Nat.not_le.mpr full (keep_has_room _ _ _ _ _ _ _ v trans matchSlot action))
      | skip => simp [framed,matchSlot,kept,action]
    · simp [framed,matchSlot,kept]
  · have bound : (framed f (o.committed ++ [r.item])).length ≤ site.policy.limit f := by
      have room := Nat.le_of_not_lt full
      unfold rank at room
      by_cases good : r.item.field = some f
      · simpa [framed,good] using room
      · have le := Nat.le_trans (Nat.le_succ _) room
        simpa [framed,good] using le
    rw [first,List.take_of_length_le bound]

theorem ranked_history (site : Site V A) (i p z : Nat) (o t : Store V A)
    (ws : List Nat) (items : List (Item V)) (xs : List Dynamic.Event)
    (hist : History site i p o ws z t items xs) (inv : Ranked site.policy o.committed) :
    Ranked site.policy t.committed := by
  induction hist with
  | done => exact inv
  | step trans _ _ ih => exact ih (ranked_step _ _ _ _ _ _ trans inv)

theorem first_projection (site : Site V A) (i p z : Nat) (o t : Store V A)
    (ws : List Nat) (items : List (Item V)) (xs : List Dynamic.Event)
    (hist : History site i p o ws z t items xs) (fresh : o.committed = []) (f : Nat) :
    let effective := Projection.project f 0 t.committed
    effective.map Prod.snd = first (site.policy.limit f) f t.committed ∧
    effective.length ≤ site.policy.limit f := by
  have ranked := ranked_history _ _ _ _ _ _ _ _ _ hist
    (fun g => by simp [fresh,framed,first])
  dsimp only
  have eq := (Projection.values f 0 t.committed).trans (ranked f)
  refine ⟨eq,?_⟩
  have bound := first_limit (site.policy.limit f) f t.committed
  rw [← eq,List.length_map] at bound
  exact bound

/- RX-P4. Starting at the already returned prefix, inspect one excess
   alias. Its positive span, mandatory priority and new parent extent
   have been checked independently. No body action appears in the bill. -/
theorem append_excess (lim : Vector) (site : Site V A) (i f rule reason : Nat)
    (s : State (Store V A) Book) (h : Header)
    (index : i = s.staged.committed.length)
    (fr : (Funding.reference (site.header i s.pos s.cap s.staged.facts)).2 = .ok h)
    (fit : s.pos ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ s.cap)
    (pos : s.pos < h.stop) (clear : h.mandatory = none)
    (alias : site.policy.known h.key = some f)
    (full : site.policy.limit f < rank f s.staged.committed)
    (permit : site.policy.excess f = some (rule,reason)) :
    let x := omission s h f rule reason
    let bill := (Funding.reference (site.header i s.pos s.cap s.staged.facts)).1 ++
      [site.inspect i s.pos h,site.evidence i x]
    (∀ k, Prefixes.required s.book bill k ≤ lim k) →
      ∃ t, runOne lim site i s = .ok t [] ∧ t.pos = h.stop ∧ t.cap = s.cap ∧
        t.staged.committed = s.staged.committed ++ [x] ∧ t.staged.facts = s.staged.facts ∧
        t.book = Prefixes.finish s.book bill ∧ Transaction.Keeps s.book t.book ∧
        (∀ g, kept (framed g t.staged.committed) = kept (framed g s.staged.committed)) ∧
        rank f t.staged.committed = rank f s.staged.committed + 1 := by
  let x := omission s h f rule reason
  let bill := (Funding.reference (site.header i s.pos s.cap s.staged.facts)).1 ++
    [site.inspect i s.pos h,site.evidence i x]
  let t := update s (Prefixes.finish s.book bill) ⟨x,s.staged.facts⟩
  have route : classify site.policy s.pos h s.staged.committed = .skip (some f) rule reason := by
    simp [classify,clear,alias,Nat.not_le.mpr full,permit]
  have ref : Funding.reference (request site i s.pos s.cap s.staged) =
      (bill,.ok ⟨x,s.staged.facts⟩) := by
    simp only [request,if_pos index,follow_ref,fr,examine,if_pos fit,
      Funding.reference,route,dispatch,skip,if_pos pos,record] <;> rfl
  intro _ _ paid
  have ok : runOne lim site i s = .ok t [] := by
    apply (successful _ _ _ _ _ _).mpr
    refine ⟨Prefixes.finish s.book bill,⟨x,s.staged.facts⟩,?_,
      ⟨rfl,Nat.le_of_lt pos,fit.2.2⟩,rfl,rfl⟩
    rw [Funding.result_iff,ref]
    exact ⟨paid,rfl,rfl⟩
  have keep := (item_sound lim site i).2 s
  rw [ok] at keep
  refine ⟨t,ok,rfl,rfl,rfl,rfl,rfl,keep,?_,next_rank f s.staged.committed x rfl⟩
  intro g
  change kept (framed g (s.staged.committed ++ [x])) = _
  rw [stable]
  by_cases eq : f = g
  · simp [framed,x,omission,eq,kept]
  · simp [framed,x,omission,eq,kept]

/- NI-P10/13. The continuation is arbitrary, including a second failure.
   It sees the original absolute end and post-recovery ledger. -/
theorem sibling (lim : Vector) (site : Site V A) (i f : Nat)
    (s t : State (Store V A) Book) (h : Header) (event : LocalEvent)
    (d : Error) (rule : Nat) (xs : List Dynamic.Event)
    (index : i = s.staged.committed.length)
    (fr : (Funding.reference (site.header i s.pos s.cap s.staged.facts)).2 = .ok h)
    (fit : s.pos ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ s.cap)
    (selected : classify site.policy s.pos h s.staged.committed = .select f)
    (bad : (Funding.reference (site.body i f h s.staged.facts)).2 =
      .error (.localSyntax event d))
    (allow : permission site.policy i f h event d = some rule) (pos : s.pos < h.stop)
    (ok : runOne lim site i s = .ok t xs) (next : Dynamic.Action (Store V A)) :
    let x := omission s h f rule event.reason
    let bill := localCost site s i f h x
    Sequences.bind (runOne lim site i s) next =
      next ⟨h.stop,s.cap,⟨s.staged.committed ++ [x],s.staged.facts⟩,
        Prefixes.finish s.book bill⟩ := by
  obtain ⟨_,ret,rfl⟩ := (resumes_iff lim site i f s t h event d rule xs
    index fr fit selected bad allow pos).mp ok
  have empty : ∀ r : Result (Store V A) Book Dynamic.Fault Dynamic.Event, prepend [] r = r := by
    intro r
    cases r <;> rfl
  rw [ok,ret,Sequences.bind,empty]

theorem repeatable (f n : Nat) (xs : List (Item V)) :
    first n f ((framed f xs).take n) = first n f xs := by
  have same : framed f ((framed f xs).take n) = (framed f xs).take n := by
    apply List.filter_eq_self.mpr
    intro x mem
    exact (List.mem_filter.mp (List.mem_of_mem_take mem)).2
  rw [first,same,List.take_of_length_le (by rw [List.length_take]; omega)] <;> rfl

end Receivers
