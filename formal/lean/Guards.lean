import Lexical
import NasPresence

namespace Guards
open PlacementProof

/- A3-COMMON-007/014. One Boolean observation per charged leaf in a
   fixed direction. The cost projection here is the fact-read component
   only. Evaluation preserves the ordered read trace, including reads
   that found missing knowledge. A denied lookup has no read effect. -/
inductive Space where
  | staticLoad | protocolMessage | lexicalScope
  deriving DecidableEq

structure Fact where
  space : Space
  id : Nat
  path : List (Nat × Nat)
  activation : Bool
  deriving DecidableEq

inductive Knowledge where
  | known (b : Bool)
  | absent
  | pending
  | contradictory (reason : Nat)
  deriving DecidableEq

abbrev Store := Fact → Knowledge

inductive Fault where
  | absent (key : Fact)
  | unavailable (key : Fact)
  | conflict (key : Fact) (reason : Nat)
  | denied (key : Fact)
  | mismatch
  deriving DecidableEq

inductive Answer where
  | ok (b : Bool)
  | fail (err : Fault)
  deriving DecidableEq

structure Report where
  result : Answer
  remaining : Nat
  reads : List Fact
  deriving DecidableEq

inductive Guard where
  | literal (b : Bool)
  | ask (key : Fact)
  | branch (test yes no : Guard)

def both (a b : Guard) := Guard.branch a b (.literal false)
def either (a b : Guard) := Guard.branch a (.literal true) b
def negate (a : Guard) := Guard.branch a (.literal false) (.literal true)

def observe (k : Fact) : Knowledge → Answer
  | .known b => .ok b
  | .pending => .fail (.unavailable k)
  | .absent => if k.activation then .ok false else .fail (.absent k)
  | .contradictory r => .fail (.conflict k r)

def thenDo (s : Report) (yes no : Nat → Report) : Report :=
  match s.result with
  | .fail _ => s
  | .ok b =>
    let t := if b then yes s.remaining else no s.remaining
    {t with reads := s.reads ++ t.reads}

def run (env : Store) : Guard → Nat → Report
  | .literal b, fuel => ⟨.ok b,fuel,[]⟩
  | .ask k, 0 => ⟨.fail (.denied k),0,[]⟩
  | .ask k, n+1 => ⟨observe k (env k),n,[k]⟩
  | .branch t a b, fuel => thenDo (run env t fuel) (run env a) (run env b)

def declared : Guard → List Fact
  | .literal _ => []
  | .ask k => [k]
  | .branch t a b => declared t ++ (declared a ++ declared b)

theorem left_reads (s : Report) (a b : Nat → Report) (k : Fact) (h : k ∈ s.reads) :
    k ∈ (thenDo s a b).reads := by
  cases e : s.result with
  | fail => simpa [thenDo,e] using h
  | ok v => cases v <;> simp [thenDo,e,h]

theorem declared_only (e : Guard) (env : Store) (n : Nat) (k : Fact)
    (h : k ∈ (run env e n).reads) : k ∈ declared e := by
  induction e generalizing n with
  | literal => simp [run] at h
  | ask =>
    cases n with
    | zero => simp [run] at h
    | succ => simpa [run,declared] using h
  | branch t a b it ia ib =>
    simp only [declared,List.mem_append]
    cases ht : (run env t n).result with
    | fail =>
      exact .inl (it n (by simpa [run,thenDo,ht] using h))
    | ok v =>
      cases v with
      | true =>
        simp [run,thenDo,ht] at h
        exact h.elim (fun x => .inl (it n x)) (fun x => .inr (.inl (ia _ x)))
      | false =>
        simp [run,thenDo,ht] at h
        exact h.elim (fun x => .inl (it n x)) (fun x => .inr (.inr (ib _ x)))

