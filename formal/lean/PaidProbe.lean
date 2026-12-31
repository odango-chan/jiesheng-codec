import ActualProbe
import RepeatCoverage

namespace PaidProbe
open Budget InputBudget Coverage ActualProbe Receivers

/- ER-P3. Decompose an actual failed typed evaluation at the first
   violating row. Every earlier check ran on the same ledger, and the
   failing field's paid mask is the input to any recovery. -/
def Free (lim : Vector) (b : Ledger) (e : Prefixes.Event) :=
  scan lim (Prefixes.release b.book (price b e)) (price b e).demand order = none

def AtRow (lim : Vector) (ctx : TypedBody.Context) (s t : Ledger)
    (r : TypedBody.Row) (q : Nat) (prior : List Bits) : Prop :=
  TypedBody.safe ctx q r = true ∧ TypedBody.passes ctx q prior r.test = false ∧
  Free lim s (TypedBody.charge ctx q r) ∧ t = advance s (TypedBody.charge ctx q r)

theorem split_failure (lim : Vector) (ctx : TypedBody.Context) (rs : List TypedBody.Row)
    (p : Nat) (xs : List Bits) (b t : Ledger) (e : LocalEvent) (err : Error)
    (bad : execute lim b (TypedBody.run ctx () rs p xs) = (t,.result (.error (.localSyntax e err)))) :
    ∃ pre r post s q prior, rs = pre ++ r :: post ∧
      execute lim b (TypedBody.run ctx () pre p xs) = (s,.result (.ok (q,prior,()))) ∧
      AtRow lim ctx s t r q prior ∧ e = TypedBody.label ctx r ∧ err = .child q r.code := by
  induction rs generalizing p xs b with
  | nil => simp [TypedBody.run,execute] at bad
  | cons r rs ih =>
    cases ready : TypedBody.safe ctx p r with
    | false => simp [TypedBody.run,ready,execute] at bad
    | true =>
      let fee := TypedBody.charge ctx p r
      cases pay : scan lim (Prefixes.release b.book (price b fee)) (price b fee).demand order with
      | some =>
        unfold fee at pay
        simp [TypedBody.run,ready,execute,pay] at bad
      | none =>
        unfold fee at pay
        cases check : TypedBody.passes ctx p xs r.test with
        | false =>
          simp [TypedBody.run,ready,execute,pay,check] at bad
          obtain ⟨rfl,rfl,rfl⟩ := bad
          exact ⟨[],r,rs,b,p,xs,rfl,rfl,⟨ready,check,pay,rfl⟩,rfl,rfl⟩
        | true =>
          simp only [TypedBody.run,if_pos ready,execute,pay,if_pos check] at bad
          obtain ⟨pre,y,post,s,q,prior,eq,paid,atRow,ev,code⟩ :=
            ih _ _ (advance b (TypedBody.charge ctx p r)) bad
          refine ⟨r :: pre,y,post,s,q,prior,by rw [eq]; rfl,?_,atRow,ev,code⟩
          simp only [TypedBody.run,if_pos ready,execute,pay,if_pos check]
          exact paid

def ctx (o : Owner) (history : List NestedItems.Entry) (f : Nat) (h : Header) (wire : Bits) :=
  raw o history.length f h wire

def checkBody (o : Owner) (history : List NestedItems.Entry) (f : Nat) (h : Header) (wire : Bits) :=
  TypedBody.run (ctx o history f h wire) () (o.table f) h.body []

def fee (o : Owner) (history : List NestedItems.Entry) (p : Nat) (h : Header) :=
  o.inspect history.length p h

def head (o : Owner) (wire : Bits) (p cap : Nat) :=
  ItemHeaders.frame o.framing RepeatCoverage.width (wire.take cap) p cap

def Candidate (o : Owner) (i f : Nat) (e : LocalEvent) (err : Error) : Diagnosis.Fault :=
  ⟨o.priority e.source,(match err with | .child p _ => p | _ => e.issued.body),
    e.source,o.policy.path ++ [i,f]⟩

theorem reached (o : Owner) (lim : Vector) (wire : Bits) (p cap : Nat)
    (history : List NestedItems.Entry) (b hpaid t : Ledger) (h : Header) (f : Nat)
    (e : LocalEvent) (err : Error) (bound : cap ≤ CheckedWire.maximum)
    (framed : execute lim b (head o wire p cap) = (hpaid,.result (.ok h)))
    (inspect : Free lim hpaid (fee o history p h))
    (chosen : classify o.policy p h history = .select f)
    (bad : execute lim (advance hpaid (fee o history p h)) (checkBody o history f h wire) =
      (t,.result (.error (.localSyntax e err)))) :
    ∃ s x, Reached o lim wire p cap history b s x ∧
      Pending.safe wire x = true ∧ Pending.passes wire x = false ∧
      Pending.permit wire x = permission o.policy history.length f h e err ∧
      Pending.candidate x = Candidate o history.length f e err ∧
      x.header = h ∧ x.field = f ∧
      Free lim s (TypedBody.charge (ctx o history f h wire) x.pos x.row) ∧
      t = advance s (TypedBody.charge (ctx o history f h wire) x.pos x.row) := by
  unfold checkBody at bad
  obtain ⟨pre,r,post,s,q,prior,rows,paid,⟨safe,miss,covered,after⟩,rfl,rfl⟩ :=
    split_failure _ _ _ _ _ _ _ _ _ bad
  have parsed := ((result _ _ _ _).mp (congrArg Prod.snd framed)).2
  unfold head at parsed
  obtain ⟨_,lo,hi,room,_⟩ := ItemHeaders.measured _ _ _ _ _ _ parsed
  have clear : h.mandatory = none := by
    unfold classify at chosen
    cases m : h.mandatory with
    | none => rfl
    | some d => simp [m] at chosen
  let x := make o p cap history.length f h r s q prior
  have row : Reached o lim wire p cap history b s x :=
    .ready framed inspect chosen rows paid
  refine ⟨s,x,row,?_,?_,rfl,rfl,rfl,rfl,covered,after⟩
  · have same : TypedBody.safe (Pending.ctx x wire) x.pos x.row = true := by
      simpa only [Pending.ctx,x,make,ctx,raw,TypedBody.safe] using safe
    rw [Pending.safe,Bool.and_eq_true,Bool.and_eq_true]
    exact ⟨⟨decide_eq_true (show p ≤ h.body ∧ p < h.stop ∧ h.stop ≤ cap ∧
      h.stop ≤ CheckedWire.maximum by omega),by simp [x,make,clear]⟩,same⟩
  · obtain ⟨src,why,code,test⟩ := r
    cases test <;> exact miss

end PaidProbe
