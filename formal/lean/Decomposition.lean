import Envelope

namespace Decomposition
open Octets BitSlice ScalarOrder

/- QC-P4, CS-P2 and NI-P3. An already selected finite layout.
   A missing slot is distinct from an active zero-width field.
   The surrounding sequence computes the active suffix reserve.
   A prefixed use below therefore has zero additional reserve. -/
inductive Shape where
  | absent
  | raw (w : Nat)
  | pair (a b : Shape)
  | box (f : Envelope.Site) (units : 0 < f.scale) (localOnly : f.reserve = 0) (a : Shape)

def lower : Shape → Nat
  | .absent => 0
  | .raw w => w
  | .pair a b => lower a + lower b
  | .box f _ _ a => f.width + lower a

inductive Trace where
  | absent
  | data (bits : List Bool)
  | pair (a b : Trace)
  | box (w : Envelope.Window) (body : Trace)
  deriving DecidableEq

/- DecSpec has no reserve parameter or enclosing ceiling. It states
   the placement equations directly, including physical availability. -/
inductive Reads (bs : Bytes) : Shape → Nat → Trace → Nat → Prop
  | absent {p} : p ≤ bs.length*8 → Reads bs .absent p .absent p
  | raw {p w} : p+w ≤ bs.length*8 →
      Reads bs (.raw w) p (.data (slice bs p w)) (p+w)
  | pair {a b p m q x y} : Reads bs a p x m → Reads bs b m y q →
      Reads bs (.pair a b) p (.pair x y) q
  | box {f : Envelope.Site} {hu hz a p x} {w : Envelope.Window} :
      allowed f.order f.width = true → w.start = p+f.width →
      w.count = number f.order (slice bs p f.width) →
      f.included ≤ f.extra+f.width → f.extra ≤ p → w.count ≤ f.maximum →
      w.stop = w.start-f.included+w.count*f.scale →
      Reads bs a w.start x w.stop →
      Reads bs (.box f hu hz a) p (.box w x) w.stop

theorem extent {bs : Bytes} {a : Shape} {p q : Nat} {x : Trace}
    (r : Reads bs a p x q) : p+lower a ≤ q ∧ q ≤ bs.length*8 := by
  induction r with
  | absent h => exact ⟨Nat.le_refl _,h⟩
  | raw h => exact ⟨Nat.le_refl _,h⟩
  | pair _ _ ha hb => rw [lower]; omega
  | box _ eq _ _ _ _ _ _ ih => rw [lower]; omega

def parse (bs : Bytes) : Shape → Nat → Nat → Option (Trace × Nat)
  | .absent,p,e => if p ≤ e ∧ p ≤ bs.length*8 then some (.absent,p) else none
  | .raw w,p,e =>
    if p ≤ e ∧ w ≤ e-p ∧ p ≤ bs.length*8 ∧ w ≤ bs.length*8-p
    then some (.data (slice bs p w),p+w) else none
  | .pair a b,p,e => do
    if p ≤ e ∧ lower b ≤ e-p then
      let (x,m) ← parse bs a p (e-lower b)
      let (y,q) ← parse bs b m e
      return (.pair x y,q)
    else none
  | .box f _ _ a,p,e => do
    let w ← Envelope.read f p e bs
    let (x,m) ← parse bs a w.start w.stop
    if m = w.stop then some (.box w x,m) else none

theorem complete {bs : Bytes} {a : Shape} {p q : Nat} {x : Trace}
    (r : Reads bs a p x q) (e : Nat) (bound : q ≤ e) :
    parse bs a p e = some (x,q) := by
  induction r generalizing e with
  | absent h => simp [parse,h,bound]
  | raw h => rw [parse,if_pos (by omega)]
  | @pair a b p m q x y ra rb ha hb =>
    have u := extent ra
    have v := extent rb
    rw [parse,if_pos (by omega)]
    simp [ha (e-lower b) (by omega),hb e bound]
  | @box f hu hz a p x w ord hs hn hi hp hm he r ih =>
    have u := extent r
    have h := (Envelope.read_exact f p e bs w hu).mpr
      ⟨ord,hs,hn,hi,hp,hm,by omega,by omega,u.2,he⟩
    simp [parse,h,ih _ (Nat.le_refl _)]

theorem sound (bs : Bytes) (a : Shape) (p e q : Nat) (x : Trace)
    (h : parse bs a p e = some (x,q)) : Reads bs a p x q ∧ q ≤ e := by
  induction a generalizing p e q x with
  | absent =>
    rw [parse] at h
    split at h
    · obtain ⟨rfl,rfl⟩ := Prod.mk.inj (Option.some.inj h)
      exact ⟨.absent (by omega),by omega⟩
    · contradiction
  | raw w =>
    rw [parse] at h
    split at h
    · obtain ⟨rfl,rfl⟩ := Prod.mk.inj (Option.some.inj h)
      exact ⟨.raw (by omega),by omega⟩
    · contradiction
  | pair a b ha hb =>
    rw [parse] at h
    split at h
    · obtain ⟨⟨u,m⟩,left,tail⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨⟨v,n⟩,right,eq⟩ := Option.bind_eq_some_iff.mp tail
      have eq' : (Trace.pair u v,n) = (x,q) := Option.some.inj eq
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj eq'
      have r := hb _ _ _ _ right
      exact ⟨.pair (ha _ _ _ _ left).1 r.1,r.2⟩
    · contradiction
  | box f hu hz a ih =>
    rw [parse] at h
    obtain ⟨w,hr,tail⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨⟨v,m⟩,hbody,eq⟩ := Option.bind_eq_some_iff.mp tail
    obtain ⟨ord,hs,hn,hi,hp,hm,_,hc,_,he⟩ := (Envelope.read_exact _ _ _ _ _ hu).mp hr
    change (if m = w.stop then some (Trace.box w v,m) else none) = some (x,q) at eq
    split at eq
    · rename_i last
      subst m
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj (Option.some.inj eq)
      exact ⟨.box ord hs hn hi hp hm he (ih _ _ _ _ hbody).1,by omega⟩
    · contradiction

