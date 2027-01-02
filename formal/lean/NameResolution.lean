import TextLookup
import SourceDecl
import Lexical
import InstanceReads
import IndexedSites
import IndexedRefs
import Guards
import SchemaReads
import ClosureProgram

/- A2-COMMON-003 verification. A dictionary interns spelling tokens;
   field identity is resolved per frame by SourceDecl.members and the
   directional lexical lookup. Same-named fields in different messages
   therefore retain distinct FieldIds. -/
namespace NameResolution

open Names TextLookup SourceDecl Lexical Declarations Codebooks
open SchemaReads ClosureProgram SchemaOwners MessageSlots Vocabulary

/-- Two messages share one spelling but have distinct FieldIds. -/
def sameNameSource : SourceDecl.Source where
  members f := match f.index with
    | 0 => [⟨0⟩]
    | 1 => [⟨1⟩]
    | _ => []
  field i := match i.index with
    | 0 => ⟨42, [], .scalar 0, [], 0⟩
    | _ => ⟨42, [], .scalar 0, [], 0⟩

def sameNameCheck : Check :=
  { source := sameNameSource
    activation := fun _ => ⟨0, []⟩
    purpose := .value 0
    consumer := ⟨[], 1⟩
    rank := id }

def causeDict : Dictionary := [("cause".toList, 42)]

theorem case1_dictionary :
    (causeDict.map Prod.fst).Nodup ∧ (causeDict.map Prod.snd).Nodup ∧
    intern causeDict ["cause".toList] = some [42] ∧
    pathRead causeDict sameNameCheck 0 [] "cause".toList = some 0 ∧
    pathRead causeDict sameNameCheck 1 [] "cause".toList = some 1 := by
  decide

theorem case1_lookup :
    Lexical.lookup sameNameCheck 0 [] 0 [42] = some 0 ∧
    Lexical.lookup sameNameCheck 1 [] 0 [42] = some 1 := by
  decide

/-- Parent/child shadowing, explicit ancestor and no outward fallback. -/
def shadowSource : SourceDecl.Source where
  members f := match f.index with
    | 0 => [⟨0⟩, ⟨1⟩, ⟨3⟩]
    | 1 => [⟨2⟩]
    | _ => []
  field i := match i.index with
    | 0 => ⟨42, [], .scalar 0, [], 0⟩
    | 1 => ⟨7, [], .message ⟨1⟩, [], 0⟩
    | 2 => ⟨42, [], .scalar 0, [], 0⟩
    | _ => ⟨9, [], .scalar 0, [], 0⟩

def shadowCheck : Check :=
  { source := shadowSource
    activation := fun _ => ⟨0, []⟩
    purpose := .value 0
    consumer := ⟨[], 1⟩
    rank := id }

theorem case2_shadow :
    Lexical.lookup shadowCheck 0 [1] 0 [42] = some 2 := by decide

theorem case3_ancestor :
    Lexical.lookup shadowCheck 0 [1] 1 [42] = some 0 := by decide

theorem case4_no_fallback :
    Lexical.lookup shadowCheck 0 [1] 0 [9] = none ∧
    Lexical.lookup shadowCheck 0 [1] 1 [9] = some 3 := by decide

/-- Duplicate declarations in one lexical scope are rejected. -/
def duplicateSource : SourceDecl.Source where
  members f := if f.index = 0 then [⟨0⟩, ⟨1⟩] else []
  field _ := ⟨42, [], .scalar 0, [], 0⟩

def duplicateCheck : Check :=
  { source := duplicateSource
    activation := fun _ => ⟨0, []⟩
    purpose := .value 0
    consumer := ⟨[], 1⟩
    rank := id }

theorem case5_duplicate :
    Lexical.lookup duplicateCheck 0 [] 0 [42] = none := by decide

/-- Two parent call sites reuse one message type/frame. -/
def reuseSource : SourceDecl.Source where
  members f := match f.index with
    | 0 => [⟨0⟩, ⟨1⟩]
    | 1 => [⟨2⟩]
    | _ => []
  field i := match i.index with
    | 0 => ⟨7, [], .message ⟨1⟩, [], 0⟩
    | 1 => ⟨8, [], .message ⟨1⟩, [], 0⟩
    | _ => ⟨9, [], .scalar 0, [], 0⟩

def reuseCheck : Check :=
  { source := reuseSource
    activation := fun _ => ⟨0, []⟩
    purpose := .value 0
    consumer := ⟨[], 1⟩
    rank := id }

def reuseContext : InstanceReads.Context := ⟨fun _ => none, fun _ _ => 0⟩

