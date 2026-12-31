import PaidProbe

namespace ActualInspect
open Budget InputBudget ActualProbe Receivers PaidProbe

/- ER-P3. One fixed, authorized counted continuation of a pending
   diagnostic in a single owner. The ordinary frame policy and
   evidence tariff are shared with RepeatCoverage. Each actual header
   starts at the paid predecessor's return. Never expose its history
   or a child value at the public terminal. -/
structure Rule where
  sites : RepeatCoverage.Sites
  path : NestedItems.Path
  flat : ∀ f, (sites path).children f = none
  priority : Nat → Nat
  site : Nat → Located.Site
  tariff : Demand
  same : ∀ i x, (sites path).evidence i x = ⟨x.start,zero,zero,tariff⟩

abbrev Ledger := Coverage.Ledger
abbrev Entry := NestedItems.Entry

def owner (r : Rule) : Owner :=
  let src := r.sites r.path
  ⟨NestedItems.scopedPolicy (RepeatCoverage.covered r.sites) r.path,
    src.framing,src.inspect,src.table,r.priority,r.site,fun _ => r.tariff⟩

inductive End where
  | invalid (cause : Error)
  | refused (p : Nat) (dim : Dim)
  | protocol (fault : Diagnosis.Fault)

abbrev Reply := Ledger × Except End Entry

def record (r : Rule) (lim : Vector) (s : Ledger) (i : Nat) (x : Entry) : Reply :=
  let receipt := RepeatCoverage.settle lim s ((r.sites r.path).evidence i x) x
  (receipt.1,match receipt.2 with
    | .refused p dim => .error (.refused p dim)
    | .result (.error d) => .error (.invalid d)
    | .result (.ok done) => .ok done.item)

def recover (r : Rule) (lim : Vector) (s : Ledger) (i p f : Nat)
    (h : Header) (e : LocalEvent) (err : Error) (pending : Diagnosis.Fault) : Reply :=
  let policy := (owner r).policy
  match permission policy i f h e err with
  | none => (s,.error (.protocol (Diagnosis.best pending (Candidate (owner r) i f e err))))
  | some rule =>
    if p < h.stop then record r lim s i ⟨some f,h.key,p,h.stop,.skip rule e.reason⟩
    else (s,.error (.invalid err))

def selected (r : Rule) (lim : Vector) (wire : Bits) (s : Ledger) (xs : List Entry)
    (p f : Nat) (h : Header) (pending : Diagnosis.Fault) : Reply :=
  match execute lim s (checkBody (owner r) xs f h wire) with
  | (t,.refused j dim) => (t,.error (.refused j dim))
  | (t,.result (.error (.terminal err))) => (t,.error (.invalid err))
  | (t,.result (.error (.localSyntax e err))) => recover r lim t xs.length p f h e err pending
  | (t,.result (.ok (q,v,()))) =>
    if q = h.stop then record r lim t xs.length ⟨some f,h.key,p,q,.keep (.fields v)⟩
    else (t,.error (.invalid (.trailing q)))

def inspectAt (r : Rule) (lim : Vector) (wire : Bits) (s : Ledger) (xs : List Entry)
    (p cap : Nat) (pending : Diagnosis.Fault) : Reply :=
  let o := owner r
  match execute lim s (head o wire p cap) with
  | (t,.refused j dim) => (t,.error (.refused j dim))
  | (t,.result (.error err)) => (t,.error (.invalid err))
  | (t,.result (.ok h)) =>
    let e := fee o xs p h
    let debit := price t e
    let prior := Prefixes.release t.book debit
    match scan lim prior debit.demand order with
    | some dim => (⟨prior,t.seen⟩,.error (.refused debit.site dim))
    | none =>
      let u := advance t e
      match classify o.policy p h xs with
      | .select f => selected r lim wire u xs p f h pending
      | .skip f rule why =>
        if p < h.stop then record r lim u xs.length ⟨f,h.key,p,h.stop,.skip rule why⟩
        else (u,.error (.invalid (.invariant p)))
      | .reject err => (u,.error (.invalid err))

def call (r : Rule) (lim : Vector) (wire : Bits) (s : Ledger) (xs : List Entry)
    (p cap : Nat) (pending : Diagnosis.Fault) : Reply :=
  let e := NestedItems.charge xs.length p
  let debit := price s e
  let prior := Prefixes.release s.book debit
  match scan lim prior debit.demand order with
  | some dim => (⟨prior,s.seen⟩,.error (.refused debit.site dim))
  | none => inspectAt r lim wire (advance s e) xs p cap pending

