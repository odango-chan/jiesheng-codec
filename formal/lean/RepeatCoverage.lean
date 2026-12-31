import InputBudget
import NestedProof

namespace RepeatCoverage
open Budget Coverage NestedItems Receivers InputBudget

/- PE-P6, NI-P10/13/18. The producer has no callback for the number
   of fresh octets. Both words and every typed body field submit
   their actual widths. The profile describes only non-reading
   classification and diagnostic costs. The executable family adds
   physical consumption at a Skip to those costs before admission.
   This adapter is for one physical input per root. -/
structure Source where
  framing : ItemHeaders.Scheme
  policy : Policy
  table : Nat → List TypedBody.Row
  children : Nat → Option Nat
  inspect : Nat → Nat → Header → Prefixes.Event
  evidence : Nat → Entry → Prefixes.Event
  zeroCode : Nat
  inspectOnly : ∀ i p h, (inspect i p h).demand.debit .input = 0
  evidenceOnly : ∀ i x, (evidence i x).demand.debit .input = 0

abbrev Sites := Path → Source

def width (_p w : Nat) := w

def profile (sites : Sites) : Family := fun path =>
  let src := sites path
  ⟨src.framing,src.policy,src.table,src.children,width,src.inspect,src.evidence,src.zeroCode⟩

theorem no_input (s : Ledger) (e : Prefixes.Event) (none : e.demand.debit .input = 0) :
    fresh s (hit e) = [] ∧ (pay s (hit e)).seen = s.seen := by
  constructor
  · apply List.eq_nil_iff_forall_not_mem.mpr
    intro i mem
    have seen := ((fresh_exact s (hit e) .input i).mp ⟨rfl,mem⟩).1
    obtain ⟨_,j,lo,hi,_⟩ := seen
    change e.site ≤ j at lo
    change j < e.site + e.demand.debit .input at hi
    omega
  · funext dir i
    simp [pay,hit,SliceStep.touched,none]

theorem nonreading (d : Sites) (path : Path) (i p : Nat) (h : Header) (x : Entry) :
    let src := profile d path
    (src.inspect i p h).demand.debit .input = 0 ∧
    (src.evidence i x).demand.debit .input = 0 ∧
    (charge i p).demand.debit .input = 0 ∧ (ItemHeaders.enter p).demand.debit .input = 0 :=
  ⟨(d path).inspectOnly _ _ _,(d path).evidenceOnly _ _,rfl,rfl⟩

theorem header_reads (lim : Vector) (s : Ledger) (d : ItemHeaders.Scheme)
    (wire : TypedBody.Bits) (p cap : Nat) (h : Header)
    (ok : (execute lim s (ItemHeaders.frame d width (wire.take cap) p cap)).2 =
      .result (.ok h)) :
    let operation := ItemHeaders.frame d width (wire.take cap) p cap
    h = ItemHeaders.observed d wire p ∧ h.stop ≤ cap ∧ cap ≤ wire.length ∧
    paid lim s operation =
      [⟨.input,p,0,1,0,0⟩,⟨.input,p,d.key.width,d.key.width,0,0⟩,
       ⟨.input,ItemHeaders.sizeAt d p,0,1,0,0⟩,
       ⟨.input,ItemHeaders.sizeAt d p,d.size.width,d.size.width,0,0⟩,
       ⟨.input,ItemHeaders.bodyAt d p,0,1,0,0⟩] ∧
    Exact s (execute lim s operation).1 (paid lim s operation) := by
  have ret := ((result _ _ _ _).mp ok).2
  obtain ⟨same,_,_,fit,avail⟩ := ItemHeaders.measured _ _ _ _ _ _ ret
  dsimp only
  refine ⟨same,fit,avail,?_,all_paths _ _ _⟩
  rw [full _ _ _ _ ok,ItemHeaders.billed _ _ _ _ _ _ ret] <;> rfl

