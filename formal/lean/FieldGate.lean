import FieldRun
import CheckedWire

namespace FieldGate
open Access FieldRun Coordinates

/- §§1.2–3. Operational coordinates respect the unsigned 64-bit
   ceiling as well as frame identity, liveness and local extent.
   The unbounded conversions express the mathematical relation. -/
variable {R F X : Type}

def absolute (f : Frame R F) (d : Offset f) :=
  if CheckedWire.within f.origin CheckedWire.maximum (.read d.bits) then toAbs f d else none

def relative (f : Frame R F) (p : Nat) :=
  if p ≤ CheckedWire.maximum then fromAbs f p else none

theorem located (f : Frame R F) (d : Offset f) (p : Nat) :
    absolute f d = some p ↔ toAbs f d = some p ∧ p < 2^64 := by
  unfold absolute
  simp only [CheckedWire.within_exact,hit,CheckedWire.maximum]
  split
  · rename_i fit
    exact ⟨fun h => ⟨h,by have eq := ((to_spec _ _ _).mp h).2.2; omega⟩,And.left⟩
  · rename_i bad
    rw [to_spec]
    exact iff_of_false (by simp) (by rintro ⟨⟨_,_,eq⟩,bound⟩; omega)

theorem inverse (f : Frame R F) (d : Offset f) (p : Nat) :
    absolute f d = some p ↔ relative f p = some d := by
  rw [located,Coordinates.inverse,relative]
  unfold CheckedWire.maximum
  split
  · exact ⟨And.left,fun h => ⟨h,by omega⟩⟩
  · exact iff_of_false (fun h => by omega) (by simp)

theorem transfer (f : Frame R F) (d : Offset f) (p w q cap : Nat)
    (start : absolute f d = some p) (endPos : q = p+w)
    (bound : q ≤ cap) (owner : cap ≤ f.origin+f.extent) (safe : q < 2^64) :
    ∃ e : Offset f, shift f d w = some e ∧ absolute f e = some q ∧ relative f q = some e := by
  obtain ⟨live,_,origin⟩ := (to_spec _ _ _).mp ((located _ _ _).mp start).1
  let e : Offset f := ⟨d.bits+w⟩
  have moved := (shift_spec f d e w).mpr ⟨live,by omega,rfl⟩
  have exactPos := (shift_preserves ((located _ _ _).mp start).1 moved).1
  rw [← endPos] at exactPos
  have abs := (located _ _ _).mpr ⟨exactPos,safe⟩
  exact ⟨e,moved,abs,(inverse _ _ _).mp abs⟩

/- §6.3. Measure a fixed scalar by declaration alone. This does not
   perform conversion, allocate output, or spend a validation fee.
   On the actual send, reject arithmetic and containment failures
   before the separately charged source check and wire transfer.
   The previously interpreted scalar and order must be legal. -/
def bounded (a : Site) : Site := {a with maxPos := min a.maxPos CheckedWire.maximum}

def measure (f : Scalars.Field X) (p cap : Nat) :=
  Wire.advance p (Scalars.width f) (min cap CheckedWire.maximum)

theorem measured (f : Scalars.Field X) (p cap q : Nat) :
    measure f p cap = some q ↔
      p+Scalars.width f ≤ cap ∧ p+Scalars.width f < 2^64 ∧ q = p+Scalars.width f := by
  rw [measure,Wire.advance_exact]
  unfold CheckedWire.maximum
  omega

def send (a : Site) (s : Entry) (o : ScalarOrder.Order) (f : Scalars.Field X) (x : X) :=
  let w := Scalars.width f
  if CheckedWire.within s.pos (bounded a).maxPos (.read w) then
    if CheckedWire.within s.pos (min s.cap (s.staged.data.length*8)) (.read w) then
      emit (bounded a) s (format o f) x
    else .fail a.path (.access (.region (min s.cap (s.staged.data.length*8)))) s.book
  else .fail a.path (.access (.overflow s.pos)) s.book

theorem priority (a : Site) (s : Entry) (o : ScalarOrder.Order) (f : Scalars.Field X) (x : X) :
    let q := s.pos+Scalars.width f
    send a s o f x =
      if (bounded a).maxPos < q then .fail a.path (.access (.overflow s.pos)) s.book
      else if min s.cap (s.staged.data.length*8) < q then
        .fail a.path (.access (.region (min s.cap (s.staged.data.length*8)))) s.book
      else emit (bounded a) s (format o f) x := by
  simp only [send,CheckedWire.within_exact,hit]
  by_cases h : (bounded a).maxPos < s.pos+Scalars.width f
  · rw [if_neg (by omega),if_pos h]
  rw [if_pos (by omega),if_neg h]
  by_cases b : min s.cap (s.staged.data.length*8) < s.pos+Scalars.width f
  · rw [if_neg (by omega),if_pos b]
  · rw [if_pos (by omega),if_neg b]

