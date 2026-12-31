import V8Rows

namespace GuardExpansion
open Associations V8Rows

/- #28 PE-P1 / ES-P2. This fragment replaces lookups of ordered
   executable predicates after condition binding. The activation
   function includes the independent real-group selection. It must
   not select all group members merely because they share a rule.
   The predicate check itself does not determine row classification. -/
abbrev State := Read → Datum Nat

structure Step where
  field : MessageSlots.Field
  active : Datum Bool
  bindings : List ConditionsV8.Row
  predicates : List (Datum Bool)
  deriving DecidableEq

def evaluateRow (test : Predicate → Datum Bool) (r : ConditionsV8.Row) :=
  match r.body with
  | .note _ => []
  | .executable ps => [evaluate test ps]

def original (g : Book) (send : Bool) (state : State)
    (active : MessageSlots.Field → Datum Bool) (s : Position) :=
  let rs := ConditionsV8.applicable (ConditionsV8.rowsAt g.registry (target s)) send
  Step.mk s.field (active s.field) rs (rs.flatMap (evaluateRow (lookup state)))

def lowered (send : Bool) (state : State) (active : MessageSlots.Field → Datum Bool) (y : Full) :=
  let rs := (ConditionsV8.select send y.conditions).toList
  Step.mk y.site.field (active y.site.field) rs (rs.flatMap (evaluateRow (specialize state)))

theorem step {g : Book} {s : Position} {c : Call} {y : Full} (h : Meaning g s c y)
    (send : Bool) (state : State) (active : MessageSlots.Field → Datum Bool) :
    lowered send state active y = original g send state active s := by
  obtain ⟨site,_,_,_,_,_,_,_,_,_,valid,_⟩ := h
  obtain ⟨_,_,_,tx,rx⟩ := valid
  have restore : ConditionsV8.applicable (ConditionsV8.rowsAt g.registry (target s)) send =
      (ConditionsV8.select send y.conditions).toList := by
    cases send
    · exact rx
    · exact tx
  simp only [original,lowered,site,restore,funext (singleton_exact state)]

theorem all_steps {g : Book} {owner : Nat} {fields : List MessageSlots.Field}
    {calls : Nat → Call} {ys : List (Position × Full)} (h : program g owner fields calls = some ys)
    (send : Bool) (state : State) (active : MessageSlots.Field → Datum Bool) :
    ys.map (fun p => lowered send state active p.2) =
      (locate owner 1 (MessageSlots.collect fields)).map (original g send state active) := by
  obtain ⟨eq,each⟩ := (joint _ _ _ _ _).mp h
  rw [← eq,List.map_map]
  exact List.map_congr_left (fun p hp => step (each p hp) send state active)

def push (f : MessageSlots.Field) : Datum (List MessageSlots.Field) → Datum (List MessageSlots.Field)
  | .known xs => .known (f :: xs)
  | .absent => .absent
  | .pending => .pending
  | .contradiction c => .contradiction c

def visits : List Step → Datum (List MessageSlots.Field)
  | [] => .known []
  | x :: xs =>
    match x.active with
    | .known true => push x.field (visits xs)
    | .known false => visits xs
    | .absent => .absent
    | .pending => .pending
    | .contradiction c => .contradiction c

theorem visit_order (active : MessageSlots.Field → Datum Bool)
    (xs : List Step) (ok : ∀ x ∈ xs, x.active = active x.field)
    (fs : List MessageSlots.Field) (h : visits xs = .known fs) :
    fs = (xs.map Step.field).filter (fun f => decide (active f = .known true)) := by
  induction xs generalizing fs with
  | nil =>
    cases h
    rfl
  | cons x xs ih =>
    have hx := ok x List.mem_cons_self
    have tail := ih (ok := fun y hy => ok y (List.mem_cons_of_mem _ hy))
    rw [visits] at h
    cases flag : x.active with
    | known b =>
      cases b with
      | false =>
        rw [flag] at h
        simp [← hx,flag,tail _ h]
      | true =>
        simp only [flag] at h
        cases ht : visits xs with
        | known rest =>
          rw [ht] at h
          cases h
          simp [← hx,flag,← tail _ ht]
        | _ => simp [ht,push] at h
    | _ => simp [flag] at h

theorem precisely {g : Book} {owner : Nat} {fields : List MessageSlots.Field}
    {calls : Nat → Call} {ys : List (Position × Full)} (h : program g owner fields calls = some ys)
    (send : Bool) (state : State) (active : MessageSlots.Field → Datum Bool)
    (fs : List MessageSlots.Field) (hv : visits (ys.map (fun p => lowered send state active p.2)) =
      .known fs) (ids : (fields.map MessageSlots.Field.id).Nodup) :
    fs = fields.filter (fun f => decide (active f = .known true)) ∧
      (fs.map MessageSlots.Field.id).Nodup := by
  rw [all_steps h] at hv
  have ok : ∀ x ∈ (locate owner 1 (MessageSlots.collect fields)).map
      (original g send state active), x.active = active x.field := by
    intro x hx
    obtain ⟨s,_,rfl⟩ := List.mem_map.mp hx
    rfl
  have eq := visit_order active _ ok _ hv
  rw [List.map_map] at eq
  change fs = ((locate owner 1 (MessageSlots.collect fields)).map Position.field).filter _ at eq
  rw [in_order,MessageSlots.reconstruct] at eq
  exact ⟨eq,by rw [eq]; exact ((List.filter_sublist).map _).nodup ids⟩

end GuardExpansion