theorem field_charge (d : Sites) (wire : TypedBody.Bits) (path : Path) (i f p : Nat)
    (h : Header) (r : TypedBody.Row) :
    let context := leaf (profile d) wire path i f h
    let w := TypedBody.width r.test
    hit (TypedBody.charge context p r) = ⟨.input,p,w,w+1,0,0⟩ := by
  dsimp only
  have eq : (if TypedBody.width r.test = 0 then 0 else TypedBody.width r.test) =
      TypedBody.width r.test := by split <;> omega
  simp only [hit,TypedBody.charge,leaf,profile,width,eq]

/- §4.7.1 step 3. A Skip consumes the entire certified extent, even
   when the body was bypassed or stopped on its first failing field.
   Deposit the missing physical coverage in the same precharge as
   mandatory evidence. The caller has no authority over bit positions
   or input cost. A Keep retains the original non-reading action. -/
def claim (x : Entry) (event : Prefixes.Event) : Prefixes.Event :=
  match x.action with
  | .keep _ => event
  | .skip _ _ => {event with site := x.start, demand := {event.demand with
      debit := fun dim => if dim = .input then x.stop-x.start else event.demand.debit dim}}

def covered (d : Sites) : Family := fun path =>
  {profile d path with evidence := fun i x => claim x ((d path).evidence i x)}

theorem evidence_at (d : Sites) (wire : TypedBody.Bits) (depth : Nat) (path : Path)
    (i : Nat) (x : Entry) :
    (build (covered d) wire depth path).evidence i x =
      claim x ((d path).evidence i x) := by
  cases depth <;> rfl

/- Expose the exact atomic decision at a skip. The ledger passed
   here includes all previously paid reads, even failed body reads. -/
def settle (lim : Vector) (s : Ledger) (event : Prefixes.Event) (x : Entry) :
    Ledger × Funding.Verdict (Receipt Value Unit) Error :=
  let e := claim x event
  let action := price s e
  let prior := Prefixes.release s.book action
  match scan lim prior action.demand order with
  | some dim => (⟨prior,s.seen⟩,.refused action.site dim)
  | none => (advance s e,.result (.ok ⟨x,()⟩))

theorem bypass (d : Sites) (wire : TypedBody.Bits) (depth : Nat) (path : Path)
    (lim : Vector) (s : Ledger) (i p : Nat) (h : Header) (f : Option Nat)
    (rule reason : Nat) (pos : p < h.stop) :
    let site := build (covered d) wire depth path
    let x : Entry := ⟨f,h.key,p,h.stop,.skip rule reason⟩
    execute lim s (dispatch site i p h () (.skip f rule reason)) =
      settle lim s ((d path).evidence i x) x := by
  dsimp only
  rw [dispatch,skip,if_pos pos,record,evidence_at]
  simp only [execute,settle]
  split <;> rename_i scanEq <;> rw [scanEq] <;> rfl

theorem recovered (d : Sites) (wire : TypedBody.Bits) (depth : Nat) (path : Path)
    (lim : Vector) (s t : Ledger) (i p f rule : Nat) (h : Header)
    (e : LocalEvent) (err : Error)
    (bad : execute lim s ((build (covered d) wire depth path).body i f h ()) =
      (t,.result (.error (.localSyntax e err))))
    (allow : permission (scopedPolicy (covered d) path) i f h e err = some rule)
    (pos : p < h.stop) :
    let site := build (covered d) wire depth path
    let x : Entry := ⟨some f,h.key,p,h.stop,.skip rule e.reason⟩
    execute lim s (dispatch site i p h () (.select f)) =
      settle lim t ((d path).evidence i x) x ∧
    Exact s t (paid lim s (site.body i f h ())) := by
  let site := build (covered d) wire depth path
  have pol : site.policy = scopedPolicy (covered d) path := by unfold site; cases depth <;> rfl
  have step := resume _ _ _ _ _ (afterBody site i p f h ()) bad
  have exactPay := all_paths lim s (site.body i f h ())
  change execute lim s (site.body i f h ()) = _ at bad
  rw [bad] at exactPay
  change execute lim s (dispatch site i p h () (.select f)) = _ at step
  simp only [afterBody,pol,allow,if_pos pos,skip] at step
  dsimp only
  refine ⟨?_,exactPay⟩
  unfold site at step
  rw [step,record,evidence_at]
  simp only [execute,settle]
  split <;> rename_i scanEq <;> rw [scanEq] <;> rfl

