import OneChoice
import Emission
import Coverage

namespace PaidEmission
open Budget Located Octets

/- The measured representation supplies immutable code words and
   bit payloads. This pass only writes them. Entries, predicates
   and measurement are distinct actions. Each atom is a bit copy,
   with one work unit per bit. Byte copies have a separate tariff. -/
structure Output where
  bs : Bytes
  pos : Nat
  seen : Coverage.Direction → Nat → Bool

def hit (s : Output) (w : Nat) : Coverage.Hit := ⟨.output,s.pos,w,w,0,0⟩
def ledger (s : Output) : Coverage.Ledger := ⟨initial,s.seen⟩

def event (site : Site) (s : Output) (w : Nat) : Tick :=
  ⟨{site with pos := some s.pos},
    ⟨s.pos,zero,zero,Coverage.demand (ledger s) (hit s w)⟩⟩

def finish (s : Output) (w : Nat) (out : Bytes) (q : Nat) : Output :=
  ⟨out,q,(Coverage.pay (ledger s) (hit s w)).seen⟩

abbrev Program := Supply.Program Output

def atom (site : Site) (cap w : Nat) (x : Emission.Plan) (s : Output) : Program :=
  if s.pos ≤ cap ∧ w ≤ cap-s.pos ∧ s.pos ≤ s.bs.length*8 ∧ w ≤ s.bs.length*8-s.pos then
    .action (event site s w) fun _ =>
      match Emission.emit cap x s.bs s.pos with
      | none => .done (.error .outOfDomain)
      | some (out,q) => .done (.ok (finish s w out q))
  else .done (.error (.shortInput (min cap (s.bs.length*8))))

def write (site : Site) (cap : Nat) : Emission.Plan → Output → Program
  | .empty,s =>
    if s.pos ≤ cap ∧ s.pos ≤ s.bs.length*8 then .done (.ok s)
    else .done (.error (.shortInput (min cap (s.bs.length*8))))
  | .word o w n,s => atom site cap w (.word o w n) s
  | .payload w v,s => atom site cap w (.payload w v) s
  | .seq a b,s => OneChoice.bind (write site cap a s) (write site cap b)

def Written (site : Site) (cap : Nat) :
    Emission.Plan → Output → Output → List Tick → Prop
  | .empty,s,t,xs => s.pos ≤ cap ∧ s.pos ≤ s.bs.length*8 ∧ t = s ∧ xs = []
  | .seq a b,s,t,xs => ∃ u ys zs, Written site cap a s u ys ∧
      Written site cap b u t zs ∧ xs = ys ++ zs
  | .word o w n,s,t,xs => Emission.Writes cap (.word o w n) s.bs s.pos t.bs t.pos ∧
      t.seen = (Coverage.pay (ledger s) (hit s w)).seen ∧ xs = [event site s w]
  | .payload w v,s,t,xs => Emission.Writes cap (.payload w v) s.bs s.pos t.bs t.pos ∧
      t.seen = (Coverage.pay (ledger s) (hit s w)).seen ∧ xs = [event site s w]

theorem atomic (site : Site) (cap w : Nat) (x : Emission.Plan)
    (s t : Output) (xs : List Tick) (size : (Emission.widths x).sum = w) :
    trace (atom site cap w x s) = (xs,.ok t) ↔
    Emission.Writes cap x s.bs s.pos t.bs t.pos ∧
      t.seen = (Coverage.pay (ledger s) (hit s w)).seen ∧ xs = [event site s w] := by
  constructor
  · intro good
    rw [atom] at good
    split at good
    · cases h : Emission.emit cap x s.bs s.pos with
      | none => simp [trace,h] at good
      | some out =>
        obtain ⟨bs,q⟩ := out
        simp only [trace,h,Prod.mk.injEq,Except.ok.injEq] at good
        obtain ⟨rfl,rfl⟩ := good
        exact ⟨(Emission.faithful _ _ _ _ _ _).mp h,rfl,rfl⟩
    · simp [trace] at good
  · rintro ⟨ok,seen,rfl⟩
    obtain ⟨_,endPos,capOK,len,_⟩ := Emission.measured ok
    have safe : s.pos ≤ cap ∧ w ≤ cap-s.pos ∧ s.pos ≤ s.bs.length*8 ∧
        w ≤ s.bs.length*8-s.pos := by omega
    have eq : finish s w t.bs t.pos = t := by
      obtain ⟨data,pos,mask⟩ := t
      change mask = _ at seen
      subst mask
      rfl
    simp only [atom,if_pos safe,trace,(Emission.faithful _ _ _ _ _ _).mpr ok,eq]

