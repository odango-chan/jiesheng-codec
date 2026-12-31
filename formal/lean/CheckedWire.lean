import WireCycles
import Retention

namespace CheckedWire
open Access BitSlice Octets PlacementProof

/- §§1.1, 4.10 and 6.3. The concrete Octet constructor requires both
   integer bounds. The guard for each operation uses only subtraction,
   division by eight and comparison before forming a wire address. -/
def octet (x : Int) : Option (BitVec 8) :=
  if h : 0 ≤ x ∧ x < 256 then
    some ⟨⟨x.toNat,by change x.toNat < 256; omega⟩⟩
  else none

theorem conversion (x : Int) :
    ((∃ b, octet x = some b) ↔ 0 ≤ x ∧ x < 256) ∧
    (∀ b, octet x = some b → (b.toNat : Int) = x) := by
  unfold octet
  split
  · rename_i h
    refine ⟨⟨fun _ => h,fun _ => ⟨_,rfl⟩⟩,?_⟩
    intro b eq
    obtain rfl := Option.some.inj eq
    change (x.toNat : Int) = x
    omega
  · rename_i bad
    simp [bad]

def within (p bound : Nat) : Job → Bool
  | .peek i w => decide (p ≤ bound ∧ i ≤ bound-p ∧ w ≤ bound-p-i)
  | .read w => decide (p ≤ bound ∧ w ≤ bound-p)
  | .write bs => decide (p ≤ bound ∧ bs.length ≤ bound-p)
  | .getBytes n => decide (p ≤ bound ∧ n ≤ (bound-p)/8)
  | .putBytes xs => decide (p ≤ bound ∧ xs.length ≤ (bound-p)/8)

theorem within_exact (p bound : Nat) (j : Job) :
    within p bound j = true ↔ (hit p j).start + (hit p j).width ≤ bound := by
  cases j <;> simp only [within,hit,decide_eq_true_eq] <;> omega

def maximum : Nat := 2^64 - 1

def checked (lim : Budget.Vector) (m : Nat) (j : Job) : Action := fun s =>
  if within s.pos m j then
    if within s.pos s.cap j && within s.pos (s.staged.data.length*8) j then
      let h := hit s.pos j
      match Budget.scan lim s.book.book (Coverage.demand s.book h) Budget.order with
      | some d => .fail (.denied h.start d) s.book []
      | none => .ok (next s j) [h]
    else
      let available := s.staged.data.length*8
      match j with
      | .peek _ _ | .read _ | .getBytes _ =>
        .fail (if available ≤ s.cap then .truncated available else .region (min available s.cap))
          s.book []
      | .write _ | .putBytes _ => .fail (.region (min available s.cap)) s.book []
  else .fail (.overflow s.pos) s.book []

theorem checked_step (lim : Budget.Vector) (m : Nat) (j : Job) :
    checked lim m j = step lim m j := by
  funext s
  rw [precedence]
  simp only [checked,Bool.and_eq_true_iff,within_exact]
  by_cases arith : m < (hit s.pos j).start + (hit s.pos j).width
  · rw [if_neg (by omega),if_pos arith]
  rw [if_pos (by omega),if_neg arith]
  by_cases bound : min s.cap (s.staged.data.length*8) <
      (hit s.pos j).start + (hit s.pos j).width
  · rw [if_neg (by omega),if_pos bound]
    cases j <;> simp [outside,hit]
  rw [if_pos (by omega),if_neg bound]
  cases Budget.scan lim s.book.book (Coverage.demand s.book (hit s.pos j)) Budget.order <;> rfl

theorem safe_address (lim : Budget.Vector) (j : Job) (s t : Entry)
    (xs : List Coverage.Hit) (ok : checked lim maximum j s = .ok t xs) :
    (hit s.pos j).start < 2^64 ∧
    (hit s.pos j).start + (hit s.pos j).width < 2^64 ∧ t.pos < 2^64 := by
  rw [checked_step] at ok
  obtain ⟨fit,_,rfl,_⟩ := (accepted _ _ _ _ _ _).mp ok
  have bound := fit.1
  unfold maximum at bound
  cases j <;> simp only [hit,next,advance] at bound ⊢ <;> omega

/- The indexed equality uses the absolute physical bit formula even
   for a byte that straddles two physical octets. -/
theorem point (xs : List Bool) (p n i : Nat) (fit : i < n) :
    getStreamBit (readBitsLoop xs p n) i = getStreamBit xs (p+i) := by
  induction n generalizing p i with
  | zero => omega
  | succ n ih =>
    cases i with
    | zero => rfl
    | succ i =>
      rw [readBitsLoop,getStreamBit,ih _ _ (by omega),show p+1+i = p+(i+1) by omega]

