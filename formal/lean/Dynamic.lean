import Counted
import Transaction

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
  | primary (site ceiling : Nat)

inductive Fault where
  | denied (atBit : Nat) (d : Dim)
  | invalidBoundary (atBit : Nat)
  | invalidCondition (site atBit : Nat)
  | overflow (atBit : Nat)
  | short (atBit : Nat)
  | trailing (atBit : Nat)
  | invariant (atBit : Nat)
  | child (atBit code : Nat)

abbrev Action (V : Type) := Step V Book Fault Event

def fee : Event → Demand
  | .boundary _ => ⟨fun d => if d = .steps then 1 else 0,zero⟩
  | .instanceAt _ _ => ⟨fun d => if d = .instances then 1 else 0,zero⟩
  | .primary _ _ | .localEvent _ => ⟨zero,zero⟩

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

def failedDerivation (lim : Vector) (s : State V Book) : Result V Book Fault Event :=
  match Budget.scan lim s.book (fee (.boundary s.pos)) order with
  | some d => .fail (.denied s.pos d) s.book [.boundary s.pos]
  | none => .fail (.invalidBoundary s.pos) (commit s.book (fee (.boundary s.pos)))
      [.boundary s.pos]

/- A C3 boundary is a paid derivation even when its endpoint is
   invalid. Inspection uses the old book, exactly one debit is
   committed. The check in invoke is the same pure budget test. -/
def frame (lim : Vector) (f : Frame) (child : Action V) : Action V := fun s =>
  match Budget.scan lim s.book (fee (.boundary s.pos)) order with
  | some d => .fail (.denied s.pos d) s.book [.boundary s.pos]
  | none =>
    match endpoint f s with
    | none => .fail (.invalidBoundary s.pos) (commit s.book (fee (.boundary s.pos)))
        [.boundary s.pos]
    | some bound => invoke lim (.boundary s.pos) bound 0 true child s

theorem precharge (lim : Vector) (f : Frame) (child : Action V) (s : State V Book) (d : Dim)
    (denied : Budget.scan lim s.book (fee (.boundary s.pos)) order = some d) :
    frame lim f child s = .fail (.denied s.pos d) s.book [.boundary s.pos] := by
  rw [frame,denied]

theorem frame_split (lim : Vector) (f : Frame) (child : Action V) (s : State V Book) :
    frame lim f child s =
      match endpoint f s with
      | none => failedDerivation lim s
      | some bound => invoke lim (.boundary s.pos) bound 0 true child s := by
  cases h : endpoint f s with
  | none =>
    cases pay : Budget.scan lim s.book (fee (.boundary s.pos)) order <;>
      simp only [frame,h,failedDerivation,pay]
  | some q =>
    have pos : 0 < f.unit := by
      apply Classical.byContradiction
      intro bad
      have zero : f.unit = 0 := by omega
      simp [endpoint,Regions.receive,Frames.decodeEnd,zero] at h
    have eq := (Regions.receive_exact _ _ _ _ _ _ _ _ _ pos).mp h
    have fit : s.pos ≤ q ∧ q ≤ s.cap ∧ 0 ≤ q - s.pos := by omega
    cases pay : Budget.scan lim s.book (fee (.boundary s.pos)) order with
    | none => simp only [frame,pay,h]
    | some d => simp only [frame,pay,invoke,if_pos fit]

theorem never_ok (lim : Vector) (s t : State V Book) (xs : List Event) :
    failedDerivation lim s ≠ .ok t xs := by
  unfold failedDerivation
  split <;> simp

theorem paid_invalid (lim : Vector) (f : Frame) (child : Action V) (s : State V Book)
    (paid : ∀ d, need s.book (fee (.boundary s.pos)) d ≤ lim d) (bad : endpoint f s = none) :
    frame lim f child s = .fail (.invalidBoundary s.pos) (commit s.book (fee (.boundary s.pos)))
      [.boundary s.pos] := by
  simp only [frame,(grant _ _ _).mpr paid,bad]

theorem exact_frame (lim : Vector) (f : Frame) (child : Action V)
    (s t : State V Book) (xs : List Event) (hu : 0 < f.unit)
    (ok : frame lim f child s = .ok t xs) :
    s.pos ≤ t.pos ∧ t.pos + f.reserve ≤ s.cap ∧ t.cap = s.cap ∧
    t.pos = s.pos - f.inc + f.len * f.unit ∧
    ∃ u ys, child (narrow s (.boundary s.pos) t.pos) = .ok u ys ∧
      u.pos = t.pos ∧ u.cap = t.pos ∧ t.book = u.book ∧ xs = .boundary s.pos :: ys := by
  cases e : endpoint f s with
  | none => simp [frame_split,e,never_ok] at ok
  | some bound =>
    simp only [frame_split,e] at ok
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
  | none => simp [frame_split,e,never_ok] at ok
  | some q =>
    simp only [frame_split,e] at ok
    obtain ⟨lo,hi,cap,eq,_⟩ := invoke_bound _ _ _ _ _ _ _ _ _ ok
    exact ⟨by omega,by omega,eq⟩

