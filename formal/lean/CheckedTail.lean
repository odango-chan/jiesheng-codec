import PaidTail

namespace CheckedTail
open Budget Coverage Comparisons PaidTail Continuation Decomposition Octets

/- A-F2. An admitted receive-only IgnoreSuffix layout with an unsigned
   octet length, one required unsigned octet and a discard record.
   Charge each scalar's entry and read separately. Derive the child's
   exclusive end from the paid length, never from the assertion.
   The parent cap is already narrowed for required siblings. -/
abbrev Output := Comparisons.Outcome Data
abbrev Read := Child Data Reason

def event (p : Nat) (s : Data) : Prefixes.Event :=
  ⟨p,zero,zero,demand ⟨Budget.initial,s.seen⟩ ⟨.input,p,8,8,0,0⟩⟩

def observed (bs : Bytes) (p : Nat) (s : Data) : Output :=
  let bits := BitSlice.slice bs p 8
  let seen := (Coverage.pay ⟨Budget.initial,s.seen⟩ ⟨.input,p,8,8,0,0⟩).seen
  ⟨p+8,{s with prefixValue := .data bits,seen := seen},ScalarOrder.number ⟨false,false⟩ bits⟩

def octet (bs : Bytes) (cap : Nat) : Read := fun p s =>
  .pay (charge p) fun _ =>
    if p+8 ≤ cap ∧ cap ≤ bs.length*8 then
      .pay (event p s) fun _ => .accept (observed bs p s)
    else .reject (.inner (.child p))

def pair (first second : Output) : Effect :=
  .accept {second with data := {second.data with
    prefixValue := .pair first.data.prefixValue second.data.prefixValue}}

def required (bs : Bytes) (stop : Nat) (first : Output) : Read := fun p s =>
  plug (pass (pair first)) (octet bs stop p s)

def bound (first : Output) := first.stop + first.value*8

def remainder (first : Output) : Site :=
  ⟨bound first,bound first-(first.stop+8),0,0⟩

def after (bs : Bytes) (cap : Nat) (first : Output) : Effect :=
  .pay (charge first.stop) fun _ =>
    if bound first ≤ cap ∧ cap ≤ bs.length*8 then
      attach (remainder first) (required bs (bound first) first) first.stop first.data
    else .reject (.inner (.overrun first.stop))

def target (bs : Bytes) (cap : Nat) : Read := fun p s =>
  plug (pass (after bs cap)) (octet bs cap p s)

theorem unavailable (bs : Bytes) (cap : Nat) (first : Output) (short : bs.length*8 < bound first) :
    Funding.reference (after bs cap first) =
      ([charge first.stop],.error (.inner (.overrun first.stop))) := by
  have denied : ¬ (bound first ≤ cap ∧ cap ≤ bs.length*8) := by omega
  simp [after,denied,Funding.reference]

theorem scalar (bs : Bytes) (cap p : Nat) (s : Data) (x : Output)
    (ok : (Funding.reference (octet bs cap p s)).2 = .ok x) :
    p+8 ≤ cap ∧ cap ≤ bs.length*8 ∧ x = observed bs p s ∧
      (Funding.reference (octet bs cap p s)).1 = [charge p,event p s] := by
  by_cases avail : p+8 ≤ cap ∧ cap ≤ bs.length*8
  · simp only [octet,Funding.reference,if_pos avail,Except.ok.injEq] at ok
    exact ⟨avail.1,avail.2,ok.symm,by simp [octet,avail,Funding.reference]⟩
  · simp [octet,avail,Funding.reference] at ok

theorem passed {X Y D : Type} (op : Funding.Program X D)
    (k : X → Funding.Program Y D) (y : Y)
    (ok : (Funding.reference (plug (pass k) op)).2 = .ok y) :
    ∃ x, (Funding.reference op).2 = .ok x ∧ (Funding.reference (k x)).2 = .ok y := by
  rw [logical] at ok
  cases ret : (Funding.reference op).2 with
  | error => simp [ret,pass,Funding.reference] at ok
  | ok x => exact ⟨x,rfl,by simpa only [ret,pass] using ok⟩

def finish (first second : Output) : Output :=
  {second with data := {second.data with
    prefixValue := .pair first.data.prefixValue second.data.prefixValue}}