theorem replay (e : Guard) (left right : Store) (n : Nat)
    (same : ∀ k ∈ (run left e n).reads, left k = right k) :
    run left e n = run right e n := by
  induction e generalizing n with
  | literal => rfl
  | ask k =>
    cases n with
    | zero => rfl
    | succ n => simp [run,same k (by simp [run])]
  | branch t a b it ia ib =>
    have ht := it n (fun k hk => same k (left_reads (run left t n) (run left a) (run left b) k hk))
    rw [run,run,← ht]
    cases ho : (run left t n).result with
    | fail => simp [thenDo,ho]
    | ok v =>
      cases v with
      | true =>
        have ha := ia (run left t n).remaining (fun k hk =>
          same k (by simp [run,thenDo,ho,hk]))
        simp [thenDo,ho,ha]
      | false =>
        have hb := ib (run left t n).remaining (fun k hk =>
          same k (by simp [run,thenDo,ho,hk]))
        simp [thenDo,ho,hb]

theorem noninterference (e : Guard) (left right : Store) (n : Nat)
    (same : ∀ k ∈ declared e, left k = right k) : run left e n = run right e n :=
  replay _ _ _ _ (fun k hk => same k (declared_only _ _ _ _ hk))

theorem paid (e : Guard) (env : Store) (n : Nat) :
    (run env e n).reads.length + (run env e n).remaining = n := by
  induction e generalizing n with
  | literal => simp [run]
  | ask => cases n <;> simp [run,Nat.add_comm]
  | branch t a b it ia ib =>
    have ht := it n
    cases ho : (run env t n).result with
    | fail => simpa [run,thenDo,ho] using ht
    | ok v =>
      have ha := ia (run env t n).remaining
      have hb := ib (run env t n).remaining
      cases v <;> simp [run,thenDo,ho] <;> omega

/- A resolved lexical Boolean operand carries its precise producer.
   Use the enclosing use-site path, never a previous iteration's key. -/
def key (c : Lexical.Check) (path : List (Nat × Nat)) (i : Nat) : Fact :=
  ⟨.lexicalScope,i,path,match c.purpose with | .present => true | .value _ => false⟩

theorem lexical_ready (c : Lexical.Check) (root : Nat) (calls : List Nat) (up : Nat)
    (ks : List Nat) (i : Nat) (h : Lexical.lookup c root calls up ks = some i) :
    c.rank ((Lexical.terminal c).field ⟨i⟩).producer < c.rank c.consumer.event := by
  obtain ⟨_,_,_,_,ht⟩ := (Lexical.lookup_exact _ _ _ _ _ _).mp h
  exact (Lexical.type_and_event ht).2

inductive Action (α : Type) where
  | skip
  | child (input : α)
  | stop (err : Fault)
  deriving DecidableEq

def send {α : Type} (g : Answer) (value : Option α) : Action α :=
  match g,value with
  | .fail err,_ => .stop err
  | .ok false,none => .skip
  | .ok true,some a => .child a
  | _,_ => .stop .mismatch

def receive (g : Answer) : Action Unit :=
  match g with
  | .fail err => .stop err
  | .ok false => .skip
  | .ok true => .child ()

theorem send_presence {α : Type} (b : Bool) (x : Option α) :
    send (.ok b) x ≠ .stop .mismatch ↔
      checkPresence .biconditional (some b) x.isSome = some true := by
  rw [check_presence_biconditional_iff]
  cases b <;> cases x <;> simp [send]

theorem unknown_stops {α : Type} (err : Fault) (x : Option α) :
    checkPresence .biconditional none x.isSome = none ∧
    send (.fail err) x = .stop err ∧ receive (.fail err) = .stop err :=
  ⟨check_presence_unknown _ _,rfl,rfl⟩

def probe : Fact := ⟨.lexicalScope,7,[(2,1)],false⟩

theorem guard_controls :
    let missing : Store := fun _ => .pending
    run missing (both (.literal false) (.ask probe)) 0 = ⟨.ok false,0,[]⟩ ∧
    run missing (both (.ask probe) (.literal false)) 1 =
      ⟨.fail (.unavailable probe),0,[probe]⟩ ∧
    run missing (either (.ask probe) (.literal true)) 0 = ⟨.fail (.denied probe),0,[]⟩ ∧
    observe probe .absent = .fail (.absent probe) ∧
    observe {probe with activation := true} .absent = .ok false ∧
    send (.ok false) (some 0) = .stop .mismatch ∧ send (.ok true) (some 0) = .child 0 := by decide

end Guards