/- Transactional evidence includes rejected attempts, child failures and
   failures after a successful child returned at the wrong endpoint. -/
theorem invoke_sound (lim : Vector) (e : Event) (q a : Nat) (exactEnd : Bool)
    (child : Action V) (hc : Transaction.Sound child) :
    Transaction.Sound (invoke lim e q a exactEnd child) := by
  constructor
  · intro s t xs _ ok
    obtain ⟨lo,hi,cap,eq,_⟩ := invoke_bound _ _ _ _ _ _ _ _ _ ok
    exact ⟨by omega,by omega,eq⟩
  · intro s
    have paid : Transaction.Keeps s.book (narrow s e q).book := by
      intro d
      cases h : peak d <;> simp [narrow,commit,h,Nat.le_max_left]
    have debit := Transaction.chain paid (hc.2 (narrow s e q))
    unfold invoke
    split
    · cases bill : Budget.scan lim s.book (fee e) order with
      | some => exact Transaction.stable _
      | none =>
        cases h : child (narrow s e q) with
        | fail => rw [h] at debit; exact debit
        | ok =>
          rw [h] at debit
          simp only
          split
          · split <;> exact debit
          · exact debit
    · exact Transaction.stable _

theorem frame_sound (lim : Vector) (f : Frame) (child : Action V)
    (hc : Transaction.Sound child) :
    Transaction.Sound (frame lim f child) := by
  refine ⟨frame_bound _ _ _,?_⟩
  intro s
  rw [frame_split]
  cases endpoint f s with
  | none =>
    simp only [failedDerivation]
    split
    · exact Transaction.stable _
    · intro d
      cases h : peak d <;> simp [Transaction.spent,commit,h,Nat.le_max_left]
  | some q => exact (invoke_sound lim (.boundary s.pos) q 0 true child hc).2 s

theorem counted_sound (lim : Vector) (suffix a : Nat) (item : Nat → Action V)
    (hc : ∀ i, Transaction.Sound (item i)) (n i : Nat) :
    Transaction.Sound (counted lim suffix a item n i) := by
  refine ⟨counted_bound _ _ _ _ _ _,?_⟩
  intro s
  induction n generalizing i s with
  | zero =>
    rw [counted]
    split <;> exact Transaction.stable _
  | succ n ih =>
    rw [counted]
    cases Counted.ceiling s.pos s.cap suffix n a with
    | none => exact Transaction.stable _
    | some q =>
      have keep := (invoke_sound lim (.instanceAt i s.pos) q a false (item i) (hc i)).2 s
      simp only
      cases h : invoke lim (.instanceAt i s.pos) q a false (item i) s with
      | fail => rw [h] at keep; exact keep
      | ok u xs =>
        rw [h] at keep
        apply Transaction.chain (b := u.book) keep
        have rest := ih (i+1) u
        simp only [Sequences.bind]
        cases t : counted lim suffix a item n (i+1) u <;> rw [t] at rest <;> exact rest

/- A nested item may itself contain repetitions. Each direct occurrence
   still costs at least one, even if it contributes no bits or is skipped. -/
theorem instance_debits (lim : Vector) (suffix a : Nat) (item : Nat → Action V)
    (hc : ∀ i, Transaction.Sound (item i)) (n i : Nat)
    (s t : State V Book) (xs : List Event)
    (ok : counted lim suffix a item n i s = .ok t xs) :
    s.book.current .instances + n ≤ t.book.current .instances := by
  induction n generalizing i s xs with
  | zero =>
    rw [counted] at ok
    split at ok
    · obtain ⟨rfl,_⟩ := Result.ok.inj ok
      exact Nat.le_refl _
    · contradiction
  | succ n ih =>
    rw [counted] at ok
    split at ok
    · contradiction
    · rename_i q eq
      obtain ⟨u,ys,zs,first,rest,_⟩ := (bind_ok_iff _ _ _ _).mp ok
      obtain ⟨_,_,v,_,call,_,_,rfl,_⟩ := (granted _ _ _ _ _ _ _ _ _).mp first
      have entry := ((hc i).2 (narrow s (.instanceAt i s.pos) q) .instances).1 rfl
      rw [call] at entry
      change s.book.current .instances + 1 ≤ v.book.current .instances at entry
      have tail := ih (i+1) _ zs rest
      change v.book.current .instances + n ≤ t.book.current .instances at tail
      omega

