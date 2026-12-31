import Aliases
import Continuation

namespace Dispatch
open ObjectRows Funding Budget Prefixes

/- RV-06/07 and R2 at one versioned owner, occurrence, absolute cursor
   and operation. Site identifiers in Prefixes.Event are scoped to that
   fixed configuration. Each ordinary comparison consumes one whole
   evaluation step. OTHERWISE has no extra comparison. -/
inductive Stop where
  | unavailable
  | shortInput (atBit : Nat)
  | outOfDomain
  | unknown
  | forbidden
  | inverse
  | child (code : Nat)

def cost (id : Nat) : Event := ⟨id,zero,zero,
  ⟨fun d => if d = .steps then 1 else 0,zero⟩⟩

variable {X : Type}

def fallback : Option (Entry X) → Program (Entry X) Stop
  | none => .reject .unknown
  | some e => .accept e

def search (k : Key) (fb : Option (Entry X)) : List (Rule X) → Program (Entry X) Stop
  | [] => fallback fb
  | r :: rs => .pay (cost r.entry.id) (fun _ =>
    if tuple r.tests k then .accept r.entry else search k fb rs)

def decideAt (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X)) :
    Except Stop Key → Program (Entry X) Stop
  | .error d => .reject d
  | .ok k => if within ws k then search k fb rs else .reject .outOfDomain

theorem actual_rows (k : Key) (fb : Option (Entry X)) (rs : List (Rule X)) :
    reference (search k fb rs) =
      ((Decision.visits k (rs.map compile)).map cost,
        match first k rs <|> fb with
        | none => .error .unknown
        | some e => .ok e) := by
  induction rs with
  | nil => cases fb <;> rfl
  | cons r rs ih =>
    cases h : tuple r.tests k
    · simp only [search,reference,h,Bool.false_eq_true,if_false,ih]
      simp [first,Decision.select,Decision.visits,compile,h]
    · simp [search,reference,h,first,Decision.select,Decision.visits,compile]

theorem chosen (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (k : Key) (e : Entry X) :
    (reference (decideAt ws rs fb (.ok k))).2 = .ok e ↔
    within ws k = true ∧ EffectiveRow rs fb k e := by
  rw [← lookup_exact]
  cases h : within ws k
  · simp [decideAt,h,reference,lookup]
  · simp only [decideAt,h,if_true,actual_rows,lookup]
    cases (first k rs <|> fb) <;> simp

theorem partition (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (k : Key) (valid : within ws k = true) :
    (∃ e, EffectiveRow rs fb k e ∧ ∀ y, EffectiveRow rs fb k y → y = e) ∨
    (fb = none ∧ (∀ r ∈ rs, ¬ matchesKey r.tests k) ∧
      (reference (decideAt ws rs fb (.ok k))).2 = .error .unknown) := by
  have unique : ∀ e, EffectiveRow rs fb k e → ∀ y, EffectiveRow rs fb k y → y = e := by
    intro e he y hy
    exact ObjectRows.Answer.chosen.inj
      (((lookup_exact ws rs fb k y).mpr ⟨valid,hy⟩).symm.trans
        ((lookup_exact ws rs fb k e).mpr ⟨valid,he⟩))
  cases h : first k rs with
  | some e =>
    have yes : EffectiveRow rs fb k e := .inl ((indexed _ _ _).mp h)
    exact .inl ⟨e,yes,unique _ yes⟩
  | none =>
    have no := (missing _ _).mp h
    cases fb with
    | none =>
      exact .inr ⟨rfl,no,by simp [decideAt,valid,actual_rows,h]⟩
    | some e =>
      have yes : EffectiveRow rs (some e) k e := .inr ⟨no,rfl⟩
      exact .inl ⟨e,yes,unique _ yes⟩

theorem handoff (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (k : Key) (e : Entry X) (lim : Vector) (s t : Book) :
    actual lim s (decideAt ws rs fb (.ok k)) = (t,.result (.ok e)) ↔
      let charges := (Decision.visits k (rs.map compile)).map cost
      within ws k = true ∧ EffectiveRow rs fb k e ∧
        (∀ d, required s charges d ≤ lim d) ∧ finish s charges = t := by
  rw [result_iff,chosen]
  cases h : within ws k <;> simp [h,decideAt,actual_rows,and_comm,and_left_comm,and_assoc]

theorem before_rows (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (d : Stop) (lim : Vector) (s : Book) (k : Key) (bad : within ws k = false) :
    actual lim s (decideAt ws rs fb (.error d)) = (s,.result (.error d)) ∧
    actual lim s (decideAt ws rs fb (.ok k)) = (s,.result (.error .outOfDomain)) := by
  simp [decideAt,bad,actual]

/- A successful measurement returns a frozen ticket for emission.
   Failures of the chosen child are terminal in this scope. -/
structure Ticket (X M : Type) where
  key : Key
  entry : Entry X
  measured : M

variable {M : Type}

def measure (k : Key) (body : Entry X → Program M Stop) (e : Entry X) :
    Program (Ticket X M) Stop :=
  Continuation.plug (Continuation.pass (fun x => .accept ⟨k,e,x⟩)) (body e)

def send (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (inverseSite : Nat) (a : Aliases.Policy Key) (keys : List Key)
    (body : Entry X → Program M Stop) : Program (Ticket X M) Stop :=
  .pay (cost inverseSite) (fun _ =>
    match Aliases.resolve a keys with
    | none => .reject .inverse
    | some k => Continuation.plug (Continuation.pass (measure k body))
        (decideAt ws rs fb (.ok k)))

theorem frozen_ticket (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (i : Nat) (a : Aliases.Policy Key) (keys : List Key)
    (body : Entry X → Program M Stop) (k : Key) (e : Entry X)
    (chosenKey : Aliases.resolve a keys = some k)
    (picked : within ws k = true ∧ EffectiveRow rs fb k e) :
    reference (send ws rs fb i a keys body) =
      (cost i :: ((Decision.visits k (rs.map compile)).map cost ++ (reference (body e)).1),
       match (reference (body e)).2 with
       | .error d => .error d
       | .ok x => .ok ⟨k,e,x⟩) := by
  have ok := (chosen ws rs fb k e).mpr picked
  have trace : (reference (decideAt ws rs fb (.ok k))).1 =
      (Decision.visits k (rs.map compile)).map cost := by
    simp [decideAt,picked.1,actual_rows]
  simp only [send,reference,chosenKey,Continuation.logical,ok,trace,Continuation.pass,measure]
  cases (reference (body e)).2 <;> simp [Continuation.pass,reference]

end Dispatch
