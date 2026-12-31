import Frames

namespace Regions
open Frames

/- A3-COMMON-006, §§4.4 and 4.4.2. All absolute coordinates count bits.
   p follows any owned prefix. prior is the certified contiguous envelope.
   reserve is the minimum active suffix. limit caps the observed length.
   The caller checks the length expression and supplies a positive unit. -/
def receive (p prior inc unit len limit cap reserve : Nat) : Option Nat :=
  if p ≤ cap ∧ reserve ≤ cap - p ∧ len ≤ limit then
    decodeEnd p prior inc unit len (cap - reserve)
  else none

theorem receive_exact (p prior inc unit len limit cap reserve q : Nat)
    (hu : 0 < unit) :
    receive p prior inc unit len limit cap reserve = some q ↔
      inc ≤ prior ∧ prior ≤ p ∧ len ≤ limit ∧ p ≤ q ∧
      q + reserve ≤ cap ∧ q = p - inc + len * unit := by
  unfold receive
  split
  · rw [boundary_exact _ _ _ _ _ _ _ hu]
    omega
  · simp
    omega

/- REST needs an independently exact suffix, unlike a recursive child. -/
def restEnd (p cap suffix : Nat) : Option Nat :=
  if p ≤ cap ∧ suffix ≤ cap - p then some (cap - suffix) else none

theorem rest_exact (p cap suffix q : Nat) :
    restEnd p cap suffix = some q ↔ p ≤ q ∧ q + suffix = cap := by
  unfold restEnd
  split <;> simp <;> omega

/- Send from the selected outgoing child widths, including any emitted
   remainder. Only an active slot enters here. Nothing is inferred from
   a previous receive. The assertion may be explicitly zero. -/
def send (p prior inc unit limit cap reserve : Nat) (ws : List Nat)
    (claim : Option Nat) : Option Nat :=
  (measure inc ws.sum unit).bind fun m =>
  if inc ≤ prior ∧ prior ≤ p ∧ m ≤ limit ∧ p ≤ cap ∧ reserve ≤ cap - p ∧
      ws.sum ≤ cap - p - reserve ∧ (claim = none ∨ claim = some m)
  then some m else none

theorem send_exact (p prior inc unit limit cap reserve m : Nat) (ws : List Nat)
    (claim : Option Nat) (hu : 0 < unit) :
    send p prior inc unit limit cap reserve ws claim = some m ↔
      inc ≤ prior ∧ prior ≤ p ∧ m ≤ limit ∧ p + ws.sum + reserve ≤ cap ∧
      inc + ws.sum = m * unit ∧ (claim = none ∨ claim = some m) := by
  by_cases h : measure inc ws.sum unit = some m
  · have hm := (measure_exact _ _ _ _ hu).mp h
    simp only [send, h, Option.bind_some]
    constructor
    · split
      · rename_i ok
        intro _
        obtain ⟨hi,hp,hl,hcap,hres,hfit,hc⟩ := ok
        exact ⟨hi,hp,hl,by omega,hm,hc⟩
      · intro bad
        contradiction
    · rintro ⟨hi,hp,hl,hc,_,ha⟩
      exact if_pos ⟨hi,hp,hl,by omega,by omega,by omega,ha⟩
  · have hm := mt (measure_exact inc ws.sum unit m hu).mpr h
    cases e : measure inc ws.sum unit with
    | none => simp [send, e, hm]
    | some n =>
      have ne : n ≠ m := by
        intro eq
        exact h (eq ▸ e)
      simp only [send, e, Option.bind_some]
      split
      · simp [ne, hm]
      · simp [hm]

theorem selected_handoff (p prior inc unit limit cap reserve m : Nat) (ws : List Nat)
    (claim : Option Nat) (hu : 0 < unit)
    (ok : send p prior inc unit limit cap reserve ws claim = some m) :
    walk (cap - reserve) p ws = some (p + ws.sum) ∧
    receive p prior inc unit m limit cap reserve = some (p + ws.sum) := by
  obtain ⟨hi,hp,hl,hc,hm,_⟩ := (send_exact _ _ _ _ _ _ _ _ _ _ hu).mp ok
  constructor
  · exact (walk_exact _ _ _ _ (by omega)).mpr ⟨by omega,rfl⟩
  · rw [receive_exact _ _ _ _ _ _ _ _ _ hu]
    omega

/- A3-COMMON-006, §4.4.5. Direct arithmetic reuse from NAS #152
   e87ce8adf53550152b2f3858e69aecd599a373fd, formal/lean/.
   Zero width and a truncated header are excluded by the V1 bridge.
   LengthCountProof.lean (Git blob 421635bca4eb0e9313ed7f5a2731e0c5164ad0fa) -/
def countFromBits (total header elementBits : Nat) : Nat :=
  if elementBits = 0 then 0 else (total - header) / elementBits

def derivedLength (header count elementBits : Nat) : Nat :=
  header + count * elementBits

theorem count_from_bits_nonzero
    (total header elementBits : Nat) (h : elementBits ≠ 0) :
    countFromBits total header elementBits = (total - header) / elementBits := by
  simp [countFromBits, h]

