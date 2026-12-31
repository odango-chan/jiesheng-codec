import ActualInspect

namespace InspectBridge
open ActualInspect ActualProbe InputBudget Budget PaidProbe Receivers

/- ER-P3. A local row evaluated with full immutable input is identical
   to one evaluated with its input clipped to the certified end. -/
def crop (c : TypedBody.Context) := {c with wire := c.wire.take c.owner.stop}

theorem row (c : TypedBody.Context) (p : Nat) (r : TypedBody.Row) (prior : List Bits)
    (safe : TypedBody.safe c p r = true) :
    TypedBody.passes (crop c) p prior r.test = TypedBody.passes c p prior r.test ∧
    TypedBody.push (crop c) p prior r.test = TypedBody.push c p prior r.test := by
  cases test : r.test with
  | endRequired | cardinality => exact ⟨rfl,rfl⟩
  | field n domain =>
    have fit : n ≤ c.owner.stop-p := by
      simp [TypedBody.safe,test] at safe
      omega
    have slice : TypedBody.bits (crop c) p n = TypedBody.bits c p n := by
      simp only [TypedBody.bits,crop,List.drop_take,List.take_take,Nat.min_eq_left fit]
    simp only [TypedBody.passes,TypedBody.push,slice,and_self]

theorem clipped (c : TypedBody.Context) (rs : List TypedBody.Row)
    (p : Nat) (prior : List Bits) (fit : c.owner.stop ≤ c.wire.length) :
    TypedBody.run (crop c) () rs p prior = TypedBody.run c () rs p prior := by
  induction rs generalizing p prior with
  | nil => rfl
  | cons r rs ih =>
    have safe : TypedBody.safe (crop c) p r = TypedBody.safe c p r := by
      simp [TypedBody.safe,crop,List.length_take,Nat.min_eq_left fit,fit]
    rw [TypedBody.run,TypedBody.run,safe]
    split
    · rename_i valid
      obtain ⟨test,push⟩ := row c p r prior valid
      simp only [test,push,ih]
      rfl
    · rfl

abbrev Result := Ledger × Funding.Verdict (Receipt NestedItems.Value Unit) Error

inductive Done where
  | refused (p : Nat) (d : Dim)
  | kept (x : Entry)
  | terminal

def check : Reply → Ledger × Done
  | (b,.ok x) => (b,.kept x)
  | (b,.error (.refused p d)) => (b,.refused p d)
  | (b,.error _) => (b,.terminal)

def ordinary : Result → Ledger × Done
  | (b,.result (.ok x)) => (b,.kept x.item)
  | (b,.refused p dim) => (b,.refused p dim)
  | (b,.result (.error _)) => (b,.terminal)

def site (r : Rule) (wire : Bits) : NestedItems.Local :=
  NestedItems.build (RepeatCoverage.covered r.sites) wire 0 r.path

theorem evidence (r : Rule) (wire : Bits) (lim : Vector) (s : Ledger) (i : Nat) (x : Entry) :
    check (ActualInspect.record r lim s i x) =
      ordinary (execute lim s (Receivers.record (site r wire) i x ())) := by
  let e := RepeatCoverage.claim x ((r.sites r.path).evidence i x)
  have ev : (site r wire).evidence i x = e := rfl
  have eq : execute lim s (Receivers.record (site r wire) i x ()) =
      RepeatCoverage.settle lim s ((r.sites r.path).evidence i x) x := by
    rw [Receivers.record,ev]
    simp only [RepeatCoverage.settle,execute]
    split <;> rename_i scanEq <;> rw [scanEq] <;> rfl
  rw [eq,ActualInspect.record]
  cases RepeatCoverage.settle lim s ((r.sites r.path).evidence i x) x with
  | mk b v =>
    cases v with
    | refused => rfl
    | result a => cases a <;> rfl

def wrapped (x : Nat × ItemSources.Value × Unit) : Nat × NestedItems.Value × Unit :=
  (x.1,.fields x.2.1,())

def lift : Ledger × Funding.Verdict (Nat × ItemSources.Value × Unit) BodyFault →
    Ledger × Funding.Verdict (Nat × NestedItems.Value × Unit) BodyFault
  | (b,.result (.ok x)) => (b,.result (.ok (wrapped x)))
  | (b,.result (.error e)) => (b,.result (.error e))
  | (b,.refused p d) => (b,.refused p d)

theorem adapted (lim : Vector) (s : Ledger) (a : TypedBody.Body Unit) :
    execute lim s (NestedItems.adapt wrapped id a) = lift (execute lim s a) := by
  induction a generalizing s with
  | accept | reject => rfl
  | pay e k ih =>
    simp only [NestedItems.adapt,execute]
    cases scan lim (Prefixes.release s.book (price s e)) (price s e).demand order with
    | some => rfl
    | none => exact ih () _