theorem case6_reused_type :
    InstanceReads.read reuseContext reuseCheck 0 [(0, 0)]
      [("cause".toList, 9)] "cause".toList = some ⟨2, [(0, 0)]⟩ ∧
    InstanceReads.read reuseContext reuseCheck 0 [(1, 0)]
      [("cause".toList, 9)] "cause".toList = some ⟨2, [(1, 0)]⟩ ∧
    Guards.key reuseCheck [(0, 0)] 2 ≠ Guards.key reuseCheck [(1, 0)] 2 := by
  decide

def reusePresent (ev : Nat) : Check :=
  { reuseCheck with
    activation := fun i => if i = 2 then ⟨ev, []⟩ else ⟨0, []⟩
    purpose := .present
    consumer := ⟨[], 10⟩ }

theorem case6_distinct_activation_events :
    InstanceReads.read reuseContext (reusePresent 3) 0 [(0, 0)]
      [("cause".toList, 9)] "cause".toList = some ⟨2, [(0, 0)]⟩ ∧
    InstanceReads.read reuseContext (reusePresent 7) 0 [(1, 0)]
      [("cause".toList, 9)] "cause".toList = some ⟨2, [(1, 0)]⟩ ∧
    Guards.key (reusePresent 3) [(0, 0)] 2 ≠
      Guards.key (reusePresent 7) [(1, 0)] 2 := by decide

/-- Sibling scope is not visible; repeated traversal is rejected. -/
def siblingSource : SourceDecl.Source where
  members f := match f.index with
    | 0 => [⟨0⟩, ⟨1⟩]
    | 1 => [⟨2⟩]
    | 2 => [⟨3⟩]
    | _ => []
  field i := match i.index with
    | 0 => ⟨7, [], .message ⟨1⟩, [], 0⟩
    | 1 => ⟨8, [], .message ⟨2⟩, [], 0⟩
    | 2 => ⟨9, [], .scalar 0, [], 0⟩
    | _ => ⟨10, [], .scalar 0, [], 0⟩

def siblingCheck : Check :=
  { source := siblingSource
    activation := fun _ => ⟨0, []⟩
    purpose := .value 0
    consumer := ⟨[], 1⟩
    rank := id }

theorem case7_sibling_and_repeat :
    Lexical.lookup siblingCheck 0 [0] 0 [9] = some 2 ∧
    Lexical.lookup siblingCheck 0 [0] 0 [10] = none ∧
    Lexical.lookup siblingCheck 0 [1] 0 [10] = some 3 ∧
    Operands.bind Operands.repeatedDemo "items.value".toList false = none ∧
    Operands.bind Operands.repeatedDemo "../items.value".toList true = none ∧
    Operands.bind {Operands.demo with calls := [1]} "value".toList false = none := by
  decide

/-- REF and PRESENT use different availability conditions and shapes. -/
theorem case8_ref_present :
    Operands.bind Operands.demo "child".toList false = none ∧
    (Operands.bind Operands.demo "child".toList true).isSome = true ∧
    Operands.bind {Operands.demo with consumer := ⟨[], 1⟩} "child.value".toList false = none ∧
    (Operands.bind {Operands.demo with consumer := ⟨[], 1⟩} "child".toList true).isSome = true := by
  decide

/- Real SchemaReads instance with two messages sharing one field spelling. -/

def fA : MessageSlots.Field := ⟨0, 0, "cause".toList, .plain⟩
def fB : MessageSlots.Field := ⟨1, 0, "cause".toList, .plain⟩

def dummyNative : NativeFields.Field :=
  ⟨.boolean none, .singular, none, none, none, none, none⟩

def dummyMatchSchema : MatchPaths.Schema :=
  ⟨SourceDecl.exampleSource, [], fun _ => none, fun _ => false⟩

def dummyExitCtx : ExitTests.Context :=
  ⟨dummyMatchSchema, 0, Operands.demo, 0⟩

def dummyCheckCtx : CheckPlans.Context :=
  ⟨dummyExitCtx, fun _ => []⟩

def msgSchema (id : Nat) (f : MessageSlots.Field) : MessageRules.Schema :=
  ⟨id, [f], [], dummyCheckCtx, dummyCheckCtx⟩

def msgA : SchemaOwners.Message :=
  ⟨0, ("A".toList, []), msgSchema 0 fA⟩

def msgB : SchemaOwners.Message :=
  ⟨1, ("B".toList, []), msgSchema 1 fB⟩

def src : SchemaOwners.Source :=
  ⟨⟨[0], fun _ => [], []⟩, 0, fun _ => 0, [msgA, msgB], []⟩