def minimum (r : Rule) := NestedItems.minimum (RepeatCoverage.covered r.sites) r.path

def inspect (r : Rule) (lim : Vector) (wire : Bits) (cap : Nat) (pending : Diagnosis.Fault) :
    Nat → Ledger → Nat → List Entry → Ledger × End
  | 0,s,_,_ => (s,.protocol pending)
  | k+1,s,p,xs =>
    if cap ≤ CheckedWire.maximum then
      match Counted.ceiling p cap 0 k (minimum r) with
      | none => (s,.invalid (.short p))
      | some q =>
        if minimum r ≤ q-p then
          match call r lim wire s xs p q pending with
          | (t,.error why) => (t,why)
          | (t,.ok x) =>
            if p + minimum r ≤ x.stop then inspect r lim wire cap pending k t x.stop (xs ++ [x])
            else (t,.invalid (.invariant p))
        else (s,.invalid (.short p))
    else (s,.invalid (.overflow p))

theorem failure (r : Rule) (lim : Vector) (wire : Bits) (xs : List Entry) (p cap f : Nat)
    (s u t : Ledger) (h : Header) (e : LocalEvent) (err : Error) (pending : Diagnosis.Fault)
    (fit : cap ≤ CheckedWire.maximum)
    (read : execute lim s (head (owner r) wire p cap) = (u,.result (.ok h)))
    (paid : Free lim u (fee (owner r) xs p h))
    (picked : classify (owner r).policy p h xs = .select f)
    (bad : execute lim (advance u (fee (owner r) xs p h))
      (checkBody (owner r) xs f h wire) = (t,.result (.error (.localSyntax e err)))) :
    ∃ b x, Reached (owner r) lim wire p cap xs s b x ∧
      Pending.safe wire x = true ∧ Pending.passes wire x = false ∧
      (inspectAt r lim wire s xs p cap pending =
        match Pending.permit wire x with
        | none => (t,.error (.protocol (Diagnosis.best pending (Pending.candidate x))))
        | some rule => record r lim t xs.length ⟨some f,h.key,p,h.stop,.skip rule e.reason⟩) ∧
      (∀ id, Pending.permit wire x = some id →
        Authorized (owner r).policy xs.length f h e err id) ∧
      t = advance b (TypedBody.charge (ctx (owner r) xs f h wire) x.pos x.row) := by
  obtain ⟨b,x,reach,safe,miss,permit,diagnostic,_,_,_,after⟩ :=
    reached _ _ _ _ _ _ _ _ _ _ _ _ _ fit read paid picked bad
  have parsed := ((result _ _ _ _).mp (congrArg Prod.snd read)).2
  unfold head at parsed
  obtain ⟨_,lo,hi,_,_⟩ := ItemHeaders.measured _ _ _ _ _ _ parsed
  have pos : p < h.stop := by omega
  refine ⟨b,x,reach,safe,miss,?_,?_,after⟩
  · unfold Free at paid
    simp only [inspectAt,read,paid,picked,selected,bad,recover,permit,diagnostic,if_pos pos]
    cases permission (owner r).policy xs.length f h e err <;> rfl
  · intro id yes
    rw [permit] at yes
    exact syntax_only _ _ _ _ _ _ _ yes

theorem skip_fee (r : Rule) (lim : Vector) (s : Ledger) (i p : Nat)
    (h : Header) (f : Option Nat) (rule why : Nat) :
    let x : Entry := ⟨f,h.key,p,h.stop,.skip rule why⟩
    let debit := price s (RepeatCoverage.claim x ⟨p,zero,zero,r.tariff⟩)
    debit.demand.debit .input = (Coverage.fresh s ⟨.input,p,h.stop-p,0,0,0⟩).length ∧
    (∀ d, d ≠ .input → debit.demand.debit d = r.tariff.debit d) ∧
    record r lim s i x =
      match scan lim s.book debit.demand order with
      | some dim => (s,.error (.refused p dim))
      | none => (⟨commit s.book debit.demand,
          (Coverage.pay s ⟨.input,p,h.stop-p,0,0,0⟩).seen⟩,.ok x) := by
  dsimp only
  refine ⟨rfl,?_,?_⟩
  · intro d ne
    simp [price,RepeatCoverage.claim,ne]
  · let x : Entry := ⟨f,h.key,p,h.stop,.skip rule why⟩
    let e := RepeatCoverage.claim x ⟨p,zero,zero,r.tariff⟩
    have eq : Prefixes.release s.book (price s e) = s.book :=
      Spend.unchanged _ _ (fun _ => ⟨rfl,rfl⟩)
    rw [record,r.same]
    change (let out := RepeatCoverage.settle lim s ⟨p,zero,zero,r.tariff⟩ x
            (out.1,match out.2 with
            | .refused j dim => .error (End.refused j dim)
            | .result (.error d) => .error (.invalid d)
            | .result (.ok done) => .ok done.item)) = _
    simp only [RepeatCoverage.settle,advance,Prefixes.next]
    cases test : scan lim s.book (price s e).demand order <;> rw [eq,test] <;> rfl

