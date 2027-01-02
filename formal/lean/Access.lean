import Coverage
import Adjacent
import Handoff
import Dynamic

namespace Access
open Budget Coverage Sequences BitSlice Octets

/- A3-COMMON-002/003/012. Raw C1 wire transfers and nonadvancing
   input probes after entry. Fix a site, a checked operation width
   and preallocated storage. Width in bits charges one step per bit.
   A byte-string action charges per byte and retains every octet.
   Inputs and outputs are bit views of the caller's physical octets.
   The caller schedules scalar validation and any extra costs separately.
   Arithmetic and containment precede all data access. -/
inductive Job where
  | peek (offset width : Nat)
  | read (width : Nat)
  | write (bits : List Bool)
  | getBytes (count : Nat)
  | putBytes (data : Bytes)

def hit (p : Nat) : Job → Hit
  | .peek i w => ⟨.input,p+i,w,w,0,0⟩
  | .read w => ⟨.input,p,w,w,0,0⟩
  | .write xs => ⟨.output,p,xs.length,xs.length,0,0⟩
  | .getBytes k => ⟨.input,p,8*k,k,0,0⟩
  | .putBytes data => ⟨.output,p,8*data.length,data.length,0,0⟩

def advance (p : Nat) : Job → Nat
  | .peek _ _ => p
  | j => p + (hit p j).width

abbrev Buffer := Handoff.Frame (List Bool)
abbrev Entry := State Buffer Ledger

def effect (s : Entry) : Job → Buffer
  | .peek i w => ⟨s.staged.data,slice s.staged.data (s.pos+i) w⟩
  | .read w => ⟨s.staged.data,slice s.staged.data s.pos w⟩
  | .write xs => ⟨copy s.staged.data s.pos xs,s.staged.value⟩
  | .getBytes k => ⟨s.staged.data,slice s.staged.data s.pos (8*k)⟩
  | .putBytes ys => ⟨copy s.staged.data s.pos (stream ys),s.staged.value⟩

inductive Fault where
  | overflow (p : Nat)
  | truncated (p : Nat)
  | region (p : Nat)
  | denied (p : Nat) (d : Dim)

abbrev Action := Step Buffer Ledger Fault Hit

def outside (h : Hit) (s : Entry) :=
  let available := s.staged.data.length*8
  if h.dir = .input ∧ available ≤ s.cap then Fault.truncated available
  else Fault.region (min available s.cap)

def next (s : Entry) (j : Job) : Entry :=
  ⟨advance s.pos j,s.cap,effect s j,pay s.book (hit s.pos j)⟩

def step (lim : Vector) (maxPos : Nat) (j : Job) : Action := fun s =>
  let h := hit s.pos j
  let bound := min s.cap (s.staged.data.length*8)
  if h.start ≤ maxPos ∧ h.width ≤ maxPos-h.start then
    if h.start ≤ bound ∧ h.width ≤ bound-h.start then
      match Budget.scan lim s.book.book (demand s.book h) order with
      | some d => .fail (.denied h.start d) s.book []
      | none => .ok (next s j) [h]
    else .fail (outside h s) s.book []
  else .fail (.overflow s.pos) s.book []

def Fits (maxPos : Nat) (s : Entry) (j : Job) : Prop :=
  let h := hit s.pos j
  h.start+h.width ≤ maxPos ∧ h.start+h.width ≤ s.cap ∧
    h.start+h.width ≤ s.staged.data.length*8

theorem precedence (lim : Vector) (maxPos : Nat) (j : Job) (s : Entry) :
    let h := hit s.pos j
    step lim maxPos j s =
      if maxPos < h.start+h.width then .fail (.overflow s.pos) s.book []
      else if min s.cap (s.staged.data.length*8) < h.start+h.width then
        .fail (outside h s) s.book []
      else match Budget.scan lim s.book.book (demand s.book h) order with
        | some d => .fail (.denied h.start d) s.book []
        | none => .ok (next s j) [h] := by
  unfold step
  dsimp only
  by_cases endAddr : maxPos < (hit s.pos j).start+(hit s.pos j).width
  · rw [if_neg (by omega),if_pos endAddr]
  · rw [if_pos (by omega),if_neg endAddr]
    by_cases bound : min s.cap (s.staged.data.length*8) < (hit s.pos j).start+(hit s.pos j).width
    · rw [if_neg (by omega),if_pos bound]
    · rw [if_pos (by omega),if_neg bound]

