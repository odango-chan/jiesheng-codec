import UseSites
import Decomposition

namespace Endpoint
open UseSites Derivation Decomposition Emission Octets

/- NI-P11. A fixed override imposes an additional equality.
   Suppression removes the inherited equality, never the certified
   measurement or the active parent bound. The directional site
   chooses the same unit for its decode window and encode equation. -/
def compatible (e : Evidence) (n : Nat) := e.size = none ∨ e.size = some n

def window (e : Evidence) (p cap n : Nat) : Option Nat :=
  if e.size = none ∨ e.size = some n then
    Frames.decodeEnd p 0 0 (scale e.useSite.key.unit) n cap
  else none

theorem resolved (e : Evidence) (p cap n q : Nat) :
    window e p cap n = some q ↔
    compatible e n ∧ 0 < scale e.useSite.key.unit ∧ p ≤ q ∧ q ≤ cap ∧
    Frames.measure 0 (q-p) (scale e.useSite.key.unit) = some n := by
  unfold window compatible
  split
  · rename_i fit
    rw [exact_window,and_iff_right fit]
    by_cases h : 0 < scale e.useSite.key.unit
    · rw [Frames.measure_exact _ _ _ _ h]
      omega
    · simp [h]
  · rename_i bad
    simp [bad]

def receive (e : Evidence) (bs : Bytes) (x : Shape) (p cap n : Nat) := do
  let q ← window e p cap n
  let v ← exactRead bs x p q
  return (v,q)

theorem decode (e : Evidence) (bs : Bytes) (x : Shape) (p cap n q : Nat) (v : Trace) :
    receive e bs x p cap n = some (v,q) ↔
      compatible e n ∧ 0 < scale e.useSite.key.unit ∧ q ≤ cap ∧ Reads bs x p v q ∧
      Frames.measure 0 (q-p) (scale e.useSite.key.unit) = some n := by
  constructor
  · intro ok
    obtain ⟨stop,w,k⟩ := Option.bind_eq_some_iff.mp ok
    obtain ⟨data,r,z⟩ := Option.bind_eq_some_iff.mp k
    obtain ⟨rfl,rfl⟩ := Prod.mk.inj (show (data,stop) = (v,q) from Option.some.inj z)
    obtain ⟨a,b,_,c,d⟩ := (resolved _ _ _ _ _).mp w
    exact ⟨a,b,c,(exact_iff _ _ _ _ _).mp r,d⟩
  · rintro ⟨a,b,c,r,d⟩
    have fit := (extent r).1
    have w := (resolved e p cap n q).mpr ⟨a,b,by omega,c,d⟩
    simp [receive,w,(exact_iff _ _ _ _ _).mpr r]

def write (e : Evidence) (bs : Bytes) (x : Plan) (p cap maximum : Nat) (hint : Option Nat) :=
  (Frames.measure 0 (widths x).sum (scale e.useSite.key.unit)).bind fun n =>
    if n ≤ maximum ∧ (hint = none ∨ hint = some n) then
      (window e p cap n).bind fun q =>
        (emit q x bs p).map fun y => (n,y)
    else none

theorem encode (e : Evidence) (bs out : Bytes) (x : Plan) (p cap maximum n q : Nat)
    (hint : Option Nat) :
    write e bs x p cap maximum hint = some (n,out,q) ↔
      n ≤ maximum ∧ (hint = none ∨ hint = some n) ∧ compatible e n ∧
      0 < scale e.useSite.key.unit ∧ q ≤ cap ∧
      (widths x).sum = n*scale e.useSite.key.unit ∧ Writes q x bs p out q := by
  constructor
  · intro ok
    obtain ⟨k,h,ok⟩ := Option.bind_eq_some_iff.mp ok
    split at ok
    · rename_i checks
      obtain ⟨u,w,ok⟩ := Option.bind_eq_some_iff.mp ok
      obtain ⟨⟨dst,v⟩,sent,eq⟩ := Option.map_eq_some_iff.mp ok
      obtain ⟨rfl,rfl,rfl⟩ := (show k = n ∧ dst = out ∧ v = q by simpa using eq)
      obtain ⟨agree,pos,_,bound,m⟩ := (resolved _ _ _ _ _).mp w
      have law := (Frames.measure_exact _ _ _ _ pos).mp h
      have hw := (faithful _ _ _ _ _ _).mp sent
      have stop := (measured hw).2.1
      have win := (Frames.measure_exact _ _ _ _ pos).mp m
      have eq : v = u := by
        have low := ((resolved _ _ _ _ _).mp w).2.2.1
        omega
      subst u
      exact ⟨checks.1,checks.2,agree,pos,bound,by omega,hw⟩
    · contradiction
  · rintro ⟨fit,ag,good,pos,high,size,hw⟩
    have stop := (measured hw).2.1
    have nEq := (Frames.measure_exact 0 (widths x).sum _ n pos).mpr (by omega)
    have w := (resolved e p cap n q).mpr
      ⟨good,pos,by omega,high,(Frames.measure_exact _ _ _ _ pos).mpr (by omega)⟩
    rw [write,nEq,Option.bind_some,if_pos ⟨fit,ag⟩,w,Option.bind_some,
      (faithful _ _ _ _ _ _).mpr hw]
    rfl

def sampleUse (src : Source) : Use := ⟨{sample with unit := .octets},src,⟨5,[9]⟩⟩

def sampleEvidence (src : Source) : Evidence :=
  ⟨sampleUse src,⟨1,[2]⟩,6,0,match src with
    | .overrideSize n => some n
    | .suppress => none
    | .inheritSize => some 1⟩

theorem controls :
    let inherited := sampleEvidence .inheritSize
    let own := sampleEvidence (.overrideSize 2)
    let dynamic := sampleEvidence .suppress
    let wire := [8#8,9#8,10#8]
    let plan := Plan.word ⟨false,false⟩ 16 2057
    window inherited 0 24 2 = none ∧
    window own 0 24 2 = some 16 ∧ window own 0 24 1 = none ∧
    window dynamic 0 24 1 = some 8 ∧ window dynamic 0 24 2 = some 16 ∧
    receive dynamic wire (.raw 16) 0 24 1 = none ∧
    (receive dynamic wire (.raw 16) 0 24 2).isSome = true ∧
    write dynamic wire plan 0 24 255 (some 1) = none ∧
    write dynamic wire plan 0 24 255 (some 2) = some (2,wire,16) ∧
    write own wire plan 0 24 1 none = none := by decide

end Endpoint
