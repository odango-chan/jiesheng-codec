import Found
import ExitSchedule
import PaidEmission

namespace ProofBind
open Verdict Located Reached MatchInputs

/- Exit bindings carry their independent predicate interpretation.
   The caller supplies its resolved non-expression rules. An admitted
   expression always uses the witness-carrying compiler. -/
variable {V : Type}

structure Env (V : Type) where
  ctx : ExitTests.Context
  whereAt : String → C2Gate.Facts → Site
  input : Bool → Site → C2Gate.Facts → Input V
  spec : Bool → Site → C2Gate.Facts → Spec V
  correct : ∀ b i f, Correct (input b i f) (spec b i f)
  other : Bool → ExitInputs.Rule → Option C2Gate.Rule

def rule (e : Env V) (send : Bool) (id : String) (f : ExitTests.Formula) :
    C2Gate.Rule := fun facts =>
  let i := e.whereAt id facts
  Found.assertion i (e.input send i facts) f

def compile (e : Env V) (send : Bool) (r : ExitInputs.Rule) : Option C2Gate.Rule :=
  if r.kind.getD .test = .test then
    match r.tests,r.slots,r.left,r.right,r.physical with
    | [t],[],none,none,none => (ExitTests.analyzeTest e.ctx t).map (rule e send r.id)
    | _,_,_,_,_ => none
  else e.other send r

def load (e : Env V) (send : Bool) (ts : List Vocabulary.Tree) :=
  (ExitInputs.forDirection send ts).bind fun rs => rs.mapM (compile e send)

theorem selected (e : Env V) (send : Bool) (ts : List Vocabulary.Tree)
    (checks : List C2Gate.Rule) :
    load e send ts = some checks ↔
      ∃ rs, ExitInputs.readAll ts = some rs ∧ (rs.map ExitInputs.Rule.id).Nodup ∧
        (rs.filter (fun r => ExitInputs.runs r send)).mapM (compile e send) =
          some checks := by
  rw [load,Option.bind_eq_some_iff]
  constructor
  · rintro ⟨xs,ok,ready⟩
    obtain ⟨rs,h,unique,rfl⟩ := (ExitInputs.ordered_checks _ _ _).mp ok
    exact ⟨rs,h,unique,ready⟩
  · rintro ⟨rs,h,unique,ready⟩
    exact ⟨_,(ExitInputs.ordered_checks _ _ _).mpr ⟨rs,h,unique,rfl⟩,ready⟩

theorem correct (e : Env V) (send : Bool) (id : String) (t : Vocabulary.Tree)
    (f : ExitTests.Formula) (facts : C2Gate.Facts) (valid : ExitTests.analyzeTest e.ctx t = some f) :
    let i := e.whereAt id facts
    result (rule e send id f facts) = .ok () ↔
      ExitTests.run (Found.mathematical (e.input send i facts) (e.spec send i facts)) false f =
        .ok true :=
  Found.approved _ _ _ (e.correct _ _ _) _ _ _ valid

def composite (lim : Budget.Vector) (b : Budget.Book) (q : Check Unit)
    (owner : Located.Site) (cap : Nat) (plan : Emission.Plan)
    (s : PaidEmission.Output) :
    Budget.Book × Exit PaidEmission.Output (Sum Verdict.Fault Dispatch.Stop) :=
  match run lim b (lower q) with
  | (u, Exit.refused i d) => (u, Exit.refused i d)
  | (u, Exit.done (.error d)) => (u, Exit.done (.error (.inl d)))
  | (u, Exit.done (.ok ())) =>
    match run lim u (PaidEmission.write owner cap plan s) with
    | (v, Exit.refused i d) => (v, Exit.refused i d)
    | (v, Exit.done (.error d)) => (v, Exit.done (.error (.inr d)))
    | (v, Exit.done (.ok t')) => (v, Exit.done (.ok t'))

