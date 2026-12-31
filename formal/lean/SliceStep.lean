import BitSlice
import Budget
import Init.Data.List.Nat.Range

namespace SliceStep
open BitSlice Octets Budget

/- A3-COMMON-002 / 012. One scheduled copy after the entry event and
   representable address check. The call fixes a single direction.
   Decode allocates fresh packed storage. Encode uses the staged buffer.
   Additional allocation and live costs refer to the same atomic action. -/
structure Account where
  book : Budget.Book
  seen : Nat → Bool

def touched (p n i : Nat) : Bool :=
  decide (0 < n ∧ p < 8*i+8 ∧ 8*i < p+n)

def fresh (a : Account) (p n : Nat) : List Nat :=
  (List.range (count (p+n))).filter fun i => touched p n i && !a.seen i

theorem fresh_exact (a : Account) (p n i : Nat) :
    i ∈ fresh a p n ↔
    (∃ bit, p ≤ bit ∧ bit < p+n ∧ bit / 8 = i) ∧ a.seen i = false := by
  have := (storage (p+n)).1
  simp [fresh,touched]
  constructor
  · intro h
    exact ⟨⟨max p (8*i),by omega,by omega,by omega⟩,h.2.2⟩
  · rintro ⟨⟨bit,h₁,h₂,h₃⟩,no⟩
    exact ⟨by omega,⟨by omega,by omega,by omega⟩,no⟩

theorem unique (a : Account) (p n : Nat) : (fresh a p n).Nodup :=
  List.Pairwise.filter _ List.nodup_range

inductive Job where
  | read
  | write (v : Bits)

structure Cost where
  allocated : Nat
  live : Nat

def storageCost (job : Job) (n : Nat) : Nat :=
  match job with
  | .read => count n
  | .write _ => 0

def request (job : Job) (c : Cost) (a : Account) (p n : Nat) : Demand where
  debit
    | .steps => n
    | .input => match job with
      | .read => (fresh a p n).length
      | .write _ => 0
    | .output => match job with
      | .read => 0
      | .write _ => (fresh a p n).length
    | .allocation => c.allocated + storageCost job n
    | .live => c.live + storageCost job n
    | _ => 0
  reserve := Budget.zero

def debit (job : Job) (c : Cost) (a : Account) (p n : Nat) : Account where
  book := commit a.book (request job c a p n)
  seen i := a.seen i || touched p n i

theorem no_rebill (job : Job) (c : Cost) (a : Account) (p n s k i : Nat)
    (first : i ∈ fresh a p n) : i ∉ fresh (debit job c a p n) s k := by
  have hit : touched p n i = true := (Bool.and_eq_true_iff.mp
    (List.mem_filter.mp first).2).1
  rw [fresh_exact]
  simp [debit,hit]

theorem retry_work (job : Job) (c : Cost) (a : Account) (p n : Nat) :
    (debit job c a p n).book.current .steps = a.book.current .steps + n ∧
      fresh (debit job c a p n) p n = [] := by
  refine ⟨rfl,?_⟩
  apply List.eq_nil_iff_forall_not_mem.mpr
  intro i
  cases h : touched p n i <;> simp [fresh,debit,h]

structure Staged where
  bytes : Bytes
  value : Option Bits

inductive Fault where
  | truncated | region | invalid | refused (d : Dim)

structure Event where
  start : Nat
  cost : Demand
  denial : Option Dim

abbrev State := Sequences.State Staged Account
abbrev Step := Sequences.Step Staged Account (Nat × Fault) Event

def effect (job : Job) (s : State) (n : Nat) : Staged :=
  match job with
  | .read => ⟨s.staged.bytes,some (pack (slice s.staged.bytes s.pos n))⟩
  | .write v =>
    ⟨copy s.staged.bytes s.pos ((stream v.data).take n),s.staged.value⟩

def copyStep (job : Job) (c : Cost) (lim : Budget.Vector) (n : Nat) : Step := fun s =>
  let cost := request job c s.book s.pos n
  match scan lim s.book.book cost order with
  | some d => .fail (s.pos,.refused d) s.book [⟨s.pos,cost,some d⟩]
  | none =>
    .ok ⟨s.pos+n,s.cap,effect job s n,debit job c s.book s.pos n⟩ [⟨s.pos,cost,none⟩]

def run (job : Job) (c : Cost) (lim : Budget.Vector) (n : Nat) : Step := fun s =>
  let physical := s.staged.bytes.length * 8
  if s.pos ≤ min s.cap physical ∧ n ≤ min s.cap physical - s.pos then
    match job with
    | .read => copyStep .read c lim n s
    | .write v =>
      if Valid n v then copyStep (.write v) c lim n s else .fail (s.pos,.invalid) s.book []
  else
    match job with
    | .read =>
      if physical ≤ s.cap then .fail (physical,.truncated) s.book []
      else .fail (s.cap,.region) s.book []
    | .write _ => .fail (min physical s.cap,.region) s.book []

def Ready (job : Job) (s : State) (n : Nat) : Prop :=
  s.pos+n ≤ s.cap ∧ s.pos+n ≤ s.staged.bytes.length*8 ∧
    match job with
    | .read => True
    | .write v => Valid n v

theorem dispatch (job : Job) (c : Cost) (lim : Budget.Vector) (n : Nat) (s : State)
    (fit : Ready job s n) : run job c lim n s = copyStep job c lim n s := by
  obtain ⟨hc,hb,hv⟩ := fit
  unfold run
  dsimp only
  rw [if_pos (by omega)]
  cases job with
  | read => rfl
  | write v => exact if_pos hv

theorem denied (job : Job) (c : Cost) (lim : Budget.Vector) (n : Nat) (s : State)
    (fit : Ready job s n) (d : Dim)
    (no : scan lim s.book.book (request job c s.book s.pos n) order = some d) :
    run job c lim n s =
      .fail (s.pos,.refused d) s.book [⟨s.pos,request job c s.book s.pos n,some d⟩] ∧
      Sequences.unwind s (run job c lim n s) = s := by
  rw [dispatch job c lim n s fit]
  simp [copyStep,no,Sequences.unwind]

theorem granted (job : Job) (c : Cost) (lim : Budget.Vector) (n : Nat) (s : State)
    (fit : Ready job s n)
    (ok : ∀ d, need s.book.book (request job c s.book s.pos n) d ≤ lim d) :
    run job c lim n s =
      .ok ⟨s.pos+n,s.cap,effect job s n,debit job c s.book s.pos n⟩
        [⟨s.pos,request job c s.book s.pos n,none⟩] := by
  rw [dispatch job c lim n s fit]
  simp [copyStep,(grant _ _ _).mpr ok]

theorem read_effect (s : State) (n : Nat) (fit : Ready .read s n) :
    ∃ v, (effect .read s n).value = some v ∧
      decode s.staged.bytes s.pos n s.cap = some (v,s.pos+n) := by
  obtain ⟨hp,hb,_⟩ := fit
  refine ⟨_,rfl,?_⟩
  unfold decode
  exact if_pos (by omega)

theorem write_effect (s : State) (n : Nat) (v : Bits) (fit : Ready (.write v) s n) :
    encode s.staged.bytes s.pos n s.cap v = some ((effect (.write v) s n).bytes,s.pos+n) := by
  obtain ⟨hp,hb,hv⟩ := fit
  unfold encode
  exact if_pos ⟨by omega,by omega,by omega,by omega,hv⟩

end SliceStep