/- Connect a counted region to the independently checked length and
   count equations on the very widths returned by actual invocations.
   Re-emitting the same widths is conditional, not a codec round trip. -/
theorem framed_count (lim : Vector) (f : Frame) (dom : Counted.Domain)
    (a n : Nat) (item : Nat → Action V)
    (hc : ∀ i, Transaction.Sound (item i)) (s t : State V Book) (xs : List Event)
    (hu : 0 < f.unit) (hn : Counted.allowed dom n = true)
    (ok : frame lim f (counted lim 0 a item n 0) s = .ok t xs) :
    s.book.current .steps + 1 ≤ t.book.current .steps ∧
    s.book.current .instances + n ≤ t.book.current .instances ∧
    t.pos + f.reserve ≤ s.cap ∧ t.cap = s.cap ∧
    ∃ ws, ws.length = n ∧ (∀ w ∈ ws, a ≤ w) ∧ t.pos = s.pos + ws.sum ∧
      Regions.send s.pos f.prior f.inc f.unit f.limit s.cap f.reserve ws (some f.len) =
        some f.len ∧ Counted.outgoing dom true (some ws) (some n) = some n := by
  cases ep : endpoint f s with
  | none => simp [frame_split,ep,never_ok] at ok
  | some q =>
    simp only [frame_split,ep] at ok
    obtain ⟨_,_,u,ys,call,_,he,rfl,_⟩ := (granted _ _ _ _ _ _ _ _ _).mp ok
    have fin := he rfl
    have steps := ((counted_sound lim 0 a item hc n 0).2
      (narrow s (.boundary s.pos) q) .steps).1 rfl
    rw [call] at steps
    have occ := instance_debits _ _ _ _ hc _ _ _ _ _ call
    obtain ⟨_,ws,trace⟩ := reads _ _ _ _ _ _ _ _ _ call
    obtain ⟨len,lower,_,pos⟩ := (Counted.walk_exact _ _ _ _ _ _ _).mp trace
    change u.pos = s.pos + ws.sum at pos
    unfold endpoint at ep
    obtain ⟨hi,hp,hl,_,bound,eq⟩ := (Regions.receive_exact _ _ _ _ _ _ _ _ _ hu).mp ep
    refine ⟨steps,occ,show u.pos + f.reserve ≤ s.cap by omega,rfl,ws,len,lower,pos,?_,?_⟩
    · apply (Regions.send_exact _ _ _ _ _ _ _ _ _ _ hu).mpr
      exact ⟨hi,hp,hl,by omega,by omega,Or.inr rfl⟩
    · exact (Counted.selected_count _ _ _ _).mpr ⟨len,hn,Or.inr rfl⟩

theorem failed_child (lim : Vector) (e : Event) (q a : Nat) (exactEnd : Bool)
    (child : Action V) (hc : Transaction.Sound child) (s : State V Book)
    (d : Fault) (b : Book) (xs : List Event)
    (fit : s.pos ≤ q ∧ q ≤ s.cap ∧ a ≤ q - s.pos)
    (paid : Budget.scan lim s.book (fee e) order = none)
    (bad : child (narrow s e q) = .fail d b xs) :
    invoke lim e q a exactEnd child s = .fail d b (e :: xs) ∧
    Transaction.Keeps (commit s.book (fee e)) b ∧
    unwind s (invoke lim e q a exactEnd child s) = {s with book := b} := by
  have keep := hc.2 (narrow s e q)
  rw [bad] at keep
  have eq : invoke lim e q a exactEnd child s = .fail d b (e :: xs) := by
    simp only [invoke,if_pos fit,paid,bad]
  exact ⟨eq,keep,by rw [eq]; rfl⟩

/- Calls records actual framed child runs and their exact states.
   It does not run the C6 controller or use its ceiling/scan decisions.
   A feasible width tuple alone never establishes execution. -/
