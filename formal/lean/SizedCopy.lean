import CheckedWire
import SizeUnits

namespace SizedCopy
open Budget BitSlice SliceStep SizeUnits

/- C1 §4.2.1 after entry. The field and use provide the two
   independently resolved size intervals. The extent n is fixed or
   independently allocated, never inferred by inspecting the input.
   Inspect storage and low padding only for an available source value.
   Decode allocates packed storage in the single copy precharge. -/
def shape (v : Bits) : Shape :=
  .packed v.logical v.data.length (low v.logical)
    (if (stream v.data).drop v.logical = List.replicate (low v.logical) false then 0 else 1)

theorem shape_exact (v : Bits) :
    checked (shape v) = true ↔ Valid v.logical v := by
  have st := storage v.logical
  unfold shape
  by_cases h : (stream v.data).drop v.logical = List.replicate (low v.logical) false
  · simp [checked,Valid,h]
    omega
  · simp [checked,Valid,h]

theorem measured (v : Bits) (a b : Bounds) (n p cap q : Nat) :
    v.logical = n ∧ finish (shape v) a b p cap = some q ↔
      Valid n v ∧ accepts .bits n a b = true ∧ p+n ≤ cap ∧ q = p+n := by
  have bounds : accepts .bits v.logical a b = true ↔
      admitted (shape v) a ∧ admitted (shape v) b := intersection (shape v) a b
  rw [exact_set,shape_exact]
  constructor
  · rintro ⟨rfl,ok,ha,hb,fit,pos⟩
    exact ⟨ok,bounds.mpr ⟨ha,hb⟩,fit,pos⟩
  · rintro ⟨ok,yes,fit,pos⟩
    have h := ok.1
    subst n
    exact ⟨rfl,ok,(bounds.mp yes).1,(bounds.mp yes).2,fit,pos⟩

inductive Fault where
  | overflow
  | length
  | copy (reason : SliceStep.Fault)

abbrev Result := Sequences.Result Staged Account (Nat × Fault) Event

def lift : Sequences.Result Staged Account (Nat × SliceStep.Fault) Event → Result
  | .ok t xs => .ok t xs
  | .fail (p,d) z xs => .fail (p,.copy d) z xs

def run (j : Job) (c : Cost) (lim : Vector) (a b : Bounds) (n : Nat) (s : State) : Result :=
  if CheckedWire.within s.pos CheckedWire.maximum (.read n) then
    if accepts .bits n a b then lift (SliceStep.run j c lim n s)
    else .fail (s.pos,.length) s.book []
  else .fail (s.pos,.overflow) s.book []

def Fits (s : State) (a b : Bounds) (n : Nat) :=
  s.pos+n ≤ CheckedWire.maximum ∧ accepts .bits n a b = true

theorem preflight (j : Job) (c : Cost) (lim : Vector) (a b : Bounds) (n : Nat) (s : State) :
    run j c lim a b n s =
      if CheckedWire.maximum < s.pos+n then .fail (s.pos,.overflow) s.book []
      else if accepts .bits n a b then lift (SliceStep.run j c lim n s)
      else .fail (s.pos,.length) s.book [] := by
  unfold run
  simp only [CheckedWire.within_exact,Access.hit]
  by_cases h : CheckedWire.maximum < s.pos+n
  · rw [if_neg (by omega),if_pos h]
  · rw [if_pos (by omega),if_neg h]

theorem active (j : Job) (c : Cost) (lim : Vector) (a b : Bounds) (n : Nat)
    (s : State) (fit : Fits s a b n) :
    run j c lim a b n s = lift (SliceStep.run j c lim n s) := by
  rw [preflight,if_neg (Nat.not_lt_of_ge fit.1),if_pos fit.2]

def outside (j : Job) (s : State) :=
  let physical := s.staged.bytes.length*8
  match j with
  | .read =>
    if physical ≤ s.cap then (physical,Fault.copy .truncated) else (s.cap,Fault.copy .region)
  | .write _ => (min physical s.cap,Fault.copy .region)

