import Guards
import Decision

namespace Causal
open Guards

/- A3-COMMON-014. A finite causal schedule in one direction and one
   guarded context. A producer publishes exactly one Boolean fact on
   success. The static certificate is sufficient, not necessary: a path
   split can certify a smaller read set on each reachable alternative.
   The replay result uses only the actual demanded observations. -/
structure Rule where
  output : Fact
  guard : Guard

def publish (s : Store) (k : Fact) (b : Bool) : Store :=
  fun q => if q = k then .known b else s q

def check (seen : List Fact) : List Rule → Bool
  | [] => true
  | x :: xs =>
    decide (x.output ∉ seen) &&
      ((declared x.guard).all (fun k => decide (k ∈ seen)) &&
        check (x.output :: seen) xs)

def execute (s : Store) (fuel : Nat) : List Rule → List Report
  | [] => []
  | x :: xs =>
    let r := run s x.guard fuel
    r :: match r.result with
      | .fail _ => []
      | .ok b => execute (publish s x.output b) r.remaining xs

def Ready (s : Store) (keys : List Fact) : Prop :=
  ∀ k ∈ keys, ∃ b, observe k (s k) = .ok b

def reserve : List Rule → Nat
  | [] => 0
  | x :: xs => (declared x.guard).length + reserve xs

def Completed (rs : List Report) : Prop :=
  ∀ r ∈ rs, ∃ b, r.result = .ok b

theorem published {s : Store} {keys : List Fact} (h : Ready s keys)
    (k : Fact) (b : Bool) : Ready (publish s k b) (k :: keys) := by
  intro q hq
  by_cases he : q = k
  · subst q
    exact ⟨b,by simp [publish,observe]⟩
  · obtain ⟨v,hv⟩ := h q ((List.mem_cons.mp hq).resolve_left he)
    exact ⟨v,by simpa [publish,he] using hv⟩

theorem guard_progress (e : Guard) (s : Store) (n : Nat)
    (h : Ready s (declared e)) (hn : (declared e).length ≤ n) :
    (∃ b, (run s e n).result = .ok b) ∧ n ≤ (run s e n).remaining + (declared e).length := by
  induction e generalizing n with
  | literal b => exact ⟨⟨b,rfl⟩,Nat.le_refl _⟩
  | ask k =>
    obtain ⟨b,hb⟩ := h k (by simp [declared])
    cases n with
    | zero => simp [declared] at hn
    | succ n => exact ⟨⟨b,hb⟩,Nat.le_refl _⟩
  | branch t a b it ia ib =>
    simp only [declared,List.length_append] at hn
    obtain ⟨⟨v,hv⟩,hrem⟩ := it n (fun k hk => h k (by simp [declared,hk])) (by omega)
    cases v with
    | true =>
      obtain ⟨⟨w,hw⟩,ha⟩ := ia (run s t n).remaining
        (fun k hk => h k (by simp [declared,hk])) (by omega)
      simp [run,thenDo,hv,hw,declared] <;> omega
    | false =>
      obtain ⟨⟨w,hw⟩,hb⟩ := ib (run s t n).remaining
        (fun k hk => h k (by simp [declared,hk])) (by omega)
      simp [run,thenDo,hv,hw,declared] <;> omega

theorem schedule_progress (xs : List Rule) (seen : List Fact) (s : Store) (fuel : Nat)
    (valid : check seen xs = true) (ready : Ready s seen) (enough : reserve xs ≤ fuel) :
    (execute s fuel xs).length = xs.length ∧ Completed (execute s fuel xs) := by
  induction xs generalizing seen s fuel with
  | nil => simp [execute,Completed]
  | cons x xs ih =>
    simp [check,List.all_eq_true] at valid
    simp only [reserve] at enough
    obtain ⟨⟨b,hb⟩,hrem⟩ := guard_progress x.guard s fuel
      (fun k hk => ready k (valid.2.1 k hk)) (by omega)
    obtain ⟨hl,hs⟩ := ih (x.output :: seen) (publish s x.output b)
      (run s x.guard fuel).remaining valid.2.2 (published ready _ _) (by omega)
    simp only [execute,hb,List.length_cons,hl]
    constructor
    · trivial
    · intro r hr
      rcases List.mem_cons.mp hr with he | ht
      · subst r
        exact ⟨b,hb⟩
      · exact hs r ht

theorem causal_replay (xs : List Rule) (s t : Store) (n : Nat)
    (same : ∀ r ∈ execute s n xs, ∀ k ∈ r.reads, s k = t k) :
    execute s n xs = execute t n xs := by
  induction xs generalizing s t n with
  | nil => rfl
  | cons x xs ih =>
    have head := replay x.guard s t n (same _ (by rw [execute]; exact List.mem_cons_self))
    simp only [execute,← head]
    cases h : (run s x.guard n).result with
    | fail => rfl
    | ok b =>
      apply congrArg (List.cons (run s x.guard n))
      apply ih
      intro r hr k hk
      by_cases he : k = x.output
      · simp [publish,he]
      · have hm : r ∈ execute s n (x :: xs) := by
          rw [execute]
          simp only [h]
          exact List.mem_cons_of_mem _ hr
        simpa [publish,he] using same r hm k hk

/- Consult the ordinary row schedule only after a successful key
   decision. Identical acquired evidence fixes visits, denial or result,
   and the remaining budget, regardless of the unread suffix. -/
def decideRows {α : Type} (rows : List (Decision.Row Bool α)) (r : Report) :
    Except Fault (List Nat × Decision.Answer Bool α) :=
  match r.result with
  | .fail err => .error err
  | .ok b => .ok (Decision.probe b rows r.remaining)

theorem equal_prefix {α : Type} (rows : List (Decision.Row Bool α))
    (e : Guard) (s t : Store) (fuel : Nat)
    (same : ∀ k ∈ (run s e fuel).reads, s k = t k) :
    decideRows rows (run s e fuel) = decideRows rows (run t e fuel) :=
  congrArg _ (replay e s t fuel same)

theorem unique_target {α : Type} {rows : List (Decision.Row Bool α)}
    {e : Guard} {s t : Store} {fuel : Nat} {a b : Bool} {r u : Decision.Row Bool α}
    (same : ∀ k ∈ (run s e fuel).reads, s k = t k)
    (ha : (run s e fuel).result = .ok a) (hb : (run t e fuel).result = .ok b)
    (hr : Decision.Effective a rows r) (hu : Decision.Effective b rows u) : r = u := by
  rw [← replay _ _ _ _ same,ha] at hb
  cases hb
  exact Decision.unique hr hu

def derived : Fact := {probe with id := 8}

theorem causal_controls :
    let a : Rule := ⟨derived,.ask probe⟩
    let b : Rule := ⟨{probe with id := 9},.ask derived⟩
    check [probe] [a,b] = true ∧ check [probe] [b,a] = false ∧
    check [probe] [a,a] = false ∧ check [] [⟨probe,.ask probe⟩] = false ∧
    execute (fun _ => .known false) 1 [a,b] =
      [⟨.ok false,0,[probe]⟩,⟨.fail (.denied derived),0,[]⟩] := by decide

end Causal