theorem handoff (r : Rule) (lim : Vector) (wire : Bits) (cap : Nat) (pending : Diagnosis.Fault)
    (k p q : Nat) (s t : Ledger) (xs : List Entry) (x : Entry)
    (fit : cap ≤ CheckedWire.maximum)
    (ceiling : Counted.ceiling p cap 0 k (minimum r) = some q)
    (room : minimum r ≤ q-p) (done : call r lim wire s xs p q pending = (t,.ok x))
    (progress : p + minimum r ≤ x.stop) :
    inspect r lim wire cap pending (k+1) s p xs =
      inspect r lim wire cap pending k t x.stop (xs ++ [x]) := by
  simp only [inspect,if_pos fit,ceiling,if_pos room,done,if_pos progress]

theorem halted (r : Rule) (lim : Vector) (wire : Bits) (cap : Nat) (pending : Diagnosis.Fault)
    (k p q : Nat) (s t : Ledger) (xs : List Entry) (why : End)
    (fit : cap ≤ CheckedWire.maximum)
    (ceiling : Counted.ceiling p cap 0 k (minimum r) = some q)
    (room : minimum r ≤ q-p) (stop : call r lim wire s xs p q pending = (t,.error why)) :
    inspect r lim wire cap pending (k+1) s p xs = (t,why) := by
  simp only [inspect,if_pos fit,ceiling,if_pos room,stop]

def meta : Located.Site := ⟨0,0,0,[],[],0,none,none,none⟩

def sample (s : RepeatCoverage.Sites)
    (flat : ∀ f, (s []).children f = none)
    (fee : ∀ i x, (s []).evidence i x = ItemHeaders.enter x.start) : Rule :=
  ⟨s,[],flat,fun _ => 2,fun _ => meta,Dynamic.fee (.boundary 0),fee⟩

def wide := sample RepeatCoverage.wideSite (fun _ => rfl) (fun _ _ => rfl)
def earlier : Diagnosis.Fault := ⟨9,0,99,[]⟩

def strict : Rule :=
  sample (fun path =>
    {RepeatCoverage.wideSite path with policy := {samplePolicy with localRules := []}})
    (fun _ => rfl) (fun _ _ => rfl)

def firstOnly : Rule :=
  sample (fun path => {RepeatCoverage.pairSite path with policy := samplePolicy})
    (fun _ => rfl) (fun _ _ => rfl)

theorem recovery_control :
    let wire := [false,false,false,false,true,true,false,false,false]
    let low := inspect wide RepeatCoverage.oneOctet wire 9 earlier 1 Coverage.initial 4 []
    let high := inspect wide RepeatCoverage.twoOctets wire 9 earlier 1 Coverage.initial 4 []
    let terminal := inspect strict RepeatCoverage.oneOctet wire 9 earlier 1 Coverage.initial 4 []
    low.2 = .refused 4 .input ∧ low.1.book.current .input = 1 ∧
    low.1.book.current .steps = 9 ∧ low.1.seen .input 1 = false ∧
    high.2 = .protocol earlier ∧ high.1.book.current .input = 2 ∧
    high.1.book.current .steps = 10 ∧ high.1.seen .input 1 = true ∧
    terminal.2 = .protocol ⟨2,7,41,[0,2]⟩ ∧ terminal.1.book.current .steps = 9 :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

theorem sibling_control :
    let wire := [true,true,false,true,true,true]
    let pair := sample RepeatCoverage.pairSite (fun _ => rfl) (fun _ _ => rfl)
    let low := inspect firstOnly RepeatCoverage.oneOctet wire 6 earlier 2 Coverage.initial 0 []
    let ok := inspect pair RepeatCoverage.oneOctet wire 6 earlier 2 Coverage.initial 0 []
    low.2 = .invalid (.child 3 12) ∧ low.1.book.current .instances = 2 ∧
    ok.2 = .protocol earlier ∧ ok.1.book.current .instances = 2 ∧
    ok.1.book.current .steps = 18 ∧ ok.1.book.current .input = 1 :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl⟩

end ActualInspect