def Calls (lim : Vector) (suffix a : Nat) (item : Nat → Action V) :
    List Nat → Nat → State V Book → State V Book → List Event → Prop
  | [], _, s, t, xs => s = t ∧ xs = []
  | w :: ws, i, s, t, xs =>
    ∃ (q : Nat) (u : State V Book) (ys zs : List Event),
      q + ws.length*a + suffix = s.cap ∧
      (∀ d, need s.book (fee (.instanceAt i s.pos)) d ≤ lim d) ∧
      item i (narrow s (.instanceAt i s.pos) q) = .ok u ys ∧
      u.pos = s.pos+w ∧ u.cap = q ∧
      Calls lim suffix a item ws (i+1) {u with cap := s.cap} t zs ∧
      xs = (.instanceAt i s.pos :: ys) ++ zs

theorem paid_path (lim : Vector) (suffix a : Nat) (item : Nat → Action V) (n i : Nat)
    (s t : State V Book) (xs : List Event) :
    counted lim suffix a item n i s = .ok t xs ↔
      ∃ ws : List Nat, ws.length = n ∧ (∀ w ∈ ws, a ≤ w) ∧ s.pos + ws.sum + suffix ≤ s.cap ∧
        Calls lim suffix a item ws i s t xs := by
  induction n generalizing i s xs with
  | zero =>
    constructor
    · intro h
      rw [counted] at h
      split at h
      · rename_i fit
        have bound : s.pos + 0 + suffix ≤ s.cap := by omega
        obtain ⟨rfl,rfl⟩ := Result.ok.inj h
        exact ⟨[],rfl,by simp,bound,by simp [Calls]⟩
      · contradiction
    · rintro ⟨ws,h,_,fit,calls⟩
      have hx : ws = [] := by simpa using h
      subst ws
      rw [Calls] at calls
      obtain ⟨rfl,rfl⟩ := calls
      simp only [List.sum_nil] at fit
      rw [counted,if_pos (by omega)]
  | succ n ih =>
    constructor
    · intro h
      rw [counted] at h
      split at h
      · contradiction
      · rename_i q eq
        have ceiling := (Counted.ceiling_exact _ _ _ _ _ _).mp eq
        obtain ⟨_,ys,zs,first,rest,rfl⟩ := (bind_ok_iff _ _ _ _).mp h
        obtain ⟨_,pay,u,us,child,⟨lo,_,cap⟩,_,rfl,rfl⟩ := (granted _ _ _ _ _ _ _ _ _).mp first
        obtain ⟨ws,len,lower,fit,calls⟩ := (ih (i+1) _ zs).mp rest
        change u.pos + ws.sum + suffix ≤ s.cap at fit
        refine ⟨(u.pos-s.pos) :: ws,by simp [len],List.forall_mem_cons.mpr ⟨by omega,lower⟩,
          by rw [List.sum_cons]; omega,?_⟩
        rw [Calls]
        exact ⟨q,u,us,zs,by rw [len]; exact ceiling.2,pay,child,by omega,cap,calls,rfl⟩
    · rintro ⟨ws,len,lower,fit,calls⟩
      cases ws with
      | nil => simp at len
      | cons w ws =>
        rw [List.length_cons] at len
        have hn := Nat.succ.inj len
        rw [List.sum_cons] at fit
        obtain ⟨lo,each⟩ := List.forall_mem_cons.mp lower
        have minSum := Counted.minimum_sum ws a each
        rw [Calls] at calls
        obtain ⟨q,u,ys,zs,ceiling,pay,child,pos,cap,rest,rfl⟩ := calls
        rw [hn] at minSum ceiling
        have eq := (Counted.ceiling_exact s.pos s.cap suffix n a q).mpr ⟨by omega,ceiling⟩
        rw [counted,eq]
        apply (bind_ok_iff _ _ _ _).mpr
        refine ⟨{u with cap := s.cap},.instanceAt i s.pos :: ys,zs,?_,?_,rfl⟩
        · apply (granted _ _ _ _ _ _ _ _ _).mpr
          exact ⟨by omega,pay,u,ys,child,⟨by omega,by omega,cap⟩,by simp,rfl,rfl⟩
        · apply (ih (i+1) _ zs).mpr
          exact ⟨ws,hn,each,show u.pos + ws.sum + suffix ≤ s.cap by omega,rest⟩

theorem call_endpoint (lim : Vector) (suffix a : Nat) (item : Nat → Action V)
    (ws : List Nat) (i : Nat) (s t : State V Book) (xs : List Event)
    (calls : Calls lim suffix a item ws i s t xs) :
    t.pos = s.pos + ws.sum ∧ t.cap = s.cap := by
  induction ws generalizing s i xs with
  | nil =>
    rw [Calls] at calls
    obtain ⟨rfl,_⟩ := calls
    exact ⟨rfl,rfl⟩
  | cons w ws ih =>
    rw [Calls] at calls
    obtain ⟨_,u,_,zs,_,_,_,pos,_,rest,_⟩ := calls
    obtain ⟨endPos,cap⟩ := ih (i+1) _ zs rest
    change t.pos = u.pos + ws.sum at endPos
    exact ⟨by rw [List.sum_cons,endPos,pos,Nat.add_assoc],cap⟩

