import Emission
import Dynamic

namespace Envelope
open Emission ScalarOrder BitSlice Octets

/- §4.4, LB-P2, IR-P3, NI-P11. Independent directional use.
   extra is the certified contiguous envelope before this prefix.
   The prefix is owned exactly once. reserve is a lower bound on
   the following siblings. It never defines the actual child end. -/
structure Site where
  order : Order
  width : Nat
  extra : Nat
  included : Nat
  scale : Nat
  maximum : Nat
  reserve : Nat

def measure (f : Site) (p cap : Nat) (body : Plan) (hint : Option Nat) :=
  Regions.send (p+f.width) (f.extra+f.width) f.included f.scale
    f.maximum cap f.reserve (widths body) hint

def send (f : Site) (p cap : Nat) (body : Plan) (hint : Option Nat) (bs : Bytes) :
    Option (Bytes × Nat) := do
  let n ← measure f p cap body hint
  let q := p+f.width+(widths body).sum
  emit q (.seq (.word f.order f.width n) body) bs p

def Enc (f : Site) (p cap : Nat) (body : Plan) (hint : Option Nat)
    (bs out : Bytes) (q : Nat) : Prop :=
  ∃ n mid, f.included ≤ f.extra+f.width ∧ f.extra ≤ p ∧ n ≤ f.maximum ∧
    q+f.reserve ≤ cap ∧ f.included+(q-(p+f.width)) = n*f.scale ∧
    (hint = none ∨ hint = some n) ∧
    Writes q (.word f.order f.width n) bs p mid (p+f.width) ∧
    Writes q body mid (p+f.width) out q

theorem write_exact (f : Site) (p cap : Nat) (body : Plan) (hint : Option Nat)
    (bs out : Bytes) (q : Nat) (hu : 0 < f.scale) :
    send f p cap body hint bs = some (out,q) ↔ Enc f p cap body hint bs out q := by
  unfold send measure
  constructor
  · intro h
    obtain ⟨n,hme,write⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨hi,hp,hl,hc,hm,ha⟩ := (Regions.send_exact _ _ _ _ _ _ _ _ _ _ hu).mp hme
    have hw := (faithful _ _ _ _ _ _).mp write
    rw [Writes] at hw
    obtain ⟨mid,m,front,back⟩ := hw
    have first := (measured front).2.1
    change m = p+f.width at first
    subst m
    have last := (measured back).2.1
    subst q
    exact ⟨n,mid,hi,by omega,hl,hc,by omega,ha,front,back⟩
  · rintro ⟨n,mid,hi,hp,hl,hc,hm,ha,front,back⟩
    have last := (measured back).2.1
    subst q
    refine Option.bind_eq_some_iff.mpr ⟨n,?_,?_⟩
    · exact (Regions.send_exact _ _ _ _ _ _ _ _ _ _ hu).mpr
        ⟨hi,by omega,hl,hc,by omega,ha⟩
    · exact (faithful _ _ _ _ _ _).mpr ⟨mid,_,front,back⟩

theorem feasible (f : Site) (p cap : Nat) (body : Plan) (hint : Option Nat)
    (bs : Bytes) (hu : 0 < f.scale) :
    (∃ out q, Enc f p cap body hint bs out q) ↔
      ∃ n, measure f p cap body hint = some n ∧ allowed f.order f.width = true ∧
        n < 2^f.width ∧ legal body ∧ p+f.width+(widths body).sum ≤ bs.length*8 := by
  constructor
  · rintro ⟨out,q,n,mid,hi,hp,hl,hc,hm,ha,front,back⟩
    obtain ⟨⟨ord,hn⟩,_,_,_,len,_⟩ := measured front
    obtain ⟨valid,last,_,fit,_⟩ := measured back
    refine ⟨n,?_,ord,hn,valid,by omega⟩
    exact (Regions.send_exact _ _ _ _ _ _ _ _ _ _ hu).mpr
      ⟨hi,by omega,hl,by omega,by omega,ha⟩
  · rintro ⟨n,h,ord,hn,hb,fit⟩
    let a := Plan.seq (.word f.order f.width n) body
    have eq : p + (widths a).sum = p+f.width+(widths body).sum := by
      simp [a,widths,Nat.add_assoc]
    obtain ⟨out,ok⟩ := exists_write (p+f.width+(widths body).sum) a bs p
      ⟨⟨ord,hn⟩,hb⟩ (by omega) (by omega)
    refine ⟨out,p+(widths a).sum,(write_exact _ _ _ _ _ _ _ _ hu).mp ?_⟩
    exact Option.bind_eq_some_iff.mpr ⟨n,h,(faithful _ _ _ _ _ _).mpr ok⟩

theorem one_measure (f : Site) (p cap : Nat) (body : Plan) (a b : Option Nat)
    (m n : Nat) (hu : 0 < f.scale) (x : measure f p cap body a = some m)
    (y : measure f p cap body b = some n) : m = n := by
  have hx := ((Regions.send_exact _ _ _ _ _ _ _ _ _ _ hu).mp x).2.2.2.2.1
  have hy := ((Regions.send_exact _ _ _ _ _ _ _ _ _ _ hu).mp y).2.2.2.2.1
  exact Nat.eq_of_mul_eq_mul_right hu (hx.symm.trans hy)

