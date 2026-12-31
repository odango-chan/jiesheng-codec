import Decomposition
import Dispatch
import ProbeLoop

namespace Phases
open ObjectRows Sequences Budget

/- #28 SP-03 and UB-P4. One selected position has its own grammar
   and exactness owner. An independent outer extent is required for
   a remainder before an active successor. Nothing infers a length
   from absence. An inherited recursive ceiling gives no endpoint. -/
inductive Form where
  | noLength (body : Decomposition.Shape)
  | field (site : Envelope.Site)
  | bound (f : Dynamic.Frame)
  | remainder (suffix : Option Nat)

structure Span where
  first : Nat
  stop : Nat
  lengthValue : Option Nat
  deriving DecidableEq

def openAt (bs : Octets.Bytes) (p cap : Nat) (next : Bool) : Form → Option Span
  | .noLength body => (Decomposition.parse bs body p cap).map fun t => ⟨p,t.2,none⟩
  | .field f => (Envelope.read f p cap bs).map fun w => ⟨w.start,w.stop,some w.count⟩
  | .bound f =>
    (Regions.receive p f.prior f.inc f.unit f.len f.limit cap f.reserve).map
      fun q => ⟨p,q,some f.len⟩
  | .remainder suffix => if next && suffix.isNone then none else
      (Regions.restEnd p cap (suffix.getD 0)).map fun q => ⟨p,q,none⟩

theorem recursive (bs : Octets.Bytes) (p cap : Nat) (next : Bool)
    (body : Decomposition.Shape) (z : Span) :
    openAt bs p cap next (.noLength body) = some z ↔
      ∃ x q, Decomposition.Reads bs body p x q ∧ q ≤ cap ∧ z = ⟨p,q,none⟩ := by
  constructor
  · intro h
    obtain ⟨⟨x,q⟩,yes,eq⟩ := Option.map_eq_some_iff.mp h
    obtain ⟨r,hq⟩ := Decomposition.sound _ _ _ _ _ _ yes
    exact ⟨x,q,r,hq,eq.symm⟩
  · rintro ⟨x,q,r,hq,rfl⟩
    simp [openAt,Decomposition.complete r cap hq]

theorem independent (bs : Octets.Bytes) (p cap : Nat) (next : Bool)
    (suffix : Option Nat) (z : Span) :
    openAt bs p cap next (.remainder suffix) = some z ↔
      (next = true → suffix ≠ none) ∧
      ∃ q, p ≤ q ∧ q+suffix.getD 0 = cap ∧ z = ⟨p,q,none⟩ := by
  rw [openAt]
  by_cases h : next = true → suffix ≠ none
  · have go : ¬ (next && suffix.isNone) = true := by
      cases next <;> cases suffix <;> simp_all
    rw [if_neg go,and_iff_right h,Option.map_eq_some_iff]
    constructor
    · rintro ⟨q,hit,eq⟩
      obtain ⟨lo,hi⟩ := (Regions.rest_exact _ _ _ _).mp hit
      exact ⟨q,lo,hi,eq.symm⟩
    · rintro ⟨q,lo,hi,eq⟩
      exact ⟨q,(Regions.rest_exact _ _ _ _).mpr ⟨lo,hi⟩,eq.symm⟩
  · cases next <;> cases suffix <;> simp_all

variable {X : Type}

/- A completed, admitted search is the only way to enter the length
   controller. A failure or refusal cannot fall through to a prefix. -/
def receive (lim : Vector) (s : Book) (ws : List Nat) (rs : List (Rule X))
    (fb : Option (Entry X)) (key : Except Dispatch.Stop Key)
    (form : Entry X → Form) (bs : Octets.Bytes) (p cap : Nat) (next : Bool) :
    Book × Funding.Verdict (Entry X) Dispatch.Stop × Option Span :=
  let hit := Funding.actual lim s (Dispatch.decideAt ws rs fb key)
  (hit.1,hit.2,match hit.2 with
    | .result (.ok e) => openAt bs p cap next (form e)
    | _ => none)

theorem before_length (lim : Vector) (s t : Book) (ws : List Nat) (rs : List (Rule X))
    (fb : Option (Entry X)) (k : Key) (form : Entry X → Form) (bs : Octets.Bytes)
    (p cap : Nat) (next : Bool) (e : Entry X) (z : Option Span) :
    receive lim s ws rs fb (.ok k) form bs p cap next = (t,.result (.ok e),z) ↔
      let charges := (Decision.visits k (rs.map compile)).map Dispatch.cost
      (within ws k = true ∧ EffectiveRow rs fb k e ∧
        (∀ d, Prefixes.required s charges d ≤ lim d) ∧ Prefixes.finish s charges = t) ∧
        openAt bs p cap next (form e) = z := by
  dsimp only
  rw [← Dispatch.handoff]
  unfold receive
  cases Funding.actual lim s (Dispatch.decideAt ws rs fb (.ok k)) with
  | mk b result =>
    cases result with
    | refused => simp
    | result r =>
      cases r with
      | error => simp
      | ok a =>
        simp only [Prod.mk.injEq,Funding.Verdict.result.injEq,Except.ok.injEq]
        constructor
        · rintro ⟨rfl,rfl,h⟩
          exact ⟨⟨rfl,rfl⟩,h⟩
        · rintro ⟨⟨rfl,rfl⟩,h⟩
          exact ⟨rfl,rfl,h⟩