theorem count_times_element_le
    (total header elementBits : Nat) (h : elementBits ≠ 0) :
    countFromBits total header elementBits * elementBits ≤ total - header := by
  rw [count_from_bits_nonzero total header elementBits h]
  exact Nat.div_mul_le_self (total - header) elementBits

theorem count_derived_le_total
    (total header elementBits : Nat) (hheader : header ≤ total)
    (h : elementBits ≠ 0) :
    derivedLength header (countFromBits total header elementBits) elementBits ≤ total := by
  unfold derivedLength
  have hle := count_times_element_le total header elementBits h
  omega

theorem count_remainder_lt
    (total header elementBits : Nat) (hheader : header ≤ total)
    (h : elementBits ≠ 0) :
    total - derivedLength header (countFromBits total header elementBits) elementBits <
      elementBits := by
  unfold derivedLength
  rw [count_from_bits_nonzero total header elementBits h]
  have hdiv := Nat.div_add_mod' (total - header) elementBits
  have hmod := Nat.mod_lt (total - header) (Nat.pos_of_ne_zero h)
  have hsub : total - (header + (total - header) / elementBits * elementBits)
      = (total - header) % elementBits := by
    omega
  rw [hsub]
  exact hmod

-- LengthExactProof.lean (Git blob 568f4dd8f5e545d832dd27a8cdac15e8a371ba73)
theorem count_exact_iff
    (total header elementBits : Nat)
    (hheader : header ≤ total) (h : elementBits ≠ 0) :
    derivedLength header (countFromBits total header elementBits) elementBits = total ↔
      (total - header) % elementBits = 0 := by
  unfold derivedLength
  rw [count_from_bits_nonzero total header elementBits h]
  have hdiv := Nat.div_add_mod' (total - header) elementBits
  have hmod := Nat.mod_lt (total - header) (Nat.pos_of_ne_zero h)
  constructor
  · intro heq
    omega
  · intro hzero
    omega

theorem count_remainder_eq_zero_iff
    (total header elementBits : Nat)
    (hheader : header ≤ total) (h : elementBits ≠ 0) :
    total - derivedLength header (countFromBits total header elementBits) elementBits = 0 ↔
      (total - header) % elementBits = 0 := by
  have hexact := count_exact_iff total header elementBits hheader h
  have hle := count_derived_le_total total header elementBits hheader h
  constructor
  · intro hzero
    apply hexact.mp
    omega
  · intro hmod
    have heq := hexact.mpr hmod
    omega

/- Uniqueness uses the separately justified strict residual rule.
   A positive stride by itself does not imply the rule. -/
theorem short_split (total header w n x : Nat) (hh : header ≤ total) (hw : w ≠ 0) :
    derivedLength header n w + x = total ∧ x < w ↔
      n = countFromBits total header w ∧
      x = total - derivedLength header (countFromBits total header w) w := by
  have hb := count_derived_le_total total header w hh hw
  have hr := count_remainder_lt total header w hh hw
  unfold derivedLength at *
  let k := countFromBits total header w
  constructor
  · rintro ⟨he,hx⟩
    have le : n ≤ k := by
      apply Nat.le_of_not_gt
      intro hn
      have h := Nat.mul_le_mul_right w (show k + 1 ≤ n by omega)
      rw [Nat.add_mul, Nat.one_mul] at h
      unfold k at h
      omega
    have ge : k ≤ n := by
      apply Nat.le_of_not_gt
      intro hk
      have h := Nat.mul_le_mul_right w (show n + 1 ≤ k by omega)
      rw [Nat.add_mul, Nat.one_mul] at h
      unfold k at h
      omega
    have e : n = countFromBits total header w := Nat.le_antisymm le ge
    rw [e] at he
    exact ⟨e, by omega⟩
  · rintro ⟨rfl,rfl⟩
    omega

theorem exact_split (total header w n : Nat) (hh : header ≤ total) (hw : w ≠ 0) :
    derivedLength header n w = total ↔
      n = countFromBits total header w ∧ (total - header) % w = 0 := by
  have h := short_split total header w n 0 hh hw
  have pos := Nat.pos_of_ne_zero hw
  rw [← count_remainder_eq_zero_iff total header w hh hw]
  rw [Nat.add_zero, and_iff_left pos] at h
  exact h.trans (and_congr_right fun _ => eq_comm)

theorem stride_ambiguity (w : Nat) (hw : 0 < w) :
    ∃ n m x y : Nat, n ≠ m ∧ n*w + x = w ∧ m*w + y = w ∧ x ≥ w ∧ y < w := by
  exact ⟨0,1,w,0,by decide, by simp, by simp, Nat.le_refl _,hw⟩

theorem directional_controls :
    receive 24 8 0 8 2 255 48 8 = some 40 ∧
    receive 24 8 0 8 4 255 48 0 = none ∧
    receive 24 8 0 8 3 255 48 8 = none ∧
    restEnd 24 48 8 = some 40 ∧ restEnd 24 48 25 = none ∧
    send 8 8 0 8 255 32 0 [8,8] (some 2) = some 2 ∧
    send 8 8 0 8 255 32 0 [8,8] (some 3) = none ∧
    send 8 8 0 8 255 32 0 [8] (some 0) = none ∧
    send 8 8 0 8 255 32 0 [] (some 0) = some 0 := by decide

end Regions