theorem agrees (site : Site) (cap : Nat) (x : Emission.Plan) (s t : Output) (xs : List Tick) :
    trace (write site cap x s) = (xs,.ok t) ↔ Written site cap x s t xs := by
  induction x generalizing s t xs with
  | empty =>
    by_cases ok : s.pos ≤ cap ∧ s.pos ≤ s.bs.length*8
    · simp [write,ok.1,ok.2,trace,Written,eq_comm,and_comm]
    · rw [write,if_neg ok,Written]
      simp only [trace,Prod.mk.injEq]
      constructor
      · rintro ⟨_,h⟩; contradiction
      · rintro ⟨a,b,_⟩; exact False.elim (ok ⟨a,b⟩)
  | word => exact atomic _ _ _ _ _ _ _ rfl
  | payload => exact atomic _ _ _ _ _ _ _ rfl
  | seq a b ha hb =>
    rw [write,Written]
    obtain ⟨left,right⟩ := OneChoice.sequence (write site cap a s) (write site cap b)
    rw [Prod.ext_iff,left,right]
    constructor
    · rintro ⟨join,ok⟩
      cases h : (trace (write site cap a s)).2 with
      | error => rw [h] at ok; contradiction
      | ok u =>
        rw [h] at join ok
        exact ⟨u,_,_,(ha _ _ _).mp (Prod.ext rfl h),(hb _ _ _).mp (Prod.ext rfl ok),join.symm⟩
    · rintro ⟨u,ys,zs,h,k,rfl⟩
      simp only [(ha _ _ _).mpr h,(hb _ _ _).mpr k]
      exact ⟨trivial,trivial⟩

theorem content (site : Site) (cap : Nat) (x : Emission.Plan)
    (s t : Output) (xs : List Tick) (w : Written site cap x s t xs) :
    Emission.Writes cap x s.bs s.pos t.bs t.pos := by
  induction x generalizing s t xs with
  | empty =>
    obtain ⟨lo,hi,rfl,_⟩ := w
    exact ⟨lo,hi,rfl,rfl⟩
  | word | payload => exact w.1
  | seq a b ha hb =>
    obtain ⟨u,ys,zs,h,k,_⟩ := w
    exact ⟨_,_,ha _ _ _ h,hb _ _ _ k⟩

theorem paid (site : Site) (cap : Nat) (x : Emission.Plan)
    (s t : Output) (lim : Vector) (b c : Book) :
    run lim b (write site cap x s) = (c,.done (.ok t)) ↔
    ∃ xs, Written site cap x s t xs ∧
      (∀ d, Prefixes.required b (xs.map Tick.cost) d ≤ lim d) ∧
      Prefixes.finish b (xs.map Tick.cost) = c := by
  rw [full]
  constructor
  · rintro ⟨funds,last,ret⟩
    exact ⟨_,(agrees _ _ _ _ _ _).mp (Prod.ext rfl ret),funds,last⟩
  · rintro ⟨xs,ok,funds,last⟩
    rw [(agrees _ _ _ _ _ _).mpr ok]
    exact ⟨funds,last,rfl⟩

theorem frame (site : Site) (cap : Nat) (x : Emission.Plan)
    (s t : Output) (lim : Vector) (b c : Book)
    (ok : run lim b (write site cap x s) = (c,.done (.ok t))) :
    Emission.emit cap x s.bs s.pos = some (t.bs,t.pos) ∧
      Emission.legal x ∧ Adjacent.Frame s.bs t.bs s.pos (Emission.widths x).sum cap t.pos := by
  obtain ⟨xs,w,_⟩ := (paid _ _ _ _ _ _ _ _).mp ok
  have spec := content _ _ _ _ _ _ w
  exact ⟨(Emission.faithful _ _ _ _ _ _).mpr spec,Emission.measured spec⟩

end PaidEmission