def dummyProfile : ProfileOptions.Profile :=
  ⟨0, [], none, [], .root ⟨0, ("A".toList, []), 0⟩⟩

def program : Program :=
  ⟨[], dummyProfile, [], [],
    [⟨fA, .localBody dummyNative⟩, ⟨fB, .localBody dummyNative⟩]⟩

def events : Events :=
  ⟨[("cause".toList, 42)], fun _ => [], fun _ => [], fun _ => 0,
    fun _ => ⟨0, []⟩, id⟩

def dummySiteInfo : NativeFields.SiteInfo :=
  ⟨0, .boolean, .singular, false,
    ⟨Operands.demo, Operands.demo⟩, Operands.demo, fun _ _ => 0, 0⟩

def input : ClosureProgram.Input :=
  ⟨src, fun _ => [], Operands.demo, [], fun _ => dummySiteInfo,
    fun _ => none, [], 0, []⟩

theorem covers_two_same_named_messages :
    covers program events = true ∧ token events "cause".toList = 42 := by
  decide

theorem members_two_frames :
    SchemaReads.members src ⟨0⟩ = [FieldId.mk 0] ∧
    SchemaReads.members src ⟨1⟩ = [FieldId.mk 1] := by
  constructor <;> rfl

theorem node_names :
    (SchemaReads.node program events ⟨0⟩).name = 42 ∧
    (SchemaReads.node program events ⟨1⟩).name = 42 := by
  decide

def sameCheck : Lexical.Check :=
  { source := SchemaReads.lexical input program events
    activation := events.activation
    purpose := .present
    consumer := ⟨[], 1⟩
    rank := id }

theorem same_token_two_field_ids :
    Lexical.lookup sameCheck 0 [] 0 [42] = some 0 ∧
    Lexical.lookup sameCheck 1 [] 0 [42] = some 1 := by
  decide

/-- The interned symbol for a spelling is frame-independent. -/
theorem token_exact {e : SchemaReads.Events} {w : Names.Word} {k : Nat}
    (hd : (e.dictionary.map Prod.fst).Nodup) (hm : (w,k) ∈ e.dictionary) :
    SchemaReads.token e w = k := by
  simp only [SchemaReads.token]
  rw [(Codebooks.search Prod.fst e.dictionary w (w,k) hd).mpr ⟨hm, rfl⟩]
  rfl

/-- Under covers, a node's interned name is the slot name's token. -/
theorem node_name {p : ClosureProgram.Program} {e : SchemaReads.Events}
    {x : SchemaReads.Slot} (ok : SchemaReads.covers p e = true) (hx : x ∈ p.slots) :
    (SchemaReads.node p e ⟨x.1.id⟩).name = SchemaReads.token e x.1.name := by
  simp only [SchemaReads.covers, Bool.and_eq_true, decide_eq_true_eq] at ok
  have found : SchemaReads.slot p x.1.id = some x :=
    (Codebooks.search SchemaReads.owner p.slots x.1.id x ok.1.1).mpr ⟨hx, rfl⟩
  simp [SchemaReads.node, found]

/-- One symbol may resolve to distinct FieldIds in two frames. -/
theorem step_same_symbol_two_frames {s : SourceDecl.Source} {u : Use} {r : Nat → Nat}
    {f g k i j : Nat} (hi : candidates s f k = [i]) (hj : candidates s g k = [j])
    (ai : Available (s.field ⟨i⟩) u r) (aj : Available (s.field ⟨j⟩) u r) :
    Declarations.step (environment s u r) f k = some i ∧
    Declarations.step (environment s u r) g k = some j :=
  ⟨(source_step s u r f k i).mpr ⟨hi, ai⟩,
   (source_step s u r g k j).mpr ⟨hj, aj⟩⟩

/-- Two slots in different messages may share one spelling and token
    while retaining distinct FieldIds. -/
theorem shared_spelling_two_slots {p : ClosureProgram.Program} {e : SchemaReads.Events}
    {x y : SchemaReads.Slot} (ok : SchemaReads.covers p e = true)
    (hx : x ∈ p.slots) (hy : y ∈ p.slots) (same : x.1.name = y.1.name) :
    (SchemaReads.node p e ⟨x.1.id⟩).name = (SchemaReads.node p e ⟨y.1.id⟩).name ∧
    SchemaReads.token e x.1.name = SchemaReads.token e y.1.name := by
  constructor
  · rw [node_name ok hx, node_name ok hy, same]
  · rw [same]

end NameResolution
