import ChildLease
import DelegateRules
import CoveredHandoff

namespace PrivateCall
open Budget Reserve Delegate Metered DelegateRules

/- §§4.11, 7.3. Runtime use of the resolved error map. The external
   environment supplies a faithful isolated usage trace, never a new
   source of wire bytes. Validate release authority before settlement. -/
variable {V : Type}

def translate (c : Contract) : Reply V → Reply V
  | .error n i =>
    match Codebooks.findBy Prod.fst c.errorMap n with
    | some pair => .error pair.2 i
    | none => .wrongType
  | r => r

theorem mapped {cs : List Contract} {u : Use} {c : Contract}
    (h : resolve cs u = some c) (n m i j : Nat) :
    translate (V := V) c (.error n i) = .error m j ↔ (n,m) ∈ c.errorMap ∧ i = j := by
  have ok := ((DelegateRules.selected _ _ _).mp h).2
  simp only [safe,Bool.and_eq_true,List.all_eq_true,decide_eq_true_eq] at ok
  have nd := ok.1.1.1.2.2.2.2.2.2.1
  constructor
  · intro eq
    rw [translate] at eq
    split at eq
    · rename_i pair found
      obtain ⟨rfl,rfl⟩ := Reply.error.inj eq
      have ⟨mem,key⟩ := (Codebooks.search _ _ _ _ nd).mp found
      rw [← key]
      exact ⟨mem,rfl⟩
    · contradiction
  · rintro ⟨mem,rfl⟩
    rw [translate,(Codebooks.search Prod.fst c.errorMap n (n,m) nd).mpr ⟨mem,rfl⟩]

def inspect (c : Contract) (r : Record V) : Record V :=
  {ChildLease.sanitize r with reply := translate c r.reply}

def run (lim : Vector) (c : Contract) (b : Book) (p w : Nat)
    (invoke : Vector → Record V) : Delegate.Result V :=
  Delegate.call lim (cap c) b p w (fun _ _ v => response v (inspect c (invoke v))) ()

theorem returned (lim : Vector) (c : Contract) (b : Book) (p w : Nat)
    (invoke : Vector → Record V) (y : V) :
    (run lim c b p w invoke).verdict = .staged y ↔
      (∀ d, need b (request (cap c)) d ≤ lim d) ∧
      (∃ xs, (invoke (cap c)).evidence = some xs ∧ Spend.Path initial xs ∧
        ∀ d, Prefixes.required initial xs d ≤ cap c d) ∧
      (invoke (cap c)).reply = .success w y := by
  rw [run,Delegate.success_iff]
  apply and_congr_right
  intro _
  apply and_congr
  · change (∃ u, account (cap c) (ChildLease.checked (invoke (cap c)).evidence) =
        some u ∧ Certified (cap c) u) ↔ _
    cases h : (invoke (cap c)).evidence with
    | none => simp [ChildLease.checked,account]
    | some xs =>
      constructor
      · rintro ⟨u,ok,_⟩
        obtain ⟨valid,fit,_⟩ := (ChildLease.evidence _ _ _).mp ok
        exact ⟨xs,rfl,valid,fit⟩
      · rintro ⟨ys,e,valid,fit⟩
        obtain rfl := Option.some.inj e
        have good := (ChildLease.evidence (cap c) xs _).mpr ⟨valid,fit,rfl⟩
        exact ⟨_,good,cap_valid _ _ _ good⟩
  · change translate c (invoke (cap c)).reply = .success w y ↔ _
    cases (invoke (cap c)).reply with
    | wrongType => simp [translate]
    | success => simp [translate]
    | error => rw [translate]; split <;> simp

theorem once (lim : Vector) (c : Contract) (b : Book) (p w : Nat)
    (invoke : Vector → Record V) :
    let result := run lim c b p w invoke
    match scan lim b (request (cap c)) order with
    | some d => result = ⟨.exhausted d,b,.exactUsage,0⟩
    | none =>
      let r := invoke (cap c)
      let u := (account (cap c) (ChildLease.checked r.evidence)).getD (cap c)
      result.calls = 1 ∧ result.book = Prefixes.finish b (ChildLease.events p (cap c) u) ∧
        ∀ d, result.book.held d = b.held d := by
  dsimp only
  cases h : scan lim b (request (cap c)) order with
  | some d => exact Delegate.denied _ _ _ _ _ _ _ _ h
  | none =>
    have a := ChildLease.actual_report b p w (cap c) (invoke (cap c))
    have z := (settles b (cap c) (ChildLease.checked (invoke (cap c)).evidence)).2.1
    rw [run,Delegate.call,h]
    exact ⟨rfl,a.2.2.1,z⟩

/- A contracted measurement is an isolated action producing a
   typed continuation token for exactly this binding, operation and
   input. Its result is the only token passed to the producer. -/
variable {A T : Type}
structure Codec (A T : Type) (width : Nat) where
  measure : A → Vector → Record T
  produce : A → T → Vector → Record (Handoff.Private width)

inductive Stage (T : Type) (w : Nat) where
  | stopped (r : Delegate.Result T)
  | emitted (r : Delegate.Result T) (z : Delegate.Result (Handoff.Private w))

def both (lim : Vector) (c : Contract) (b : Book) (p w : Nat)
    (codec : Codec A T w) (input : A) : Stage T w :=
  let r := run lim c b p w (codec.measure input)
  match r.verdict with
  | .staged proof => .emitted r (run lim c r.book p w (codec.produce input proof))
  | _ => .stopped r

theorem no_retry (lim : Vector) (c : Contract) (b : Book) (p w : Nat)
    (codec : Codec A T w) (input : A)
    (bad : ∀ token, (run lim c b p w (codec.measure input)).verdict ≠ .staged token) :
    both lim c b p w codec input = .stopped (run lim c b p w (codec.measure input)) := by
  unfold both
  dsimp only
  split
  · rename_i token good
    exact False.elim (bad token good)
  · rfl

theorem reuse (lim : Vector) (c : Contract) (b : Book) (p w : Nat)
    (codec : Codec A T w) (input : A) (r : Delegate.Result T)
    (z : Delegate.Result (Handoff.Private w)) :
    both lim c b p w codec input = .emitted r z ↔
      run lim c b p w (codec.measure input) = r ∧
      ∃ token, r.verdict = .staged token ∧ run lim c r.book p w (codec.produce input token) = z := by
  constructor
  · intro ok
    unfold both at ok
    dsimp only at ok
    split at ok
    · rename_i token good
      obtain ⟨rfl,rfl⟩ := Stage.emitted.inj ok
      exact ⟨rfl,token,good,rfl⟩
    · contradiction
  · rintro ⟨rfl,token,good,rfl⟩
    simp only [both,good]

end PrivateCall