theorem same_body (r : Rule) (lim : Vector) (wire : Bits) (s : Ledger)
    (xs : List Entry) (f : Nat) (h : Header) (fit : h.stop ≤ wire.length) :
    execute lim s ((site r wire).body xs.length f h ()) =
      lift (execute lim s (checkBody (owner r) xs f h wire)) := by
  have flat : (RepeatCoverage.covered r.sites r.path).children f = none := r.flat _
  change execute lim s (NestedItems.localBody (RepeatCoverage.covered r.sites)
    wire r.path none xs.length f h) = _
  rw [NestedItems.localBody,flat]
  let c := ctx (owner r) xs f h wire
  change execute lim s (NestedItems.adapt wrapped id
    (TypedBody.run (crop c) () ((owner r).table f) h.body [])) = _
  rw [clipped c _ _ _ fit,adapted] <;> rfl

theorem refused {X Y D : Type} (lim : Vector) (s t : Ledger)
    (op : Funding.Program X D) (k : Except D X → Program Y) (p : Nat) (d : Dim)
    (fail : execute lim s op = (t,.refused p d)) :
    execute lim s (follow op k) = (t,.refused p d) := by
  induction op generalizing s with
  | accept | reject => simp [execute] at fail
  | pay e next ih =>
    simp only [follow,execute] at fail ⊢
    cases hit : scan lim (Prefixes.release s.book (price s e)) (price s e).demand order with
    | some dim =>
      rw [hit] at fail
      simp only [Prod.mk.injEq,Funding.Verdict.refused.injEq] at fail
      obtain ⟨rfl,rfl,rfl⟩ := fail
      rfl
    | none =>
      rw [hit] at fail
      exact ih () _ fail

theorem selected_eq (r : Rule) (lim : Vector) (wire : Bits) (s : Ledger)
    (xs : List Entry) (p f : Nat) (h : Header) (pending : Diagnosis.Fault)
    (pos : p < h.stop) (fit : h.stop ≤ wire.length) :
    check (selected r lim wire s xs p f h pending) =
    ordinary (execute lim s (dispatch (site r wire) xs.length p h () (.select f))) := by
  have body := same_body r lim wire s xs f h fit
  have policy : (site r wire).policy = (owner r).policy := rfl
  rw [selected,dispatch]
  cases result : execute lim s (checkBody (owner r) xs f h wire) with
  | mk b out =>
    rw [result] at body
    cases out with
    | refused j dim =>
      rw [lift] at body
      rw [refused _ _ _ _ _ _ _ body]
      rfl
    | result ret =>
      cases ret with
      | ok item =>
        obtain ⟨q,v,u⟩ := item
        cases u
        simp only [lift,wrapped] at body
        rw [resume _ _ _ _ _ _ body]
        by_cases exactEnd : q = h.stop
        · simp only [afterBody,if_pos exactEnd]
          exact evidence _ _ _ _ _ _
        · simp only [afterBody,if_neg exactEnd]
          rfl
      | error err =>
        rw [lift] at body
        rw [resume _ _ _ _ _ _ body]
        cases err with
        | terminal => rfl
        | localSyntax e d =>
          simp only [recover,afterBody,policy]
          cases permission (owner r).policy xs.length f h e d with
          | none => rfl
          | some rule =>
            simp only [skip,if_pos pos]
            exact evidence _ _ _ _ _ _

theorem framed (r : Rule) (lim : Vector) (wire : Bits) (s : Ledger)
    (xs : List Entry) (p cap : Nat) (pending : Diagnosis.Fault) :
    check (inspectAt r lim wire s xs p cap pending) =
      ordinary (execute lim s (request (site r wire) xs.length p cap ⟨xs,()⟩)) := by
  let o := owner r
  let a := head o wire p cap
  let k := examine (site r wire) xs.length p cap ⟨xs,()⟩
  rw [request,if_pos rfl]
  change _ = ordinary (execute lim s (follow a k))
  cases first : execute lim s a with
  | mk b v =>
    unfold a o at first
    simp only [inspectAt,first]
    cases v with
    | refused j d =>
      rw [refused _ _ _ a k _ _ first]
      rfl
    | result ret =>
      rw [resume _ _ _ a _ k first]
      cases ret with
      | error => rfl
      | ok h =>
        have parsed := ((result _ _ _ _).mp (congrArg Prod.snd first)).2
        unfold head at parsed
        obtain ⟨_,lo,hi,room,avail⟩ := ItemHeaders.measured _ _ _ _ _ _ parsed
        have bound : p ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ cap := ⟨Nat.le_of_lt lo,hi,room⟩
        have pos := Nat.lt_of_lt_of_le lo hi
        have fit := Nat.le_trans room avail
        unfold k
        rw [examine,if_pos bound,execute]
        let e := fee (owner r) xs p h
        have inspectEq : (site r wire).inspect xs.length p h = e := rfl
        rw [inspectEq]
        have policy : (site r wire).policy = (owner r).policy := rfl
        simp only [policy]
        unfold e
        cases scan lim (Prefixes.release b.book (price b (fee (owner r) xs p h)))
            (price b (fee (owner r) xs p h)).demand order with
        | some => rfl
        | none =>
          cases classify (owner r).policy p h xs with
          | reject => rfl
          | select f => exact selected_eq _ _ _ _ _ _ _ _ _ pos fit
          | skip f rule reason =>
            simp only [dispatch,skip,if_pos pos]
            exact evidence _ _ _ _ _ _

end InspectBridge