theorem paid_frame_iff (lim : Vector) (f : Frame) (hu : 0 < f.unit)
    (a n : Nat) (item : Nat → Action V) (s t : State V Book) (xs : List Event) :
    frame lim f (counted lim 0 a item n 0) s = .ok t xs ↔
      (∀ d, need s.book (fee (.boundary s.pos)) d ≤ lim d) ∧
      ∃ (ws : List Nat) (u : State V Book) (ys : List Event),
        ws.length = n ∧ (∀ w ∈ ws, a ≤ w) ∧
        Regions.send s.pos f.prior f.inc f.unit f.limit s.cap f.reserve ws (some f.len) =
          some f.len ∧
        Calls lim 0 a item ws 0 (narrow s (.boundary s.pos) (s.pos+ws.sum)) u ys ∧
        t = {u with cap := s.cap} ∧ xs = .boundary s.pos :: ys := by
  constructor
  · intro ok
    cases e : endpoint f s with
    | none => simp [frame_split,e,never_ok] at ok
    | some q =>
      simp only [frame_split,e] at ok
      obtain ⟨_,pay,u,ys,call,_,he,ret,ev⟩ := (granted _ _ _ _ _ _ _ _ _).mp ok
      obtain ⟨ws,len,lo,_,calls⟩ := (paid_path _ _ _ _ _ _ _ _ _).mp call
      have fin := (call_endpoint _ _ _ _ _ _ _ _ _ calls).1
      change u.pos = s.pos + ws.sum at fin
      have eq : q = s.pos + ws.sum := (he rfl).symm.trans fin
      subst q
      unfold endpoint at e
      obtain ⟨hi,hp,hl,_,fit,measure⟩ := (Regions.receive_exact _ _ _ _ _ _ _ _ _ hu).mp e
      exact ⟨pay,ws,u,ys,len,lo,(Regions.send_exact _ _ _ _ _ _ _ _ _ _ hu).mpr
        ⟨hi,hp,hl,fit,by omega,Or.inr rfl⟩,calls,ret,ev⟩
  · rintro ⟨pay,ws,u,ys,len,lo,valid,calls,rfl,rfl⟩
    have ep : endpoint f s = some (s.pos+ws.sum) := (Regions.selected_handoff
      _ _ _ _ _ _ _ _ _ _ hu valid).2
    obtain ⟨_,_,_,fit,_,_⟩ := (Regions.send_exact _ _ _ _ _ _ _ _ _ _ hu).mp valid
    obtain ⟨pos,cap⟩ := call_endpoint _ _ _ _ _ _ _ _ _ calls
    change u.pos = s.pos + ws.sum at pos
    change u.cap = s.pos + ws.sum at cap
    rw [frame_split,ep]
    apply (granted _ _ _ _ _ _ _ _ _).mpr
    refine ⟨by omega,pay,u,ys,?_,⟨by omega,by omega,cap⟩,fun _ => pos,rfl,rfl⟩
    exact (paid_path _ _ _ _ _ _ _ _ _).mpr ⟨ws,len,lo,Nat.le_refl _,calls⟩

theorem invoke_abort (lim : Vector) (e : Event) (q a : Nat) (exactEnd : Bool)
    (child : Action V) (hc : Transaction.Sound child) (s : State V Book)
    (d : Fault) (b : Book) (xs : List Event)
    (bad : invoke lim e q a exactEnd child s = .fail d b xs) :
    Transaction.publish (invoke lim e q a exactEnd child s) = .error d ∧
    unwind s (invoke lim e q a exactEnd child s) = {s with book := b} ∧
    Transaction.Keeps s.book b := by
  have keep := (invoke_sound lim e q a exactEnd child hc).2 s
  rw [bad] at keep
  rw [bad]
  exact ⟨rfl,rfl,keep⟩

theorem frame_abort (lim : Vector) (f : Frame) (child : Action V)
    (hc : Transaction.Sound child) (s : State V Book)
    (d : Fault) (b : Book) (xs : List Event)
    (bad : frame lim f child s = .fail d b xs) :
    Transaction.publish (frame lim f child s) = .error d ∧
    unwind s (frame lim f child s) = {s with book := b} ∧
    Transaction.Keeps s.book b := by
  have keep := (frame_sound lim f child hc).2 s
  rw [bad] at keep
  rw [bad]
  exact ⟨rfl,rfl,keep⟩