theorem boundary (j : Job) (c : Cost) (lim : Vector) (a b : Bounds) (n : Nat)
    (s : State) (fit : Fits s a b n)
    (bad : min s.cap (s.staged.bytes.length*8) < s.pos+n) :
    run j c lim a b n s = .fail (outside j s) s.book [] := by
  rw [active _ _ _ _ _ _ _ fit]
  unfold SliceStep.run
  dsimp only
  rw [if_neg (by omega)]
  cases j with
  | read =>
    by_cases h : s.staged.bytes.length*8 ≤ s.cap <;> simp [lift,outside,h]
  | write => rfl

theorem invalid (v : Bits) (c : Cost) (lim : Vector) (a b : Bounds) (n : Nat)
    (s : State) (fit : Fits s a b n) (ok : s.pos+n ≤ min s.cap (s.staged.bytes.length*8))
    (bad : ¬ Valid n v) :
    run (.write v) c lim a b n s = .fail (s.pos,.copy .invalid) s.book [] := by
  rw [active _ _ _ _ _ _ _ fit]
  unfold SliceStep.run
  dsimp only
  rw [if_pos (by omega),if_neg bad] <;> rfl

theorem denied (j : Job) (c : Cost) (lim : Vector) (a b : Bounds) (n : Nat)
    (s : State) (fit : Fits s a b n) (ready : Ready j s n) (d : Dim)
    (no : scan lim s.book.book (request j c s.book s.pos n) order = some d) :
    let r := run j c lim a b n s
    r = .fail (s.pos,.copy (.refused d)) s.book
      [⟨s.pos,request j c s.book s.pos n,some d⟩] ∧ Sequences.unwind s r = s := by
  dsimp only
  rw [active _ _ _ _ _ _ _ fit,(SliceStep.denied _ _ _ _ _ ready d no).1]
  exact ⟨rfl,rfl⟩

theorem success (j : Job) (c : Cost) (lim : Vector) (a b : Bounds) (n : Nat)
    (s t : State) (xs : List Event) :
    run j c lim a b n s = .ok t xs ↔
      Fits s a b n ∧ Ready j s n ∧
      (∀ d, need s.book.book (request j c s.book s.pos n) d ≤ lim d) ∧
      t = ⟨s.pos+n,s.cap,effect j s n,debit j c s.book s.pos n⟩ ∧
      xs = [⟨s.pos,request j c s.book s.pos n,none⟩] := by
  constructor
  · intro ok
    have fit : Fits s a b n := by
      rw [preflight] at ok
      split at ok
      · contradiction
      · rename_i inside
        split at ok
        · rename_i valid
          exact ⟨by omega,valid⟩
        · contradiction
    have span : s.pos+n ≤ min s.cap (s.staged.bytes.length*8) := by
      by_cases bad : min s.cap (s.staged.bytes.length*8) < s.pos+n
      · rw [boundary _ _ _ _ _ _ _ fit bad] at ok
        contradiction
      · omega
    have ready : Ready j s n := by
      refine ⟨by omega,by omega,?_⟩
      cases j with
      | read => trivial
      | write v =>
        by_cases valid : Valid n v
        · exact valid
        · rw [invalid _ _ _ _ _ _ _ fit span valid] at ok
          contradiction
    cases h : scan lim s.book.book (request j c s.book s.pos n) order with
    | some d =>
      rw [(denied _ _ _ _ _ _ _ fit ready d h).1] at ok
      contradiction
    | none =>
      have paid := (grant _ _ _).mp h
      rw [active _ _ _ _ _ _ _ fit,granted _ _ _ _ _ ready paid] at ok
      obtain ⟨rfl,rfl⟩ := Sequences.Result.ok.inj ok
      exact ⟨fit,ready,paid,rfl,rfl⟩
  · rintro ⟨fit,ready,paid,rfl,rfl⟩
    rw [active _ _ _ _ _ _ _ fit,granted _ _ _ _ _ ready paid] <;> rfl