structure Window where
  count : Nat
  start : Nat
  stop : Nat
  deriving DecidableEq

/- Do not acquire any prefix bit in the protected suffix. -/
def acquire (f : Site) (p cap : Nat) (bs : Bytes) :=
  if p ≤ cap ∧ f.reserve ≤ cap-p then
    getWord f.order bs p f.width (cap-f.reserve)
  else none

theorem front_exact (f : Site) (p cap : Nat) (bs : Bytes) (n s : Nat) :
    acquire f p cap bs = some (n,s) ↔
    allowed f.order f.width = true ∧ p+f.width+f.reserve ≤ cap ∧
    p+f.width ≤ bs.length*8 ∧ s = p+f.width ∧ n = number f.order (slice bs p f.width) := by
  unfold acquire
  split
  · rw [get_spec]
    constructor
    · rintro ⟨a,_,b,c,d⟩
      exact ⟨a,by omega,b,c,d⟩
    · rintro ⟨a,_,b,c,d⟩
      exact ⟨a,by omega,b,c,d⟩
  · exact iff_of_false (by simp) (by rintro ⟨_,_,_⟩; omega)

theorem protected_suffix (f : Site) (p cap : Nat) (bs : Bytes)
    (short : cap < p+f.width+f.reserve) : acquire f p cap bs = none := by
  cases h : acquire f p cap bs with
  | none => rfl
  | some z =>
    obtain ⟨n,s⟩ := z
    exact False.elim (Nat.not_le.mpr short ((front_exact _ _ _ _ _ _).mp h).2.1)

def read (f : Site) (p cap : Nat) (bs : Bytes) : Option Window := do
  let (n,s) ← acquire f p cap bs
  let q ← Regions.receive s (f.extra+f.width) f.included f.scale n
    f.maximum cap f.reserve
  if q ≤ bs.length*8 then some ⟨n,s,q⟩ else none

theorem read_exact (f : Site) (p cap : Nat) (bs : Bytes) (w : Window) (hu : 0 < f.scale) :
    read f p cap bs = some w ↔
      allowed f.order f.width = true ∧ w.start = p+f.width ∧
      w.count = number f.order (slice bs p f.width) ∧
      f.included ≤ f.extra+f.width ∧ f.extra ≤ p ∧ w.count ≤ f.maximum ∧
      w.start ≤ w.stop ∧ w.stop+f.reserve ≤ cap ∧ w.stop ≤ bs.length*8 ∧
      w.stop = w.start-f.included+w.count*f.scale := by
  unfold read
  constructor
  · intro ok
    obtain ⟨⟨n,s⟩,front,tail⟩ := Option.bind_eq_some_iff.mp ok
    obtain ⟨q,hr,hw⟩ := Option.bind_eq_some_iff.mp tail
    obtain ⟨ord,_,_,rfl,rfl⟩ := (front_exact _ _ _ _ _ _).mp front
    obtain ⟨hi,hp,hl,hq,hc,he⟩ := (Regions.receive_exact _ _ _ _ _ _ _ _ _ hu).mp hr
    split at hw
    · rename_i fit
      obtain rfl := Option.some.inj hw
      exact ⟨ord,rfl,rfl,hi,by omega,hl,hq,hc,fit,he⟩
    · contradiction
  · rintro ⟨ord,hs,hn,hi,hp,hl,hq,hc,fit,he⟩
    refine Option.bind_eq_some_iff.mpr ⟨(w.count,w.start),
      (front_exact _ _ _ _ _ _).mpr ⟨ord,by omega,by omega,hs,hn⟩,?_⟩
    refine Option.bind_eq_some_iff.mpr ⟨w.stop,
      (Regions.receive_exact _ _ _ _ _ _ _ _ _ hu).mpr ⟨hi,by omega,hl,hq,hc,he⟩,?_⟩
    exact if_pos fit

def octet : Site := ⟨⟨false,false⟩,8,0,0,8,255,0⟩

theorem controls :
    let v := Plan.word ⟨false,false⟩ 8 7
    send octet 0 24 v (some 1) [0#8,0#8,51#8] = some ([1#8,7#8,51#8],16) ∧
    send octet 0 24 v (some 0) [0#8,0#8,51#8] = none ∧
    send octet 0 8 .empty (some 0) [9#8] = some ([0#8],8) ∧
    measure octet 0 2056 (.word ⟨false,false⟩ 2048 0) none = none ∧
    acquire {octet with reserve := 8} 0 8 [0#8] = none ∧
    read octet 0 24 [1#8,7#8,51#8] = some ⟨1,8,16⟩ ∧
    read octet 0 24 [2#8,7#8] = none ∧
    read {octet with reserve := 8} 0 24 [2#8,7#8,51#8] = none := by decide

end Envelope