theorem accepted (lim : Vector) (maxPos : Nat) (j : Job) (s t : Entry) (log : List Hit) :
    step lim maxPos j s = .ok t log ↔
      Fits maxPos s j ∧ (∀ d, need s.book.book (demand s.book (hit s.pos j)) d ≤ lim d) ∧
      t = next s j ∧ log = [hit s.pos j] := by
  constructor
  · intro h
    unfold step at h
    dsimp only at h
    split at h
    · split at h
      · cases e : Budget.scan lim s.book.book (demand s.book (hit s.pos j)) order with
        | some d => rw [e] at h; contradiction
        | none =>
          rw [e] at h
          obtain ⟨rfl,rfl⟩ := Result.ok.inj h
          exact ⟨by unfold Fits; dsimp only; omega,(grant _ _ _).mp e,rfl,rfl⟩
      · contradiction
    · contradiction
  · rintro ⟨fit,paid,rfl,rfl⟩
    unfold Fits at fit
    unfold step
    dsimp only at fit ⊢
    rw [if_pos (by omega),if_pos (by omega),(grant _ _ _).mpr paid]

theorem refused (lim : Vector) (maxPos : Nat) (j : Job) (s : Entry) (d : Dim)
    (fit : Fits maxPos s j)
    (h : Budget.scan lim s.book.book (demand s.book (hit s.pos j)) order = some d) :
    step lim maxPos j s = .fail (.denied (hit s.pos j).start d) s.book [] ∧
    ∃ front back, order = front ++ d :: back ∧
      (∀ k ∈ front, need s.book.book (demand s.book (hit s.pos j)) k ≤ lim k) ∧
      lim d < need s.book.book (demand s.book (hit s.pos j)) d := by
  refine ⟨?_,first_denied _ _ _ _ _ h⟩
  unfold Fits at fit
  unfold step
  dsimp only at fit ⊢
  rw [if_pos (by omega),if_pos (by omega),h]

theorem result_bounds (maxPos : Nat) (s : Entry) (j : Job)
    (fit : Fits maxPos s j) (inside : s.pos ≤ s.cap) :
    s.pos ≤ (next s j).pos ∧ (next s j).pos ≤ s.cap ∧ (next s j).cap = s.cap := by
  cases j <;> simp only [Fits,hit,next,advance] at fit ⊢ <;>
    exact ⟨by first | trivial | omega,by first | trivial | omega,True.intro⟩

theorem read_exact (lim : Vector) (maxPos n : Nat) (s t : Entry) (log : List Hit)
    (ok : step lim maxPos (.read n) s = .ok t log) :
    t.pos = s.pos+n ∧ t.staged.data = s.staged.data ∧
    t.staged.value = PlacementProof.readBitsLoop (stream s.staged.data) s.pos n ∧
    t.book.book.current .steps = s.book.book.current .steps + n := by
  obtain ⟨fit,_,rfl,_⟩ := (accepted _ _ _ _ _ _).mp ok
  exact ⟨rfl,rfl,ByteSpan.saved_slice _ _ _ fit.2.2,rfl⟩

theorem write_exact (lim : Vector) (maxPos : Nat) (xs : List Bool)
    (s t : Entry) (log : List Hit) (ok : step lim maxPos (.write xs) s = .ok t log) :
    t.pos = s.pos+xs.length ∧
    stream t.staged.data = (stream s.staged.data).take s.pos ++
      (xs ++ (stream s.staged.data).drop t.pos) ∧
    ∀ i, i < s.pos ∨ t.pos ≤ i →
      Adjacent.At t.staged.data i = Adjacent.At s.staged.data i := by
  obtain ⟨fit,_,rfl,_⟩ := (accepted _ _ _ _ _ _).mp ok
  exact ⟨rfl,copy_frame _ _ _ fit.2.2,Adjacent.unchanged _ _ _ fit.2.2⟩

/- Each action contributes its actual successful physical access or no
   entry. Denied attempts are recorded by their diagnostic. -/
def last : Result Buffer Ledger Fault Hit → Ledger
  | .ok t _ => t.book
  | .fail _ b _ => b

