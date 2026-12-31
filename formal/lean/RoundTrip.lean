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