theorem closes (r : Site) (x y : Output)
    (ok : (Funding.reference (tail r x)).2 = .ok y) :
    x.stop ≤ r.stop ∧ y.stop = r.stop ∧ y.value = x.value ∧
    y.data.prefixValue = x.data.prefixValue ∧
    y.data.records = if x.stop = r.stop then x.data.records
      else x.data.records ++ [⟨x.stop,r.stop,none⟩] := by
  by_cases fits : x.stop ≤ r.stop
  · by_cases same : x.stop = r.stop
    · simp [tail,same,Funding.reference] at ok
      subst y
      exact ⟨fits,same,rfl,rfl,by rw [if_pos same]⟩
    · simp [tail,fits,same,Funding.reference] at ok
      subst y
      exact ⟨fits,rfl,rfl,rfl,by rw [if_neg same]; rfl⟩
  · simp [tail,fits,Funding.reference] at ok

theorem physical (bs : Bytes) (cap p : Nat) (s : Data) (y : Output)
    (ok : (Funding.reference (target bs cap p s)).2 = .ok y) :
    let first := observed bs p s
    let second := observed bs (p+8) first.data
    Reads bs (.pair (.raw 8) (.raw 8)) p y.data.prefixValue (p+8+8) ∧
    p+8+8 ≤ y.stop ∧ y.stop = p+8+first.value*8 ∧ y.stop ≤ cap ∧ cap ≤ bs.length*8 ∧
    y.value = second.value ∧ y.data.records = if p+8+8 = y.stop then s.records
      else s.records ++ [⟨p+8+8,y.stop,none⟩] := by
  obtain ⟨x,left,rest⟩ := passed _ _ _ ok
  obtain ⟨lo,avail,rfl,_⟩ := scalar _ _ _ _ _ left
  let first := observed bs p s
  let e := bound first
  have cut : e ≤ cap := by
    apply Nat.le_of_not_lt
    intro large
    have h : ¬ e ≤ cap := Nat.not_le.mpr large
    change (Funding.reference (after bs cap first)).2 = _ at rest
    change ¬ bound first ≤ cap at h
    simp [after,h,Funding.reference] at rest
  change (Funding.reference (after bs cap first)).2 = _ at rest
  have guard : bound first ≤ cap ∧ cap ≤ bs.length*8 := ⟨cut,avail⟩
  simp only [after,Funding.reference,if_pos guard] at rest
  change (Funding.reference (plug (pass (tail (remainder first)))
    (required bs (bound first) first first.stop first.data))).2 = .ok y at rest
  obtain ⟨value,req,closed⟩ := passed _ _ _ rest
  change (Funding.reference (plug (pass (pair first))
    (octet bs (bound first) first.stop first.data))).2 = .ok value at req
  obtain ⟨z,body,paired⟩ := passed _ _ _ req
  obtain ⟨fit,_,rfl,_⟩ := scalar _ _ _ _ _ body
  have eq : finish first (observed bs first.stop first.data) = value := Except.ok.inj paired
  subst value
  obtain ⟨before,last,val,tr,recs⟩ := closes _ _ _ closed
  change y.stop = e at last
  change p+8+8 ≤ e at before
  dsimp only
  rw [last]
  refine ⟨?_,before,rfl,cut,avail,val,recs⟩
  rw [tr]
  exact .pair (.raw (Nat.le_trans lo avail)) (.raw (Nat.le_trans before (Nat.le_trans cut avail)))