def events : Result Buffer Ledger Fault Hit → List Hit
  | .ok _ xs | .fail _ _ xs => xs

def Tracks (f : Action) : Prop :=
  ∀ s, last (f s) = Coverage.finish s.book (events (f s))

theorem tracks (lim : Vector) (maxPos : Nat) (j : Job) : Tracks (step lim maxPos j) := by
  intro s
  unfold step
  dsimp only
  split
  · split
    · split <;> rfl
    · rfl
  · rfl

theorem append (s : Ledger) (xs ys : List Hit) :
    Coverage.finish s (xs ++ ys) = Coverage.finish (Coverage.finish s xs) ys := by
  induction xs generalizing s with
  | nil => rfl
  | cons x xs ih => exact ih _

theorem chain (fs : List Action) (h : ∀ f ∈ fs, Tracks f) : Tracks (run fs) := by
  intro s
  induction fs generalizing s with
  | nil => rfl
  | cons f fs ih =>
    obtain ⟨one,rest⟩ := List.forall_mem_cons.mp h
    have head := one s
    rw [run]
    cases a : f s with
    | fail => rw [a] at head; exact head
    | ok u xs =>
      rw [a] at head
      change u.book = Coverage.finish s.book xs at head
      have tail := ih rest u
      cases b : run fs u <;> rw [b] at tail <;>
        simp only [Sequences.bind,b,prepend,last,events,append,← head] <;> exact tail

theorem rollback (fs : List Action) (h : ∀ f ∈ fs, Tracks f)
    (s : Entry) (d : Fault) (b : Ledger) (xs : List Hit)
    (bad : run fs s = .fail d b xs) :
    unwind s (run fs s) = {s with book := Coverage.finish s.book xs} ∧
    ∀ dir, b.book.current (dim dir) =
      s.book.book.current (dim dir) + (charges dir s.book xs).length ∧
      (charges dir s.book xs).Nodup := by
  have eq := chain fs h s
  rw [bad] at eq
  change b = Coverage.finish s.book xs at eq
  subst b
  rw [bad]
  exact ⟨rfl,fun dir => ⟨cumulative _ _ _,once _ _ _⟩⟩

theorem retry_after_abort (fs : List Action) (h : ∀ f ∈ fs, Tracks f)
    (s : Entry) (d : Fault) (b : Ledger) (xs : List Hit)
    (bad : run fs s = .fail d b xs) (prior : Hit) (seen : prior ∈ xs) :
    fresh (unwind s (run fs s)).book prior = [] ∧
    (pay (unwind s (run fs s)).book prior).book.current .steps =
      b.book.current .steps + prior.work := by
  refine ⟨?_,by rw [bad]; rfl⟩
  rw [(rollback fs h s d b xs bad).1]
  apply List.eq_nil_iff_forall_not_mem.mpr
  intro i hi
  obtain ⟨span,absent⟩ := (fresh_exact (Coverage.finish s.book xs) prior prior.dir i).mp ⟨rfl,hi⟩
  rw [(remembered _ _ _ _).mpr (.inr ⟨prior,seen,span⟩)] at absent
  contradiction

theorem peek_then_read (lim : Vector) (maxPos n : Nat) (s t u : Entry) (xs ys : List Hit)
    (peek : step lim maxPos (.peek 0 n) s = .ok t xs)
    (read : step lim maxPos (.read n) t = .ok u ys) :
    t.pos = s.pos ∧ u.pos = s.pos+n ∧ u.staged.value = t.staged.value ∧
    u.book.book.current .input = t.book.book.current .input ∧
    u.book.book.current .steps = s.book.book.current .steps + n + n := by
  obtain ⟨_,_,rfl,_⟩ := (accepted _ _ _ _ _ _).mp read
  obtain ⟨_,_,rfl,_⟩ := (accepted _ _ _ _ _ _).mp peek
  refine ⟨rfl,rfl,rfl,?_,rfl⟩
  have h := (retry s.book (hit s.pos (.read n))).1
  change s.book.book.current .input + (fresh s.book (hit s.pos (.read n))).length +
    (fresh (pay s.book (hit s.pos (.read n))) (hit s.pos (.read n))).length = _
  rw [h] <;> rfl

end Access
