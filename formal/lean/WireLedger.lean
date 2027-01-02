import Access
import Structure

namespace WireLedger
open Budget Coverage Sequences

/- A3-COMMON-002/003/012. Project a full access ledger onto the
   terminal Dynamic interface. The projection records only the site
   and effective ceiling for IR-P6. Use Access directly for recovery,
   since a terminal Dynamic fault omits the retry mask. -/
abbrev Marks := Direction → Nat → Bool
abbrev View := Access.Buffer × Marks

def enter (s : State View Book) : Access.Entry :=
  ⟨s.pos,s.cap,s.staged.1,⟨s.book,s.staged.2⟩⟩

def leave (s : Access.Entry) : State View Book :=
  ⟨s.pos,s.cap,(s.staged,s.book.seen),s.book.book⟩

theorem inverse (s : State View Book) (u : Access.Entry) :
    leave (enter s) = s ∧ enter (leave u) = u := ⟨rfl,rfl⟩

/- Internal fault tags for this projection only. -/
def fault : Access.Fault → Dynamic.Fault
  | .overflow p => .overflow p
  | .truncated p => .short p
  | .region p => .invalidBoundary p
  | .denied p d => .denied p d

def action (lim : Vector) (maxPos i : Nat) (j : Access.Job) : Dynamic.Action View := fun s =>
  match Access.step lim maxPos j (enter s) with
  | .ok t _ => .ok (leave t) [.primary i s.cap]
  | .fail d b _ => .fail (fault d) b.book []

theorem success (lim : Vector) (maxPos i : Nat) (j : Access.Job)
    (s t : State View Book) (xs : List Dynamic.Event) :
    action lim maxPos i j s = .ok t xs ↔
      Access.Fits maxPos (enter s) j ∧
      (∀ d, need s.book (demand (enter s).book (Access.hit s.pos j)) d ≤ lim d) ∧
      t = leave (Access.next (enter s) j) ∧ xs = [.primary i s.cap] := by
  unfold action
  constructor
  · intro h
    split at h
    · rename_i u ys eq
      obtain ⟨fit,paid,rfl,_⟩ := (Access.accepted _ _ _ _ _ _).mp eq
      obtain ⟨rfl,rfl⟩ := Result.ok.inj h
      exact ⟨fit,paid,rfl,rfl⟩
    · contradiction
  · rintro ⟨fit,paid,rfl,rfl⟩
    have h := (Access.accepted lim maxPos j (enter s) (Access.next (enter s) j)
      [Access.hit s.pos j]).mpr ⟨fit,paid,rfl,rfl⟩
    rw [h]

theorem retained (s : Ledger) (xs : List Hit) :
    Transaction.Keeps s.book (finish s xs).book := by
  induction xs generalizing s with
  | nil => exact Transaction.stable _
  | cons x xs ih => exact Transaction.chain (keeps s x) (ih (pay s x))

theorem sound (lim : Vector) (maxPos i : Nat) (j : Access.Job) :
    Transaction.Sound (action lim maxPos i j) := by
  constructor
  · intro s t xs inside ok
    obtain ⟨fit,_,rfl,_⟩ := (success _ _ _ _ _ _ _).mp ok
    exact Access.result_bounds maxPos (enter s) j fit inside
  · intro s
    have eq : Transaction.spent (action lim maxPos i j s) =
        (Access.last (Access.step lim maxPos j (enter s))).book := by
      unfold action
      cases Access.step lim maxPos j (enter s) <;> rfl
    rw [eq,Access.tracks lim maxPos j (enter s)]
    exact retained (enter s).book _

theorem log (lim : Vector) (maxPos i : Nat) (j : Access.Job)
    (s t : State View Book) (xs : List Dynamic.Event)
    (h : action lim maxPos i j s = .ok t xs) :
    Structure.sites xs = [(i,s.cap)] ∧ Structure.count xs = 0 := by
  rw [((success _ _ _ _ _ _ _).mp h).2.2.2]
  exact ⟨rfl,rfl⟩

def primary (lim : Vector) (maxPos i : Nat) (j : Access.Job) : Structure.Node View :=
  .primary i ⟨action lim maxPos i j,sound lim maxPos i j⟩ (log lim maxPos i j)

theorem evaluate (lim : Vector) (maxPos i : Nat) (j : Access.Job) :
    Structure.eval lim (primary lim maxPos i j) = action lim maxPos i j := rfl

end WireLedger
