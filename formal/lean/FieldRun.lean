import Access
import Coordinates

namespace FieldRun
open Access Budget Coverage BitSlice

/- C1 after node entry, dependency resolution and path selection (§§4.2,
   6.3, 7). The scalar order and declaration are checked at Load.
   A validation fee is separate from the transfer. Its step count
   is zero if the check is already paid for. A failed outcome carries
   only the path, failure cause and private irreversible ledger. -/
structure Site where
  path : List Nat
  limit : Vector
  maxPos : Nat
  checks : Nat

inductive Cause where
  | access (reason : Fault)
  | denied (start : Nat) (dim : Dim)
  | invalid (start : Nat)

inductive Outcome (α : Type) where
  | ok (x : α) (t : Entry)
  | fail (path : List Nat) (reason : Cause) (b : Ledger)

variable {α : Type}

def fee (a : Site) : Demand :=
  ⟨fun d => if d = .steps then a.checks else 0,zero⟩

def paid (a : Site) (s : Entry) : Entry :=
  {s with book := {s.book with book := commit s.book.book (fee a)}}

def verdict (a : Site) (s : Entry) := scan a.limit s.book.book (fee a) order

def check (a : Site) (p : Nat) (read : List Bool → Option α) (t : Entry) : Outcome α :=
  match verdict a t with
  | some d => .fail a.path (.denied p d) t.book
  | none =>
    match read t.staged.value with
    | none => .fail a.path (.invalid p) (paid a t).book
    | some x => .ok x (paid a t)

def acquire (a : Site) (s : Entry) (w : Nat) (read : List Bool → Option α) : Outcome α :=
  match step a.limit a.maxPos (.read w) s with
  | .fail d b _ => .fail a.path (.access d) b
  | .ok t _ => check a s.pos read t

def emit (a : Site) (s : Entry) (write : α → Option (List Bool)) (x : α) : Outcome α :=
  match verdict a s with
  | some d => .fail a.path (.denied s.pos d) s.book
  | none =>
    match write x with
    | none => .fail a.path (.invalid s.pos) (paid a s).book
    | some bits =>
      match step a.limit a.maxPos (.write bits) (paid a s) with
      | .fail d b _ => .fail a.path (.access d) b
      | .ok t _ => .ok x t

def Ready (a : Site) (s : Entry) (j : Job) :=
  Fits a.maxPos s j ∧ ∀ d, need s.book.book (demand s.book (hit s.pos j)) d ≤ a.limit d

theorem prepared (a : Site) (s : Entry) (j : Job) (ok : Ready a s j) :
    step a.limit a.maxPos j s = .ok (next s j) [hit s.pos j] :=
  (accepted _ _ _ _ _ _).mpr ⟨ok.1,ok.2,rfl,rfl⟩

theorem checked (a : Site) (s : Entry) (w : Nat) (read : List Bool → Option α)
    (x : α) (t : Entry) :
    acquire a s w read = .ok x t ↔
      Ready a s (.read w) ∧ verdict a (next s (.read w)) = none ∧
      read (slice s.staged.data s.pos w) = some x ∧ t = paid a (next s (.read w)) := by
  unfold acquire
  constructor
  · intro h
    split at h
    · contradiction
    · rename_i u xs ok
      obtain ⟨fit,grant,rfl,_⟩ := (accepted _ _ _ _ _ _).mp ok
      unfold check at h
      split at h
      · contradiction
      · rename_i debit
        split at h
        · contradiction
        · rename_i v eq
          obtain ⟨rfl,rfl⟩ := Outcome.ok.inj h
          exact ⟨⟨fit,grant⟩,debit,eq,rfl⟩
  · rintro ⟨ok,can,valid,rfl⟩
    rw [prepared _ _ _ ok]
    change check a s.pos read (next s (.read w)) = _
    change read (next s (.read w)).staged.value = some x at valid
    rw [check,can,valid]

theorem emitted (a : Site) (s : Entry) (write : α → Option (List Bool)) (x : α) (t : Entry) :
    emit a s write x = .ok x t ↔
      verdict a s = none ∧ ∃ bits, write x = some bits ∧
        Ready a (paid a s) (.write bits) ∧ t = next (paid a s) (.write bits) := by
  unfold emit
  constructor
  · intro h
    split at h
    · contradiction
    · rename_i can
      split at h
      · contradiction
      · rename_i bits valid
        split at h
        · contradiction
        · rename_i u xs ok
          obtain ⟨fit,grant,rfl,_⟩ := (accepted _ _ _ _ _ _).mp ok
          exact ⟨can,bits,valid,⟨fit,grant⟩,(Outcome.ok.inj h).2.symm⟩
  · rintro ⟨can,bits,valid,ok,rfl⟩
    simp only [can,valid,prepared _ _ _ ok]

theorem rejection (a : Site) (s : Entry) (w : Nat) (read : List Bool → Option α) :
    let t := next s (.read w)
    acquire a s w read =
      if a.maxPos < s.pos+w then .fail a.path (.access (.overflow s.pos)) s.book
      else if min s.cap (s.staged.data.length*8) < s.pos+w then
        .fail a.path (.access (outside (hit s.pos (.read w)) s)) s.book
      else match scan a.limit s.book.book (demand s.book (hit s.pos (.read w))) order with
      | some d => .fail a.path (.access (.denied s.pos d)) s.book
      | none =>
        match verdict a t with
        | some d => .fail a.path (.denied s.pos d) t.book
        | none =>
          match read (slice s.staged.data s.pos w) with
          | none => .fail a.path (.invalid s.pos) (paid a t).book
          | some x => .ok x (paid a t) := by
  unfold acquire
  rw [precedence]
  dsimp only [hit]
  by_cases large : a.maxPos < s.pos+w
  · rw [if_pos large,if_pos large]
  · rw [if_neg large,if_neg large]
    by_cases short : min s.cap (s.staged.data.length*8) < s.pos+w
    · rw [if_pos short,if_pos short]
    · rw [if_neg short,if_neg short]
      cases scan a.limit s.book.book (demand s.book (hit s.pos (.read w))) order <;> rfl