theorem receipt_event (site : Local) (i p q : Nat) (xs : List Entry)
    (r : Receipt Value Unit) (tr : Transition site i p q ⟨xs,()⟩ r) :
    site.evidence i r.item ∈ (Funding.reference (request site i p q ⟨xs,()⟩)).1 := by
  obtain ⟨index,h,head,fit,eff⟩ := tr
  simp only [request,if_pos index,follow_ref,head,examine,if_pos fit,Funding.reference]
  change Effect site i p h () (classify site.policy p h xs) r at eff
  generalize classify site.policy p h xs = route at eff ⊢
  cases eff with
  | bypass pos => simp [dispatch,skip,pos,record,Funding.reference]
  | accept ok => simp [dispatch,follow_ref,ok,afterBody,record,Funding.reference]
  | recover bad allow pos =>
    simp [dispatch,follow_ref,bad,afterBody,allow,pos,skip,record,Funding.reference]

theorem deposits (site : Local) (cap a k i p : Nat) (xs : List Entry)
    (out : ResultList) (es : List Prefixes.Event) (walk : Walk site cap a k i p xs out es)
    (x : Entry) (member : x ∈ out.2) :
    x ∈ xs ∨ ∃ j, site.evidence j x ∈ es := by
  induction walk with
  | done => exact Or.inl member
  | @step k i p q xs out tail r _ _ tr _ _ ih =>
    rcases ih member with present | ⟨j,ev⟩
    · rcases List.mem_append.mp present with old | freshItem
      · exact Or.inl old
      · have eq := List.mem_singleton.mp freshItem
        subst x
        exact Or.inr ⟨i,List.mem_cons_of_mem _
          (List.mem_append.mpr (Or.inl (receipt_event _ _ _ _ _ _ tr)))⟩
    · exact Or.inr ⟨j,List.mem_cons_of_mem _ (List.mem_append.mpr (Or.inr ev))⟩

def program (d : Sites) (wire : TypedBody.Bits) (depth : Nat) (path : Path)
    (p cap count : Nat) :=
  plan (covered d) wire depth path p cap count

theorem accepted (d : Sites) (wire : TypedBody.Bits) (depth : Nat) (path : Path)
    (p cap count : Nat) (lim : Vector) (s : Ledger) (out : ResultList) :
    (execute lim s (program d wire depth path p cap count)).2 = .result (.ok out) ↔
    ∃ es, Walk (build (covered d) wire depth path) cap (minimum (covered d) path)
      count 0 p [] out es ∧
      ∀ dim, Prefixes.required s.book (bill s es) dim ≤ lim dim := by
  rw [result]
  unfold program plan
  constructor
  · rintro ⟨fit,ret⟩
    refine ⟨_,(walk_iff _ _ _ _ _ _ _ _ _).mp ?_,fit⟩
    rw [← ret]
  · rintro ⟨es,hist,fit⟩
    rw [(walk_iff _ _ _ _ _ _ _ _ _).mpr hist]
    exact ⟨fit,rfl⟩

