import ScalarCycle
import ByteSpan

namespace Adjacent
open Octets PlacementProof BitSlice

/- A3-COMMON-002/003/013. C1 accesses sequenced at the returned cursor
   in the same backing array. These laws concern successful, admitted
   content operations. They do not fuse two scheduled actions. -/
structure Site (X : Type) where
  width : Nat
  send : Bytes → Nat → Nat → X → Option (Bytes × Nat)
  read : Bytes → Nat → Nat → Option (X × Nat)

def At (bs : Bytes) (i : Nat) := getStreamBit (stream bs) i

def Frame (bs out : Bytes) (p w cap q : Nat) : Prop :=
  q = p+w ∧ q ≤ cap ∧ q ≤ bs.length*8 ∧ out.length = bs.length ∧
  ∀ i, i < p ∨ q ≤ i → At out i = At bs i

variable {X Y : Type}

structure Correct (s : Site X) : Prop where
  frame : ∀ {bs out p cap x q}, s.send bs p cap x = some (out,q) →
    Frame bs out p s.width cap q
  localRead : ∀ {bs out : Bytes} {p cap x q},
    s.read bs p cap = some (x,q) → out.length = bs.length →
    (∀ i, p ≤ i → i < q → At out i = At bs i) → s.read out p cap = some (x,q)
  recover : ∀ {bs out p cap x q}, s.send bs p cap x = some (out,q) →
    s.read out p cap = some (x,q)
  replay : ∀ {bs p cap x q}, s.read bs p cap = some (x,q) →
    s.send bs p cap x = some (bs,q)

theorem unchanged (bs : Bytes) (p : Nat) (xs : List Bool)
    (fit : p + xs.length ≤ bs.length*8) (i : Nat)
    (away : i < p ∨ p + xs.length ≤ i) :
    At (copy bs p xs) i = At bs i := by
  induction xs generalizing bs p with
  | nil => rfl
  | cons b xs ih =>
    rw [List.length_cons] at fit away
    rw [copy,ih _ (p+1) (by rw [go_update_octet_length]; omega) (by omega)]
    have hp := go_byte_coordinate_octet_in_range p bs.length (by omega)
    have pos : 8 * goOctetIndex p + (goBitPosition p).val = p :=
      (go_byte_coordinate_reconstruct _).symm
    unfold At stream
    rw [go_byte_array_bits_update_octet _ _ _ _ hp,pos]
    exact get_stream_bit_after_set_other _ _ _ _ (by omega)

theorem frame_of_cut {bs out : Bytes} {p w cap : Nat} (xs : List Bool)
    (size : xs.length = w) (hc : p+w ≤ cap) (hb : p+w ≤ bs.length*8)
    (cut : stream out = (stream bs).take p ++ (xs ++ (stream bs).drop (p+w))) :
    Frame bs out p w cap (p+w) := by
  subst w
  have same := view_injective (cut.trans (copy_frame bs p xs hb).symm)
  subst out
  exact ⟨rfl,hc,hb,copy_size _ _ _,unchanged _ _ _ hb⟩

theorem reads_agree (bs out : Bytes) (p w : Nat)
    (same : ∀ i, p ≤ i → i < p+w → At out i = At bs i) :
    readBitsLoop (stream out) p w = readBitsLoop (stream bs) p w := by
  induction w generalizing p with
  | zero => rfl
  | succ w ih =>
    unfold At at same
    rw [readBitsLoop,readBitsLoop,same p (by omega) (by omega)]
    rw [ih (p+1) (fun i h k => same i (by omega) (by omega))]

theorem slice_agrees (bs out : Bytes) (p w : Nat)
    (fit : p+w ≤ bs.length*8) (size : out.length = bs.length)
    (same : ∀ i, p ≤ i → i < p+w → At out i = At bs i) :
    slice out p w = slice bs p w := by
  rw [ByteSpan.saved_slice out p w (by omega),ByteSpan.saved_slice bs p w fit]
  exact reads_agree _ _ _ _ same

