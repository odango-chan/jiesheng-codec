import Sequences

namespace RoundTrip

/- T7. Fix two independently successful relations at the selected
   observation boundary. A is the common retained meaning. Neither
   direction defines the other. Presence is part of the observation if
   and only if the chosen projection retains it. -/
structure Pair (X W A : Type) where
  enc : X → W → Prop
  dec : W → X → Prop
  value : X → A
  wire : W → A
  sendable : X → Prop
  readable : W → Prop

variable {X W A Y Z B : Type}

structure Compatible (p : Pair X W A) : Prop where
  emit : ∀ x, p.sendable x → ∃ w, p.enc x w
  parse : ∀ w, p.readable w → ∃ x, p.dec w x
  sent : ∀ x w, p.sendable x → p.enc x w → p.readable w ∧ p.wire w = p.value x
  read : ∀ w x, p.readable w → p.dec w x → p.sendable x ∧ p.value x = p.wire w

theorem value_cycle (p : Pair X W A) (ok : Compatible p) (x : X) (hx : p.sendable x) :
    (∃ w y, p.enc x w ∧ p.dec w y) ∧
    ∀ w y, p.enc x w → p.dec w y → p.value y = p.value x := by
  constructor
  · obtain ⟨w,hw⟩ := ok.emit x hx
    obtain ⟨y,hy⟩ := ok.parse w (ok.sent _ _ hx hw).1
    exact ⟨w,y,hw,hy⟩
  · intro w y hw hy
    obtain ⟨good,agree⟩ := ok.sent _ _ hx hw
    exact (ok.read _ _ good hy).2.trans agree

theorem wire_cycle (p : Pair X W A) (ok : Compatible p) (w : W) (hw : p.readable w) :
    (∃ x z, p.dec w x ∧ p.enc x z) ∧
    ∀ x z, p.dec w x → p.enc x z → p.wire z = p.wire w := by
  constructor
  · obtain ⟨x,hx⟩ := ok.parse w hw
    obtain ⟨z,hz⟩ := ok.emit x (ok.read _ _ hw hx).1
    exact ⟨x,z,hx,hz⟩
  · intro x z hx hz
    obtain ⟨good,agree⟩ := ok.read _ _ hw hx
    exact (ok.sent _ _ good hz).2.trans agree

theorem canonical (p : Pair X W A) (ok : Compatible p)
    (canonicalize : A → W)
    (policy : ∀ x z, p.sendable x → p.enc x z → canonicalize (p.wire z) = z)
    {w z : W} {x : X} (hw : p.readable w) (dec : p.dec w x) (enc : p.enc x z) :
    z = canonicalize (p.wire w) ∧ (z = w ↔ canonicalize (p.wire w) = w) := by
  have agree := (wire_cycle _ ok _ hw).2 x z dec enc
  have eq := policy x z (ok.read _ _ hw dec).1 enc
  rw [agree] at eq
  exact ⟨eq.symm,by rw [eq]⟩

theorem normalized_value_cycle (p : Pair X W A) (ok : Compatible p)
    (Normal : X → Prop)
    (decodeNormal : ∀ w y, p.readable w → p.dec w y → Normal y)
    (separates : ∀ x y, Normal x → Normal y →
      p.value x = p.value y → x = y)
    (x : X) (hx : Normal x) (sendable : p.sendable x) :
    (∃ w y, p.enc x w ∧ p.dec w y) ∧
    (∀ w y, p.enc x w → p.dec w y → y = x) := by
  have cycle := value_cycle p ok x sendable
  constructor
  · exact cycle.1
  · intro w y enc dec
    have readable := (ok.sent x w sendable enc).1
    have yNormal := decodeNormal w y readable dec
    have sameValue := cycle.2 w y enc dec
    exact separates y x yNormal hx sameValue

def CanonicalWire (p : Pair X W A) (canonicalize : A → W) (w : W) : Prop :=
  p.readable w ∧ w = canonicalize (p.wire w)

