import Scheduled
import Continuation

namespace Comparisons
open Budget Funding Prefixes Assertions Returns

/- A-F2, §§4.4.1 and 6.3. Use the actual returned position for a
   comparison action and the carrier position for a wrong measure.
   The comparison is an atomic step in the full budget vector.
   A slot failure never reaches its assertion or the successor. -/
def charge (pos : Nat) : Prefixes.Event :=
  ⟨pos,zero,zero,⟨fun d => if d = .steps then 1 else 0,zero⟩⟩

variable {V D : Type}
structure Exit (V : Type) where
  pos : Nat
  data : V
  history : Journal

inductive Fault (D : Type) where
  | inner (cause : D)
  | length (carrier : Nat)

abbrev Process (V D : Type) := Program (Exit V) (Fault D)

def compareAll (u : Exit V) : List Span → Process V D
  | [] => .accept u
  | x :: xs => .pay (charge u.pos) fun _ =>
      if verify x then compareAll u xs else .reject (.length x.site)

theorem charges (u v : Exit V) (xs : List Span) :
    (reference (compareAll (D := D) u xs)).2 = .ok v ↔
      u = v ∧ ∀ x ∈ xs, verify x = true := by
  induction xs with
  | nil => simp [compareAll,reference]
  | cons x xs ih =>
    cases h : verify x <;> simp [compareAll,reference,h,ih]

theorem trace {D : Type} (u : Exit V) (xs : List Span) (all : ∀ x ∈ xs, verify x = true) :
    reference (compareAll (D := D) u xs) =
      (List.replicate xs.length (charge u.pos),.ok u) := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    obtain ⟨a,b⟩ := List.forall_mem_cons.mp all
    simp [compareAll,reference,a,ih b,List.replicate_succ]

theorem wrong {D : Type} (u : Exit V) (pre post : List Span) (x : Span)
    (earlier : ∀ y ∈ pre, verify y = true) (hu : 0 < x.unit)
    (mismatch : x.stop ≠ x.start + x.observed*x.unit) :
    reference (compareAll (D := D) u (pre ++ x :: post)) =
      (List.replicate (pre.length+1) (charge u.pos),.error (.length x.site)) := by
  have bad := mt (span_exact x hu).mp mismatch
  induction pre with
  | nil => simp [compareAll,reference,bad]
  | cons y pre ih =>
    obtain ⟨a,b⟩ := List.forall_mem_cons.mp earlier
    simp [compareAll,reference,a,ih b,List.replicate_succ]

theorem funded {D : Type} (lim : Vector) (s t : Book) (u v : Exit V) (xs : List Span) :
    actual lim s (compareAll (D := D) u xs) = (t,.result (.ok v)) ↔
      u = v ∧ (∀ x ∈ xs, verify x = true) ∧
      let fees := List.replicate xs.length (charge u.pos)
      (∀ d, required s fees d ≤ lim d) ∧ finish s fees = t := by
  rw [result_iff,charges]
  constructor
  · rintro ⟨paid,endPos,rfl,all⟩
    rw [trace _ _ all] at paid endPos
    exact ⟨rfl,all,paid,endPos⟩
  · rintro ⟨rfl,all,paid,endPos⟩
    rw [trace _ _ all]
    exact ⟨paid,endPos,rfl,all⟩

structure Outcome (V : Type) where
  stop : Nat
  data : V
  value : Nat

abbrev Child (V D : Type) := Nat → V → Program (Outcome V) (Fault D)

def stamp (s : Exit V) (i : Nat) (out : Outcome V) : Exit V :=
  ⟨out.stop,out.data,fun j => if j = i then ⟨s.pos,out.stop,out.value⟩ else s.history j⟩

def onReturn (rs : List Binding) (i : Nat) (s : Exit V) (x : Outcome V) : Process V D :=
  let t := stamp s i x
  compareAll t (ready t.history i rs)

def step (rs : List Binding) (i : Nat) (s : Exit V) (a : Child V D) : Process V D :=
  Continuation.plug (Continuation.pass (onReturn rs i s)) (a s.pos s.data)

theorem step_ok (rs : List Binding) (i : Nat) (s t : Exit V) (a : Child V D)
    (lim : Vector) (b c : Book) :
    actual lim b (step rs i s a) = (c,.result (.ok t)) ↔
      ∃ h x, actual lim b (a s.pos s.data) = (h,.result (.ok x)) ∧
        stamp s i x = t ∧ (∀ y ∈ ready t.history i rs, verify y = true) ∧
        let fees := List.replicate (ready t.history i rs).length (charge t.pos)
        (∀ d, required h fees d ≤ lim d) ∧ finish h fees = c := by
  constructor
  · intro ok
    rw [step,Continuation.limited] at ok
    cases h : actual lim b (a s.pos s.data) with
    | mk z r =>
      rw [h] at ok
      cases r with
      | refused => simp [Continuation.resume] at ok
      | result v =>
        cases v with
        | error => simp [Continuation.resume,Continuation.pass,actual] at ok
        | ok x =>
          have good := (funded (D := D) lim z c (stamp s i x) t
            (ready (stamp s i x).history i rs)).mp ok
          obtain ⟨rfl,all,cost⟩ := good
          exact ⟨z,x,rfl,rfl,all,cost⟩
  · rintro ⟨h,x,hit,rfl,all,cost⟩
    rw [step,Continuation.pass_to_parent _ _ _ _ _ _ hit]
    exact (funded _ _ _ _ _ _).mpr ⟨rfl,all,cost⟩

