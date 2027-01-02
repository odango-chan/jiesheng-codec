import Reserve
import Wire

namespace Delegate
open Budget Reserve

/- §4.11. A binding fixes input type I and staged result type V.
   Load supplies version and pure or transactionally isolated semantics.
   A selected direction sees its own bounded input. No external
   implementation is certified. Costs are new usage in this call. -/
inductive Reply (V : Type) where
  | wrongType
  | error (code offset : Nat)
  | success (extent : Nat) (value : V)

structure Response (V : Type) where
  usage : Option Vector
  reply : Reply V

inductive Verdict (V : Type) where
  | exhausted (d : Dim)
  | badUsage
  | invalid
  | child (code position : Nat)
  | staged (v : V)

structure Result (V : Type) where
  verdict : Verdict V
  book : Book
  status : Status
  calls : Nat

variable {I V : Type}

def check (p w : Nat) : Reply V → Verdict V
  | .wrongType => .invalid
  | .error code i => if i ≤ w then .child code (p+i) else .invalid
  | .success n v => if n = w then .staged v else .invalid

theorem exact_result (p w : Nat) (r : Reply V) (v : V) :
    check p w r = .staged v ↔ r = .success w v := by
  cases r with
  | wrongType => simp [check]
  | error code i => by_cases h : i ≤ w <;> simp [check,h]
  | success n x => by_cases h : n = w <;> simp [check,h]

theorem checked_location (p w stop code i : Nat) (inside : p+w ≤ stop)
    (h : check (V := V) p w (.error code i) = .child code (p+i)) :
    p ≤ p+i ∧ p+i ≤ stop := by
  rw [check] at h
  split at h
  · omega
  · contradiction

def finish (s : Book) (cap : Vector) (p w : Nat) (r : Response V) : Result V :=
  let a := settle (reserve s cap) cap r.usage
  ⟨match a.2 with
    | .upperBound => .badUsage
    | .exactUsage => check p w r.reply,
   a.1,a.2,1⟩

theorem finish_cases (s : Book) (cap : Vector) (p w : Nat) (r : Response V) :
    let a := settle (reserve s cap) cap r.usage
    (a.2 = .upperBound ∧
        finish s cap p w r = ⟨.badUsage,a.1,.upperBound,1⟩) ∨
    (a.2 = .exactUsage ∧
      match r.reply with
      | .wrongType =>
          finish s cap p w r = ⟨.invalid,a.1,.exactUsage,1⟩
      | .error code i =>
          (i ≤ w ∧ finish s cap p w r =
            ⟨.child code (p+i),a.1,.exactUsage,1⟩) ∨
          (w < i ∧ finish s cap p w r =
            ⟨.invalid,a.1,.exactUsage,1⟩)
      | .success n v =>
          (n = w ∧ finish s cap p w r =
            ⟨.staged v,a.1,.exactUsage,1⟩) ∨
          (n ≠ w ∧ finish s cap p w r =
            ⟨.invalid,a.1,.exactUsage,1⟩)) := by
  rcases r with ⟨usage, reply⟩
  dsimp only
  cases hst : (settle (reserve s cap) cap usage).2 with
  | upperBound =>
    left
    exact ⟨rfl,by unfold finish; simp [hst]⟩
  | exactUsage =>
    right
    refine ⟨rfl,?_⟩
    cases reply with
    | wrongType =>
      simp [finish,check,hst]
    | error code i =>
      by_cases hi : i ≤ w
      · left
        exact ⟨hi,by simp [finish,check,hst,hi]⟩
      · right
        exact ⟨Nat.lt_of_not_le hi,by simp [finish,check,hst,hi]⟩
    | success n v =>
      by_cases hn : n = w
      · left
        exact ⟨hn,by simp [finish,check,hst,hn]⟩
      · right
        exact ⟨hn,by simp [finish,check,hst,hn]⟩

def call (lim cap : Vector) (s : Book) (p w : Nat)
    (external : I → Nat → Vector → Response V) (input : I) : Result V :=
  match scan lim s (request cap) order with
  | some d => ⟨.exhausted d,s,.exactUsage,0⟩
  | none => finish s cap p w (external input w cap)

theorem denied (lim cap : Vector) (s : Book) (p w : Nat)
    (external : I → Nat → Vector → Response V) (input : I) (d : Dim)
    (h : scan lim s (request cap) order = some d) :
    call lim cap s p w external input = ⟨.exhausted d,s,.exactUsage,0⟩ := by
  rw [call,h]

