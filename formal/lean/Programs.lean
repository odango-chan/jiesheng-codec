import Guards

namespace Programs
open Guards

/- A2-COMMON-004, #28 PE-P1 and ES-P2. Source paths are ordered,
   already resolved Boolean expressions at a single evidence snapshot.
   Each member retains all enclosing gates and its own gate. Use this
   lemma for the visit projection only, before publishing member data.
   The resource component is the ordered charged fact-read trace. -/
structure Rule where
  id : Nat
  binding : Guard

structure Member where
  role : Nat
  tag : Nat
  outer : List Rule
  localRule : Rule

def gates (x : Member) := x.outer ++ [x.localRule]

def compile : List Rule → Guard
  | [] => .literal true
  | r :: rs => both r.binding (compile rs)

def test (env : Store) : List Rule → Nat → Report
  | [], n => ⟨.ok true,n,[]⟩
  | r :: rs, n =>
    let t := run env r.binding n
    match t.result with
    | .ok true =>
      let u := test env rs t.remaining
      {u with reads := t.reads ++ u.reads}
    | .ok false | .fail _ => t

theorem guard_path (env : Store) (rs : List Rule) (n : Nat) :
    run env (compile rs) n = test env rs n := by
  induction rs generalizing n with
  | nil => rfl
  | cons r rs ih =>
    cases he : run env r.binding n with
    | mk result remaining reads =>
      cases result with
      | fail => simp [compile,both,run,thenDo,test,he]
      | ok b =>
        cases b with
        | true => simp [compile,both,run,thenDo,test,he,ih]
        | false => simp [compile,both,run,thenDo,test,he]

/- No budget or permission to inspect a later inactive operand is
   implicit in the denotation. An actual successful test must agree. -/
def truth (env : Store) : Guard → Answer
  | .literal b => .ok b
  | .ask k => observe k (env k)
  | .branch t a b =>
    match truth env t with
    | .ok true => truth env a
    | .ok false => truth env b
    | .fail e => .fail e

theorem agrees (env : Store) (g : Guard) (n : Nat) (b : Bool)
    (h : (run env g n).result = .ok b) : truth env g = .ok b := by
  induction g generalizing n b with
  | literal => exact h
  | ask => cases n with
    | zero => simp [run] at h
    | succ => exact h
  | branch t x y it ix iy =>
    cases ht : (run env t n).result with
    | fail => simp [run,thenDo,ht] at h
    | ok v =>
      rw [truth,it n v ht]
      cases v with
      | true => exact ix (run env t n).remaining b (by simpa [run,thenDo,ht] using h)
      | false => exact iy (run env t n).remaining b (by simpa [run,thenDo,ht] using h)

def enabled (env : Store) (x : Member) : Bool :=
  (gates x).all fun r => decide (truth env r.binding = .ok true)

theorem all_gates (env : Store) (rs : List Rule) :
    truth env (compile rs) = .ok true ↔ ∀ r ∈ rs, truth env r.binding = .ok true := by
  induction rs with
  | nil => simp [compile,truth]
  | cons r rs ih =>
    cases e : truth env r.binding with
    | fail => simp [compile,both,truth,e]
    | ok v =>
      cases v with
      | true => simp [compile,both,truth,e,ih]
      | false => simp [compile,both,truth,e]

theorem decided (env : Store) (x : Member) (n : Nat) (b : Bool)
    (h : (test env (gates x) n).result = .ok b) : enabled env x = b := by
  rw [← guard_path] at h
  have ht := agrees env _ _ _ h
  have iffTrue : enabled env x = true ↔ b = true := by
    simp only [enabled,List.all_eq_true,decide_eq_true_eq,← all_gates,ht,Answer.ok.injEq]
  cases b with
  | true => exact iffTrue.mpr rfl
  | false =>
    cases hv : enabled env x with
    | false => rfl
    | true => exact False.elim (Bool.false_ne_true (iffTrue.mp hv))

structure Trace where
  visits : List Nat
  failure : Option (Nat × Fault)
  remaining : Nat
  reads : List Fact
  deriving DecidableEq

