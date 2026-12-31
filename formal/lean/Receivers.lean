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

structure Policy where
  known : Option Nat → Option Nat
  unknown : Nat → Option Nat → Route
  limit : Nat → Nat
  excess : Nat → Option (Nat × Nat)
  excessCode : Nat → Nat
  localRules : List (Nat × Nat × Nat)

def lookup (f reason : Nat) : List (Nat × Nat × Nat) → Option Nat
  | [] => none
  | (g,r,id) :: rows => if f = g ∧ reason = r then some id else lookup f reason rows

theorem listed (f reason id : Nat) (rows : List (Nat × Nat × Nat))
    (hit : lookup f reason rows = some id) : (f,reason,id) ∈ rows := by
  induction rows with
  | nil => contradiction
  | cons row rows ih =>
    obtain ⟨g,r,k⟩ := row
    rw [lookup] at hit
    split at hit
    · rename_i same
      obtain ⟨rfl,rfl⟩ := same
      obtain rfl := Option.some.inj hit
      simp
    · exact List.mem_cons_of_mem _ (ih hit)

variable {V A X Y D : Type}

def classify (policy : Policy) (p : Nat) (h : Header) (xs : List (Item V)) : Route :=
  match h.mandatory with
  | some d => .reject d
  | none =>
    let route := match policy.known h.key with
      | some f => Route.select f
      | none => policy.unknown p h.key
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
    Funding.Program (Nat × V × A) (Recovery.Fault Error)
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
    Except (Recovery.Fault Error) (Nat × V × A) → Program (Receipt V A)
  | .ok (q,v,b) =>
    if q = h.stop then record site i ⟨some f,h.key,p,q,.keep v⟩ b
    else .reject (.trailing q)
  | .error (.terminal d) => .reject d
  | .error (.localSyntax reason d) =>
    match lookup f reason site.policy.localRules with
    | none => .reject d
    | some rule =>
      if p < h.stop then skip site i p h (some f) rule reason a else .reject d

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
    (permit : site.policy.unknown p h.key = .skip none rule reason)
    (positive : p < h.stop) :
    dispatch site i p h o.facts (classify site.policy p h o.committed) =
      record site i ⟨none,h.key,p,h.stop,.skip rule reason⟩ o.facts := by
  simp [classify,clear,miss,permit,dispatch,skip,positive]

theorem terminal (site : Site V A) (i p f : Nat) (h : Header) (a : A) (d : Error)
    (bad : (Funding.reference (site.body i f h a)).2 = .error (.terminal d)) :
    Funding.reference (dispatch site i p h a (.select f)) =
      ((Funding.reference (site.body i f h a)).1,.error d) := by
  simp [dispatch,follow_ref,bad,afterBody,Funding.reference]

theorem local_recovery (site : Site V A) (i p f : Nat) (h : Header) (a : A) (d : Error)
    (reason : Nat)
    (bad : (Funding.reference (site.body i f h a)).2 = .error (.localSyntax reason d))
    (r : Receipt V A) (recover :
      (Funding.reference (dispatch site i p h a (.select f))).2 = .ok r) :
    ∃ rule, (f,reason,rule) ∈ site.policy.localRules ∧ p < h.stop ∧
      r.item = ⟨some f,h.key,p,h.stop,.skip rule reason⟩ ∧ r.facts = a ∧
      (Funding.reference (dispatch site i p h a (.select f))).1 =
        (Funding.reference (site.body i f h a)).1 ++ [site.evidence i r.item] := by
  cases hit : lookup f reason site.policy.localRules with
  | none => simp [dispatch,follow_ref,bad,afterBody,hit,Funding.reference] at recover
  | some rule =>
    by_cases pos : p < h.stop
    · have eq : (⟨⟨some f,h.key,p,h.stop,.skip rule reason⟩,a⟩ : Receipt V A) = r := by
        simpa [dispatch,follow_ref,bad,afterBody,hit,pos,skip,record,Funding.reference] using recover
      subst r
      refine ⟨rule,listed _ _ _ _ hit,pos,rfl,rfl,?_⟩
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

end Receivers