theorem actual_items (d : Sites) (wire : TypedBody.Bits) (depth : Nat) (path : Path)
    (p cap count : Nat) (lim : Vector) (s : Ledger) (out : ResultList)
    (ok : (execute lim s (program d wire depth path p cap count)).2 = .result (.ok out)) :
    let op := program d wire depth path p cap count
    NestedProof.Trace (covered d) wire path cap p count [] out ∧
    NestedProof.Progress cap p count [] out ∧
    Transaction.Keeps s.book (execute lim s op).1.book ∧
    Exact s (execute lim s op).1 ((Funding.reference op).1.map hit) := by
  obtain ⟨es,hist,_⟩ := (accepted _ _ _ _ _ _ _ _ _ _).mp ok
  have tr := NestedProof.all_depths _ _ _ _ _ _ _ _ _ hist
  dsimp only
  refine ⟨tr,NestedProof.progress _ _ _ _ _ _ _ _ tr,InputBudget.keeps _ _ _,?_⟩
  rw [← full _ _ _ _ ok]
  exact all_paths _ _ _

/- Every successful repeat with arbitrary nesting depth has paid for
   each physical octet touched by a skipped occurrence in this list.
   Previously covered octets are still marked and have no new debit. -/
theorem skipped_span (d : Sites) (wire : TypedBody.Bits) (depth : Nat) (path : Path)
    (p cap count : Nat) (lim : Vector) (s : Ledger) (out : ResultList)
    (ok : (execute lim s (program d wire depth path p cap count)).2 = .result (.ok out))
    (x : Entry) (member : x ∈ out.2) (rule reason : Nat) (ignored : x.action = .skip rule reason)
    (b : Nat) (lo : x.start ≤ b) (hi : b < x.stop) :
    let op := program d wire depth path p cap count
    let hs := paid lim s op
    (execute lim s op).1.seen .input (b/8) = true ∧
    (b/8 ∈ charges .input s hs ↔ s.seen .input (b/8) = false) ∧
    (charges .input s hs).Nodup := by
  let op := program d wire depth path p cap count
  obtain ⟨es,w,_⟩ := (accepted _ _ _ _ _ _ _ _ _ _).mp ok
  obtain ⟨j,ev⟩ := (deposits _ _ _ _ _ _ _ _ _ w x member).resolve_left (by simp)
  have eq : (Funding.reference op).1 = es :=
    (Prod.mk.inj ((walk_iff _ _ _ _ _ _ _ _ _).mpr w)).1
  let action := claim x ((d path).evidence j x)
  rw [evidence_at] at ev
  have touched : ∃ h ∈ paid lim s op, touches h .input (b/8) := by
    rw [full lim s op _ ok,eq]
    refine ⟨hit action,List.mem_map.mpr ⟨action,ev,rfl⟩,rfl,b,?_,?_,rfl⟩
    · simp only [action,hit,claim,ignored]
      exact lo
    simp only [action,hit,claim,ignored,if_true]
    omega
  obtain ⟨distinct,_,amount,seen⟩ := all_paths lim s op
  exact ⟨(seen _ _).mpr (Or.inr touched),
    ⟨fun h => ((amount _).mp h).1,fun h => (amount _).mpr ⟨h,touched⟩⟩,distinct⟩

/- Auxiliary profile only, before attaching physical consumption.
   Isolate the effect of a non-reading diagnostic on prior marks. -/
theorem record_only (lim : Vector) (s : Ledger) (site : Local) (i : Nat) (x : Entry)
    (none : (site.evidence i x).demand.debit .input = 0) :
    let t := (execute lim s (record site i x ())).1
    t.seen = s.seen ∧ t.book.current .input = s.book.current .input := by
  obtain ⟨empty,seen⟩ := no_input s _ none
  let e := site.evidence i x
  dsimp only [record,execute]
  cases scan lim (Prefixes.release s.book (price s e)) (price s e).demand order with
  | some => exact ⟨rfl,rfl⟩
  | none =>
    refine ⟨seen,?_⟩
    change s.book.current .input + (fresh s (hit (site.evidence i x))).length = _
    rw [empty] <;> rfl