theorem indexed (bs data : Bytes) (p n cap q : Nat)
    (ok : decode bs p (8*n) cap = some (⟨8*n,data⟩,q))
    (i : Nat) (inside : i < n) :
    (fun j : Fin 8 => (data.getD i 0#8).getLsbD (7-j.val)) =
      fun j : Fin 8 => goReadBitAtOctets bs (p + 8*i + j.val) := by
  obtain ⟨_,fit,_,len,eq⟩ := (ByteSpan.preserved _ _ _ _ _ _).mp ok
  funext j
  have atBit := go_byte_array_stream_bit data (8*i+j.val) (by omega)
  have index : goOctetIndex (8*i+j.val) = i := by unfold goOctetIndex; omega
  have offset : goBitFromMSB (8*i+j.val) = j.val := by unfold goBitFromMSB; omega
  rw [index,offset] at atBit
  rw [← atBit,go_read_bit_at_octets_eq_stream _ _ (by omega)]
  unfold stream at eq
  rw [eq,point _ _ _ _ (by omega),Nat.add_assoc]

theorem retain (lim : Budget.Vector) (m n : Nat) (s t : Entry) (xs : List Coverage.Hit)
    (ok : checked lim m (.getBytes n) s = .ok t xs)
    (mem : Retention.Memory) (visible : Bool) (lease : Option Retention.Token)
    (valid : ∀ id, lease = some id → mem id = some s.staged.data) :
    ∃ data : Bytes, data.length = n ∧ stream data = t.staged.value ∧
      t.book.book.current .steps = s.book.book.current .steps + n ∧
      (∀ i, i < n → ∀ j : Fin 8, (data.getD i 0#8).getLsbD (7-j.val) =
        goReadBitAtOctets s.staged.data (s.pos+8*i+j.val)) ∧
      let save := Retention.record s.pos n s.cap t.pos data (.preserve visible lease)
      let drop := Retention.record s.pos n s.cap t.pos data .discard
      save.exposed = (if visible then some data else none) ∧
      Retention.obtainBytes mem save.replay = some data ∧
      Retention.resend mem save s.staged.data s.pos n s.cap = some (s.staged.data,t.pos) ∧
      drop.exposed = none ∧ Retention.resend mem drop s.staged.data s.pos n s.cap = none := by
  rw [checked_step] at ok
  obtain ⟨fee,data,len,stored,wire⟩ := WireCycles.bytes_in _ _ _ _ _ _ ok
  have read := (Adjacent.read_octets _ _ _ _ _ _).mpr wire
  obtain ⟨shown,copy,replay⟩ := Retention.retained mem _ _ _ _ _ _ visible lease valid read
  obtain ⟨_,_,hidden,gone⟩ := Retention.loss mem _ _ _ _ _ _ read
  exact ⟨data,len,stored,fee,fun i hi j => congrFun (indexed _ _ _ _ _ _ wire i hi) j,
    shown,copy,replay,hidden,gone⟩

def replayBytes (lim : Budget.Vector) (m n : Nat) (s : Entry)
    (mem : Retention.Memory) (r : Retention.Report) := do
  let data ← Retention.obtainBytes mem r.replay
  if data.length = n then some (checked lim m (.putBytes data) s) else none

theorem replay_exact (lim : Budget.Vector) (m n : Nat) (s t : Entry) (xs : List Coverage.Hit)
    (mem : Retention.Memory) (r : Retention.Report) :
    replayBytes lim m n s mem r = some (.ok t xs) ↔
      ∃ data, Retention.obtainBytes mem r.replay = some data ∧ data.length = n ∧
        step lim m (.putBytes data) s = .ok t xs ∧
        Retention.resend mem r s.staged.data s.pos n s.cap = some (t.staged.data,t.pos) ∧
        t.book.book.current .steps = s.book.book.current .steps + n := by
  unfold replayBytes
  constructor
  · intro h
    obtain ⟨data,source,write⟩ := Option.bind_eq_some_iff.mp h
    split at write
    · rename_i len
      have actual := Option.some.inj write
      rw [checked_step] at actual
      obtain ⟨work,wire⟩ := WireCycles.bytes_out _ _ _ _ _ _ actual
      subst n
      refine ⟨data,source,rfl,actual,?_,work⟩
      rw [Retention.resend,source,Option.bind_some]
      exact wire
    · contradiction
  · rintro ⟨data,source,len,actual,_⟩
    exact Option.bind_eq_some_iff.mpr ⟨data,source,by rw [if_pos len,checked_step,actual]⟩

theorem controls :
    octet (-1) = none ∧ octet 255 = some 255#8 ∧ octet 256 = none ∧
    within maximum maximum (.peek 1 0) = false ∧
    within (maximum-7) maximum (.getBytes 1) = false ∧
    within (maximum-8) maximum (.getBytes 1) = true := by decide

end CheckedWire