theorem send_rejection (a : Site) (s : Entry) (write : α → Option (List Bool)) (x : α) :
    (∀ d, verdict a s = some d →
      emit a s write x = .fail a.path (.denied s.pos d) s.book) ∧
    (verdict a s = none → write x = none →
      emit a s write x = .fail a.path (.invalid s.pos) (paid a s).book) ∧
    (∀ bits d b xs, verdict a s = none → write x = some bits →
      step a.limit a.maxPos (.write bits) (paid a s) = .fail d b xs →
      emit a s write x = .fail a.path (.access d) b) := by
  refine ⟨fun d h => ?_,fun h bad => ?_,fun bits d b xs h valid bad => ?_⟩
  · rw [emit,h]
  · rw [emit,h,bad]
  · simp only [emit,h,valid,bad]

def parse (o : ScalarOrder.Order) (f : Scalars.Field α) (bits : List Bool) :=
  Scalars.value f (ScalarOrder.number o bits)

def format (o : ScalarOrder.Order) (f : Scalars.Field α) (x : α) :=
  (Scalars.code f x).map (ScalarOrder.digits o (Scalars.width f))

theorem receive_scalar (a : Site) (s : Entry) (o : ScalarOrder.Order)
    (f : Scalars.Field α) (x : α) (t : Entry)
    (valid : ScalarOrder.allowed o (Scalars.width f) = true) :
    let w := Scalars.width f
    acquire a s w (parse o f) = .ok x t ↔
      Ready a s (.read w) ∧ verdict a (next s (.read w)) = none ∧
      Scalars.read o f s.staged.data s.pos s.cap = some (x,t.pos) ∧
      t = paid a (next s (.read w)) := by
  dsimp only
  rw [checked,Scalars.read_spec]
  constructor
  · rintro ⟨ok,can,h,rfl⟩
    exact ⟨ok,can,⟨_,(ScalarOrder.get_spec _ _ _ _ _ _ _).mpr
      ⟨valid,ok.1.2.1,ok.1.2.2,rfl,rfl⟩,h⟩,rfl⟩
  · rintro ⟨ok,can,⟨n,hw,h⟩,rfl⟩
    have eq := ((ScalarOrder.get_spec _ _ _ _ _ _ _).mp hw).2.2.2.2
    subst n
    exact ⟨ok,can,h,rfl⟩

theorem send_scalar (a : Site) (s : Entry) (o : ScalarOrder.Order)
    (f : Scalars.Field α) (x : α) (t : Entry)
    (valid : ScalarOrder.allowed o (Scalars.width f) = true)
    (decl : Types.legal (Scalars.decl f) = true)
    (ok : emit a s (format o f) x = .ok x t) :
    Scalars.send o f s.staged.data s.pos s.cap x = some (t.staged.data,t.pos) ∧
    t.pos = s.pos + Scalars.width f ∧
    t.book.book.current .steps = s.book.book.current .steps + a.checks + Scalars.width f ∧
    ∀ i, i < s.pos ∨ t.pos ≤ i →
      Adjacent.At t.staged.data i = Adjacent.At s.staged.data i := by
  obtain ⟨_,bits,hb,ready,rfl⟩ := (emitted _ _ _ _ _).mp ok
  obtain ⟨n,code,rfl⟩ := Option.map_eq_some_iff.mp hb
  obtain ⟨pos,frame,away⟩ := write_exact _ _ _ _ _ _ (prepared _ _ _ ready)
  have len := ScalarOrder.digits_width o (Scalars.width f) n
  rw [len] at pos
  obtain ⟨_,cap,physical⟩ := ready.1
  simp only [hit,paid,len] at cap physical
  refine ⟨(Scalars.send_spec _ _ _ _ _ _ _ _).mpr
    ⟨n,code,valid,Scalars.fit _ decl _ _ code,cap,physical,pos,frame⟩,pos,?_,away⟩
  exact congrArg (fun w => s.book.book.current .steps + a.checks + w) len

theorem frame_member {R F : Type} (f : Coordinates.Frame R F) (d : Coordinates.Offset f)
    (a : Site) (s : Entry) (j : Job) (origin : Coordinates.toAbs f d = some s.pos)
    (inside : s.cap ≤ f.origin + f.extent) (ready : Ready a s j) :
    ∃ q : Coordinates.Offset f,
      Coordinates.toAbs f q = some (next s j).pos ∧ d.bits ≤ q.bits := by
  obtain ⟨live,_,start⟩ := (Coordinates.to_spec _ _ _).mp origin
  have fit := ready.1.2.1
  have lo : s.pos ≤ (hit s.pos j).start := by cases j <;> simp [hit]
  obtain ⟨p,h,_⟩ := result_bounds _ _ _ ready.1 (by omega)
  refine ⟨⟨(next s j).pos - f.origin⟩,(Coordinates.to_spec _ _ _).mpr ⟨live,?_,?_⟩,?_⟩ <;>
    dsimp only <;> omega

end FieldRun