def advance (role : Nat) (t : Report) (k : Nat → Trace) : Trace :=
  match t.result with
  | .fail e => ⟨[],some (role,e),t.remaining,t.reads⟩
  | .ok b =>
    let tail := k t.remaining
    {tail with visits := if b then role :: tail.visits else tail.visits,
               reads := t.reads ++ tail.reads}

def source (env : Store) : List Member → Nat → Trace
  | [], n => ⟨[],none,n,[]⟩
  | x :: xs, n => advance x.role (test env (gates x) n) (source env xs)

def lower (xs : List Member) := xs.map fun x => (x.role,compile (gates x))

def execute (env : Store) : List (Nat × Guard) → Nat → Trace
  | [], n => ⟨[],none,n,[]⟩
  | (i,g) :: rest, n => advance i (run env g n) (execute env rest)

theorem expand (env : Store) (xs : List Member) (n : Nat) :
    execute env (lower xs) n = source env xs n := by
  induction xs generalizing n with
  | nil => rfl
  | cons x xs ih =>
    change execute env ((x.role,compile (gates x)) :: lower xs) n = _
    rw [execute,guard_path,funext ih,source]

theorem visit_order (env : Store) (xs : List Member) (n : Nat)
    (h : (source env xs n).failure = none) :
    (source env xs n).visits = (xs.filter (enabled env)).map Member.role := by
  induction xs generalizing n with
  | nil => rfl
  | cons x xs ih =>
    cases ht : (test env (gates x) n).result with
    | fail => simp [source,advance,ht] at h
    | ok b =>
      have hb := decided env x n b ht
      have good : (source env xs (test env (gates x) n).remaining).failure = none := by
        simpa [source,advance,ht] using h
      cases b <;> simp [source,advance,ht,hb,ih _ good]

theorem once (env : Store) (xs : List Member) (n : Nat)
    (unique : (xs.map Member.role).Nodup)
    (done : (execute env (lower xs) n).failure = none) :
    (execute env (lower xs) n).visits.Nodup ∧
    ∀ i, i ∈ (execute env (lower xs) n).visits ↔
      ∃ x ∈ xs, enabled env x = true ∧ x.role = i := by
  rw [expand] at done ⊢
  rw [visit_order _ _ _ done]
  constructor
  · have sub : List.Sublist (xs.filter (enabled env)) xs := List.filter_sublist
    exact (sub.map Member.role).nodup unique
  · intro i
    simp [List.mem_map,and_assoc]

theorem metered (env : Store) (xs : List Member) (n : Nat) :
    (execute env (lower xs) n).reads.length + (execute env (lower xs) n).remaining = n := by
  rw [expand]
  induction xs generalizing n with
  | nil => simp [source]
  | cons x xs ih =>
    have hc := paid (compile (gates x)) env n
    rw [guard_path] at hc
    have hr := ih (test env (gates x) n).remaining
    cases ht : (test env (gates x) n).result with
    | fail => simpa [source,advance,ht] using hc
    | ok => simp [source,advance,ht,Nat.add_assoc,hr,hc]

theorem visit_controls :
    let k : Fact := ⟨.protocolMessage,0,[],false⟩
    let x : Member := ⟨9,20,[⟨3,.literal true⟩],⟨7,.literal true⟩⟩
    let y : Member := ⟨2,10,[⟨3,.literal true⟩],⟨7,.ask k⟩⟩
    let e : Store := fun _ => .known true
    (execute e (lower [x,y]) 1).visits = [9,2] ∧
    (execute e (lower [y,x]) 1).visits = [2,9] ∧
    (execute (fun _ => .known false) (lower [x,y]) 1).visits = [9] ∧
    execute (fun _ => .pending) (lower [x,y,x]) 1 =
      ⟨[9],some (2,.unavailable k),0,[k]⟩ ∧
    execute e (lower [y,x]) 0 = ⟨[],some (2,.denied k),0,[]⟩ := by decide

end Programs
