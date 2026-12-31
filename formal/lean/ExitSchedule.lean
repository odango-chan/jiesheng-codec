import C2Scope
import MatchMerge
import PairRules

namespace ExitSchedule
open Budget Verdict

/- §§4.3, 4.9. Resolve each rule in the direction selected by Load.
   Rule sources, ordered key views, expressions and downward slots are
   fixed by the typed site and the just-completed facts. Neither wire
   access nor a continuation is an input to a checker. -/
variable {V : Type}

structure Context (V : Type) where
  schema : ExitTests.Context
  whereAt : String → C2Gate.Facts → Located.Site
  order : Bool → C2Gate.Facts → PairRules.Facts
  model : Bool → Located.Site → C2Gate.Facts → MatchEval.Model V

def assertion (i : Located.Site) (m : MatchEval.Model V) (f : ExitTests.Formula) : Check Unit :=
  .ask i fun _ => seq (MatchEval.execute m f) fun b =>
    if b then .stop (.ok ()) else .stop (.error (.violation i i none))

theorem predicate (i : Located.Site) (m : MatchEval.Model V) (c : ExitTests.Context)
    (t : Vocabulary.Tree) (f : ExitTests.Formula) (ok : ExitTests.analyzeTest c t = some f) :
    result (assertion i m f) = .ok () ↔
      ExitTests.run (MatchEval.reference m) false f = .ok true := by
  simp only [assertion,result,(sequence _ _).1,MatchEval.accepted m c t f ok]
  cases ExitTests.run (MatchEval.reference m) false f with
  | error => simp [Except.bind]
  | ok b => cases b <;> simp [Except.bind,result]

def compile (ctx : Context V) (sending : Bool) (r : ExitInputs.Rule) : Option C2Gate.Rule :=
  match r.kind.getD .test,r.tests,r.slots,r.left,r.right,r.physical with
  | .test,[t],[],none,none,none =>
    (ExitTests.analyzeTest ctx.schema t).map fun f => fun facts =>
      let i := ctx.whereAt r.id facts
      assertion i (ctx.model sending i facts) f
  | .test,_,_,_,_,_ => none
  | _,_,_,_,_,_ =>
    (ExitInputs.bind ctx.schema.source ctx.schema.depth sending r).map fun b => fun facts =>
      PairRules.bind (ctx.order sending facts)
        (fun i _ => .stop (.error (.missing i))) (ctx.whereAt r.id facts) b

def load (ctx : Context V) (sending : Bool) (ts : List Vocabulary.Tree) :=
  (ExitInputs.forDirection sending ts).bind fun rs => rs.mapM (compile ctx sending)

theorem selected (ctx : Context V) (sending : Bool) (ts : List Vocabulary.Tree)
    (checks : List C2Gate.Rule) :
    load ctx sending ts = some checks ↔
      ∃ rs, ExitInputs.readAll ts = some rs ∧ (rs.map ExitInputs.Rule.id).Nodup ∧
        (rs.filter (fun r => ExitInputs.runs r sending)).mapM (compile ctx sending) =
          some checks := by
  rw [load,Option.bind_eq_some_iff]
  constructor
  · rintro ⟨xs,ok,ready⟩
    obtain ⟨rs,h,unique,rfl⟩ := (ExitInputs.ordered_checks _ _ _).mp ok
    exact ⟨rs,h,unique,ready⟩
  · rintro ⟨rs,h,unique,ready⟩
    exact ⟨_,(ExitInputs.ordered_checks _ _ _).mpr ⟨rs,h,unique,rfl⟩,ready⟩

def direction (sending : Bool) := if sending then Coverage.Direction.output else .input

def agenda (checks : List C2Gate.Rule) (s : CallWire.StateAt) :=
  ordered (checks.map fun (r : C2Gate.Rule) => r (C2Gate.facts s))