theorem counted_abort (lim : Vector) (suffix a : Nat) (item : Nat → Action V)
    (hc : ∀ i, Transaction.Sound (item i)) (n i : Nat) (s : State V Book)
    (d : Fault) (b : Book) (xs : List Event)
    (bad : counted lim suffix a item n i s = .fail d b xs) :
    Transaction.publish (counted lim suffix a item n i s) = .error d ∧
    unwind s (counted lim suffix a item n i s) = {s with book := b} ∧
    Transaction.Keeps s.book b := by
  have keep := (counted_sound lim suffix a item hc n i).2 s
  rw [bad] at keep
  rw [bad]
  exact ⟨rfl,rfl,keep⟩

theorem frame_child_failure (lim : Vector) (f : Frame) (child : Action V)
    (s : State V Book) (d : Fault) (b : Book) (ys : List Event) (q : Nat)
    (ep : endpoint f s = some q)
    (paid : Budget.scan lim s.book (fee (.boundary s.pos)) order = none)
    (fit : s.pos ≤ q ∧ q ≤ s.cap ∧ 0 ≤ q - s.pos)
    (bad : child (narrow s (.boundary s.pos) q) = .fail d b ys) :
    frame lim f child s = .fail d b (.boundary s.pos :: ys) ∧
    unwind s (frame lim f child s) = {s with book := b} ∧
    Transaction.publish (frame lim f child s) = .error d := by
  have eq : frame lim f child s = .fail d b (.boundary s.pos :: ys) := by
    simp only [frame,paid,ep,invoke,if_pos fit,bad]
  exact ⟨eq,by rw [eq]; rfl,by rw [eq]; rfl⟩

/- Two nested frames. A failed inner child keeps its fault and trace
   after both already-paid boundary events. Unwinding at the outer
   frame restores the original staged state and retains the exact
   failure book. -/
theorem nested_frame_failure (lim : Vector) (f g : Frame) (child : Action V)
    (s : State V Book) (d : Fault) (b : Book) (ys : List Event)
    (qF qG : Nat)
    (epF : endpoint f s = some qF)
    (paidF : Budget.scan lim s.book (fee (.boundary s.pos)) order = none)
    (fitF : s.pos ≤ qF ∧ qF ≤ s.cap ∧ 0 ≤ qF - s.pos)
    (epG : endpoint g (narrow s (.boundary s.pos) qF) = some qG)
    (paidG : Budget.scan lim (narrow s (.boundary s.pos) qF).book
      (fee (.boundary s.pos)) order = none)
    (fitG : s.pos ≤ qG ∧ qG ≤ qF ∧ 0 ≤ qG - s.pos)
    (bad : child (narrow (narrow s (.boundary s.pos) qF)
      (.boundary s.pos) qG) = .fail d b ys) :
    frame lim f (frame lim g child) s =
      .fail d b (.boundary s.pos :: .boundary s.pos :: ys) ∧
    unwind s (frame lim f (frame lim g child) s) = {s with book := b} ∧
    Transaction.publish (frame lim f (frame lim g child) s) = .error d := by
  let s1 : State V Book := narrow s (.boundary s.pos) qF
  have innerFail : frame lim g child s1 =
      .fail d b (.boundary s.pos :: ys) := by
    have fitG' : s1.pos ≤ qG ∧ qG ≤ s1.cap ∧ 0 ≤ qG - s1.pos := by
      simpa [s1,narrow] using fitG
    have bad' : child (narrow s1 (.boundary s1.pos) qG) = .fail d b ys := by
      simpa [s1] using bad
    exact (frame_child_failure lim g child s1 d b ys qG epG paidG fitG' bad').1
  have outer := frame_child_failure lim f (frame lim g child) s d b
    (.boundary s.pos :: ys) qF epF paidF fitF (by simpa [s1] using innerFail)
  exact ⟨outer.1,outer.2.1,outer.2.2⟩

