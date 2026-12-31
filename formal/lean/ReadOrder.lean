import BranchFacts

namespace ReadOrder
open MessageSlots ClosureProgram

/- A2-COMMON-003. An ordinary wire operand enters its base frame
   through the first named member. That member must belong to an
   earlier completed position. Going up chooses the calling slot,
   never the point at which the parent will eventually return.
   A multi-member real group contributes one position. -/
def slotId : Slot → Nat
  | .field f => f.id
  | .choice c => c.group

def owner (f : Field) :=
  match f.role with
  | .arm g => g
  | _ => f.id

def index (m : MessageRules.Schema) (id : Nat) :=
  Catalogue.position slotId id (collect m.fields)

def before (m : MessageRules.Schema) (id : Nat) (cut : Option Nat) :=
  match index m id,cut with
  | none,_ => false
  | some _,none => true
  | some x,some stop =>
    match index m stop with
    | none => false
    | some y => decide (x < y)

theorem earlier (m : MessageRules.Schema) (id cut : Nat)
    (h : before m id (some cut) = true) :
    ∃ x y, index m id = some x ∧ index m cut = some y ∧ x < y := by
  cases hx : index m id with
  | none => simp [before,hx] at h
  | some x =>
    cases hy : index m cut with
    | none => simp [before,hx,hy] at h
    | some y => exact ⟨x,y,rfl,rfl,by simpa [before,hx,hy] using h⟩

theorem no_self (m : MessageRules.Schema) (id : Nat) :
    before m id (some id) = false := by
  cases hx : index m id <;> simp [before,hx]

inductive Edge (m : MessageRules.Schema) : Nat → Nat → Prop where
  | direct {i j} : before m i (some j) = true → Edge m i j
  | join {i j k} : Edge m i j → Edge m j k → Edge m i k

theorem acyclic {m : MessageRules.Schema} {i j : Nat} (h : Edge m i j) :
    ∃ x y, index m i = some x ∧ index m j = some y ∧ x < y := by
  induction h with
  | direct one => exact earlier _ _ _ one
  | join _ _ ih jk =>
    obtain ⟨x,y,hx,hy,l⟩ := ih
    obtain ⟨z,w,hz,hw,r⟩ := jk
    have eq := Option.some.inj (hy.symm.trans hz)
    subst z
    exact ⟨x,w,hx,hw,Nat.lt_trans l r⟩

theorem no_cycle (m : MessageRules.Schema) (i : Nat) : ¬ Edge m i i := by
  intro h
  obtain ⟨x,y,hx,hy,lt⟩ := acyclic h
  have eq := Option.some.inj (hx.symm.trans hy)
  omega

def entry (m : MessageRules.Schema) (cut : Option Nat) (name : Names.Word) :=
  (Codebooks.findBy Field.name m.fields name).any fun f => before m (owner f) cut

def ordered (s : SchemaOwners.Source) (r : CallPaths.Route)
    (m : MessageRules.Schema) (cut : Option Nat) (word : Names.Word) :=
  match Names.parse word with
  | none => false
  | some p =>
    match p.up with
    | 0 => entry m cut p.names.1
    | n+1 =>
      match r.calls.reverse[n]? with
      | none => false
      | some call =>
        s.messages.any fun outer =>
          outer.schema.fields.any fun f =>
            decide (f.id = call) && entry outer.schema (some (owner f)) p.names.1

theorem same_field {s : SchemaOwners.Source} {r : CallPaths.Route}
    {m : MessageRules.Schema} {word : Names.Word} {p : Names.Path} {f : Field}
    (parsed : Names.parse word = some p) (localName : p.up = 0)
    (found : Codebooks.findBy Field.name m.fields p.names.1 = some f) :
    ordered s r m (some (owner f)) word = false := by
  simp [ordered,parsed,localName,entry,found,no_self]

abbrev Check := Operands.Binding → Bool

def needs (ok : Check) (x : Expressions.Result) :=
  x.needs.all fun n => match n with
    | .field b => ok b
    | _ => true

def formula (ok : BranchFacts.Permit) (a : Operands.Site) (n : Nat) (t : Vocabulary.Tree) :=
  (Expressions.analyze a n t).isSome && BranchFacts.valid ok a n [] t

def boundary (ok : BranchFacts.Permit) (a : Operands.Site) (n : Nat) (p : FrameRules.Parameters) :=
  match p.source with
  | .length t => formula ok a n t
  | _ => true

def listInputs (ok : Check) (p : ListOptions.Policy) :=
  p.logical.toList.all (fun x => ok x.1) &&
    match p.mode with
    | .counted (.viaField b _) => ok b
    | _ => true

def fieldsOK (gate : BranchFacts.Permit) (send : Bool) (i : Input) (p : Program) (f : Field) :=
  let d := i.site f.id
  let conditions := GuardOrigins.guards p send f.id
  let ok := BranchFacts.grant gate conditions
  let guardSite := if send then d.guards.send else d.guards.receive
  (field i p.items f).any fun x =>
    match x with
    | .delegated _ =>
      ((NativeFields.frame d i.depth (NativeFields.byOwner d p.items)).bind id).any
        (boundary ok d.here i.depth)
    | .localBody b =>
      b.boundary.toList.all (boundary ok d.here i.depth) &&
      b.repetition.toList.all (listInputs (ok [])) &&
      conditions.all (formula gate guardSite i.depth) &&
      b.deriveValue.toList.all fun v => match v.binding with
        | .computed t _ => formula ok d.here i.depth t
        | .measured _ id => decide (id ≠ f.id)

def groupOK (ok : BranchFacts.Permit) (i : Input) (p : Program) (ev : ChoiceUse.Evidence)
    (g : ChoiceUse.Group) :=
  let site := ev.operands g.choice.group
  (ChoiceUse.check i p ev g).any fun b =>
    b.params.keys.all (formula ok site i.depth) &&
      match b.mode with
      | .direct _ => true
      | .named _ _ obj =>
        obj.source.all fun row => row.frame.toList.all (boundary ok site i.depth)

def exitTest (ok : Check) : ExitTests.Formula → Bool
  | .ordinary _ x => needs ok x
  | .compare _ _ _ => true
  | .neg x => exitTest ok x
  | .conj x y | .disj x y => exitTest ok x && exitTest ok y
  | .branch x y z => exitTest ok x && exitTest ok y && exitTest ok z

def exitsOK (ok : Check) (xs : CheckPlans.Plan) :=
  xs.all fun p => match p.2 with
    | .test t => exitTest ok t
    | .exclusive bs => bs.all ok
    | .ordered _ _ _ _ _ _ => true

def message (s : SchemaOwners.Source) (r : CallPaths.Route) (send : Bool)
    (i : Input) (p : Program) (ev : ChoiceUse.Evidence) (m : SchemaOwners.Message)
    (exits : CheckPlans.Context) :=
  let earlier := fun cut under (b : Operands.Binding) =>
    ordered s r m.schema cut b.spelling && GuardOrigins.safe s p send i.depth r m.schema under b
  m.schema.fields.all (fun f =>
    fieldsOK (earlier (some (owner f))) send i p f) &&
  (ChoiceUse.groups m).all (fun g => groupOK (earlier (some g.choice.group)) i p ev g) &&
  (CheckPlans.build exits send (MessageRules.checks m.schema p.items)).any (exitsOK (earlier none []))

theorem dependency (ok : Check) (x : Expressions.Result) (h : needs ok x = true)
    (b : Operands.Binding) (hb : Expressions.Need.field b ∈ x.needs) : ok b = true :=
  List.all_eq_true.mp h _ hb

end ReadOrder