theorem once (e : Env V) (send : Bool) (id : String)
    (f : ExitTests.Formula) (facts : C2Gate.Facts)
    (owner : Located.Site) (cap : Nat) (plan : Emission.Plan)
    (s t : PaidEmission.Output) (lim : Budget.Vector)
    (b c : Budget.Book) :
    let q := rule e send id f facts
    let fees := bill (sites q)
    ((match run lim b (lower q) with
     | (u, Exit.refused i d) => (u, Exit.refused i d)
     | (u, Exit.done (.error d)) => (u, Exit.done (.error (.inl d)))
     | (u, Exit.done (.ok ())) =>
       match run lim u (PaidEmission.write owner cap plan s) with
       | (v, Exit.refused i d) => (v, Exit.refused i d)
       | (v, Exit.done (.error d)) => (v, Exit.done (.error (.inr d)))
       | (v, Exit.done (.ok t')) => (v, Exit.done (.ok t'))) :
        Budget.Book × Exit PaidEmission.Output (Sum Verdict.Fault Dispatch.Stop)) =
      (c, Exit.done (.ok t)) ↔
    (∀ d, Prefixes.required b fees d ≤ lim d) ∧
    result q = .ok () ∧
    ∃ ticks, PaidEmission.Written owner cap plan s t ticks ∧
      (∀ d, Prefixes.required (Prefixes.finish b fees)
        (ticks.map Tick.cost) d ≤ lim d) ∧
      Prefixes.finish (Prefixes.finish b fees)
        (ticks.map Tick.cost) = c := by
  dsimp only
  constructor
  · intro ok
    cases h : run lim b (lower (rule e send id f facts)) with
    | mk u first =>
      cases first with
      | refused i d => simp [h] at ok
      | done out =>
        cases out with
        | error d => simp [h] at ok
        | ok unitValue =>
          cases unitValue
          obtain ⟨fits,uEq,pass⟩ := (Verdict.complete _ _ _ _ _).mp h
          subst uEq
          simp only [h] at ok
          cases hw : run lim (Prefixes.finish b
              (bill (sites (rule e send id f facts))))
              (PaidEmission.write owner cap plan s) with
          | mk v second =>
            cases second with
            | refused i d => simp [hw] at ok
            | done out =>
              cases out with
              | error d => simp [hw] at ok
              | ok t' =>
                simp only [hw,Prod.mk.injEq,Exit.done.injEq,Except.ok.injEq] at ok
                obtain ⟨rfl,rfl⟩ := ok
                exact ⟨fits,pass,(PaidEmission.paid _ _ _ _ _ _ _ _).mp hw⟩
  · rintro ⟨fits,pass,ticks,w⟩
    have first : run lim b (lower (rule e send id f facts)) =
        (Prefixes.finish b (bill (sites (rule e send id f facts))),Exit.done (.ok ())) :=
      (Verdict.complete _ _ _ _ _).mpr ⟨fits,rfl,pass⟩
    have sent : run lim (Prefixes.finish b
        (bill (sites (rule e send id f facts))))
        (PaidEmission.write owner cap plan s) = (c,Exit.done (.ok t)) :=
      (PaidEmission.paid _ _ _ _ _ _ _ _).mpr ⟨ticks,w⟩
    simp only [first,sent]

theorem classified (e : Env V) (send : Bool) (id : String)
    (f : ExitTests.Formula) (facts : C2Gate.Facts)
    (owner : Located.Site) (cap : Nat) (plan : Emission.Plan)
    (s : PaidEmission.Output) (lim : Budget.Vector) (b : Budget.Book) :
    let q := rule e send id f facts
    (∃ c i d, run lim b (lower q) = (c,Exit.refused i d) ∧
      composite lim b q owner cap plan s = (c,Exit.refused i d)) ∨
    (∃ c d, run lim b (lower q) = (c,Exit.done (.error d)) ∧
      composite lim b q owner cap plan s = (c,Exit.done (.error (.inl d)))) ∨
    ∃ u, run lim b (lower q) = (u,Exit.done (.ok ())) ∧
      ((∃ c i d, run lim u (PaidEmission.write owner cap plan s) =
          (c,Exit.refused i d) ∧
          composite lim b q owner cap plan s = (c,Exit.refused i d)) ∨
       (∃ c d, run lim u (PaidEmission.write owner cap plan s) =
          (c,Exit.done (.error d)) ∧
          composite lim b q owner cap plan s = (c,Exit.done (.error (.inr d)))) ∨
       ∃ c t, run lim u (PaidEmission.write owner cap plan s) =
          (c,Exit.done (.ok t)) ∧
          composite lim b q owner cap plan s = (c,Exit.done (.ok t))) := by
  dsimp only
  cases h : run lim b (lower (rule e send id f facts)) with
  | mk u first =>
    cases first with
    | refused i d =>
      exact Or.inl ⟨u,i,d,rfl,by simp [composite,h]⟩
    | done out =>
      cases out with
      | error d =>
        exact Or.inr (Or.inl ⟨u,d,rfl,by simp [composite,h]⟩)
      | ok unitValue =>
        cases unitValue
        cases hw : run lim u (PaidEmission.write owner cap plan s) with
        | mk v second =>
          cases second with
          | refused i d =>
            exact Or.inr (Or.inr ⟨u,rfl,Or.inl
              ⟨v,i,d,hw,by simp [composite,h,hw]⟩⟩)
          | done out2 =>
            cases out2 with
            | error d =>
              exact Or.inr (Or.inr ⟨u,rfl,Or.inr (Or.inl
                ⟨v,d,hw,by simp [composite,h,hw]⟩)⟩)
            | ok t =>
              exact Or.inr (Or.inr ⟨u,rfl,Or.inr (Or.inr
                ⟨v,t,hw,by simp [composite,h,hw]⟩)⟩)

