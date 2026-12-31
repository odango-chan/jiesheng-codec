import SizedCopy
import FieldGate

namespace StringGate
open SizeUnits Access BitSlice

/- §§4.2.1, 4.10 and Type System SIZE. Bounds come from accepted
   declaration and use rules. Missing SIZE selects the full domain.
   A rejected signed bound never enters the Nat conversion. -/
abbrev Rule := Option Types.BoundRule

def endpoints : Rule → Int × Int
  | none => (0,2^64-1)
  | some r => Types.limits 0 (2^64-1) r

def interval (u : Derivation.UnitOf) (r : Rule) : Bounds :=
  ⟨u,(endpoints r).1.toNat,(endpoints r).2.toNat⟩

def Contains (r : Rule) (n : Nat) :=
  (endpoints r).1 ≤ (n : Int) ∧ (n : Int) ≤ (endpoints r).2

theorem domain (r : Rule) (ok : Types.sizeOK r = true) :
    0 ≤ (endpoints r).1 ∧ (endpoints r).1 ≤ (endpoints r).2 ∧
    (endpoints r).2 ≤ 2^64-1 := by
  cases r with
  | none => decide
  | some b =>
    simp only [Types.sizeOK,Types.inDomain,decide_eq_true_eq] at ok
    exact ok.2

theorem exact_size (x : Shape) (r : Rule) (ok : Types.sizeOK r = true) :
    admitted x (interval (unitOf x) r) ↔ Contains r (amount x) := by
  have bounds := domain r ok
  simp only [admitted,interval,Contains,true_and]
  omega

theorem sizes (x : Shape) (r v : Rule) (decl : Types.sizeOK r = true)
    (useOK : Types.sizeOK v = true) :
    accepts (unitOf x) (amount x) (interval (unitOf x) r) (interval (unitOf x) v) = true ↔
      Contains r (amount x) ∧ Contains v (amount x) := by
  rw [intersection,exact_size x r decl,exact_size x v useOK]

theorem bit_value (x : Bits) (r v : Rule) (n p cap q : Nat)
    (decl : Types.sizeOK r = true) (useOK : Types.sizeOK v = true) :
    x.logical = n ∧ finish (SizedCopy.shape x) (interval .bits r) (interval .bits v) p cap =
      some q ↔ Valid n x ∧ (Contains r n ∧ Contains v n) ∧ p+n ≤ cap ∧ q = p+n := by
  have bounds : accepts .bits n (interval .bits r) (interval .bits v) = true ↔
      Contains r n ∧ Contains v n :=
    sizes (.packed n (count n) (low n) 0) r v decl useOK
  rw [SizedCopy.measured,bounds]

theorem fixed_value (x : Bits) (n : Nat) (width : Int) (opts : Types.FieldOptions)
    (decl : Types.interpret opts = some (.fixedBits width)) :
    accepts .bits n (interval .bits (some (.fixed width))) (interval .bits none) = true ∧
      Valid n x ↔ (n : Int) = width ∧ Valid n x := by
  have ok : Types.sizeOK (some (.fixed width)) = true :=
    ((Types.interpretation_exact _ _).mp decl).1
  have eq := sizes (.packed n (count n) (low n) 0) _ none ok rfl
  change accepts .bits n _ _ = true ↔ _ at eq
  simp only [unitOf,amount,Contains,endpoints,Types.limits] at eq
  have bound := domain _ ok
  simp only [endpoints,Types.limits] at bound
  rw [eq]
  apply and_congr_left
  intro _
  omega

/- After the outer occurrence has independently resolved the length.
   This is the byte transfer on available storage. Retention rights are
   projected by CheckedWire.retain and replay_exact. -/
inductive Job where
  | receive
  | send (data : Octets.Bytes)

def action (j : Job) (n : Nat) : Access.Job :=
  match j with
  | .receive => .getBytes n
  | .send data => .putBytes data

def supplied (j : Job) (n : Nat) : Bool :=
  match j with
  | .receive => true
  | .send data => decide (data.length = n)

abbrev Result := Sequences.Result Buffer Coverage.Ledger (Sum Nat Access.Fault) Coverage.Hit

def lift : Sequences.Result Buffer Coverage.Ledger Access.Fault Coverage.Hit → Result
  | .ok t xs => .ok t xs
  | .fail d b xs => .fail (.inr d) b xs

def run (j : Job) (n : Nat) (r v : Rule) (lim : Budget.Vector) (s : Entry) : Result :=
  if CheckedWire.within s.pos CheckedWire.maximum (.getBytes n) then
    if accepts .octets n (interval .octets r) (interval .octets v) && supplied j n then
      lift (CheckedWire.checked lim CheckedWire.maximum (action j n) s)
    else .fail (.inl s.pos) s.book []
  else .fail (.inr (.overflow s.pos)) s.book []

