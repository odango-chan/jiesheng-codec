import ReplayGate
import ProofBind

namespace BoundExit
open Budget CallWire C2Evidence ExitSchedule ReplayGate

/- §§4.3, 4.7.1, 4.9. The outer dispatch fixes an admitted route
   and event registry. A mandatory header error cannot be skipped.
   A check is reached only after entry, children and tail ownership.
   The raw result is kept privately until the recovery decision. -/
variable {V : Type}

structure Scope (V : Type) where
  env : ProofBind.Env V
  sending : Bool
  tests : List Vocabulary.Tree
  owner : Located.Site
  parts : List C2Scope.Child
  tail : C2Scope.Policy
  permit : Permit

def frame (p : Scope V) (s : StateAt) :=
  {s with pos := p.permit.header.body, cap := p.permit.header.stop}

def ready (p : Scope V) (s : StateAt) : Bool :=
  let h := p.permit.header
  h.mandatory.isNone && decide (s.pos ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ s.cap ∧
    h.stop ≤ s.staged.effects.1.data.length*8)

def raw (lim : Vector) (k : Nat) (p : Scope V) (s : StateAt) (rs : List C2Gate.Rule) :=
  observed lim (direction p.sending) k (C2Scope.scope p.owner p.parts p.tail rs) (frame p s)

def run (lim : Vector) (k : Nat) (p : Scope V) (s : StateAt) : Option Outcome :=
  if ready p s then
    (ProofBind.load p.env p.sending p.tests).map fun rs =>
      handle lim p.permit p.sending s (raw lim k p s rs)
  else none

theorem source (lim : Vector) (k : Nat) (p : Scope V) (s t : StateAt)
    (x : Occurrences.Item (List Value)) (e : Detail)
    (ok : run lim k p s = some (.omitted t x e)) :
    let a := p.permit
    ready p s = true ∧ p.sending = false ∧
      ∃ rs d b xs hs r w pair pos,
        ProofBind.load p.env p.sending p.tests = some rs ∧
        raw lim k p s rs = .fail d b xs hs (some e) ∧
        C2Origin.origin lim (direction p.sending) d e
          (C2Scope.scope p.owner p.parts p.tail rs) (CallFunds.prepare (frame p s) k) ∧
        d.message = a.message ∧ d.path = a.path ∧
        e = .done (.error (.violation a.site w pair)) ∧ w.pos = some pos ∧
        d.cause = .invalidCondition a.site.owner pos ∧
        Receivers.Authorized a.policy a.ordinal a.field a.header a.event (.child pos a.code) r ∧
        scan lim b (Coverage.demand (carried s b hs) (hit a s)) order = none ∧
        t = restore a s (Coverage.pay (carried s b hs) (hit a s)) ∧
        x = skipped a s r := by
  rw [run] at ok
  split at ok <;> try contradiction
  rename_i active
  obtain ⟨rs,loaded,done⟩ := Option.map_eq_some_iff.mp ok
  obtain ⟨d,b,xs,hs,r,bad,_,valid,fee,last,item⟩ :=
    (omission lim p.permit p.sending s (raw lim k p s rs) t x e).mp done
  obtain ⟨send,msg,path,w,pair,pos,err,atPos,cause,_,auth⟩ := licensed _ _ _ _ _ valid
  have actual := (C2Origin.complete lim (direction p.sending) k
    (C2Scope.scope p.owner p.parts p.tail rs) (frame p s) d e).mp (by
      change publish _ (raw lim k p s rs) = _
      rw [bad]
      rfl)
  exact ⟨active,send,rs,d,b,xs,hs,r,w,pair,pos,loaded,bad,actual.2,msg,path,err,atPos,
    cause,auth,fee,last,item⟩

theorem rejected (lim : Vector) (k : Nat) (p : Scope V) (s a b c : StateAt)
    (ys zs : Log) (pre post : List C2Gate.Rule) (r : C2Gate.Rule) (why : Verdict.Fault)
    (loaded : ProofBind.load p.env p.sending p.tests = some (pre ++ r :: post))
    (start : scan lim (frame p s).book (CallFunds.tariff k) order = none)
    (he : C2Scope.Accepts lim (direction p.sending) (.gate (.enter p.owner))
      (CallFunds.prepare (frame p s) k) a [])
    (hb : C2Scope.Accepts lim (direction p.sending) (C2Scope.children p.parts) a b ys)
    (hc : C2Scope.Accepts lim (direction p.sending) (C2Scope.finish p.owner p.tail) b c zs)
    (pass : ∀ q ∈ pre, Verdict.result (q (C2Gate.facts c)) = .ok ())
    (bad : Verdict.result (r (C2Gate.facts c)) = .error why)
    (fee : ∀ j, Prefixes.required c.book
      (Verdict.bill (Verdict.sites (agenda (pre ++ r :: post) c))) j ≤ lim j)
    (active : ready p s = true) :
    let rs := pre ++ r :: post
    let z := raw lim k p s rs
    let u := Prefixes.finish c.book (Verdict.bill (Verdict.sites (agenda rs c)))
    run lim k p s = some (handle lim p.permit p.sending s z) ∧
      publish (frame p s).staged.message z =
        .error (CallStack.freeze c (C2Gate.problem c why),some (.done (.error why))) ∧
      (CallSeen.resumeAt (frame p s) (erase z)).staged.facts = s.staged.facts ∧
      (CallSeen.resumeAt (frame p s) (erase z)).staged.children = s.staged.children ∧
      (CallSeen.resumeAt (frame p s) (erase z)).staged.effects.1 = s.staged.effects.1 ∧
      Metered.usage (Transaction.spent (erase z).1) = Metered.usage u := by
  obtain ⟨_,gate,failed⟩ := ExitSchedule.rejected lim pre post r c why pass bad fee
  have back := ExitSchedule.rollback lim p.sending k p.owner p.parts p.tail
    (pre ++ r :: post) (frame p s) a b c ys zs _ _ start he hb hc failed
  refine ⟨by simp [run,active,loaded],?_,?_⟩
  · apply (C2Origin.complete _ _ _ _ _ _ _).mpr
    refine ⟨start,Or.inr ⟨a,[],he,Or.inr ⟨b,ys,hb,Or.inr ⟨c,zs,hc,?_,rfl⟩⟩⟩⟩
    exact congrArg Prod.snd gate
  · simp only [raw,projection]
    exact back.2

end BoundExit