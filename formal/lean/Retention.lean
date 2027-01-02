import Adjacent

namespace Retention
open Adjacent Octets BitSlice

/- §4.10. Decode publishes an optional projection and a separate replay
   right. Storage tokens identify an immutable allocation and generation.
   The environment revokes a token when its lifetime ends. Allocation
   and copy costs are handled at the scheduled access, not by this pure
   retention projection. -/
abbrev Token := Nat × Nat
abbrev Memory := Token → Option Bytes

inductive Right where
  | discarded
  | owned (value : Bytes)
  | view (lease : Token) (start count cap : Nat)

structure Report where
  start : Nat
  stop : Nat
  exposed : Option Bytes
  replay : Right

inductive Policy where
  | discard
  | preserve (expose : Bool) (lease : Option Token)

def record (p k cap q : Nat) (xs : Bytes) : Policy → Report
  | .discard => ⟨p,q,none,.discarded⟩
  | .preserve visible lease =>
    ⟨p,q,if visible then some xs else none,
     match lease with
     | none => .owned xs
     | some t => .view t p k cap⟩

def obtainBytes (mem : Memory) : Right → Option Bytes
  | .discarded => none
  | .owned xs => some xs
  | .view id p k cap => do
    let bs ← mem id
    let r ← (octets k).read bs p cap
    return r.1

def resend (mem : Memory) (r : Report) (dst : Bytes) (p k cap : Nat) :=
  (obtainBytes mem r.replay).bind ((octets k).send dst p cap)

theorem retained (mem : Memory) (bs xs : Bytes) (p k cap q : Nat)
    (visible : Bool) (lease : Option Token)
    (valid : ∀ id, lease = some id → mem id = some bs)
    (ok : (octets k).read bs p cap = some (xs,q)) :
    let r := record p k cap q xs (.preserve visible lease)
    r.exposed = (if visible then some xs else none) ∧
    obtainBytes mem r.replay = some xs ∧
    resend mem r bs p k cap = some (bs,q) := by
  have same : obtainBytes mem (record p k cap q xs (.preserve visible lease)).replay =
      some xs := by
    cases lease with
    | none => rfl
    | some id => simp [record,obtainBytes,valid id rfl,ok]
  refine ⟨rfl,same,?_⟩
  dsimp only [resend]
  rw [same,Option.bind_some]
  exact (octets_correct k).replay ok

theorem stale (mem : Memory) (id : Token) (gone : mem id = none)
    (bs xs : Bytes) (p k cap q : Nat) (visible : Bool) :
    resend mem (record p k cap q xs (.preserve visible (some id))) bs p k cap = none := by
  simp [resend,record,obtainBytes,gone]

theorem loss (mem : Memory) (bs xs : Bytes) (p k cap q : Nat)
    (ok : (octets k).read bs p cap = some (xs,q)) :
    let r := record p k cap q xs .discard
    r.start = p ∧ r.stop = p+8*k ∧ r.exposed = none ∧ resend mem r bs p k cap = none := by
  have span := (ByteSpan.preserved _ _ _ _ _ _).mp ((read_octets _ _ _ _ _ _).mp ok)
  exact ⟨rfl,span.2.2.1,rfl,rfl⟩

theorem emitted (mem : Memory) (r : Report) (bs out : Bytes) (p k cap q : Nat) :
    resend mem r bs p k cap = some (out,q) ↔
      ∃ xs, obtainBytes mem r.replay = some xs ∧
        p+8*k ≤ cap ∧ p+8*k ≤ bs.length*8 ∧ q = p+8*k ∧ xs.length = k ∧
        stream out = (stream bs).take p ++ (stream xs ++ (stream bs).drop q) := by
  simp only [resend,Option.bind_eq_some_iff,octets,ByteSpan.transmitted]

theorem controls :
    let mem : Memory := fun _ => none
    let r := record 3 0 8 3 [] (.preserve true none)
    r.exposed = some [] ∧ r.exposed ≠ none ∧ r.stop = r.start ∧
      resend mem r [0#8] 3 0 8 = some ([0#8],3) ∧
      resend mem (record 0 2 16 16 [0#8,2#8] (.preserve false none)) [0#8,0#8] 0 2 16 =
        some ([0#8,2#8],16) := by decide

end Retention
