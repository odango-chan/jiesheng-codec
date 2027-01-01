import Reject

namespace TreeFaults
open Denotation Structure Dynamic Budget Sequences Reject

/- Independent failure clauses at the restricted constructor
   boundary. The enclosing ledger already includes node entry work.
   A region deriving no legal endpoint still attempts its C3 fee.
   A count stops at its first impossible allocation, denied instance,
   failed child or malformed child return. -/
variable {V : Type}

def Instant (reason : Fault) : Bad V :=
  fun s d b xs => d = reason ∧ b = s.book ∧ xs = []

def invalid (lim : Vector) : Bad V := fun s d b xs =>
  let e := Event.boundary s.pos
  xs = [e] ∧
    ((∃ i, FirstDenied lim s.book (fee e) i ∧ d = .denied s.pos i ∧ b = s.book) ∨
     (∀ i, need s.book (fee e) i ≤ lim i) ∧
       d = .invalidBoundary s.pos ∧ b = commit s.book (fee e))

def zone (lim : Vector) (f : Dynamic.Frame) (good : Rel V) (bad : Bad V) :
    Bad V := fun s =>
  let q := s.pos-f.inc+f.len*f.unit
  if f.inc ≤ f.prior ∧ f.prior ≤ s.pos ∧ f.len ≤ f.limit ∧
      s.pos ≤ q ∧ q+f.reserve ≤ s.cap then
    atCall lim (.boundary s.pos) q 0 true good bad s
  else invalid lim s

theorem boundary (lim : Vector) (f : Dynamic.Frame) (op : Action V)
    (good : Rel V) (bad : Bad V) (hu : 0 < f.unit)
    (yes : Implements op good) (no : Rejects op bad) :
    Rejects (frame lim f op) (zone lim f good bad) := by
  intro s d b xs
  rw [frame_split]
  cases eq : endpoint f s with
  | some q =>
    obtain ⟨i,j,k,l,h,e⟩ := (Regions.receive_exact _ _ _ _ _ _ _ _ _ hu).mp eq
    subst q
    simp only [zone,if_pos (And.intro i (And.intro j (And.intro k (And.intro l h))))]
    exact call _ _ _ _ _ _ _ _ yes no s d b xs
  | none =>
    have impossible : ¬ (f.inc ≤ f.prior ∧ f.prior ≤ s.pos ∧ f.len ≤ f.limit ∧
        s.pos ≤ s.pos-f.inc+f.len*f.unit ∧ s.pos-f.inc+f.len*f.unit+f.reserve ≤ s.cap) := by
      rintro ⟨i,j,k,l,h⟩
      have ok : endpoint f s = some (s.pos-f.inc+f.len*f.unit) :=
        (Regions.receive_exact _ _ _ _ _ _ _ _ _ hu).mpr ⟨i,j,k,l,h,rfl⟩
      rw [eq] at ok
      contradiction
    simp only [zone,if_neg impossible,invalid,← denied,← grant,failedDerivation]
    cases scan lim s.book (fee (.boundary s.pos)) order <;>
      simp [eq_comm,and_assoc,and_left_comm,and_comm]

def many (lim : Vector) (suffix a : Nat) (good : Rel V) (bad : Bad V) :
    Nat → Nat → Bad V
  | 0,_,s => fun d b xs => s.cap < s.pos+suffix ∧ Instant (.short s.pos) s d b xs
  | n+1,i,s =>
    let q := s.cap-suffix-n*a
    let e := Event.instanceAt i s.pos
    if s.pos+n*a+suffix ≤ s.cap then
      thenBad (admittedCall lim e q a false good)
        (atCall lim e q a false good bad) (many lim suffix a good bad n (i+1)) s
    else Instant (.short s.pos) s

theorem iteration (lim : Vector) (suffix a : Nat) (op : Action V)
    (good : Rel V) (bad : Bad V) (yes : Implements op good) (no : Rejects op bad)
    (n i : Nat) :
    Rejects (counted lim suffix a (fun _ => op) n i) (many lim suffix a good bad n i) := by
  induction n generalizing i with
  | zero =>
    intro s d b xs
    by_cases ok : s.pos ≤ s.cap ∧ suffix ≤ s.cap-s.pos
    · have fit : ¬ s.cap < s.pos+suffix := by omega
      simp [counted,ok,many,fit]
    · have short : s.cap < s.pos+suffix := by omega
      rw [counted,if_neg ok]
      simp [many,short,Instant,eq_comm]
  | succ n ih =>
    intro s d b xs
    rw [counted,many]
    by_cases ok : s.pos+n*a+suffix ≤ s.cap
    · have cut := (Counted.ceiling_exact s.pos s.cap suffix n a
        (s.cap-suffix-n*a)).mpr (by omega)
      simp only [cut,if_pos ok]
      exact Reject.next _ _ _ _ _ (accepted _ _ _ _ _ _ _ yes)
        (call _ _ _ _ _ _ _ _ yes no) (ih (i+1)) s d b xs
    · have cut : Counted.ceiling s.pos s.cap suffix n a = none := by
        cases h : Counted.ceiling s.pos s.cap suffix n a with
        | none => rfl
        | some q =>
          have eq := (Counted.ceiling_exact _ _ _ _ _ _).mp h
          omega
      simp [cut,ok,Instant,eq_comm]

