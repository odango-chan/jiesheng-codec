import ClosureProgram

namespace OrderedGroups
open ClosureProgram LayoutRules

/- A2-001, encoding-rules §Order and ownership. Use the full ordered
   field stream, retaining nonparticipants as barriers. Only DERIVE
   can supply a field dependency to an unguarded unframed scalar.
   A dynamic predecessor may leave the absolute position unknown.
   In that case all AT_BIT assertions within a group must still agree
   on one start. Execution checks that start against its actual cursor. -/
def dependencies : Option DeriveRules.Policy → List Nat
  | none => []
  | some p =>
    match p.binding with
    | .measured _ id => [id]
    | .computed _ r => r.needs.filterMap fun n => match n with
      | .field b => some b.occurrence
      | _ => none

def blank : Options := ⟨none,none,none,none⟩

def project (x : MessageSlots.Field × Binding) : Slot :=
  match x.2 with
  | .delegated _ => ⟨x.1.id,.octets none,blank,false,false,true,[]⟩
  | .localBody b =>
    let single := match b.useSite with
      | .singular => true
      | _ => false
    ⟨x.1.id,b.element,b.position.getD blank,single,b.whenGuard.isSome,b.boundary.isSome,
      dependencies b.deriveValue⟩

def stream (m : SchemaOwners.Message) (p : Program) :=
  (p.slots.filter fun x => decide (x.1 ∈ m.schema.fields)).map project

def starts : Nat → List Slot → List Nat
  | _,[] => [0]
  | offset,x :: xs =>
    let rest := starts (offset + size x) xs
    match x.options.atBit with
    | some n => (n - offset) :: rest
    | none => rest

def validHead (pos : Option Nat) (x : Slot) (xs : List Slot) :=
  if x.options.group.isNone then true else
    (List.range (xs.length+1)).any fun n =>
      let tail := xs.take n
      let candidates := match pos with
        | some p => [p]
        | none => starts 0 (x :: tail)
      candidates.any fun p => group p x tail

def advance (pos : Option Nat) (x : Slot) :=
  if x.single && !x.guarded && !x.framed && Scalars.isScalar x.element then
    (pos <|> x.options.atBit).map (fun p => p + size x)
  else none

def scan : Option Nat → List Slot → Bool
  | _,[] => true
  | pos,x :: xs => validHead pos x xs && scan (advance pos x) xs

def verified (s : SchemaOwners.Source) (p : Program) :=
  s.messages.all fun m => scan (some 0) (stream m p)

theorem head (pos : Option Nat) (x : Slot) (xs : List Slot) (w : Nat)
    (marked : x.options.group = some w) (ok : validHead pos x xs = true) :
    ∃ n ≤ xs.length, ∃ start, group start x (xs.take n) = true ∧
    w = ((x :: xs.take n).map size).sum := by
  unfold validHead at ok
  rw [if_neg (by simp [marked])] at ok
  simp only [List.any_eq_true,List.mem_range] at ok
  obtain ⟨n,hn,start,_,hg⟩ := ok
  refine ⟨n,by omega,start,hg,?_⟩
  simp only [group,Bool.and_eq_true,decide_eq_true_eq] at hg
  exact Option.some.inj (marked.symm.trans hg.1.1.1.2.1)

theorem every_group (s : SchemaOwners.Source) (p : Program) (h : verified s p = true)
    (m : SchemaOwners.Message) (hm : m ∈ s.messages)
    (before : List Slot) (x : Slot) (after : List Slot)
    (eq : stream m p = before ++ x :: after) (w : Nat) (marked : x.options.group = some w) :
    ∃ n ≤ after.length, ∃ start, group start x (after.take n) = true ∧
      w = ((x :: after.take n).map size).sum := by
  have ok := List.all_eq_true.mp h m hm
  rw [eq] at ok
  suffices ∀ pos, scan pos (before ++ x :: after) = true →
      ∃ q, validHead q x after = true by
    obtain ⟨q,hq⟩ := this _ ok
    exact head q _ _ _ marked hq
  clear eq ok
  induction before with
  | nil =>
    intro pos hpos
    simp only [List.nil_append,scan,Bool.and_eq_true] at hpos
    exact ⟨pos,hpos.1⟩
  | cons y ys ih =>
    intro pos hpos
    simp only [List.cons_append,scan,Bool.and_eq_true] at hpos
    exact ih _ hpos.2

end OrderedGroups