theorem measured_exit (bs : Bytes) (cap i : Nat) (rs : List Returns.Binding)
    (lim : Vector) (b c : Book) (s t : Exit Data)
    (ok : Funding.actual lim b (step rs i s (target bs cap)) = (c,.result (.ok t))) :
    Reads bs (.pair (.raw 8) (.raw 8)) s.pos t.data.prefixValue (s.pos+8+8) ∧
    s.pos+8+8 ≤ t.pos ∧ t.pos ≤ cap ∧ t.pos ≤ bs.length*8 ∧
    (t.history i).start = s.pos ∧ (t.history i).stop = t.pos ∧
    (∀ q ∈ rs, max q.carrier q.target = i → 0 < q.unit →
      (t.history q.target).stop =
        (t.history q.target).start + (t.history q.carrier).value*q.unit) ∧
    t.data.records = if s.pos+8+8 = t.pos then s.data.records
      else s.data.records ++ [⟨s.pos+8+8,t.pos,none⟩] := by
  obtain ⟨start,last,_,matched⟩ := cursor _ _ _ _ _ _ _ _ ok
  obtain ⟨_,x,body,rfl,_⟩ := (step_ok _ _ _ _ _ _ _ _).mp ok
  have hit := ((Funding.result_iff _ _ _ _ _).mp body).2.2
  obtain ⟨trace,lo,_,hi,avail,_,recorded⟩ := physical _ _ _ _ _ hit
  exact ⟨trace,lo,hi,Nat.le_trans hi avail,start,last,matched,recorded⟩

theorem no_repair (bs : Bytes) (cap i : Nat) (rs : List Returns.Binding)
    (lim : Vector) (b c : Book) (s : Exit Data) (err : Comparisons.Fault Reason)
    (bad : Funding.actual lim b (target bs cap s.pos s.data) = (c,.result (.error err))) :
    Funding.actual lim b (step rs i s (target bs cap)) = (c,.result (.error err)) :=
  forward_failure _ _ _ _ _ _ bad

theorem no_repair_on_denial (bs : Bytes) (cap i : Nat) (rs : List Returns.Binding)
    (lim : Vector) (b c : Book) (s : Exit Data) (p : Nat) (dim : Dim)
    (denied : Funding.actual lim b (target bs cap s.pos s.data) = (c,.refused p dim)) :
    Funding.actual lim b (step rs i s (target bs cap)) = (c,.refused p dim) :=
  no_catch _ _ _ _ _ _ _ denied

/- The receive carrier is an observed assertion, not an outer
   length prefix. An outgoing caller may independently assert the
   new length or request fresh derivation. -/
def start : Exit Data :=
  ⟨0,⟨fun _ _ => false,.absent,[]⟩,fun _ => ⟨0,0,0⟩⟩

def receive (bs : Bytes) :=
  schedule [⟨0,1,8⟩] 0 [octet bs (bs.length*8),target bs (bs.length*8)] start

def emit (value : Nat) (assertion : Option Nat) :=
  Envelope.send Envelope.octet 0 24
    (.seq (.word ⟨false,false⟩ 8 1) (.word ⟨false,false⟩ 8 value)) assertion [0#8,0#8,0#8]

def view (exit : Exit Data) :=
  (exit.pos,(exit.history 0).value,(exit.history 1).value,
    exit.data.records.map fun x => (x.first,x.stop))

def run (limit : Nat) (bs : Bytes) :=
  Funding.actual (fun d => if d = .steps then limit else 4) Budget.initial (receive bs)

def application (limit : Nat) (bs : Bytes) :=
  match (run limit bs).2 with
  | .result (.ok x) => some (view x)
  | _ => none

/- A second, independent call, with no receive-side record or leftover
   bytes in the requested value. Keeping the observed assertion is an
   explicit caller decision. -/
def resend (bs : Bytes) (keep : Bool) :=
  match (run 37 bs).2 with
  | .result (.ok x) =>
    emit (x.history 1).value (if keep then some (x.history 0).value else none)
  | _ => none

theorem fixture :
    let wire := [3#8,2#8,7#8,255#8]
    let ok := run 37 wire
    application 37 wire = some (32,3,7,[(24,32)]) ∧
    ok.1.current .input = 4 ∧ ok.1.current .steps = 37 ∧
    (run 37 [2#8,2#8,7#8,255#8]).2 = .result (.error (.length 0)) ∧
    (run 37 [3#8,2#8,7#8]).2 = .result (.error (.inner (.overrun 16))) ∧
    (run 36 wire).2 = .refused 32 .steps ∧ (run 35 wire).2 = .refused 24 .steps ∧
    (run 35 wire).1.current .input = 3 ∧
    resend wire false = some ([2#8,1#8,7#8],24) ∧ resend wire true = none ∧
    resend [2#8,2#8,7#8,255#8] false = none :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

end CheckedTail
