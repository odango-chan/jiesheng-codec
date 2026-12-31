import Causal
import Sequences

namespace Project
open Guards Sequences

/- A3-COMMON-007. Optional C4 result, separate from an excluded
   occurrence in C6. Parent data M contains the reversible buffer and
   bindings apart from the Boolean observations and projected slot.
   Only the status fact is exported here. Child facts remain private.
   The irreversible component in this slice counts fact-read fuel. -/
structure Site where
  id : Nat
  path : List (Nat × Nat)

def status (site : Site) : Fact := ⟨.lexicalScope,site.id,site.path,true⟩

structure Parent (V M : Type) where
  data : M
  store : Store
  slot : Option V

abbrev Child (A V M D E : Type) := A → State M Nat → Result (V × M) Nat D E
abbrev Out (V M D E : Type) := Result (Parent V M) Nat (Sum Fault D) (Sum Report E)

variable {A V M D E : Type}

def entry (s : State (Parent V M) Nat) (r : Report) : State M Nat :=
  ⟨s.pos,s.cap,s.staged.data,r.remaining⟩

def stage (s : State (Parent V M) Nat) (site : Site) (pos left : Nat) (d : M)
    (x : Option V) : State (Parent V M) Nat :=
  ⟨pos,s.cap,⟨d,Causal.publish s.staged.store (status site) x.isSome,x⟩,left⟩

def applyAction (site : Site) (child : Child A V M D E) (s : State (Parent V M) Nat)
    (r : Report) : Action A → Out V M D E
  | .stop err => .fail (.inl err) r.remaining [.inl r]
  | .skip => .ok (stage s site s.pos r.remaining s.staged.data none) [.inl r]
  | .child a =>
    match child a (entry s r) with
    | .fail err left log => .fail (.inr err) left (.inl r :: log.map Sum.inr)
    | .ok t log =>
      .ok (stage s site t.pos t.book t.staged.2 (some t.staged.1)) (.inl r :: log.map Sum.inr)

def test (s : State (Parent V M) Nat) (g : Guard) := Guards.run s.staged.store g s.book

def encode (site : Site) (g : Guard) (x : Option A) (child : Child A V M D E)
    (s : State (Parent V M) Nat) :=
  let r := test s g
  applyAction site child s r (send r.result x)

def decode (site : Site) (g : Guard) (child : Child Unit V M D E)
    (s : State (Parent V M) Nat) :=
  let r := test s g
  applyAction site child s r (receive r.result)

theorem status_only (site : Site) (s : State (Parent V M) Nat) (p n : Nat)
    (d : M) (x : Option V) (k : Fact) :
    (stage s site p n d x).staged.store (status site) = .known x.isSome ∧
    (k ≠ status site → (stage s site p n d x).staged.store k = s.staged.store k) := by
  constructor
  · simp [stage,Causal.publish]
  · intro h
    simp [stage,Causal.publish,h]

theorem no_child (site : Site) (g : Guard) (s : State (Parent V M) Nat)
    (writer : Child A V M D E) (reader : Child Unit V M D E)
    (h : (test s g).result = .ok false) :
    let r := test s g
    let t := stage s site s.pos r.remaining s.staged.data none
    encode site g none writer s = .ok t [.inl r] ∧
    decode site g reader s = .ok t [.inl r] ∧
    t.pos = s.pos ∧ t.staged.data = s.staged.data ∧ t.staged.slot = none := by
  simp [encode,decode,h,send,receive,applyAction,stage]

theorem reject_mismatch (site : Site) (g : Guard) (s : State (Parent V M) Nat)
    (writer : Child A V M D E) (b : Bool) (x : Option A)
    (h : (test s g).result = .ok b) (m : x.isSome ≠ b) :
    encode site g x writer s =
      .fail (.inl .mismatch) (test s g).remaining [.inl (test s g)] := by
  cases b <;> cases x <;> simp [encode,h,send,applyAction] at m ⊢

theorem guard_fault (site : Site) (g : Guard) (s : State (Parent V M) Nat)
    (writer : Child A V M D E) (reader : Child Unit V M D E) (x : Option A) (err : Fault)
    (h : (test s g).result = .fail err) :
    let r := test s g
    encode site g x writer s = .fail (.inl err) r.remaining [.inl r] ∧
    decode site g reader s = .fail (.inl err) r.remaining [.inl r] := by
  simp [encode,decode,h,send,receive,applyAction]

theorem encode_present (site : Site) (g : Guard) (s : State (Parent V M) Nat)
    (writer : Child A V M D E) (a : A)
    (h : (test s g).result = .ok true) :
    encode site g (some a) writer s = applyAction site writer s (test s g) (.child a) := by
  simp [encode,h,send]

theorem decode_present (site : Site) (g : Guard) (s : State (Parent V M) Nat)
    (reader : Child Unit V M D E) (h : (test s g).result = .ok true) :
    decode site g reader s = applyAction site reader s (test s g) (.child ()) := by
  simp [decode,h,receive]

theorem child_return (site : Site) (s : State (Parent V M) Nat) (r : Report)
    (child : Child A V M D E) (a : A) (t : State (V × M) Nat) (log : List E)
    (h : child a (entry s r) = .ok t log) :
    applyAction site child s r (.child a) =
      .ok (stage s site t.pos t.book t.staged.2 (some t.staged.1))
        (.inl r :: log.map Sum.inr) := by
  simp [applyAction,h]

theorem child_unwind (site : Site) (s : State (Parent V M) Nat) (r : Report)
    (child : Child A V M D E) (a : A) (err : D) (left : Nat) (log : List E)
    (h : child a (entry s r) = .fail err left log) :
    let out := applyAction site child s r (.child a)
    out = .fail (.inr err) left (.inl r :: log.map Sum.inr) ∧
      unwind s out = {s with book := left} := by
  simp [applyAction,h,unwind]

end Project