theorem unique {bs : Bytes} {a : Shape} {p q r : Nat} {x y : Trace}
    (left : Reads bs a p x q) (right : Reads bs a p y r) : x = y ∧ q = r :=
  Prod.mk.inj (Option.some.inj ((complete left _ (extent left).2).symm.trans
    (complete right _ (extent right).2)))


theorem same_cut (a b : Bytes) (p n : Nat)
    (ha : p+n ≤ a.length*8) (hb : p+n ≤ b.length*8)
    (eq : ∀ i, p ≤ i → i < p+n → Adjacent.At a i = Adjacent.At b i) :
    slice a p n = slice b p n := by
  rw [ByteSpan.saved_slice a p n ha,ByteSpan.saved_slice b p n hb]
  exact Adjacent.reads_agree b a p n eq

theorem external {a b : Bytes} {shape : Shape} {p q : Nat} {x : Trace}
    (r : Reads a shape p x q) (hb : q ≤ b.length*8)
    (eq : ∀ i, p ≤ i → i < q → Adjacent.At a i = Adjacent.At b i) :
    Reads b shape p x q := by
  induction r with
  | absent => exact .absent hb
  | raw ha =>
    rw [same_cut _ _ _ _ ha hb eq]
    exact .raw hb
  | pair ra rb left right =>
    have first := extent ra
    have last := extent rb
    exact .pair (left (by omega) (fun i lo hi => eq i lo (by omega)))
      (right hb (fun i lo hi => eq i (by omega) hi))
  | @box f hu hz body p x w ord hs hn hi hp hm he r ih =>
    have lim := extent r
    have cut := same_cut a b p f.width (by omega) (by omega)
      (fun i lo hi => eq i lo (by omega))
    exact .box ord hs (by rw [← cut]; exact hn) hi hp hm he
      (ih hb (fun i lo last => eq i (by omega) last))

theorem sibling (a b : Bytes) (shape : Shape) (p e : Nat)
    (ha : e ≤ a.length*8) (hb : e ≤ b.length*8)
    (eq : ∀ i, p ≤ i → i < e → Adjacent.At a i = Adjacent.At b i) :
    parse a shape p e = parse b shape p e := by
  cases left : parse a shape p e with
  | some z =>
    obtain ⟨x,q⟩ := z
    obtain ⟨ra,l⟩ := sound _ _ _ _ _ _ left
    exact (complete (external (b := b) ra (by omega)
      (fun i lo hi => eq i lo (by omega))) e l).symm
  | none =>
    cases right : parse b shape p e with
    | none => rfl
    | some z =>
      obtain ⟨x,q⟩ := z
      obtain ⟨rb,l⟩ := sound _ _ _ _ _ _ right
      have ok := complete (external (b := a) rb (by omega)
        (fun i lo hi => (eq i lo (by omega)).symm)) e l
      rw [left] at ok
      contradiction

def exactRead (bs : Bytes) (a : Shape) (p cap : Nat) : Option Trace := do
  let (x,q) ← parse bs a p cap
  if q = cap then some x else none

theorem exact_iff (bs : Bytes) (a : Shape) (p cap : Nat) (x : Trace) :
    exactRead bs a p cap = some x ↔ Reads bs a p x cap := by
  constructor
  · intro h
    obtain ⟨⟨y,q⟩,r,last⟩ := Option.bind_eq_some_iff.mp h
    change (if q = cap then some y else none) = some x at last
    split at last
    · rename_i hq
      subst q
      obtain rfl := Option.some.inj last
      exact (sound _ _ _ _ _ _ r).1
    · contradiction
  · intro r
    simp [exactRead,complete r cap (Nat.le_refl _)]

def prefixed (n : Nat) := Shape.box Envelope.octet (by decide) rfl (.raw n)

theorem controls :
    (exactRead [1#8,7#8,51#8] (.pair (prefixed 8) (.raw 8)) 0 24).isSome = true ∧
    exactRead [1#8,7#8,51#8] (prefixed 16) 0 24 = none ∧
    exactRead [2#8,7#8,51#8] (prefixed 8) 0 24 = none ∧
    exactRead [2#8,7#8,51#8] (.pair (prefixed 16) (.raw 8)) 0 24 = none ∧
    exactRead [] .absent 0 0 = some .absent ∧
    exactRead [] (.raw 0) 0 0 = some (.data []) ∧
    exactRead [0#8] (prefixed 0) 0 8 = some (.box ⟨0,8,8⟩ (.data [])) := by decide

end Decomposition
