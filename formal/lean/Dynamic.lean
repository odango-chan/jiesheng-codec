import Counted
import Budget

namespace Dynamic
open Sequences Budget

/- C3 and counted C6. Fix the selected active use in one direction.
   A caller supplies the available enclosing cap, checks the scalar
   domain and pays each node's entry. The separate C3 derivation
   charges one step. C6 charges an instance per attempted element.
   A child receives only the narrowed state and the paid book.
   Its actual return, not the ceiling, determines the next start. -/
inductive Event where
  | boundary (start : Nat)
  | instanceAt (index start : Nat)
  | localEvent (id : Nat)

inductive Fault where
  | denied (atBit : Nat) (d : Dim)
  | invalidBoundary (atBit : Nat)
  | short (atBit : Nat)
  | trailing (atBit : Nat)
  | invariant (atBit : Nat)
  | child (atBit code : Nat)

abbrev Action (V : Type) := Step V Book Fault Event

def fee : Event → Demand
  | .boundary _ => ⟨fun d => if d = .steps then 1 else 0,zero⟩
  | .instanceAt _ _ => ⟨fun d => if d = .instances then 1 else 0,zero⟩
  | .localEvent _ => ⟨zero,zero⟩

variable {V : Type}

def narrow (s : State V Book) (e : Event) (bound : Nat) : State V Book :=
  {s with cap := bound, book := commit s.book (fee e)}

def invoke (lim : Vector) (e : Event) (bound minimum : Nat) (exactEnd : Bool)
    (child : Action V) : Action V := fun s =>
  if s.pos ≤ bound ∧ bound ≤ s.cap ∧ minimum ≤ bound - s.pos then
    match Budget.scan lim s.book (fee e) order with
    | some d => .fail (.denied s.pos d) s.book [e]
    | none =>
      match child (narrow s e bound) with
      | .fail d b xs => .fail d b (e :: xs)
      | .ok u xs =>
        if s.pos + minimum ≤ u.pos ∧ u.pos ≤ bound ∧ u.cap = bound then
          if exactEnd = true ∧ u.pos ≠ bound then .fail (.trailing u.pos) u.book (e :: xs)
          else .ok {u with cap := s.cap} (e :: xs)
        else .fail (.invariant u.pos) u.book (e :: xs)
  else .fail (.short s.pos) s.book []

theorem refused (lim : Vector) (e : Event) (bound a : Nat) (exactEnd : Bool)
    (child : Action V) (s : State V Book) (d : Dim)
    (fit : s.pos ≤ bound ∧ bound ≤ s.cap ∧ a ≤ bound - s.pos)
    (bad : Budget.scan lim s.book (fee e) order = some d) :
    invoke lim e bound a exactEnd child s = .fail (.denied s.pos d) s.book [e] ∧
    ∃ left right, order = left ++ d :: right ∧
      (∀ k ∈ left, need s.book (fee e) k ≤ lim k) ∧ lim d < need s.book (fee e) d := by
  exact ⟨by simp [invoke,fit,bad],first_denied _ _ _ _ _ bad⟩

theorem granted (lim : Vector) (e : Event) (bound a : Nat) (exactEnd : Bool)
    (child : Action V) (s t : State V Book) (events : List Event) :
    invoke lim e bound a exactEnd child s = .ok t events ↔
      (s.pos ≤ bound ∧ bound ≤ s.cap ∧ a ≤ bound - s.pos) ∧
      (∀ d, need s.book (fee e) d ≤ lim d) ∧
      ∃ u xs, child (narrow s e bound) = .ok u xs ∧
        (s.pos+a ≤ u.pos ∧ u.pos ≤ bound ∧ u.cap = bound) ∧
        (exactEnd = true → u.pos = bound) ∧
        t = {u with cap := s.cap} ∧ events = e :: xs := by
  constructor
  · intro ok
    unfold invoke at ok
    split at ok
    · rename_i fit
      split at ok
      · contradiction
      · rename_i bill
        split at ok
        · contradiction
        · rename_i u xs h
          split at ok
          · rename_i good
            split at ok
            · contradiction
            · rename_i exactOk
              obtain ⟨last,trace⟩ := Result.ok.inj ok
              exact ⟨fit,(grant _ _ _).mp bill,u,xs,h,good,
                fun he => Classical.byContradiction fun hn => exactOk ⟨he,hn⟩,
                last.symm,trace.symm⟩
          · contradiction
    · contradiction
  · rintro ⟨fit,pay,u,xs,h,good,he,rfl,rfl⟩
    have complete : ¬ (exactEnd = true ∧ u.pos ≠ bound) := fun bad => bad.2 (he bad.1)
    simp only [invoke,if_pos fit,(grant _ _ _).mpr pay,h,if_pos good,if_neg complete]

theorem invoke_bound (lim : Vector) (e : Event) (bound a : Nat) (exactEnd : Bool)
    (child : Action V) (s t : State V Book) (xs : List Event)
    (ok : invoke lim e bound a exactEnd child s = .ok t xs) :
    s.pos + a ≤ t.pos ∧ t.pos ≤ bound ∧ bound ≤ s.cap ∧ t.cap = s.cap ∧
      (exactEnd = true → t.pos = bound) := by
  obtain ⟨fit,_,u,_,_,good,he,rfl,_⟩ := (granted _ _ _ _ _ _ _ _ _).mp ok
  exact ⟨good.1,good.2.1,fit.2.1,rfl,he⟩