structure Errors (V : Type) where
  localFault : Nat → Bad V
  externalFault : Nat → Bad V

def covers (err : Errors V) : Node V → Prop
  | .primary i leaf _ => Rejects leaf.eval (err.localFault i)
  | .external i leaf _ => Rejects leaf.eval (err.externalFault i)
  | .pair _ a b | .choose _ _ a b => covers err a ∧ covers err b
  | .many _ _ _ _ a | .region _ _ a => covers err a

def failure (env : Interfaces V) (err : Errors V) (lim : Vector) : Node V → Bad V
  | .primary i _ _ => err.localFault i
  | .external i _ _ => err.externalFault i
  | .pair _ a b => thenBad (spec env lim a) (failure env err lim a) (failure env err lim b)
  | .region _ f a => zone lim f (spec env lim a) (failure env err lim a)
  | .choose i test a b => fun s =>
    match test s.staged with
    | none => Instant (.invalidCondition i s.pos) s
    | some true => failure env err lim a s
    | some false => failure env err lim b s
  | .many _ suffix a amount body => fun s =>
    many lim suffix a (spec env lim body) (failure env err lim body) (amount s.staged) 0 s

theorem single (op : Action V) (s : State V Book) : run [op] s = op s := by
  cases h : op s <;> simp [run,h,Sequences.bind,prepend]

theorem lift (env : Interfaces V) (err : Errors V) (lim : Vector) (p : Node V)
    (yes : Linked env p) (no : covers err p) :
    Rejects (eval lim p) (failure env err lim p) := by
  induction p with
  | primary | external => exact no
  | pair i a b ha hb =>
    intro s d u xs
    rw [eval,run,failure]
    have eq : run [eval lim b] = eval lim b := funext (single _)
    rw [eq]
    exact Reject.next _ _ _ _ _ (Denotation.lift _ _ _ yes.1)
      (ha yes.1 no.1) (hb yes.2 no.2) s d u xs
  | region i f a ih =>
    exact boundary lim f _ _ _ yes.1 (Denotation.lift _ _ _ yes.2) (ih yes.2 no)
  | choose i test a b ha hb =>
    intro s d u xs
    cases h : test s.staged with
    | none => simp [eval,h,failure,Instant,eq_comm]
    | some x =>
      cases x with
      | true => simpa only [eval,h,failure] using ha yes.1 no.1 s d u xs
      | false => simpa only [eval,h,failure] using hb yes.2 no.2 s d u xs
  | many i suffix a amount body ih =>
    intro s d u xs
    rw [eval,failure]
    exact iteration lim suffix a (eval lim body) (spec env lim body)
      (failure env err lim body) (Denotation.lift env lim body yes) (ih yes no)
      (amount s.staged) 0 s d u xs

def tail : Bad V := fun s d b xs =>
  ¬ (s.pos = s.cap ∧ s.pos % 8 = 0) ∧ Instant (.trailing s.pos) s d b xs

theorem gate : Rejects (V := V) (Transaction.gate Fault.trailing) tail := by
  intro s d b xs
  by_cases valid : s.pos = s.cap ∧ s.pos % 8 = 0
  · rw [Transaction.gate,if_pos valid]
    simp only [tail,reduceCtorEq,false_iff]
    rintro ⟨nv,_⟩
    exact nv valid
  · rw [Transaction.gate,if_neg valid]
    simp only [Result.fail.injEq,tail,Instant]
    constructor
    · rintro ⟨hd,hb,hxs⟩
      exact ⟨valid,hd.symm,hb.symm,hxs.symm⟩
    · rintro ⟨_,hd,hb,hxs⟩
      exact ⟨hd.symm,hb.symm,hxs.symm⟩

theorem root (env : Interfaces V) (err : Errors V) (lim : Vector) (p : Node V)
    (yes : Linked env p) (no : covers err p) (s : State V Book) (d : Fault)
    (b : Book) (xs : List Event) :
    run (Transaction.plan [eval lim p] Fault.trailing) s = .fail d b xs ↔
      failure env err lim p s d b xs ∨
      ∃ u, spec env lim p s u xs ∧ (u.pos ≠ u.cap ∨ u.pos % 8 ≠ 0) ∧
        d = .trailing u.pos ∧ b = u.book := by
  change Sequences.bind (eval lim p s) (run [Transaction.gate Fault.trailing]) = .fail d b xs ↔ _
  rw [show run [Transaction.gate (V := V) (E := Event) Fault.trailing] =
      Transaction.gate Fault.trailing from funext (single _)]
  have h := Reject.next _ _ _ _ _ (Denotation.lift _ _ _ yes)
    (lift env err lim p yes no) gate s d b xs
  rw [h]
  unfold thenBad tail Instant
  constructor
  · rintro (bad|⟨t,ys,zs,good,⟨errEnd,hd,hb,rfl⟩,rfl⟩)
    · exact Or.inl bad
    · exact Or.inr ⟨t,by simpa using good,by omega,hd,hb⟩
  · rintro (bad|⟨t,good,errEnd,hd,hb⟩)
    · exact Or.inl bad
    · exact Or.inr ⟨t,xs,[],good,⟨by omega,hd,hb,rfl⟩,by simp⟩

end TreeFaults
