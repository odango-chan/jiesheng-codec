import Metered
import BitSlice

namespace Handoff
open Sequences Budget Reserve Metered Transaction Octets BitSlice

/- C10 at a checked use. Private response types are binding-specific.
   The driver supplies a fixed pure or transactionally isolated binding.
   The enclosing schedule owns the separate entry, coverage and storage
   costs. This action reserves the handoff and all new child work. -/
structure Site where
  path : List Nat
  width : Nat
  cap : Vector

inductive Fault where
  | unsupported (path : List Nat)
  | bound (path : List Nat) (p : Nat)
  | exhausted (path : List Nat) (p : Nat) (d : Dim)
  | usage (path : List Nat) (p : Nat)
  | invalid (path : List Nat) (p : Nat)
  | child (path : List Nat) (p code : Nat)

structure Log where
  path : List Nat
  atBit : Nat
  status : Status

structure Frame (V : Type) where
  data : Bytes
  value : V

abbrev Action (V : Type) := Op (Frame V) Fault Log

variable {V R : Type}

structure Binding (V R : Type) (width : Nat) where
  invoke : Frame V → Nat → Vector → Record R
  stage : Frame V → Nat → R → Frame V

def finished (a : Site) (s : State (Frame V) Book) (b : Binding V R a.width)
    (r : Record R) : Result (Frame V) Book Fault Log :=
  let t := Delegate.finish s.book a.cap s.pos a.width (response a.cap r)
  let xs := [Log.mk a.path s.pos t.status]
  match t.verdict with
  | .staged y => .ok ⟨s.pos+a.width,s.cap,b.stage s.staged s.pos y,t.book⟩ xs
  | .badUsage => .fail (.usage a.path s.pos) t.book xs
  | .invalid => .fail (.invalid a.path s.pos) t.book xs
  | .child code p => .fail (.child a.path p code) t.book xs
  | .exhausted d => .fail (.exhausted a.path s.pos d) t.book xs

def step (lim : Vector) (a : Site) (b : Binding V R a.width) : Action V := fun s =>
  if s.pos ≤ min s.cap (s.staged.data.length*8) ∧
      a.width ≤ min s.cap (s.staged.data.length*8) - s.pos then
    match scan lim s.book (request a.cap) order with
    | some d => .fail (.exhausted a.path s.pos d) s.book []
    | none => finished a s b (b.invoke s.staged s.pos a.cap)
  else .fail (.bound a.path (min s.cap (s.staged.data.length*8))) s.book []

def select (lim : Vector) (a : Site) (on : Bool) (b : Option (Binding V R a.width)) : Action V :=
  if on then match b with
    | none => fun s => .fail (.unsupported a.path) s.book []
    | some c => step lim a c
  else fun s => .ok s []

theorem cuts (lim : Vector) (a : Site) (s : State (Frame V) Book) (b : Option (Binding V R a.width)) :
    select lim a false b s = .ok s [] ∧
    select lim a true (none : Option (Binding V R a.width)) s =
      .fail (.unsupported a.path) s.book [] := ⟨rfl,rfl⟩

theorem denied (lim : Vector) (a : Site) (b : Binding V R a.width) (s : State (Frame V) Book)
    (fit : s.pos+a.width ≤ min s.cap (s.staged.data.length*8)) (d : Dim)
    (h : scan lim s.book (request a.cap) order = some d) :
    step lim a b s = .fail (.exhausted a.path s.pos d) s.book [] := by
  rw [step,if_pos (by omega),h]

theorem paid (a : Site) (s : State (Frame V) Book) (b : Binding V R a.width) (r : Record R) :
    Keeps s.book (spent (finished a s b r)) ∧
    (∀ d, (spent (finished a s b r)).held d = s.book.held d) := by
  have h := settles s.book a.cap r.evidence
  unfold finished
  dsimp only
  split <;> exact ⟨h.1,h.2.1⟩

theorem step_sound (lim : Vector) (a : Site) (b : Binding V R a.width) : Sound (step lim a b) := by
  constructor
  · intro s u xs _ ok
    unfold step at ok
    split at ok
    · split at ok
      · contradiction
      · unfold finished at ok
        dsimp only at ok
        split at ok <;> try contradiction
        obtain ⟨rfl,_⟩ := Result.ok.inj ok
        exact ⟨Nat.le_add_right _ _,by dsimp; omega,rfl⟩
    · contradiction
  · intro s
    unfold step
    split
    · split
      · exact stable _
      · exact (paid _ _ _ _).1
    · exact stable _

def decode (n : Nat) (external : List Bool → Vector → Record V) : Binding V V n where
  invoke f p cap := external (slice f.data p n) cap
  stage f _ v := {f with value := v}

abbrev Private (n : Nat) := {xs : List Bool // xs.length = n}

def encode (n : Nat) (external : V → Vector → Record (Private n)) :
    Binding V (Private n) n where
  invoke f _ cap := external f.value cap
  stage f p out := {f with data := copy f.data p out.val}

theorem receive_view (external : List Bool → Vector → Record V) (x y : Frame V)
    (p n : Nat) (cap : Vector) (same : slice x.data p n = slice y.data p n) :
    (decode n external).invoke x p cap = (decode n external).invoke y p cap := by
  simp [decode,same]

theorem private_span (n p : Nat) (external : V → Vector → Record (Private n))
    (x : Frame V) (out : Private n) (fit : p+n ≤ x.data.length*8) :
    stream ((encode n external).stage x p out).data =
      (stream x.data).take p ++ (out.val ++ (stream x.data).drop (p+n)) := by
  obtain ⟨xs,rfl⟩ := out
  exact copy_frame x.data p xs fit

theorem send_frame (lim : Vector) (a : Site)
    (external : V → Vector → Record (Private a.width))
    (s u : State (Frame V) Book) (xs : List Log)
    (ok : step lim a (encode a.width external) s = .ok u xs) :
    u.pos = s.pos + a.width ∧ u.pos ≤ s.cap ∧
    ∃ bits : List Bool, bits.length = a.width ∧
      stream u.staged.data = (stream s.staged.data).take s.pos ++
        (bits ++ (stream s.staged.data).drop u.pos) := by
  unfold step at ok
  split at ok
  · rename_i fit
    split at ok
    · contradiction
    · unfold finished at ok
      dsimp only at ok
      split at ok <;> try contradiction
      rename_i out _
      obtain ⟨rfl,_⟩ := Result.ok.inj ok
      refine ⟨rfl,?_,out.val,out.property,private_span a.width s.pos external s.staged out ?_⟩
      · dsimp; omega
      · omega
  · contradiction

def validate (n : Nat) (bits : List Bool) : Option (Private n) :=
  if h : bits.length = n then some ⟨bits,h⟩ else none

theorem width_controls :
    validate 1 [true,true] = none ∧ validate 1 [] = none ∧
    copy [0#8] 0 [true] = [128#8] ∧ copy [0#8] 0 [true,true] = [192#8] := by decide

end Handoff