structure Frame where
  prior : Nat
  inc : Nat
  unit : Nat
  len : Nat
  limit : Nat
  reserve : Nat

def endpoint (f : Frame) (s : State V Book) :=
  Regions.receive s.pos f.prior f.inc f.unit f.len f.limit s.cap f.reserve

def frame (lim : Vector) (f : Frame) (child : Action V) : Action V := fun s =>
  match endpoint f s with
  | none => .fail (.invalidBoundary s.pos) s.book []
  | some bound => invoke lim (.boundary s.pos) bound 0 true child s

theorem exact_frame (lim : Vector) (f : Frame) (child : Action V)
    (s t : State V Book) (xs : List Event) (hu : 0 < f.unit)
    (ok : frame lim f child s = .ok t xs) :
    s.pos ≤ t.pos ∧ t.pos + f.reserve ≤ s.cap ∧ t.cap = s.cap ∧
    t.pos = s.pos - f.inc + f.len * f.unit ∧
    ∃ u ys, child (narrow s (.boundary s.pos) t.pos) = .ok u ys ∧
      u.pos = t.pos ∧ u.cap = t.pos ∧ t.book = u.book ∧ xs = .boundary s.pos :: ys := by
  cases e : endpoint f s with
  | none => simp [frame,e] at ok
  | some bound =>
    simp only [frame,e] at ok
    obtain ⟨_,_,u,ys,h,g,he,rfl,hx⟩ := (granted _ _ _ _ _ _ _ _ _).mp ok
    have endEq := he rfl
    subst bound
    unfold endpoint at e
    obtain ⟨_,_,_,lo,hi,eq⟩ := (Regions.receive_exact _ _ _ _ _ _ _ _ _ hu).mp e
    exact ⟨lo,hi,rfl,eq,u,ys,h,rfl,g.2.2,rfl,hx⟩

def counted (lim : Vector) (suffix minimum : Nat) (item : Nat → Action V) :
    Nat → Nat → Action V
  | 0, _, s =>
    if s.pos ≤ s.cap ∧ suffix ≤ s.cap-s.pos then .ok s []
    else .fail (.short s.pos) s.book []
  | n+1, i, s =>
    match Counted.ceiling s.pos s.cap suffix n minimum with
    | none => .fail (.short s.pos) s.book []
    | some bound =>
      Sequences.bind (invoke lim (.instanceAt i s.pos) bound minimum false (item i) s)
        (counted lim suffix minimum item n (i+1))

theorem reads (lim : Vector) (suffix a : Nat) (item : Nat → Action V) (n i : Nat)
    (s t : State V Book) (xs : List Event)
    (ok : counted lim suffix a item n i s = .ok t xs) :
    t.cap = s.cap ∧ ∃ widths, Counted.walk s.cap suffix a s.pos n widths = some t.pos := by
  induction n generalizing i s xs with
  | zero =>
    rw [counted] at ok
    split at ok
    · rename_i fit
      obtain ⟨rfl,_⟩ := Result.ok.inj ok
      exact ⟨rfl,[],by simp [Counted.walk,fit]⟩
    · contradiction
  | succ n ih =>
    rw [counted] at ok
    split at ok
    · contradiction
    · rename_i q eq
      obtain ⟨u,ys,zs,first,rest,_⟩ := (bind_ok_iff _ _ _ _).mp ok
      obtain ⟨lo,hi,_,cap,_⟩ := invoke_bound _ _ _ _ _ _ _ _ _ first
      obtain ⟨hc,ws,walk⟩ := ih (i+1) u zs rest
      refine ⟨hc.trans cap,(u.pos-s.pos) :: ws,?_⟩
      have width : a ≤ u.pos-s.pos ∧ u.pos-s.pos ≤ q-s.pos := by omega
      rw [cap] at walk
      simp only [Counted.walk,eq,Option.bind_some,if_pos width]
      rw [show s.pos+(u.pos-s.pos) = u.pos by omega]
      exact walk

theorem counted_bound (lim : Vector) (suffix a : Nat) (item : Nat → Action V)
    (n i : Nat) : Bounded (counted lim suffix a item n i) := by
  intro s t xs _ ok
  obtain ⟨cap,ws,h⟩ := reads _ _ _ _ _ _ _ _ _ ok
  obtain ⟨_,_,hi,eq⟩ := (Counted.walk_exact _ _ _ _ _ _ _).mp h
  exact ⟨by omega,by omega,cap⟩

theorem frame_bound (lim : Vector) (f : Frame) (child : Action V) :
    Bounded (frame lim f child) := by
  intro s t xs _ ok
  cases e : endpoint f s with
  | none => simp [frame,e] at ok
  | some q =>
    simp only [frame,e] at ok
    obtain ⟨lo,hi,cap,eq,_⟩ := invoke_bound _ _ _ _ _ _ _ _ _ ok
    exact ⟨by omega,by omega,eq⟩

end Dynamic