def field (o : ScalarOrder.Order) (f : Scalars.Field X) : Site X :=
  ⟨Scalars.width f,Scalars.send o f,Scalars.read o f⟩

theorem field_correct (o : ScalarOrder.Order) (f : Scalars.Field X)
    (legal : Types.legal (Scalars.decl f) = true) : Correct (field o f) := by
  constructor
  · intro bs out p cap x q h
    obtain ⟨n,_,_,_,hc,hb,rfl,cut⟩ := (Scalars.send_spec o f bs out p cap x q).mp h
    exact frame_of_cut _ (ScalarOrder.digits_width _ _ _) hc hb cut
  · intro bs out p cap x q h len same
    obtain ⟨n,hw,hv⟩ := (Scalars.read_spec o f bs p cap x q).mp h
    obtain ⟨order,hc,hb,rfl,e⟩ := (ScalarOrder.get_spec _ _ _ _ _ _ _).mp hw
    apply (Scalars.read_spec o f out p cap x _).mpr
    refine ⟨n,(ScalarOrder.get_spec _ _ _ _ _ _ _).mpr ⟨order,hc,by omega,rfl,?_⟩,hv⟩
    rw [slice_agrees _ _ _ _ hb len same]
    exact e
  · intro bs out p cap x q h
    exact Scalars.roundtrip (o := o) (f := f) (bs := bs) legal h
  · intro bs p cap x q h
    exact Scalars.replay (o := o) (f := f) legal h

def bits (w : Nat) : Site Bits :=
  ⟨w,fun bs p cap v => encode bs p w cap v,fun bs p cap => decode bs p w cap⟩

theorem bits_correct (w : Nat) : Correct (bits w) := by
  constructor
  · intro bs out p cap x q h
    obtain ⟨hc,hb,rfl,valid,cut⟩ := (encoded bs out p w cap x q).mp h
    exact frame_of_cut _ (payload_size valid) hc hb cut
  · intro bs out p cap x q h len same
    obtain ⟨hc,hb,rfl,valid,read⟩ := (decoded bs p w cap x q).mp h
    exact (decoded out p w cap x _).mpr
      ⟨hc,by omega,rfl,valid,read.trans (slice_agrees _ _ _ _ hb len same).symm⟩
  · intro bs out p cap x q h
    exact recovered (n := w) h
  · intro bs p cap x q h
    exact replay (n := w) h

def octets (k : Nat) : Site Bytes where
  width := 8*k
  send bs p cap xs := encode bs p (8*k) cap ⟨8*k,xs⟩
  read bs p cap := (decode bs p (8*k) cap).map fun r => (r.1.data,r.2)

theorem read_octets (k : Nat) (bs : Bytes) (p cap : Nat) (xs : Bytes) (q : Nat) :
    (octets k).read bs p cap = some (xs,q) ↔
      decode bs p (8*k) cap = some (⟨8*k,xs⟩,q) := by
  constructor
  · intro h
    simp only [octets] at h
    obtain ⟨⟨⟨n,ys⟩,r⟩,hd,e⟩ := Option.map_eq_some_iff.mp h
    change (ys,r) = (xs,q) at e
    obtain ⟨rfl,rfl⟩ := Prod.mk.inj e
    have length : n = 8*k := ((decoded _ _ _ _ _ _).mp hd).2.2.2.1.1
    subst n
    exact hd
  · intro h
    simp [octets,h]

theorem octets_correct (k : Nat) : Correct (octets k) := by
  constructor
  · intro bs out p cap xs q h
    obtain ⟨hc,hb,rfl,len,cut⟩ := (ByteSpan.transmitted bs out xs p k cap q).mp h
    exact frame_of_cut (w := 8*k) (stream xs) ((view_size xs).trans (by omega)) hc hb cut
  · intro bs out p cap xs q h len same
    exact (read_octets _ _ _ _ _ _).mpr ((bits_correct (8*k)).localRead
      ((read_octets _ _ _ _ _ _).mp h) len same)
  · intro bs out p cap xs q h
    exact (read_octets _ _ _ _ _ _).mpr (recovered h)
  · intro bs p cap xs q h
    exact replay ((read_octets _ _ _ _ _ _).mp h)