theorem receive (c : Cost) (lim : Vector) (a b : Bounds) (n : Nat)
    (s t : State) (xs : List Event) (ok : run .read c lim a b n s = .ok t xs) :
    t.pos < 2^64 ∧ t.book.book.current .steps = s.book.book.current .steps + n ∧
    t.book.book.current .allocation = s.book.book.current .allocation + (c.allocated + count n) ∧
    t.book.book.current .live = s.book.book.current .live + (c.live + count n) ∧
    ∃ v, t.staged.value = some v ∧ v.logical = n ∧
      finish (shape v) a b s.pos s.cap = some t.pos ∧
      decode s.staged.bytes s.pos n s.cap = some (v,t.pos) := by
  obtain ⟨fit,ready,_,rfl,_⟩ := (success _ _ _ _ _ _ _ _ _).mp ok
  obtain ⟨v,got,wire⟩ := read_effect s n ready
  have size := ((decoded _ _ _ _ _ _).mp wire).2.2.2.1
  have hs := (measured v a b n s.pos s.cap (s.pos+n)).mpr ⟨size,fit.2,ready.1,rfl⟩
  exact ⟨Nat.lt_succ_of_le fit.1,rfl,rfl,rfl,v,got,hs.1,hs.2,wire⟩

theorem send (v : Bits) (c : Cost) (lim : Vector) (a b : Bounds) (n : Nat)
    (s t : State) (xs : List Event) (ok : run (.write v) c lim a b n s = .ok t xs) :
    t.pos < 2^64 ∧ v.logical = n ∧ finish (shape v) a b s.pos s.cap = some t.pos ∧
    encode s.staged.bytes s.pos n s.cap v = some (t.staged.bytes,t.pos) ∧
    ∀ i, i < s.pos ∨ t.pos ≤ i →
      Adjacent.At t.staged.bytes i = Adjacent.At s.staged.bytes i := by
  obtain ⟨fit,ready,_,rfl,_⟩ := (success _ _ _ _ _ _ _ _ _).mp ok
  have valid : Valid n v := ready.2.2
  have hs := (measured v a b n s.pos s.cap (s.pos+n)).mpr ⟨valid,fit.2,ready.1,rfl⟩
  refine ⟨Nat.lt_succ_of_le fit.1,hs.1,hs.2,write_effect _ _ _ ready,?_⟩
  intro i away
  change i < s.pos ∨ s.pos+n ≤ i at away
  have len := payload_size valid
  exact Adjacent.unchanged _ _ _ (by rw [len]; exact ready.2.1) i (by rw [len]; exact away)

def sample (p cap : Nat) : State :=
  ⟨p,cap,⟨[0#8,0#8],none⟩,⟨initial,fun _ => false⟩⟩

def anyBits : Bounds := ⟨.bits,0,CheckedWire.maximum⟩
def top : Vector := fun _ => 64

theorem controls :
    let c : Cost := ⟨0,0⟩
    let narrow : Bounds := ⟨.bits,0,2⟩
    let s := sample 0 8
    let x : Bits := ⟨3,[160#8]⟩
    let large := sample 1 8
    run .read c top anyBits anyBits CheckedWire.maximum large =
      .fail (1,.overflow) large.book [] ∧
    run (.write x) c top narrow anyBits 3 s = .fail (0,.length) s.book [] ∧
    run .read c top narrow anyBits 3 s = .fail (0,.length) s.book [] ∧
    run (.write ⟨3,[161#8]⟩) c top anyBits anyBits 3 s =
      .fail (0,.copy .invalid) s.book [] ∧
    run (.write x) c top anyBits anyBits 3 s =
      .ok ⟨3,8,⟨[160#8,0#8],none⟩,debit (.write x) c s.book 0 3⟩
        [⟨0,request (.write x) c s.book 0 3,none⟩] ∧
    run .read c top anyBits anyBits 0 s =
      .ok ⟨0,8,⟨[0#8,0#8],some ⟨0,[]⟩⟩,debit .read c s.book 0 0⟩
        [⟨0,request .read c s.book 0 0,none⟩] :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl⟩

theorem storage_cut :
    let c : Cost := ⟨0,0⟩
    let lim : Vector := fun d => if d = .allocation then 0 else 64
    let s := sample 0 8
    run .read c lim anyBits anyBits 3 s =
      .fail (0,.copy (.refused .allocation)) s.book
        [⟨0,request .read c s.book 0 3,some .allocation⟩] := rfl

end SizedCopy