theorem usage (lim : Vector) (checks : List C2Gate.Rule) (s t : CallWire.StateAt)
    (xs : C2Scope.Log) :
    C2Gate.step lim (.checks checks) s = .ok t xs ↔
      (∀ d, Prefixes.required s.book (bill (sites (agenda checks s))) d ≤ lim d) ∧
      (∀ r ∈ checks, result (r (C2Gate.facts s)) = .ok ()) ∧
      t = {s with book := Prefixes.finish s.book (bill (sites (agenda checks s)))} ∧ xs = [] := by
  rw [C2Gate.pass]
  simp [C2Gate.plan,agenda,all_pass]

theorem success (ctx : Context V) (sending : Bool) (ts : List Vocabulary.Tree)
    (checks : List C2Gate.Rule) (ready : load ctx sending ts = some checks)
    (lim : Vector) (i : Located.Site) (parts : List C2Scope.Child) (tail : C2Scope.Policy)
    (s t : CallWire.StateAt) (xs : C2Scope.Log)
    (ok : C2Scope.Accepts lim (direction sending) (C2Scope.scope i parts tail checks) s t xs) :
    ∃ rs a b c ys zs, ExitInputs.readAll ts = some rs ∧
      (rs.map ExitInputs.Rule.id).Nodup ∧
      (rs.filter (fun r => ExitInputs.runs r sending)).mapM (compile ctx sending) = some checks ∧
      C2Scope.Accepts lim (direction sending) (.gate (.enter i)) s a [] ∧
      C2Scope.Accepts lim (direction sending) (C2Scope.children parts) a b ys ∧
      C2Scope.Accepts lim (direction sending) (C2Scope.finish i tail) b c zs ∧
      xs = ys ++ zs ∧
      (∀ d, Prefixes.required c.book (bill (sites (agenda checks c))) d ≤ lim d) ∧
      (∀ r ∈ checks, result (r (C2Gate.facts c)) = .ok ()) ∧
      t = {c with book := Prefixes.finish c.book (bill (sites (agenda checks c)))} := by
  obtain ⟨rs,h,unique,selectedEq⟩ := (selected _ _ _ _).mp ready
  obtain ⟨a,b,c,ys,zs,he,hb,hc,hd,eq⟩ := (C2Scope.schedule _ _ _ _ _ _ _ _ _).mp ok
  obtain ⟨fit,all,frame,_⟩ := (usage lim checks c t []).mp hd
  exact ⟨rs,a,b,c,ys,zs,h,unique,selectedEq,he,hb,hc,eq,fit,all,frame⟩

theorem stopped (lim : Vector) (checks : List C2Gate.Rule) (s : CallWire.StateAt)
    (b : Book) (i : Located.Site) (d : Dim)
    (bad : Located.run lim s.book (lower (agenda checks s)) = (b,.refused i d)) :
    C2Gate.step lim (.checks checks) s = .fail (.denied (i.pos.getD s.pos) d) b [] ∧
    ∃ pre post, sites (agenda checks s) = pre ++ i :: post ∧
      b = Prefixes.finish s.book (bill pre) ∧
      b.current .steps = s.book.current .steps + pre.length ∧
      scan lim b (tick i).cost.demand order = some d := by
  obtain ⟨pre,post,eq,_,last,no⟩ := (decline _ _ _ _ _ _).mp bad
  refine ⟨?_,pre,post,eq,last,by rw [last]; exact (Verdict.paid _ _).1,no⟩
  change Located.run lim s.book (lower (C2Gate.plan s (.checks checks))) = _ at bad
  rw [C2Gate.step,bad]
  rfl