theorem call_cases (lim cap : Vector) (s : Book) (p w : Nat)
    (external : I → Nat → Vector → Response V) (input : I) :
    (∃ d, scan lim s (request cap) order = some d ∧
      call lim cap s p w external input =
        ⟨.exhausted d,s,.exactUsage,0⟩) ∨
    (scan lim s (request cap) order = none ∧
      let r := external input w cap
      let a := settle (reserve s cap) cap r.usage
      (a.2 = .upperBound ∧
          call lim cap s p w external input =
            ⟨.badUsage,a.1,.upperBound,1⟩) ∨
      (a.2 = .exactUsage ∧
        match r.reply with
        | .wrongType =>
            call lim cap s p w external input =
              ⟨.invalid,a.1,.exactUsage,1⟩
        | .error code i =>
            (i ≤ w ∧ call lim cap s p w external input =
              ⟨.child code (p+i),a.1,.exactUsage,1⟩) ∨
            (w < i ∧ call lim cap s p w external input =
              ⟨.invalid,a.1,.exactUsage,1⟩)
        | .success n v =>
            (n = w ∧ call lim cap s p w external input =
              ⟨.staged v,a.1,.exactUsage,1⟩) ∨
            (n ≠ w ∧ call lim cap s p w external input =
              ⟨.invalid,a.1,.exactUsage,1⟩))) := by
  cases h : scan lim s (request cap) order with
  | some d =>
    exact Or.inl ⟨d,rfl,denied lim cap s p w external input d h⟩
  | none =>
    refine Or.inr ⟨rfl,?_⟩
    simpa [call,h] using finish_cases s cap p w (external input w cap)

theorem selected (lim cap : Vector) (s : Book) (p w : Nat)
    (external : I → Nat → Vector → Response V) (input : I)
    (h : scan lim s (request cap) order = none) :
    (call lim cap s p w external input).calls = 1 ∧
    (call lim cap s p w external input).book =
      (settle (reserve s cap) cap (external input w cap).usage).1 := by
  rw [call,h]
  exact ⟨rfl,rfl⟩

theorem unverified (s : Book) (cap : Vector) (p w : Nat) (r : Response V)
    (bad : (settle (reserve s cap) cap r.usage).2 ≠ .exactUsage) :
    finish s cap p w r = ⟨.badUsage,reconcile (reserve s cap) cap cap,.upperBound,1⟩ := by
  simp [finish,conservative _ _ _ bad]

theorem success_iff (lim cap : Vector) (s : Book) (p w : Nat)
    (external : I → Nat → Vector → Response V) (input : I) (v : V) :
    (call lim cap s p w external input).verdict = .staged v ↔
      (∀ d, need s (request cap) d ≤ lim d) ∧
      (∃ u, (external input w cap).usage = some u ∧ Certified cap u) ∧
      (external input w cap).reply = .success w v := by
  rw [← grant]
  cases charged : scan lim s (request cap) order with
  | some d => simp [call,charged]
  | none =>
    cases usage : (external input w cap).usage with
    | none => simp [call,charged,finish,usage,settle]
    | some u =>
      have h := precise (reserve s cap) cap u
      cases hs : (settle (reserve s cap) cap (some u)).2 <;>
        simp [call,charged,finish,usage,← h,hs,exact_result]

/- Only the owned bits are passed. A successor cannot influence a
   decoder with the same slice and invocation parameters. -/
def receive (lim cap : Vector) (s : Book) (p w bound : Nat)
    (external : List Bool → Nat → Vector → Response V) (wire : List Bool) :=
  (Wire.takeField wire p w bound).map fun view =>
    call lim cap s p w external view.1

theorem isolated (lim cap : Vector) (s : Book) (p w bound : Nat)
    (external : List Bool → Nat → Vector → Response V)
    (x y : List Bool) (hx : p+w ≤ x.length) (hy : p+w ≤ y.length)
    (inside : p+w ≤ bound)
    (same : PlacementProof.readBitsLoop x p w = PlacementProof.readBitsLoop y p w) :
    receive lim cap s p w bound external x = receive lim cap s p w bound external y := by
  have a := (Wire.take_exact x p w bound _ _).mpr ⟨inside,hx,rfl,rfl⟩
  have b := (Wire.take_exact y p w bound _ _).mpr ⟨inside,hy,rfl,rfl⟩
  rw [receive,receive,a,b,same]

theorem reply_controls :
    check (V := Nat) 4 8 (.success 7 0) = .invalid ∧
    check (V := Nat) 4 8 (.error 3 9) = .invalid ∧
    check (V := Nat) 4 8 (.error 3 2) = .child 3 6 ∧
    check (V := Nat) 4 0 (.success 0 7) = .staged 7 := by
  exact ⟨rfl,rfl,rfl,rfl⟩

end Delegate
