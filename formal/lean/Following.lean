import Phases
import Endpoint

namespace Following
open Decomposition Phases UseSites Derivation Octets

/- The selected body is followed by the actual active suffix.
   The caller cannot provide a smaller minimum or a different
   cached rule. A missing active successor uses Shape.absent. -/
def first (bs : Bytes) (a b : Shape) (p cap : Nat) :=
  if p + lower b ≤ cap then openAt bs p (cap-lower b) true (.noLength a)
  else none

theorem protects (bs : Bytes) (a b : Shape) (p cap : Nat) (z : Span) :
    first bs a b p cap = some z ↔
    ∃ v q, Reads bs a p v q ∧ q + lower b ≤ cap ∧ z = ⟨p,q,none⟩ := by
  unfold first
  constructor
  · intro ok
    split at ok
    · obtain ⟨v,q,r,hi,eq⟩ := (recursive _ _ _ _ _ _).mp ok
      exact ⟨v,q,r,by omega,eq⟩
    · contradiction
  · rintro ⟨v,q,r,hi,eq⟩
    have lo := (extent r).1
    rw [if_pos (by omega : p + lower b ≤ cap)]
    exact (recursive _ _ _ _ _ _).mpr ⟨v,q,r,by omega,eq⟩

theorem pair (bs : Bytes) (a b : Shape) (p cap : Nat) (x y : Trace) (q : Nat) :
    parse bs (.pair a b) p cap = some (.pair x y,q) ↔
    ∃ m, first bs a b p cap = some ⟨p,m,none⟩ ∧ Reads bs a p x m ∧
      parse bs b m cap = some (y,q) := by
  constructor
  · intro ok
    obtain ⟨r,hi⟩ := sound _ _ _ _ _ _ ok
    cases r with
    | @pair _ _ _ m _ _ _ left right =>
      have lo := (extent right).1
      exact ⟨m,(protects _ _ _ _ _ _).mpr ⟨_,_,left,by omega,rfl⟩,left,
        Decomposition.complete right _ hi⟩
  · rintro ⟨m,_,left,k⟩
    obtain ⟨right,hi⟩ := sound _ _ _ _ _ _ k
    exact Decomposition.complete (.pair left right) _ hi

def resolve (a : Use) (rs : List Rule) (send : Bool) (p cap reserve : Nat) :=
  if a.key.sending = send ∧ p + reserve ≤ cap then UseSites.select a rs else none

def Bound (a : Use) (rs : List Rule) (send : Bool) (p cap reserve : Nat) (e : Evidence) :=
  a.key.sending = send ∧ p + reserve ≤ cap ∧
    ∃ r, hits rs a.key = [r] ∧ r.key = a.key ∧
      e = ⟨a,r.owner,r.child,r.selection,choose a r⟩

theorem identity (a : Use) (rs : List Rule) (send : Bool) (p cap reserve : Nat)
    (e : Evidence) :
    resolve a rs send p cap reserve = some e ↔ Bound a rs send p cap reserve e := by
  unfold resolve Bound UseSites.select
  constructor
  · intro h
    split at h
    · rename_i within
      split at h
      · rename_i r found
        have mem : r ∈ hits rs a.key := by rw [found]; simp
        have eq := (List.mem_filter.mp mem).2
        exact ⟨within.1,within.2,r,found,of_decide_eq_true eq,(Option.some.inj h).symm⟩
      · contradiction
    · contradiction
  · rintro ⟨dir,fit,r,only,_,rfl⟩
    rw [if_pos ⟨dir,fit⟩,only]

def receive (a : Use) (rs : List Rule) (bs : Bytes) (body : Nat → Nat → Shape)
    (suffix : Shape) (p cap n : Nat) :=
  (resolve a rs false p cap (lower suffix)).bind fun e =>
    Endpoint.receive e bs (body e.selection e.child) p (cap-lower suffix) n

theorem decode (a : Use) (rs : List Rule) (bs : Bytes) (body : Nat → Nat → Shape)
    (suffix : Shape) (p cap n q : Nat) (v : Trace) :
    receive a rs bs body suffix p cap n = some (v,q) ↔
      ∃ e, Bound a rs false p cap (lower suffix) e ∧ Endpoint.compatible e n ∧
        0 < scale e.useSite.key.unit ∧ q + lower suffix ≤ cap ∧
        Reads bs (body e.selection e.child) p v q ∧
        Frames.measure 0 (q-p) (scale e.useSite.key.unit) = some n := by
  simp only [receive,Option.bind_eq_some_iff,identity,Endpoint.decode]
  constructor <;> rintro ⟨e,b,c,u,h,r,m⟩ <;>
    exact ⟨e,b,c,u,by have := b.2.1; omega,r,m⟩

def send (a : Use) (rs : List Rule) (bs : Bytes) (body : Nat → Nat → Emission.Plan)
    (suffix : Emission.Plan) (p cap maximum : Nat) (hint : Option Nat) :=
  let later := (Emission.widths suffix).sum
  (resolve a rs true p cap later).bind fun e =>
    Endpoint.write e bs (body e.selection e.child) p (cap-later) maximum hint

theorem encode (a : Use) (rs : List Rule) (bs out : Bytes) (body : Nat → Nat → Emission.Plan)
    (suffix : Emission.Plan) (p cap maximum n q : Nat) (hint : Option Nat) :
    send a rs bs body suffix p cap maximum hint = some (n,out,q) ↔
      ∃ e, Bound a rs true p cap (Emission.widths suffix).sum e ∧ n ≤ maximum ∧
        (hint = none ∨ hint = some n) ∧ Endpoint.compatible e n ∧
        0 < scale e.useSite.key.unit ∧ q + (Emission.widths suffix).sum ≤ cap ∧
        (Emission.widths (body e.selection e.child)).sum = n*scale e.useSite.key.unit ∧
        Emission.Writes q (body e.selection e.child) bs p out q := by
  simp only [send,Option.bind_eq_some_iff,identity,Endpoint.encode]
  constructor <;> rintro ⟨e,b,hi,eq,c,u,h,r,m⟩ <;>
    exact ⟨e,b,hi,eq,c,u,by have := b.2.1; omega,r,m⟩

theorem controls :
    first [0#8,1#8] (.raw 16) (.raw 8) 0 16 = none ∧
    first [0#8,1#8] (.raw 8) (.raw 8) 0 16 = some ⟨0,8,none⟩ ∧
    first [0#8,1#8] (.raw 16) .absent 0 16 = some ⟨0,16,none⟩ := by decide

end Following
