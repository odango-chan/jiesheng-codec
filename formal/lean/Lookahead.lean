import Causal
import Primitive

namespace Lookahead
open PlacementProof Primitive

/- A3-COMMON-014. At a fixed use with an independently certified first
   carrier [cursor,endPos), a PEEK may inspect only that carrier. The
   caller supplies the active parent end and machine ceiling. The view
   never advances the cursor. The subsequent owner acquires its entire
   span and advances once. No byte alignment or implicit padding. -/
structure Window where
  cursor : Nat
  endPos : Nat
  parent : Nat
  ceiling : Nat
  offset : Nat
  width : Nat
  deriving DecidableEq

def Valid (w : Window) : Prop :=
  1 ≤ w.width ∧ w.width ≤ 64 ∧ w.cursor + w.offset + w.width ≤ w.endPos ∧
    w.endPos ≤ w.parent ∧ w.parent ≤ w.ceiling

def check (w : Window) : Bool :=
  decide (1 ≤ w.width ∧ w.width ≤ 64 ∧ w.cursor ≤ w.endPos ∧ w.endPos ≤ w.parent ∧
    w.parent ≤ w.ceiling ∧ w.offset ≤ w.endPos - w.cursor ∧
    w.width ≤ w.endPos - w.cursor - w.offset)

theorem check_exact (w : Window) : check w = true ↔ Valid w := by
  simp only [check,Valid,decide_eq_true_eq]
  omega

def peek (w : Window) (bits : List Bool) : Option (Nat × Nat) :=
  if check w then
    (readUInt bits (w.cursor + w.offset) w.width w.endPos).map
      fun r => (r.1,w.cursor)
  else none

theorem peek_exact (w : Window) (bits : List Bool) (n p : Nat) :
    peek w bits = some (n,p) ↔
    Valid w ∧ w.cursor + w.offset + w.width ≤ bits.length ∧
      n = be (readBitsLoop bits (w.cursor+w.offset) w.width) ∧ p = w.cursor := by
  constructor
  · intro h
    unfold peek at h
    split at h
    · rename_i valid
      obtain ⟨⟨v,q⟩,hr,hp⟩ := Option.map_eq_some_iff.mp h
      obtain ⟨_,hb,ev,_⟩ := (read_spec _ _ _ _ _ _).mp hr
      cases hp
      exact ⟨(check_exact _).mp valid,hb,ev,rfl⟩
    · contradiction
  · rintro ⟨hv,hb,rfl,rfl⟩
    unfold peek
    rw [if_pos ((check_exact _).mpr hv)]
    have h := (read_spec bits (w.cursor+w.offset) w.width w.endPos _ _).mpr
      ⟨hv.2.2.1,hb,rfl,rfl⟩
    rw [h]
    rfl

theorem same_view (a b : List Bool) (p w : Nat)
    (equal : ∀ i, p ≤ i → i < p+w → getStreamBit a i = getStreamBit b i) :
    readBitsLoop a p w = readBitsLoop b p w := by
  induction w generalizing p with
  | zero => rfl
  | succ w ih =>
    rw [readBitsLoop,readBitsLoop,equal p (Nat.le_refl _) (by omega),
      ih (p+1) (fun i hi hj => equal i (by omega) (by omega))]

theorem stable_view (w : Window) (a b : List Bool) (n p : Nat)
    (h : peek w a = some (n,p))
    (fit : w.cursor + w.offset + w.width ≤ b.length)
    (equal : ∀ i, w.cursor+w.offset ≤ i → i < w.cursor+w.offset+w.width →
      getStreamBit a i = getStreamBit b i) : peek w b = some (n,p) := by
  obtain ⟨hv,_,hn,hp⟩ := (peek_exact _ _ _ _).mp h
  rw [same_view _ _ _ _ equal] at hn
  exact (peek_exact _ _ _ _).mpr ⟨hv,fit,hn,hp⟩

theorem owner_handoff (w : Window) (bits : List Bool) (n p : Nat)
    (h : peek w bits = some (n,p)) (full : w.endPos ≤ bits.length) :
    p = w.cursor ∧ p < w.endPos ∧
    Wire.takeField bits p (w.endPos - p) w.parent =
      some (readBitsLoop bits p (w.endPos - p), w.endPos) := by
  obtain ⟨hv,_,_,rfl⟩ := (peek_exact _ _ _ _).mp h
  unfold Valid at hv
  refine ⟨rfl,by omega,?_⟩
  exact (Wire.take_exact _ _ _ _ _ _).mpr ⟨by omega,by omega,rfl,by omega⟩

/- Compare a received Boolean key with a checked emission into the
   actual range. This argument is independent of the choice table. -/
theorem emitted_view (w : Window) (a b : List Bool) (n q : Nat)
    (hv : Valid w)
    (emitted : Wire.emit a (w.cursor+w.offset) w.width w.endPos n = some (b,q)) :
    peek w b = some (n,w.cursor) := by
  obtain ⟨_,hb,_,_,hl,hn,_⟩ := write_spec emitted
  exact (peek_exact _ _ _ _).mpr ⟨hv,by rw [hl]; exact hb,hn.symm,rfl⟩

def decideAfter {α : Type} (w : Window) (bits : List Bool)
    (rows : List (Decision.Row Bool α)) (k : Guards.Fact)
    (expected : Nat) (s : Guards.Store) (e : Guards.Guard) (fuel : Nat) :=
  (peek w bits).map fun r =>
    Causal.decideRows rows (Guards.run (Causal.publish s k (r.1 == expected)) e fuel)

theorem suffix_independent {α : Type} (w : Window) (a b : List Bool)
    (rows : List (Decision.Row Bool α)) (k : Guards.Fact)
    (expected : Nat) (s : Guards.Store) (e : Guards.Guard) (fuel n p : Nat)
    (h : peek w a = some (n,p))
    (fit : w.cursor+w.offset+w.width ≤ b.length)
    (equal : ∀ i, w.cursor+w.offset ≤ i → i < w.cursor+w.offset+w.width →
      getStreamBit a i = getStreamBit b i) :
    decideAfter w a rows k expected s e fuel = decideAfter w b rows k expected s e fuel := by
  simp only [decideAfter,h,stable_view w a b n p h fit equal]

theorem lookahead_controls :
    let w : Window := ⟨1,4,5,5,1,2⟩
    peek w [false,true,true,false,false] = some (2,1) ∧
    peek w [true,false,true,false,true] = some (2,1) ∧
    peek w [false,true,true] = none ∧
    peek {w with endPos := 3} [false,true,true,false,false] = none ∧
    peek {w with ceiling := 4} [false,true,true,false,false] = none := by decide

end Lookahead
