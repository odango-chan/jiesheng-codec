import C2Gate
import MatchMerge
import Recovery

namespace ExitOwners
open Located Verdict MatchMerge

/- FM-P4/5 and CL-P3. The owner supplies the completed, indexed
   receive history or the proposed outgoing projection. Both use
   the same fixed, bounded contribution slots. The capture of a
   violation is private until an authorized syntax rule is selected. -/
variable {V : Type}

structure Inputs (V : Type) where
  incoming : C2Gate.Facts → List (Occurrences.Item (Group V))
  outgoing : C2Gate.Facts → List (Projection.Write (Group V))

def groups (a : Inputs V) (sending : Bool) (f : Nat) (s : C2Gate.Facts) :=
  if sending then send f (a.outgoing s) else receive f (a.incoming s)

def assess (r : Site) (m : Nat) (test : Aggregate.Predicate V)
    (xs : List (Group V)) : Check Unit :=
  .ask r fun _ =>
    seq (merge (m+1) test [] xs) fun paths =>
      .ask (Aggregate.tag r 3) fun _ =>
        match paths[m]? with
        | none => .stop (.ok ())
        | some p => .stop (.error (.violation r p none))

def check (a : Inputs V) (sending : Bool) (f : Nat) (r : Site) (m : Nat)
    (test : Aggregate.Predicate V) : C2Gate.Rule := fun s =>
  assess r m test (groups a sending f s)

theorem excess (r : Site) (m : Nat) (test : Aggregate.Predicate V) (xs : List (Group V))
    (f : V → Bool) (known : ∀ x ∈ xs, Aggregate.Total test f x.2) :
    (sites (assess r m test xs)).length = cost (m+1) test f xs + 2 ∧
    result (assess r m test xs) =
      match (Matches.hits f (xs.flatMap Prod.snd))[m]? with
      | none => .ok ()
      | some i => .error (.violation r i none) := by
  obtain ⟨eq,n⟩ := committed (m+1) test f [] xs known
  simp only [List.take_nil,List.nil_append] at eq n
  simp only [assess,result,sites,(sequence _ _).1,(sequence _ _).2,eq,Except.bind,
    List.getElem?_take,Nat.lt_succ_self,if_true,List.length_cons,List.length_append,n]
  cases (Matches.hits f (xs.flatMap Prod.snd))[m]? <;> simp [result,sites]

theorem single_contribution (a : Inputs V) (facts : C2Gate.Facts) (f : Nat) (r : Site)
    (m : Nat) (test : Aggregate.Predicate V) (policy : Projection.Sender) (ord : Projection.Order)
    (ok : Projection.prepare policy (Projection.writable (a.incoming facts)) ord =
      some (a.outgoing facts)) :
    check a true f r m test facts = check a false f r m test facts ∧
    ∀ x ∈ a.outgoing facts, policy.primary x.field = some x.key := by
  obtain ⟨eq,primary⟩ := shared (m+1) test policy _ ord _ ok f
  refine ⟨?_,primary⟩
  simp only [check,groups,if_true,Bool.false_eq_true,if_false,assess,eq]

def pairRule (r : Site) (u d : V → Bool)
    (items : C2Gate.Facts → List (Site × V)) : C2Gate.Rule :=
  fun s => forbid r u d (items s)

theorem later (r : Site) (u d : V → Bool) (items : C2Gate.Facts → List (Site × V))
    (s : C2Gate.Facts) (p q w : Site)
    (bad : result (pairRule r u d items s) = .error (.violation r w (some (p,q)))) :
    ∃ i j, Witnesses.first u 0 (items s) = some (i,p) ∧
      Witnesses.first d 0 (items s) = some (j,q) ∧ w = if i ≤ j then q else p := by
  apply Witnesses.later
  rw [pairRule,conflict] at bad
  cases h : Witnesses.conflict u d (items s) with
  | none => rw [h] at bad; contradiction
  | some z =>
    obtain ⟨x,y,v⟩ := z
    rw [h] at bad
    simp at bad
    obtain ⟨rfl,rfl,rfl⟩ := bad
    rfl

def disposition (sending : Bool) (rule : Site) (reason : Nat) :
    Located.Exit Unit Verdict.Fault → Option (Recovery.Fault Verdict.Fault)
  | .done (.error (.violation i w pair)) =>
    if !sending && decide (rule = i) then some (.localSyntax reason (.violation i w pair))
    else some (.terminal (.violation i w pair))
  | .done (.error d) => some (.terminal d)
  | _ => none

theorem permission (sending : Bool) (rule : Site) (reason : Nat) (e : Located.Exit Unit Fault)
    (d : Fault) :
    disposition sending rule reason e = some (.localSyntax reason d) ↔
      sending = false ∧ e = .done (.error d) ∧ ∃ w pair, d = .violation rule w pair := by
  cases e with
  | refused => simp [disposition]
  | done out =>
    cases out with
    | ok => simp [disposition]
    | error err =>
      cases err with
      | missing | child => cases d <;> simp [disposition]
      | violation i w pair =>
        cases d <;> cases sending <;> by_cases h : rule = i <;> simp [disposition,h,eq_comm] <;> grind

end ExitOwners
