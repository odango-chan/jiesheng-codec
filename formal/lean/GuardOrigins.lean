import SchemaReads
import CallPaths

namespace GuardOrigins
open ClosureProgram Vocabulary

/- A2-COMMON-003. A certificate for direct conditional reads.
   PRESENCE is checked at the exact path. Reuse of an equal WHEN
   formula requires the same lexical invocation and direction.
   Group membership alone never authorizes reading an arm. -/
def equalChildren (eq : Tree → Tree → Bool) :
    List Expressions.Child → List Expressions.Child → Bool
  | [],[] => true
  | (i,x) :: xs,(j,y) :: ys => decide (i = j) && eq x y && equalChildren eq xs ys
  | _,_ => false

theorem children (eq : Tree → Tree → Bool)
    (sound : ∀ x y, eq x y = true → x = y)
    (xs ys : List Expressions.Child) (h : equalChildren eq xs ys = true) : xs = ys := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp [equalChildren] at h ⊢
  | cons x xs ih =>
    obtain ⟨i,x⟩ := x
    cases ys with
    | nil => contradiction
    | cons y ys =>
      obtain ⟨j,y⟩ := y
      simp only [equalChildren,Bool.and_eq_true,decide_eq_true_eq] at h
      rw [h.1.1,sound x y h.1.2,ih ys h.2]

def equal : Nat → Tree → Tree → Bool
  | 0,_,_ => false
  | _+1,.atom x,.atom y => decide (x = y)
  | n+1,.node xs,.node ys => equalChildren (equal n) xs ys
  | _+1,_,_ => false

theorem equal_sound (n : Nat) (x y : Tree) (h : equal n x y = true) : x = y := by
  induction n generalizing x y with
  | zero => contradiction
  | succ n ih =>
    cases x with
    | atom a =>
      cases y with
      | node => contradiction
      | atom b => exact congrArg Tree.atom (of_decide_eq_true h)
    | node xs =>
      cases y with
      | atom => contradiction
      | node ys => exact congrArg Tree.node (children _ ih xs ys h)

def guards (p : Program) (send : Bool) (id : Nat) :=
  (EnumSources.atOwner p.items id .whenGuard).flatMap fun t => match t with
    | .node cs => Expressions.values cs (if send then 1 else 2)
    | _ => []

def required (p : Program) (f : MessageSlots.Field) :=
  match f.role with
  | .arm _ => true
  | _ => !(EnumSources.atOwner p.items f.id .whenGuard).isEmpty

def asserted (word : Names.Word) : Tree → Bool
  | .node [(2,.atom (.name s))] => decide (s.toList = word)
  | _ => false

def literalTrue : Tree → Bool
  | .node [(5,.atom (.boolean true))] => true
  | _ => false

/- Cursor-relative probes cannot establish an identical condition
   at a different slot. Only pure constants and lexical reads qualify. -/
def stable : Nat → Tree → Bool
  | 0,_ => false
  | _+1,.atom _ => false
  | n+1,.node cs => cs.all fun p =>
    if p.1 = 10 then stable n p.2 else decide (p.1 ≤ 6)

def supported (n : Nat) (p : Program) (send : Bool) (under : List Tree) (same : Bool)
    (word : Names.Word) (f : MessageSlots.Field) :=
  !required p f || under.any (asserted word) ||
  (guards p send f.id).any fun expr => literalTrue expr || (same && (stable n expr && under.any (equal n expr)))

theorem evidence (n : Nat) (p : Program) (send : Bool) (under : List Tree) (same : Bool)
    (word : Names.Word) (f : MessageSlots.Field) (requiredValue : required p f = true)
    (h : supported n p send under same word f = true) :
    (∃ t ∈ under, asserted word t = true) ∨
      ∃ t ∈ guards p send f.id, literalTrue t = true ∨ same = true ∧ stable n t = true ∧ t ∈ under := by
  simp [supported,requiredValue,List.any_eq_true] at h
  rcases h with present | ⟨expr,mem,condition⟩
  · exact Or.inl present
  · refine Or.inr ⟨expr,mem,?_⟩
    rcases condition with known | ⟨localUse,immutable,t,ht,he⟩
    · exact Or.inl known
    · have alternate := equal_sound _ _ _ he
      subst t
      exact Or.inr ⟨localUse,immutable,ht⟩

def child (s : SchemaOwners.Source) (p : Program) (id : Nat) :=
  match SchemaReads.element p id with
  | some (.message t) => s.messages.find? fun (m : SchemaOwners.Message) => decide (m.schema.id = t)
  | _ => none

def admits (s : SchemaOwners.Source) (p : Program) (send : Bool) (depth : Nat)
    (under : List Tree) (activation : Bool) (up : Nat) (first : Names.Word) :
    MessageRules.Schema → List Names.Word → Names.Word → List Names.Word → Bool
  | m,prev,name,rest =>
    match Codebooks.findBy MessageSlots.Field.name m.fields name with
    | none => false
    | some f =>
      let path := Names.render ⟨up,(first,prev)⟩
      let localUse := decide (up = 0) && prev.isEmpty
      let known := supported depth p send under localUse path f
      match rest with
      | [] => activation || known
      | next :: xs => known && (child s p f.id).any fun sub =>
        admits s p send depth under activation up first sub.schema (prev ++ [next]) next xs

def safe (s : SchemaOwners.Source) (p : Program) (send : Bool) (depth : Nat)
    (r : CallPaths.Route) (m : MessageRules.Schema) (under : List Tree) (b : Operands.Binding) :=
  match Names.parse b.spelling with
  | none => false
  | some path =>
    let walk := fun base => admits s p send depth under b.activation path.up path.names.1
      base [] path.names.1 path.names.2
    match path.up with
    | 0 => walk m
    | n+1 =>
      match r.calls.reverse[n]? with
      | none => false
      | some id =>
        s.messages.any fun outer =>
          (outer.schema.fields.any fun f => decide (f.id = id)) && walk outer.schema

end GuardOrigins