def join (a : Site X) (b : Site Y) : Site (X × Y) where
  width := a.width + b.width
  send bs p cap x := (a.send bs p cap x.1).bind fun r => b.send r.1 r.2 cap x.2
  read bs p cap := (a.read bs p cap).bind fun r =>
    (b.read bs r.2 cap).map fun t => ((r.1,t.1),t.2)

theorem join_read (a : Site X) (b : Site Y) (bs : Bytes) (p cap : Nat) (x : X × Y) (q : Nat) :
    (join a b).read bs p cap = some (x,q) ↔
      ∃ m, a.read bs p cap = some (x.1,m) ∧ b.read bs m cap = some (x.2,q) := by
  constructor
  · intro h
    simp only [join] at h
    obtain ⟨⟨u,m⟩,ha,hb⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨⟨v,r⟩,hv,eq⟩ := Option.map_eq_some_iff.mp hb
    change ((u,v),r) = (x,q) at eq
    obtain ⟨rfl,rfl⟩ := Prod.mk.inj eq
    exact ⟨m,ha,hv⟩
  · rintro ⟨m,ha,hb⟩
    simp [join,ha,hb]

theorem join_correct (a : Site X) (b : Site Y) (ha : Correct a) (hb : Correct b) :
    Correct (join a b) := by
  constructor
  · intro bs out p cap x q h
    simp only [join] at h
    obtain ⟨⟨mid,m⟩,first,second⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨hm,_,_,lm,fa⟩ := ha.frame first
    obtain ⟨hq,hc,hs,ls,fb⟩ := hb.frame second
    refine ⟨by change q = p + (a.width+b.width); omega,hc,by rw [← lm]; exact hs,ls.trans lm,?_⟩
    intro i away
    exact (fb i (by omega)).trans (fa i (by omega))
  · intro bs out p cap x q h len same
    obtain ⟨m,first,second⟩ := (join_read _ _ _ _ _ _ _).mp h
    have left := (ha.frame (ha.replay first)).1
    have right := (hb.frame (hb.replay second)).1
    exact (join_read _ _ _ _ _ _ _).mpr ⟨m,
      ha.localRead first len (fun i lo hi => same i lo (by omega)),
      hb.localRead second len (fun i lo hi => same i (by omega) hi)⟩
  · intro bs out p cap x q h
    simp only [join] at h
    obtain ⟨⟨mid,m⟩,first,second⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨_,_,_,size,ext⟩ := hb.frame second
    exact (join_read _ _ _ _ _ _ _).mpr ⟨m,ha.localRead (ha.recover first)
      size (fun i _ hi => ext i (.inl hi)),hb.recover second⟩
  · intro bs p cap x q h
    obtain ⟨m,first,second⟩ := (join_read _ _ _ _ _ _ _).mp h
    simp only [join]
    exact Option.bind_eq_some_iff.mpr ⟨(bs,m),ha.replay first,hb.replay second⟩

theorem controls :
    let a := field ⟨false,false⟩ (.unsigned 32 3 none)
    let b := join (bits 5) (octets 1)
    (join a b).send [0#8,0#8] 0 16 (5,⟨5,[24#8]⟩,[2#8]) = some ([163#8,2#8],16) ∧
    (join a b).read [163#8,2#8] 0 16 = some ((5,⟨5,[24#8]⟩,[2#8]),16) ∧
    (join a b).send [0#8,0#8] 0 15 (5,⟨5,[24#8]⟩,[2#8]) = none := by decide

end Adjacent