theorem priority (j : Job) (n : Nat) (r v : Rule) (lim : Budget.Vector) (s : Entry)
    (decl : Types.sizeOK r = true) (useOK : Types.sizeOK v = true) :
    (CheckedWire.maximum < s.pos+8*n →
      run j n r v lim s = .fail (.inr (.overflow s.pos)) s.book []) ∧
    (s.pos+8*n ≤ CheckedWire.maximum →
      (¬ ((Contains r n ∧ Contains v n) ∧ supplied j n = true) →
        run j n r v lim s = .fail (.inl s.pos) s.book []) ∧
      ((Contains r n ∧ Contains v n) ∧ supplied j n = true →
        run j n r v lim s = lift (step lim CheckedWire.maximum (action j n) s))) := by
  have bounds : accepts .octets n (interval .octets r) (interval .octets v) = true ↔
      Contains r n ∧ Contains v n := sizes (.bytes n) r v decl useOK
  simp only [run,CheckedWire.within_exact,hit,Bool.and_eq_true_iff,CheckedWire.checked_step]
  constructor
  · intro overflow
    rw [if_neg (Nat.not_le_of_gt overflow)]
  · intro fit
    rw [if_pos fit]
    constructor
    · intro bad
      rw [if_neg (fun h => bad ⟨bounds.mp h.1,h.2⟩)]
    · intro good
      rw [if_pos ⟨bounds.mpr good.1,good.2⟩]

theorem accepted (j : Job) (n : Nat) (r v : Rule) (lim : Budget.Vector) (s t : Entry)
    (xs : List Coverage.Hit) (decl : Types.sizeOK r = true) (useOK : Types.sizeOK v = true) :
    run j n r v lim s = .ok t xs ↔
      (Contains r n ∧ Contains v n) ∧ supplied j n = true ∧
      step lim CheckedWire.maximum (action j n) s = .ok t xs := by
  obtain ⟨over,fit⟩ := priority j n r v lim s decl useOK
  constructor
  · intro ok
    by_cases large : CheckedWire.maximum < s.pos+8*n
    · rw [over large] at ok
      contradiction
    obtain ⟨bad,good⟩ := fit (by omega)
    by_cases valid : (Contains r n ∧ Contains v n) ∧ supplied j n = true
    · rw [good valid] at ok
      refine ⟨valid.1,valid.2,?_⟩
      cases e : step lim CheckedWire.maximum (action j n) s <;> rw [e] at ok
      · simpa only [lift,Sequences.Result.ok.injEq] using ok
      · contradiction
    · rw [bad valid] at ok
      contradiction
  · rintro ⟨bounds,h,wire⟩
    have addr := ((Access.accepted _ _ _ _ _ _).mp wire).1.1
    have safe : s.pos+8*n ≤ CheckedWire.maximum := by
      cases j with
      | receive => exact addr
      | send data =>
        have eq : data.length = n := of_decide_eq_true h
        rw [← eq]
        exact addr
    rw [(fit safe).2 ⟨bounds,h⟩,wire] <;> rfl

theorem measured (j : Job) (n : Nat) (r v : Rule) (lim : Budget.Vector) (s t : Entry)
    (xs : List Coverage.Hit) (decl : Types.sizeOK r = true) (useOK : Types.sizeOK v = true)
    (ok : run j n r v lim s = .ok t xs) :
    finish (.bytes n) (interval .octets r) (interval .octets v) s.pos s.cap = some t.pos ∧
      t.pos < 2^64 ∧ t.book.book.current .steps = s.book.book.current .steps + n := by
  obtain ⟨bounds,h,wire⟩ := (accepted _ _ _ _ _ _ _ _ decl useOK).mp ok
  obtain ⟨fit,_,rfl,_⟩ := (Access.accepted _ _ _ _ _ _).mp wire
  have effects :
      s.pos+n*8 ≤ s.cap ∧ (next s (action j n)).pos = s.pos+n*8 ∧
      (next s (action j n)).pos < 2^64 ∧
      (next s (action j n)).book.book.current .steps = s.book.book.current .steps + n := by
    cases j with
    | receive =>
      change s.pos+8*n ≤ CheckedWire.maximum ∧ s.pos+8*n ≤ s.cap ∧ _ at fit
      unfold CheckedWire.maximum at fit
      exact ⟨by omega,show s.pos+8*n = s.pos+n*8 by omega,show s.pos+8*n < 2^64 by omega,rfl⟩
    | send data =>
      have eq : data.length = n := of_decide_eq_true h
      change s.pos+8*data.length ≤ CheckedWire.maximum ∧ s.pos+8*data.length ≤ s.cap ∧ _ at fit
      unfold CheckedWire.maximum at fit
      subst n
      exact ⟨by omega,show s.pos+8*data.length = s.pos+data.length*8 by omega,
        show s.pos+8*data.length < 2^64 by omega,rfl⟩
  exact ⟨(exact_set _ _ _ _ _ _).mpr ⟨rfl,
    (exact_size (.bytes n) r decl).mpr bounds.1,(exact_size (.bytes n) v useOK).mpr bounds.2,
    effects.1,effects.2.1⟩,effects.2.2⟩

theorem controls :
    let s := FieldGate.input 0 8
    let two := some (Types.BoundRule.fixed 2)
    let anySize : Rule := none
    run .receive 1 two anySize Budget.zero s = .fail (.inl 0) s.book [] ∧
    run (.send []) 1 anySize anySize Budget.zero s = .fail (.inl 0) s.book [] ∧
    run .receive (2^61) two anySize Budget.zero s = .fail (.inr (.overflow 0)) s.book [] ∧
    run (.send [2#8]) 1 anySize anySize SizedCopy.top s =
      .ok (next s (.putBytes [2#8])) [hit 0 (.putBytes [2#8])] :=
  ⟨rfl,rfl,rfl,rfl⟩

end StringGate
