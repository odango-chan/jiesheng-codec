import FrameRules

namespace DeriveRules
open Vocabulary Expressions

/- A2-COMMON-001/003. DERIVE at a native unsigned carrier.
   A direction-specific schedule names the completed measurement
   event of each target, which can differ from its value producer.
   Target arguments name one local field. Count uses the physical
   occurrence event, not the projected value length. -/
inductive Request where
  | bits | octets | count
  deriving DecidableEq

structure Job where
  site : Operands.Site
  event : Request → Nat → Nat
  explicitPresence : Bool

def measuring (j : Job) (r : Request) : SourceDecl.Source :=
  {j.site.src with field := fun i =>
    {j.site.src.field i with producer := j.event r i.index}}

def localId (a : Operands.Site) (s : String) :=
  if Names.nameOK s.toList then
    (Codebooks.findBy Prod.fst a.dict s.toList).map Prod.snd
  else none

def target (j : Job) (r : Request) (s : String) :=
  let a := j.site
  (localId a s).bind fun k =>
  (Lexical.stack (Operands.stackSource a) a.consumer.active a.root a.calls).bind fun fs =>
  fs[0]?.bind fun f =>
    Declarations.step (SourceDecl.environment (measuring j r) a.consumer a.rank) f k

theorem local_exact (a : Operands.Site) (s : String) (i : Nat)
    (hd : (a.dict.map Prod.fst).Nodup) :
    localId a s = some i ↔ Names.nameOK s.toList = true ∧ (s.toList,i) ∈ a.dict := by
  unfold localId
  constructor
  · intro h
    split at h
    · rename_i ok
      obtain ⟨⟨x,v⟩,hx,eq⟩ := (Codebooks.mapped _ _ _).mp h
      obtain ⟨hm,he⟩ := (Codebooks.search _ _ _ _ hd).mp hx
      change x = s.toList at he
      change v = i at eq
      subst x; subst v
      exact ⟨ok,hm⟩
    · contradiction
  · rintro ⟨ok,h⟩
    rw [if_pos ok]
    exact (Codebooks.mapped _ _ _).mpr
      ⟨(s.toList,i),(Codebooks.search _ _ _ _ hd).mpr ⟨h,rfl⟩,rfl⟩

theorem target_exact (j : Job) (r : Request) (s : String) (i : Nat)
    (hd : (j.site.dict.map Prod.fst).Nodup) :
    target j r s = some i ↔
    ∃ k, (Names.nameOK s.toList = true ∧ (s.toList,k) ∈ j.site.dict) ∧
    ∃ fs, Lexical.Chain (Operands.stackSource j.site) j.site.consumer.active j.site.root j.site.calls fs ∧
    ∃ f, fs[0]? = some f ∧ SourceDecl.candidates j.site.src f k = [i] ∧
    (j.site.rank (j.event r i) < j.site.rank j.site.consumer.event ∧
      ∀ g ∈ (j.site.src.field ⟨i⟩).guards, g ∈ j.site.consumer.active) := by
  simp only [target,Option.bind_eq_some_iff,local_exact _ _ _ hd,Lexical.stack_exact,
    SourceDecl.source_step] <;> rfl

def compatible (r : Request) (shape : SourceDecl.Shape) : Bool :=
  match r,shape with
  | .count,.repeated _ => true
  | .count,_ => false
  | _,_ => true

inductive Binding where
  | measured (job : Request) (field : Nat)
  | computed (expr : Tree) (result : Result)

def measure (j : Job) (r : Request) (s : String) :=
  (target j r s).bind fun i =>
    if compatible r (j.site.src.field ⟨i⟩).shape then some (Binding.measured r i) else none

def source (j : Job) (n : Nat) : List Child → Option Binding
  | [(1,.atom (.name s))] => measure j .bits s
  | [(2,.atom (.name s))] => measure j .octets s
  | [(3,.atom (.name s))] => measure j .count s
  | [(4,t)] =>
    (analyze j.site n t).bind fun r =>
      if r.domain = .u then some (.computed t r) else none
  | _ => none

structure Policy where
  binding : Binding
  output : Option Bool

def read (j : Job) (n : Nat) (xs : List Child) :=
  (source j n (xs.filter fun x => decide (x.1 ≤ 4))).bind fun b =>
    (FrameRules.optional FrameRules.flag (values xs 5)).bind fun out =>
      if j.explicitPresence || out.getD false then some (Policy.mk b out) else none

def prepare (j : Job) (n : Nat) (e : Types.Element) (xs : List Child) :=
  match e with
  | .unsigned _ _ _ =>
    if Types.legal e && check (n+1) (.obj .derivation) (.node xs) then read j n xs else none
  | _ => none

theorem policy_exact (j : Job) (n : Nat) (xs : List Child) (p : Policy) :
    read j n xs = some p ↔
      source j n (xs.filter fun x => decide (x.1 ≤ 4)) = some p.binding ∧
      FrameRules.optional FrameRules.flag (values xs 5) = some p.output ∧
      (j.explicitPresence = true ∨ p.output.getD false = true) := by
  constructor
  · intro h
    rw [read] at h
    obtain ⟨b,hb,h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨out,ho,h⟩ := Option.bind_eq_some_iff.mp h
    split at h
    · rename_i valid
      have eq := Option.some.inj h
      subst p
      exact ⟨hb,ho,by simpa only [Bool.or_eq_true] using valid⟩
    · contradiction
  · rintro ⟨hb,ho,hvalid⟩
    simp [read,hb,ho,hvalid]

def supplied (p : Policy) (given : Option Nat) (calculated : Nat) : Bool :=
  if p.output.getD false then true else decide (given = some calculated)

theorem checked (p : Policy) (given : Option Nat) (calculated : Nat)
    (h : p.output.getD false = false) :
    supplied p given calculated = true ↔ given = some calculated := by
  simp [supplied,h]

theorem derive_controls :
    let j : Job := ⟨Operands.demo,fun _ _ => 1,true⟩
    let e := Types.Element.unsigned 32 8 none
    let m : Child := (1,.atom (.name "child"))
    let c : Child := (3,.atom (.name "items"))
    let out : Child := (5,.atom (.boolean true))
    let p : Policy := ⟨.measured .count 1,none⟩
    (prepare j 3 e [m]).isSome = true ∧
    (prepare j 3 e [c]).isSome = true ∧
    (prepare j 3 e [(3,.atom (.name "child"))]).isSome = false ∧
    (prepare j 3 e [(1,.atom (.name "child.value"))]).isSome = false ∧
    (prepare j 3 e [c,m]).isSome = false ∧
    (prepare j 3 (.boolean none) [c]).isSome = false ∧
    (prepare {j with event := fun _ _ => 2} 3 e [c]).isSome = false ∧
    (prepare {j with explicitPresence := false} 3 e [c]).isSome = false ∧
    (prepare {j with explicitPresence := false} 3 e [c,out]).isSome = true ∧
    supplied p (some 0) 0 = true ∧ supplied p none 0 = false ∧ supplied p (some 0) 1 = false := by
  decide

end DeriveRules