theorem frame_failure_cases (lim : Vector) (f : Frame) (child : Action V)
    (s : State V Book) (d : Fault) (b : Book) (xs : List Event)
    (bad : frame lim f child s = .fail d b xs) :
    (∃ dim, Budget.scan lim s.book (fee (.boundary s.pos)) order = some dim ∧
      d = .denied s.pos dim ∧ b = s.book ∧ xs = [.boundary s.pos]) ∨
    (Budget.scan lim s.book (fee (.boundary s.pos)) order = none ∧
      endpoint f s = none ∧ d = .invalidBoundary s.pos ∧
      b = commit s.book (fee (.boundary s.pos)) ∧ xs = [.boundary s.pos]) ∨
    (∃ q u ys, Budget.scan lim s.book (fee (.boundary s.pos)) order = none ∧
      endpoint f s = some q ∧ child (narrow s (.boundary s.pos) q) = .ok u ys ∧
      ¬ (s.pos ≤ u.pos ∧ u.pos ≤ q ∧ u.cap = q) ∧
      d = .invariant u.pos ∧ b = u.book ∧ xs = .boundary s.pos :: ys) ∨
    (∃ q u ys, Budget.scan lim s.book (fee (.boundary s.pos)) order = none ∧
      endpoint f s = some q ∧ child (narrow s (.boundary s.pos) q) = .ok u ys ∧
      (s.pos ≤ u.pos ∧ u.pos ≤ q ∧ u.cap = q) ∧ u.pos ≠ q ∧
      d = .trailing u.pos ∧ b = u.book ∧ xs = .boundary s.pos :: ys) ∨
    (∃ q d₀ b₀ ys, Budget.scan lim s.book (fee (.boundary s.pos)) order = none ∧
      endpoint f s = some q ∧
      child (narrow s (.boundary s.pos) q) = .fail d₀ b₀ ys ∧
      d = d₀ ∧ b = b₀ ∧ xs = .boundary s.pos :: ys) := by
  cases pay : Budget.scan lim s.book (fee (.boundary s.pos)) order with
  | some dim =>
    simp only [frame,pay] at bad
    obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
    left
    exact ⟨dim,rfl,rfl,rfl,rfl⟩
  | none =>
    cases ep : endpoint f s with
    | none =>
      simp only [frame,pay,ep] at bad
      obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
      right; left
      exact ⟨rfl,rfl,rfl,rfl,rfl⟩
    | some q =>
      have hu : 0 < f.unit := by
        apply Classical.byContradiction
        intro h
        have zero : f.unit = 0 := by omega
        simp [endpoint,Regions.receive,Frames.decodeEnd,zero] at ep
      have got := (Regions.receive_exact _ _ _ _ _ _ _ _ _ hu).mp ep
      have fit : s.pos ≤ q ∧ q ≤ s.cap ∧ 0 ≤ q - s.pos := by omega
      simp only [frame,pay,ep,invoke,if_pos fit] at bad
      cases call : child (narrow s (.boundary s.pos) q) with
      | fail d₀ b₀ ys =>
        simp only [call] at bad
        obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
        right; right; right; right
        exact ⟨q,d₀,b₀,ys,rfl,rfl,call,rfl,rfl,rfl⟩
      | ok u ys =>
        simp only [call] at bad
        by_cases good : s.pos ≤ u.pos ∧ u.pos ≤ q ∧ u.cap = q
        · have good' : s.pos + 0 ≤ u.pos ∧ u.pos ≤ q ∧ u.cap = q := by omega
          rw [if_pos good'] at bad
          by_cases endOk : u.pos = q
          · rw [if_neg (show ¬ (True ∧ u.pos ≠ q) by omega)] at bad
            simp at bad
          · rw [if_pos (show True ∧ u.pos ≠ q from ⟨trivial,endOk⟩)] at bad
            obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
            right; right; right; left
            exact ⟨q,u,ys,rfl,rfl,call,good,endOk,rfl,rfl,rfl⟩
        · have good' : ¬ (s.pos + 0 ≤ u.pos ∧ u.pos ≤ q ∧ u.cap = q) := by
            intro h
            exact good ⟨by omega,h.2.1,h.2.2⟩
          rw [if_neg good'] at bad
          obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
          right; right; left
          exact ⟨q,u,ys,rfl,rfl,call,good,rfl,rfl,rfl⟩

def wrap (lim : Vector) : List Frame → Action V → Action V
  | [], child => child
  | f :: fs, child => frame lim f (wrap lim fs child)

theorem wrap_sound (lim : Vector) (fs : List Frame) (child : Action V)
    (hc : Transaction.Sound child) : Transaction.Sound (wrap lim fs child) := by
  induction fs with
  | nil => exact hc
  | cons f fs ih => exact frame_sound lim f (wrap lim fs child) ih

theorem wrap_abort (lim : Vector) (fs : List Frame) (child : Action V)
    (hc : Transaction.Sound child) (s : State V Book)
    (d : Fault) (b : Book) (xs : List Event)
    (bad : wrap lim fs child s = .fail d b xs) :
    Transaction.publish (wrap lim fs child s) = .error d ∧
    unwind s (wrap lim fs child s) = {s with book := b} ∧
    Transaction.Keeps s.book b := by
  have keep := (wrap_sound lim fs child hc).2 s
  rw [bad] at keep
  rw [bad]
  exact ⟨rfl,rfl,keep⟩

/- Successive positive paid boundaries around one child. Every frame
   derives its endpoint from the cap and book left by its parent. -/
inductive FramePath (lim : Vector) : List Frame → State V Book →
    State V Book → Prop
  | nil (s : State V Book) : FramePath lim [] s s
  | cons {f fs s q t} :
      endpoint f s = some q →
      Budget.scan lim s.book (fee (.boundary s.pos)) order = none →
      s.pos ≤ q ∧ q ≤ s.cap →
      FramePath lim fs (narrow s (.boundary s.pos) q) t →
      FramePath lim (f :: fs) s t

theorem wrap_failure (lim : Vector) (fs : List Frame) (child : Action V)
    (s t : State V Book) (path : FramePath lim fs s t)
    (d : Fault) (b : Book) (ys : List Event)
    (bad : child t = .fail d b ys) :
    wrap lim fs child s =
      .fail d b (List.replicate fs.length (.boundary s.pos) ++ ys) ∧
    unwind s (wrap lim fs child s) = {s with book := b} ∧
    Transaction.publish (wrap lim fs child s) = .error d := by
  revert bad
  induction path with
  | nil =>
    intro bad
    simp [wrap,bad,unwind,Transaction.publish]
  | @cons f fs p q t ep paid fit tail ih =>
    intro bad
    let p1 : State V Book := narrow p (.boundary p.pos) q
    have tailBad : wrap lim fs child p1 =
        .fail d b (List.replicate fs.length (.boundary p.pos) ++ ys) := by
      simpa [p1] using (ih bad).1
    have outer := frame_child_failure lim f (wrap lim fs child) p d b
      (List.replicate fs.length (.boundary p.pos) ++ ys) q ep paid
      ⟨fit.1,fit.2,Nat.zero_le _⟩ (by simpa [p1] using tailBad)
    refine ⟨?_,outer.2.1,outer.2.2⟩
    change frame lim f (wrap lim fs child) p = _
    rw [outer.1]
    simp [List.replicate_succ]

theorem wrap_control :
    let lim : Vector := fun _ => 2
    let s : State Unit Book := ⟨8,64,(),initial⟩
    let f : Frame := ⟨0,0,1,16,16,0⟩
    let g : Frame := ⟨0,0,1,8,8,0⟩
    let t := narrow (narrow s (.boundary 8) 24) (.boundary 8) 16
    let child : Action Unit := fun u =>
      .fail (.invariant u.pos) u.book [.localEvent 1]
    ∃ _ : FramePath lim [f,g] s t,
      wrap lim [f,g] child s =
        .fail (.invariant 8) t.book
          (List.replicate 2 (.boundary 8) ++ [.localEvent 1]) := by
  let lim : Vector := fun _ => 2
  let s : State Unit Book := ⟨8,64,(),initial⟩
  let f : Frame := ⟨0,0,1,16,16,0⟩
  let g : Frame := ⟨0,0,1,8,8,0⟩
  let t := narrow (narrow s (.boundary 8) 24) (.boundary 8) 16
  let child : Action Unit := fun u =>
    .fail (.invariant u.pos) u.book [.localEvent 1]
  have epF : endpoint f s = some 24 := by decide
  have paidF : Budget.scan lim s.book (fee (.boundary s.pos)) order = none := by decide
  have fitF : s.pos ≤ 24 ∧ 24 ≤ s.cap := by decide
  have epG : endpoint g (narrow s (.boundary s.pos) 24) = some 16 := by decide
  have paidG : Budget.scan lim (narrow s (.boundary s.pos) 24).book
      (fee (.boundary s.pos)) order = none := by decide
  have fitG : (narrow s (.boundary s.pos) 24).pos ≤ 16 ∧
      16 ≤ (narrow s (.boundary s.pos) 24).cap := by decide
  have path : FramePath lim [f,g] s t :=
    .cons epF paidF fitF (.cons epG paidG fitG (.nil _))
  have h := (wrap_failure lim [f,g] child s t path
    (.invariant t.pos) t.book [.localEvent 1] rfl).1
  refine ⟨path,?_⟩
  simpa [t,child,List.replicate_succ] using h

end Dynamic