theorem admitted (a : Site) (s : Entry) (o : ScalarOrder.Order)
    (f : Scalars.Field X) (x : X) (t : Entry) :
    send a s o f x = .ok x t ↔
      s.pos+Scalars.width f ≤ (bounded a).maxPos ∧
      s.pos+Scalars.width f ≤ min s.cap (s.staged.data.length*8) ∧
      verdict (bounded a) s = none ∧ ∃ bits, format o f x = some bits ∧
        Ready (bounded a) (paid (bounded a) s) (.write bits) ∧
        t = next (paid (bounded a) s) (.write bits) := by
  rw [priority,← emitted]
  by_cases h : (bounded a).maxPos < s.pos+Scalars.width f
  · rw [if_pos h]
    exact iff_of_false (by simp) (fun bad => Nat.not_le_of_gt h bad.1)
  rw [if_neg h]
  by_cases b : min s.cap (s.staged.data.length*8) < s.pos+Scalars.width f
  · rw [if_pos b]
    exact iff_of_false (by simp) (fun bad => Nat.not_le_of_gt b bad.2.1)
  rw [if_neg b]
  exact ⟨fun good => ⟨by omega,by omega,good⟩,fun good => good.2.2⟩

theorem transmitted (a : Site) (s : Entry) (o : ScalarOrder.Order) (f : Scalars.Field X)
    (x : X) (t : Entry) (order : ScalarOrder.allowed o (Scalars.width f) = true)
    (decl : Types.legal (Scalars.decl f) = true) (ok : send a s o f x = .ok x t) :
    measure f s.pos s.cap = some t.pos ∧
    Scalars.send o f s.staged.data s.pos s.cap x = some (t.staged.data,t.pos) ∧
    t.book.book.current .steps = s.book.book.current .steps + a.checks + Scalars.width f ∧
    ∀ i, i < s.pos ∨ t.pos ≤ i →
      Adjacent.At t.staged.data i = Adjacent.At s.staged.data i := by
  obtain ⟨safe,fit,charge⟩ := (admitted _ _ _ _ _ _).mp ok
  have actual := (emitted (bounded a) s (format o f) x t).mpr charge
  obtain ⟨wire,pos,fee,away⟩ := send_scalar _ _ _ _ _ _ order decl actual
  simp only [bounded,CheckedWire.maximum] at safe
  exact ⟨(measured _ _ _ _).mpr ⟨by omega,by omega,pos⟩,wire,fee,away⟩

theorem received (a : Site) (s : Entry) (o : ScalarOrder.Order) (f : Scalars.Field X)
    (x : X) (t : Entry) (order : ScalarOrder.allowed o (Scalars.width f) = true)
    (ok : acquire (bounded a) s (Scalars.width f) (parse o f) = .ok x t) :
    measure f s.pos s.cap = some t.pos ∧
    Scalars.read o f s.staged.data s.pos s.cap = some (x,t.pos) := by
  obtain ⟨ready,_,wire,rfl⟩ := (receive_scalar _ _ _ _ _ _ order).mp ok
  have fit := ready.1
  simp only [Fits,hit,bounded,CheckedWire.maximum] at fit
  exact ⟨(measured _ _ _ _).mpr ⟨by omega,by omega,rfl⟩,wire⟩

theorem measured_frame (f : Frame R F) (d : Offset f) (p cap q : Nat)
    (origin : absolute f d = some p) (bound : cap ≤ f.origin+f.extent)
    (field : Scalars.Field X) (exactPos : measure field p cap = some q) :
    ∃ e : Offset f, shift f d (Scalars.width field) = some e ∧
      absolute f e = some q ∧ relative f q = some e := by
  obtain ⟨fit,safe,pos⟩ := (measured _ _ _ _).mp exactPos
  exact transfer _ _ _ _ _ _ origin pos (by omega) bound (by omega)

def input (p cap : Nat) : Entry := ⟨p,cap,⟨[0#8],[]⟩,Coverage.initial⟩
def site (steps : Nat) : Site :=
  ⟨[5],fun d => if d = .steps then steps else 8,CheckedWire.maximum,1⟩

theorem controls :
    let o : ScalarOrder.Order := ⟨false,false⟩
    let f := Scalars.Field.boolean none
    let s := input 0 0
    let t := input 0 8
    let large := input CheckedWire.maximum 0
    send (site 0) s o f true = .fail [5] (.access (.region 0)) s.book ∧
    send (site 0) large o f true =
      .fail [5] (.access (.overflow CheckedWire.maximum)) large.book ∧
    send (site 0) t o f true = .fail [5] (.denied 0 .steps) t.book ∧
    send (site 1) t o f true =
      .fail [5] (.access (.denied 0 .steps)) (paid (site 1) t).book ∧
    send (site 2) t o (.boolean (some (some false))) true =
      .fail [5] (.invalid 0) (paid (site 2) t).book ∧
    send (site 2) t o f true = .ok true (next (paid (site 2) t) (.write [true])) :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl⟩

theorem coordinate_controls :
    let f : Frame Nat Nat := ⟨.parent 1,CheckedWire.maximum,1,true,by intro h; contradiction⟩
    toAbs f ⟨1⟩ = some (2^64) ∧ absolute f ⟨1⟩ = none ∧
      absolute f ⟨0⟩ = some CheckedWire.maximum ∧ relative f (2^64) = none :=
  ⟨rfl,rfl,rfl,rfl⟩

end FieldGate