theorem cursor (rs : List Binding) (i : Nat) (s t : Exit V) (a : Child V D)
    (lim : Vector) (b c : Book) (ok : actual lim b (step rs i s a) = (c,.result (.ok t))) :
    (t.history i).start = s.pos ∧ (t.history i).stop = t.pos ∧
    (∀ j, j < i → t.history j = s.history j) ∧
    ∀ r ∈ rs, max r.carrier r.target = i → 0 < r.unit →
      (t.history r.target).stop =
        (t.history r.target).start + (t.history r.carrier).value*r.unit := by
  obtain ⟨_,_,_,rfl,all,_⟩ := (step_ok _ _ _ _ _ _ _ _).mp ok
  refine ⟨by simp [stamp],by simp [stamp],?_,?_⟩
  · intro j hj
    simp [stamp,Nat.ne_of_lt hj]
  · intro r mem hit unit
    apply (span_exact (snapshot _ r) unit).mp
    exact all _ (List.mem_map.mpr ⟨r,List.mem_filter.mpr ⟨mem,by simp [hit]⟩,rfl⟩)

theorem refused (rs : List Binding) (i : Nat) (s : Exit V) (a : Child V D)
    (lim : Vector) (b h : Book) (x : Outcome V) (y : Span) (ys : List Span) (d : Dim)
    (hit : actual lim b (a s.pos s.data) = (h,.result (.ok x)))
    (dueNow : ready (stamp s i x).history i rs = y :: ys)
    (deny : scan lim (release h (charge x.stop)) (charge x.stop).demand order = some d) :
    actual lim b (step rs i s a) = (release h (charge x.stop),.refused x.stop d) := by
  rw [step,Continuation.pass_to_parent _ _ _ _ _ _ hit]
  simp only [onReturn,dueNow,compareAll,actual]
  change scan lim (release h (charge (stamp s i x).pos))
    (charge (stamp s i x).pos).demand order = some d at deny
  rw [deny]
  rfl


def schedule (rs : List Binding) : Nat → List (Child V D) → Exit V → Process V D
  | _,[],s => .accept s
  | i,a :: rest,s =>
      Continuation.plug (Continuation.pass (schedule rs (i+1) rest)) (step rs i s a)

theorem sequential (rs : List Binding) (i : Nat) (a : Child V D) (rest : List (Child V D))
    (s t : Exit V) (lim : Vector) (b c : Book) :
    actual lim b (schedule rs i (a :: rest) s) = (c,.result (.ok t)) ↔
      ∃ u h, actual lim b (step rs i s a) = (h,.result (.ok u)) ∧
        actual lim h (schedule rs (i+1) rest u) = (c,.result (.ok t)) := by
  rw [schedule,Continuation.limited]
  cases actual lim b (step rs i s a) with
  | mk h v =>
    cases v with
    | refused => simp [Continuation.resume]
    | result x =>
      cases x <;> simp [Continuation.resume,Continuation.pass,actual,and_assoc]

theorem no_bypass (rs : List Binding) (i : Nat) (a : Child V D) (rest : List (Child V D))
    (s : Exit V) (lim : Vector) (b c : Book) (d : Fault D)
    (failed : actual lim b (step rs i s a) = (c,.result (.error d))) :
    actual lim b (schedule rs i (a :: rest) s) = (c,.result (.error d)) := by
  rw [schedule]
  exact Continuation.forward_failure _ _ _ _ _ _ failed

theorem history (rs : List Binding) (i : Nat) (slots : List (Child V D))
    (s t : Exit V) (lim : Vector) (b c : Book)
    (success : actual lim b (schedule rs i slots s) = (c,.result (.ok t))) :
    (∀ j, j < i → t.history j = s.history j) ∧
    ∀ r ∈ rs, i ≤ max r.carrier r.target → max r.carrier r.target < i+slots.length →
      0 < r.unit → (t.history r.target).stop =
        (t.history r.target).start + (t.history r.carrier).value*r.unit := by
  induction slots generalizing s i b with
  | nil =>
    simp only [schedule,actual,Prod.mk.injEq,Verdict.result.injEq,Except.ok.injEq] at success
    rw [← success.2]
    exact ⟨fun _ _ => rfl,fun _ _ _ h => by simp at h; omega⟩
  | cons a rest ih =>
    obtain ⟨u,h,left,right⟩ := (sequential _ _ _ _ _ _ _ _ _).mp success
    obtain ⟨_,_,prev,now⟩ := cursor _ _ _ _ _ _ _ _ left
    obtain ⟨kept,later⟩ := ih _ _ _ right
    constructor
    · intro j hj
      rw [kept j (by omega),prev j hj]
    · intro r hr low high unit
      rw [List.length_cons] at high
      by_cases here : max r.carrier r.target = i
      · rw [kept r.target (by omega),kept r.carrier (by omega)]
        exact now r hr here unit
      · exact later r hr (by omega) (by omega) unit

end Comparisons