theorem recovery (d : Sites) (wire : TypedBody.Bits) (depth : Nat) (path : Path)
    (lim : Vector) (s t : Ledger) (i p f rule : Nat) (h : Header)
    (e : LocalEvent) (err : Error)
    (bad : execute lim s ((build (profile d) wire depth path).body i f h ()) =
      (t,.result (.error (.localSyntax e err))))
    (allow : permission (scopedPolicy (profile d) path) i f h e err = some rule)
    (pos : p < h.stop) :
    let site := build (profile d) wire depth path
    let reply := execute lim s (dispatch site i p h () (.select f))
    reply.1.seen = t.seen ∧ reply.1.book.current .input = t.book.current .input ∧
    Exact s t (paid lim s (site.body i f h ())) := by
  let site := build (profile d) wire depth path
  have pol : site.policy = scopedPolicy (profile d) path := by unfold site; cases depth <;> rfl
  have ein : ∀ x, (site.evidence i x).demand.debit .input = 0 := by
    intro x
    unfold site
    cases depth <;> exact (d path).evidenceOnly i x
  have step := resume _ _ _ _ _ (afterBody site i p f h ()) bad
  have exactPay := all_paths lim s (site.body i f h ())
  change execute lim s (site.body i f h ()) = _ at bad
  rw [bad] at exactPay
  change execute lim s (dispatch site i p h () (.select f)) = _ at step
  simp only [afterBody,pol,allow,if_pos pos,skip] at step
  dsimp only
  unfold site at step
  rw [step]
  have free := record_only lim t site i ⟨some f,h.key,p,h.stop,.skip rule e.reason⟩ (ein _)
  exact ⟨free.1,free.2,exactPay⟩

/- Compose with arbitrary actual C1 actions, including rollback
   after reads and probes. No staged marks are used. -/
theorem after_access (lim : Vector) (fs : List Access.Action)
    (tracked : ∀ f ∈ fs, Access.Tracks f) (s : Access.Entry)
    (d : Sites) (depth : Nat) (path : Path) (n : Nat) :
    let first := Sequences.run fs s
    let t := Sequences.unwind s first
    let op := program d (BitSlice.stream t.staged.data) depth path t.pos t.cap n
    Exact s.book (execute lim t.book op).1 (Access.events first ++ paid lim t.book op) := by
  have same := Access.chain fs tracked s
  have entry : (Sequences.unwind s (Sequences.run fs s)).book =
      Coverage.finish s.book (Access.events (Sequences.run fs s)) := by
    rw [← same]
    cases Sequences.run fs s <;> rfl
  dsimp only
  apply exact_usage
  rw [Access.append,← entry]
  exact accounting _ _ _

theorem before_access (lim : Vector) (s : Access.Entry) (d : Sites) (depth : Nat)
    (path : Path) (n : Nat) (maxPos : Nat) (job : Access.Job) :
    let op := program d (BitSlice.stream s.staged.data) depth path s.pos s.cap n
    let t := {s with book := (execute lim s.book op).1}
    let next := Access.step lim maxPos job t
    Exact s.book (Access.last next) (paid lim s.book op ++ Access.events next) := by
  dsimp only
  apply exact_usage
  rw [Access.append,Access.tracks lim maxPos job _]
  exact same_finish _ _ _ (accounting lim s.book
    (program d (BitSlice.stream s.staged.data) depth path s.pos s.cap n))

/- Regression at a physical byte boundary and at two adjacent bit
   fields in the same byte. The second attempt needs computation but
   no additional byte when the first read already paid for it. -/
def tiny : ItemHeaders.Scheme :=
  ⟨⟨⟨false,false⟩,1⟩,⟨⟨false,false⟩,1⟩,by decide,by decide,fun _ _ => none⟩

def oneOctet : Vector := fun d => if d = .input then 1 else 20

theorem header_controls :
    let same := ItemHeaders.frame tiny width [true,false] 0 2
    let cross := ItemHeaders.frame tiny width [false,false,false,false,false,false,false,true,false] 7 9
    let first := execute oneOctet Coverage.initial same
    let retry := execute oneOctet first.1 same
    let denied := execute oneOctet Coverage.initial cross
    first.2 = .result (.ok ⟨some 1,2,2,none⟩) ∧ first.1.book.current .input = 1 ∧
    first.1.book.current .steps = 5 ∧ first.1.seen .input 0 = true ∧
    retry.2 = first.2 ∧ retry.1.book.current .input = 1 ∧ retry.1.book.current .steps = 10 ∧
    denied.2 = .refused 8 .input ∧ denied.1.book.current .input = 1 ∧
    denied.1.seen .input 0 = true ∧ denied.1.seen .input 1 = false :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