theorem upper (a : Input V) (sp : Spec V) (ok : Correct a sp) (i : Site)
    (x : List Expressions.Child) (m : Checked) (n : Nat) (ps : List Site) (w : Site)
    (cap : n < m.parameter.cap) (found : reference a sp m = .ok ps)
    (first : ps[n]? = some w) :
    result (Found.assertion i a (.compare x (.below (n+1)) m)) =
      .error (.violation i w none) := by
  have seen := retained a sp ok m
  rw [found] at seen
  change result (witnesses a m) = .ok (ps.take m.parameter.cap) at seen
  have path : (ps.take m.parameter.cap)[n]? = some w := by
    rw [List.getElem?_take,if_pos cap,first]
  obtain ⟨lt,_⟩ := List.getElem?_eq_some_iff.mp path
  have bad : ExitTests.test (.below (n+1)) (ps.take m.parameter.cap).length = false := by
    exact decide_eq_false (Nat.not_lt_of_ge (Nat.succ_le_of_lt lt))
  simp only [Found.assertion,Found.evaluate,result,(sequence _ _).1,seen,Except.bind,
    Found.compare,Found.verdict,bad,Nat.add_sub_cancel,path,Bool.false_eq_true,if_false] <;> rfl

theorem compiled_excess (e : Env V) (send : Bool) (id : String)
    (t : Vocabulary.Tree) (facts : C2Gate.Facts) (x : List Expressions.Child)
    (m : Checked) (n : Nat) (ps : List Site) (w : Site)
    (valid : ExitTests.analyzeTest e.ctx t = some (.compare x (.below (n+1)) m))
    (compiled : C2Gate.Rule)
    (h : compile e send ⟨id,none,some .test,[t],[],none,none,none⟩ = some compiled)
    (found : reference (e.input send (e.whereAt id facts) facts)
      (e.spec send (e.whereAt id facts) facts) m = .ok ps)
    (first : ps[n]? = some w) :
    result (compiled facts) = .error (.violation (e.whereAt id facts) w none) := by
  simp [compile,valid] at h
  subst compiled
  have v := ExitTests.valid_parse e.ctx e.ctx.depth t (.compare x (.below (n+1)) m) (by
    unfold ExitTests.analyzeTest at valid
    split at valid
    · exact valid
    · contradiction)
  change prepare e.ctx.schema e.ctx.root e.ctx.source e.ctx.depth (.below (n+1)) x = some m at v
  have k := ((admissible _ _ _ _ _ _ _).mp v).2.2.2.1
  have cap : n < m.parameter.cap := of_decide_eq_true k
  exact upper _ _ (e.correct _ _ _) _ x m n ps w cap found first

theorem together (a : Input V) (sp : Spec V) (ok : Correct a sp) (i : Site)
    (x y : List Expressions.Child) (m n : Checked) (p q : Site) (ps qs : List Site)
    (cm : 0 < m.parameter.cap) (cn : 0 < n.parameter.cap)
    (l : reference a sp m = .ok (p :: ps)) (r : reference a sp n = .ok (q :: qs)) :
    let f := ExitTests.Formula.neg (.conj (.compare x (.above 0) m) (.compare y (.above 0) n))
    result (Found.assertion i a f) =
      .error (.violation i (Found.later p q) (some (p,q))) := by
  have left := retained a sp ok m
  have right := retained a sp ok n
  rw [l] at left
  rw [r] at right
  obtain ⟨j,h⟩ := Nat.exists_eq_succ_of_ne_zero (Nat.ne_of_gt cm)
  obtain ⟨k,g⟩ := Nat.exists_eq_succ_of_ne_zero (Nat.ne_of_gt cn)
  rw [h] at left
  rw [g] at right
  simp [Found.assertion,Found.evaluate,result,(sequence _ _).1,left,right,Except.bind,
    Found.compare,Found.verdict,Found.combine,ExitTests.test]

end ProofBind