theorem canonical_wire_cycle (p : Pair X W A) (ok : Compatible p)
    (canonicalize : A → W)
    (w : W) (hcanon : CanonicalWire p canonicalize w)
    (x : X) (dec : p.dec w x) :
    (∃ z, p.enc x z ∧ canonicalize (p.wire z) = w) ∧
    (∀ z, p.enc x z → canonicalize (p.wire z) = w) ∧
    (∀ z, p.enc x z → z = canonicalize (p.wire z) → z = w) := by
  have sendable := (ok.read w x hcanon.1 dec).1
  have canonicalOf : ∀ z, p.enc x z → canonicalize (p.wire z) = w := by
    intro z hz
    have hzWire := (ok.sent x z sendable hz).2
    have wWire := (ok.read w x hcanon.1 dec).2
    have same : p.wire z = p.wire w := hzWire.trans wWire
    rw [same]
    exact hcanon.2.symm
  refine ⟨?_,canonicalOf,?_⟩
  · obtain ⟨z,hz⟩ := ok.emit x sendable
    exact ⟨z,hz,canonicalOf z hz⟩
  · intro z hz hzCanon
    rw [hzCanon]
    exact canonicalOf z hz

theorem encodings_equivalent (p : Pair X W A) (ok : Compatible p)
    (x : X) (sendable : p.sendable x) {w z : W}
    (wEnc : p.enc x w) (zEnc : p.enc x z) :
    p.wire w = p.wire z := by
  have a := (ok.sent x w sendable wEnc).2
  have b := (ok.sent x z sendable zEnc).2
  exact a.trans b.symm

/- Two certified cuts. The product retains both cuts, so this does
   not infer an ambiguous partition from plain concatenation. -/
def product (p : Pair X W A) (q : Pair Y Z B) : Pair (X × Y) (W × Z) (A × B) where
  enc x w := p.enc x.1 w.1 ∧ q.enc x.2 w.2
  dec w x := p.dec w.1 x.1 ∧ q.dec w.2 x.2
  value x := (p.value x.1,q.value x.2)
  wire w := (p.wire w.1,q.wire w.2)
  sendable x := p.sendable x.1 ∧ q.sendable x.2
  readable w := p.readable w.1 ∧ q.readable w.2

theorem product_ok (p : Pair X W A) (q : Pair Y Z B)
    (hp : Compatible p) (hq : Compatible q) : Compatible (product p q) := by
  constructor
  · intro x h
    obtain ⟨w,hw⟩ := hp.emit _ h.1
    obtain ⟨z,hz⟩ := hq.emit _ h.2
    exact ⟨(w,z),hw,hz⟩
  · intro w h
    obtain ⟨x,hx⟩ := hp.parse _ h.1
    obtain ⟨y,hy⟩ := hq.parse _ h.2
    exact ⟨(x,y),hx,hy⟩
  · intro x w h e
    obtain ⟨a,b⟩ := hp.sent _ _ h.1 e.1
    obtain ⟨c,d⟩ := hq.sent _ _ h.2 e.2
    exact ⟨⟨a,c⟩,Prod.ext b d⟩
  · intro w x h e
    obtain ⟨a,b⟩ := hp.read _ _ h.1 e.1
    obtain ⟨c,d⟩ := hq.read _ _ h.2 e.2
    exact ⟨⟨a,c⟩,Prod.ext b d⟩