theorem rejected (lim : Vector) (pre post : List C2Gate.Rule) (r : C2Gate.Rule)
    (s : CallWire.StateAt) (d : Fault)
    (pass : ∀ p ∈ pre, result (p (C2Gate.facts s)) = .ok ())
    (bad : result (r (C2Gate.facts s)) = .error d)
    (paidEq : ∀ j, Prefixes.required s.book
      (bill (sites (agenda (pre ++ r :: post) s))) j ≤ lim j) :
    let checks := pre ++ r :: post
    let b := Prefixes.finish s.book (bill (sites (agenda checks s)))
    sites (agenda checks s) = (pre.map fun (p : C2Gate.Rule) => p (C2Gate.facts s)).flatMap sites ++
      sites (r (C2Gate.facts s)) ∧
    Located.run lim s.book (lower (agenda checks s)) = (b,.done (.error d)) ∧
    C2Gate.step lim (.checks checks) s = .fail (C2Gate.problem s d) b [] := by
  have good : ∀ p ∈ pre.map (fun (f : C2Gate.Rule) => f (C2Gate.facts s)), result p = .ok () := by
    intro p hp
    obtain ⟨f,h,rfl⟩ := List.mem_map.mp hp
    exact pass f h
  obtain ⟨failed,cost⟩ := first _ _ (post.map fun (p : C2Gate.Rule) => p (C2Gate.facts s)) _ good bad
  have err : result (agenda (pre ++ r :: post) s) = .error d := by
    simpa only [agenda,List.map_append,List.map_cons] using failed
  have run := (Verdict.complete lim s.book _ (agenda (pre ++ r :: post) s)
    (.error d)).mpr ⟨paidEq,rfl,err⟩
  refine ⟨by simpa only [agenda,List.map_append,List.map_cons] using cost,run,?_⟩
  change Located.run lim s.book (lower (C2Gate.plan s (.checks (pre ++ r :: post)))) = _ at run
  dsimp only
  rw [C2Gate.step,run]
  rfl

theorem rollback (lim : Vector) (sending : Bool) (k : Nat) (i : Located.Site)
    (parts : List C2Scope.Child) (tail : C2Scope.Policy) (rs : List C2Gate.Rule)
    (s a b c : CallWire.StateAt) (ys zs : C2Scope.Log) (d : Dynamic.Fault) (u : Book)
    (paidEq : scan lim s.book (CallFunds.tariff k) order = none)
    (he : C2Scope.Accepts lim (direction sending) (.gate (.enter i)) (CallFunds.prepare s k) a [])
    (hb : C2Scope.Accepts lim (direction sending) (C2Scope.children parts) a b ys)
    (hc : C2Scope.Accepts lim (direction sending) (C2Scope.finish i tail) b c zs)
    (bad : C2Gate.step lim (.checks rs) c = .fail d u []) :
    let x := C2Node.observed lim (direction sending) k (C2Scope.scope i parts tail rs) s
    Transaction.publish x.1 = .error (CallStack.freeze c d) ∧
    (CallSeen.resumeAt s x).staged.facts = s.staged.facts ∧
    (CallSeen.resumeAt s x).staged.children = s.staged.children ∧
    (CallSeen.resumeAt s x).staged.effects.1 = s.staged.effects.1 ∧
    Metered.usage (Transaction.spent x.1) = Metered.usage u := by
  let p := C2Scope.scope i parts tail rs
  let fault := CallStack.freeze c d
  have fail : CallStack.Fails lim (C2Node.build lim (direction sending) p)
      (CallFunds.prepare s k) fault u ([] ++ (ys ++ (zs ++ []))) := by
    simp only [p,C2Scope.scope,C2Node.build,CallStack.Fails,C2Gate.tree]
    exact .inr ⟨a,[],_,he,.inr ⟨b,ys,_,hb,.inr ⟨c,zs,[],hc,⟨d,bad,rfl⟩,rfl⟩,rfl⟩,rfl⟩
  obtain ⟨eq,pub,_,_,_,_,_,_,_,usageEq⟩ := C2Node.released lim (direction sending) k p s
    fault u _ paidEq fail
  dsimp only [CallSeen.resumeAt]
  rw [(C2Node.correct _ _ _ _ _).1]
  unfold p at eq
  rw [eq] at pub usageEq ⊢
  exact ⟨pub,rfl,rfl,rfl,usageEq⟩

end ExitSchedule