/- First body fails a covered check. The sibling is at the next
   physical start, still inside the same octet. Its valid value is
   retained at ordinal one. The output has no value for ordinal zero. -/
def pairSite : Sites := fun _ =>
  { framing := tiny
    policy := {samplePolicy with limit := fun _ => 2}
    table := fun _ => [⟨41,7,123,.field 1 [[true]]⟩]
    children := fun _ => none
    inspect := fun _ p _ => ItemHeaders.enter p
    evidence := fun _ x => ItemHeaders.enter x.start
    zeroCode := 15
    inspectOnly := fun _ _ _ => rfl
    evidenceOnly := fun _ _ => rfl }

def pairProgram :=
  program pairSite [true,true,false,true,true,true] 0 [] 0 6 2

def pairOut : ResultList :=
  (6,[⟨some 2,some 1,0,3,.skip 13 7⟩,⟨some 2,some 1,3,6,.keep (.fields [[true]])⟩])

theorem sibling_control :
    let run := execute oneOctet Coverage.initial pairProgram
    run.2 = .result (.ok pairOut) ∧ run.1.seen .input 0 = true ∧
      run.1.book.current .input = 1 ∧ run.1.book.current .instances = 2 ∧
      run.1.book.current .steps = 18 :=
  ⟨rfl,rfl,rfl,rfl,rfl⟩

/- An ignored frame and a failed field stop reading in octet zero.
   Both Skip extents include bit eight in octet one. At input limit
   one, the evidence action fails atomically, preserving earlier
   coverage and work. At limit two, each octet is charged once. -/
def ignoredSite : Sites := fun path =>
  {pairSite path with policy := {samplePolicy with known := fun _ => none, unknown := fun _ _ => .ignore 11 12}}

def wideSite : Sites := fun path =>
  {pairSite path with framing :=
    ⟨⟨⟨false,false⟩,1⟩,⟨⟨false,false⟩,2⟩,by decide,by decide,fun _ _ => none⟩}

def twoOctets : Vector := fun d => if d = .input then 2 else 20

theorem bypass_control :
    let wire := [false,false,false,false,false,false,true,true,false]
    let op := program ignoredSite wire 0 [] 6 9 1
    let low := execute oneOctet Coverage.initial op
    let ok := execute twoOctets Coverage.initial op
    low.2 = .refused 6 .input ∧ low.1.book.current .input = 1 ∧
    low.1.seen .input 0 = true ∧ low.1.seen .input 1 = false ∧
    low.1.book.current .steps = 6 ∧ ok.1.book.current .steps = 7 ∧
    ok.2 = .result (.ok (9,[⟨none,some 1,6,9,.skip 11 12⟩])) ∧
    ok.1.book.current .input = 2 ∧ ok.1.seen .input 1 = true :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

theorem recovery_control :
    let wire := [false,false,false,false,true,true,false,false,false]
    let op := program wideSite wire 0 [] 4 9 1
    let low := execute oneOctet Coverage.initial op
    let ok := execute twoOctets Coverage.initial op
    low.2 = .refused 4 .input ∧ low.1.book.current .input = 1 ∧
    low.1.seen .input 0 = true ∧ low.1.seen .input 1 = false ∧
    low.1.book.current .steps = 9 ∧ ok.1.book.current .steps = 10 ∧
    ok.2 = .result (.ok (9,[⟨some 2,some 1,4,9,.skip 13 7⟩])) ∧
    ok.1.book.current .input = 2 ∧ ok.1.seen .input 1 = true :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

end RepeatCoverage