theorem product_normalized_value_cycle (p : Pair X W A) (q : Pair Y Z B)
    (hp : Compatible p) (hq : Compatible q)
    (NormalX : X → Prop) (NormalY : Y → Prop)
    (decodeX : ∀ w x, p.readable w → p.dec w x → NormalX x)
    (decodeY : ∀ w y, q.readable w → q.dec w y → NormalY y)
    (separateX : ∀ x y, NormalX x → NormalX y →
      p.value x = p.value y → x = y)
    (separateY : ∀ x y, NormalY x → NormalY y →
      q.value x = q.value y → x = y)
    (xy : X × Y) (normal : NormalX xy.1 ∧ NormalY xy.2)
    (sendable : (product p q).sendable xy) :
    (∃ w y, (product p q).enc xy w ∧ (product p q).dec w y) ∧
    (∀ w y, (product p q).enc xy w → (product p q).dec w y → y = xy) := by
  exact normalized_value_cycle (product p q) (product_ok p q hp hq)
    (fun z => NormalX z.1 ∧ NormalY z.2)
    (fun w y readable dec =>
      ⟨decodeX w.1 y.1 readable.1 dec.1, decodeY w.2 y.2 readable.2 dec.2⟩)
    (fun a b na nb same => Prod.ext
      (separateX a.1 b.1 na.1 nb.1 (congrArg Prod.fst same))
      (separateY a.2 b.2 na.2 nb.2 (congrArg Prod.snd same)))
    xy normal sendable

theorem product_canonical_wire (p : Pair X W A) (q : Pair Y Z B)
    (canonicalP : A → W) (canonicalQ : B → Z) (w : W × Z) :
    CanonicalWire (product p q)
        (fun ab => (canonicalP ab.1,canonicalQ ab.2)) w ↔
      CanonicalWire p canonicalP w.1 ∧ CanonicalWire q canonicalQ w.2 := by
  constructor
  · rintro ⟨readable,fixed⟩
    exact ⟨⟨readable.1,congrArg Prod.fst fixed⟩,
      ⟨readable.2,congrArg Prod.snd fixed⟩⟩
  · rintro ⟨hp,hq⟩
    exact ⟨⟨hp.1,hq.1⟩,Prod.ext hp.2 hq.2⟩

theorem conditional_roundtrip (p : Pair X W A) (ok : Compatible p)
    (Normal : X → Prop)
    (decodeNormal : ∀ w y, p.readable w → p.dec w y → Normal y)
    (separates : ∀ x y, Normal x → Normal y →
      p.value x = p.value y → x = y)
    (canonicalize : A → W) :
    (∀ x, Normal x → p.sendable x →
      (∃ w y, p.enc x w ∧ p.dec w y) ∧
      (∀ w y, p.enc x w → p.dec w y → y = x)) ∧
    (∀ w, CanonicalWire p canonicalize w → ∀ x, p.dec w x →
      (∃ z, p.enc x z ∧ canonicalize (p.wire z) = w) ∧
      (∀ z, p.enc x z → canonicalize (p.wire z) = w) ∧
      (∀ z, p.enc x z → z = canonicalize (p.wire z) → z = w)) ∧
    (∀ x, p.sendable x → ∀ w z, p.enc x w → p.enc x z →
      p.wire w = p.wire z) := by
  refine ⟨?_,?_,?_⟩
  · intro x hx hs
    exact normalized_value_cycle p ok Normal decodeNormal separates x hx hs
  · intro w hw x hdec
    exact canonical_wire_cycle p ok canonicalize w hw x hdec
  · intro x hs w z hw hz
    exact encodings_equivalent p ok x hs hw hz

def aliases : Pair Bool (Bool × Bool) Bool where
  enc x w := w = (x,false)
  dec w x := x = w.1
  value := id
  wire := Prod.fst
  sendable _ := True
  readable _ := True

theorem aliases_ok : Compatible aliases := by
  constructor
  · exact fun x _ => ⟨(x,false),rfl⟩
  · exact fun w _ => ⟨w.1,rfl⟩
  · rintro x w _ rfl
    exact ⟨trivial,rfl⟩
  · rintro w x _ rfl
    exact ⟨trivial,rfl⟩

theorem wire_counterexample (x : Bool) :
    aliases.dec (x,true) x ∧ aliases.enc x (x,false) ∧
    aliases.wire (x,true) = aliases.wire (x,false) ∧ (x,true) ≠ (x,false) :=
  ⟨rfl,rfl,rfl,by simp⟩

end RoundTrip