theorem stationary (lim : Vector) (p : ProbeLoop.Plan) (parent : p.parent = true)
    (s : ProbeLoop.Cursor) (rest : List ProbeLoop.Action) :
    run (ProbeLoop.transfer lim p :: rest) s = run rest s ∧
    (Root.Config.mk s s rest).pending.length <
      (Root.Config.mk s s (ProbeLoop.transfer lim p :: rest)).pending.length := by
  constructor
  · cases h : run rest s <;> simp [run,ProbeLoop.transfer,parent,Sequences.bind,h,prepend]
  · exact Nat.lt_succ_self _

theorem controls :
    openAt [0#8,51#8] 0 16 true (.noLength .absent) = some ⟨0,0,none⟩ ∧
    openAt [0#8,51#8] 0 16 true (.field Envelope.octet) = some ⟨8,8,some 0⟩ ∧
    openAt [0#8,51#8] 0 16 true (.remainder none) = none ∧
    openAt [0#8,51#8] 0 16 true (.remainder (some 8)) = some ⟨0,8,none⟩ ∧
    openAt [0#8,51#8] 8 16 false (.remainder none) = some ⟨8,16,none⟩ := by decide


open ProbeLoop in
theorem final_peek (lim : Vector) (p : ProbeLoop.Plan) (item : Nat → ProbeLoop.Action)
    (k i : Nat) (s u : Cursor) (xs : List Dynamic.Event)
    (parent : p.parent = true)
    (h : ProbeLoop.receive lim p item k i s = .ok u xs) :
    ∃ v ys, peek lim p v = .ok u ys ∧ u.staged.1.value = p.marker := by
  induction k generalizing i s xs with
  | zero =>
    rw [ProbeLoop.receive] at h
    obtain ⟨v,ys,zs,probe,last,_⟩ := (bind_ok_iff _ _ _ _).mp h
    split at last
    · rename_i hit
      simp [ProbeLoop.transfer,parent] at last
      obtain ⟨rfl,_⟩ := last
      exact ⟨s,ys,probe,hit⟩
    · contradiction
  | succ k ih =>
    rw [ProbeLoop.receive] at h
    obtain ⟨v,ys,zs,probe,last,_⟩ := (bind_ok_iff _ _ _ _).mp h
    split at last
    · rename_i hit
      simp [ProbeLoop.transfer,parent] at last
      obtain ⟨rfl,_⟩ := last
      exact ⟨s,ys,probe,hit⟩
    · obtain ⟨t,_,bs,_,rest,_⟩ := (bind_ok_iff _ _ _ _).mp last
      exact ih (i+1) t bs rest

open ProbeLoop in
def terminated (lim : Vector) (p : ProbeLoop.Plan) (item : Nat → ProbeLoop.Action)
    (k i : Nat) : ProbeLoop.Action := fun s =>
  Sequences.bind (ProbeLoop.receive lim p item k i s) fun u =>
    if p.parent then takeMarker lim p u else .ok u []

open ProbeLoop in
theorem parent_consumes (lim : Vector) (p : ProbeLoop.Plan) (item : Nat → ProbeLoop.Action)
    (k i : Nat) (s t : Cursor) (xs : List Dynamic.Event)
    (parent : p.parent = true)
    (h : terminated lim p item k i s = .ok t xs) :
    ∃ u ys zs, ProbeLoop.receive lim p item k i s = .ok u ys ∧
      takeMarker lim p u = .ok t zs ∧ xs = ys ++ zs ∧
      t.pos = u.pos+p.marker.length ∧ t.staged.1.value = p.marker ∧
      t.book.current .input = u.book.current .input ∧
      t.book.current .steps = u.book.current .steps+p.marker.length := by
  rw [terminated] at h
  obtain ⟨u,ys,zs,parsed,read,join⟩ := (bind_ok_iff _ _ _ _).mp h
  simp only [parent,if_true] at read
  obtain ⟨v,ev,probe,hit⟩ := final_peek _ _ _ _ _ _ _ _ parent parsed
  obtain ⟨pos,qt,same,one,steps⟩ := single_coverage _ _ _ _ _ _ _ probe read
  have used := (peeks _ _ _ _ _ probe).2.2.2.2.2.1
  exact ⟨u,ys,zs,parsed,read,join,by omega,same.trans hit,one,by omega⟩

end Phases
