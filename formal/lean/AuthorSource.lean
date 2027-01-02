import A2Contract
import DescriptorReady
import Spellings

namespace AuthorSource
open AuthorFields OptionTrees OptionGroups Imports

/- A2-COMMON-001 third-round upstream construction.

   An `Authoring` is a source-level author declaration: a pinned schema
   and import graph, the existing `AuthorFields.Environment`, field
   intents, and independently supplied resolution evidence.  `requests`
   and `toInput` are functions of that data; the constructed requests are
   not a premise.  `Legal` mentions neither `ClosureProgram.load`,
   `LinkedSchema.interpret`, nor `LinkedSchema.Admitted`.

   The header declarations (profile, message, choice) are supplied as
   already-resolved requests; field-level requests are generated from the
   `AuthorFields.Intent` values and their `Environment`.  This is the
   minimal interface needed to connect the abstract intent layer to the
   option-tree layer. -/

structure Authoring where
  environment : AuthorFields.Environment
  source : SchemaOwners.Source
  groups : List Nat
  intents : List AuthorFields.Intent
  declarationRequests : List OptionTrees.Request
  fileOf : Nat → Nat
  location : Nat → Nat
  /-- Resolved spelling token for each owner and option extension. -/
  spellOf : Nat → OptionGroups.Extension → Nat
  packages : Nat → List Nat
  entry : Operands.Site
  entryKeys : List ObjectRows.Key
  sites : Nat → NativeFields.SiteInfo
  externalUse : Nat → Option DelegateRules.Use
  contracts : List DelegateRules.Contract
  choice : ChoiceUse.Evidence

def fields (s : Authoring) : List MessageSlots.Field :=
  ClosureProgram.fields s.source

/-- One resolved extension request produced by a field intent. -/
def atomRequest (s : Authoring) (owner : Nat)
    (a : Spellings.Atom Vocabulary.Tree) :
    OptionTrees.Request :=
  let item := PrimitiveOptions.serialize a
  ⟨s.fileOf owner,s.location owner,owner,.field,
    s.spellOf owner (Spellings.label a),[],
    ⟨(Vocabulary.extensionSpec item.1).1,item.2⟩⟩

/-- The field-level requests generated directly from an `AuthorFields.Intent`. -/
def intentRequests (s : Authoring) (x : AuthorFields.Intent) :
    List OptionTrees.Request :=
  let slot := Types.author x.element (AuthorFields.term s.environment x)
  (Spellings.printSlot slot).map (atomRequest s x.field.id)

def requests (s : Authoring) : List OptionTrees.Request :=
  s.declarationRequests ++ s.intents.flatMap (intentRequests s)

def toInput (s : Authoring) : ClosureProgram.Input :=
  ⟨s.source,s.packages,s.entry,s.entryKeys,s.sites,s.externalUse,s.contracts,
    s.environment.depth,requests s⟩

def toAuthor (s : Authoring) : AuthorLegal.Author :=
  ⟨toInput s,s.choice⟩

/-- The deterministic post-certification stages, with every annotation
    supplied as an independently checkable source-level obligation. -/
structure Assembly (s : Authoring) (items : List OptionTrees.Item) where
  entry : ProfileOptions.Profile
  entryOK : ProfileOptions.select (ClosureProgram.profile (toInput s))
    s.environment.depth items = some entry
  enums : List (SchemaOwners.Enumeration × Types.EnumTable)
  enumsOK : CheckPlans.annotate (ClosureProgram.enumerationUse items)
    s.source.enums = some enums
  messages : List (SchemaOwners.Message × MessageRules.Plan)
  messagesOK : CheckPlans.annotate (ClosureProgram.message items)
    s.source.messages = some messages
  slots : List (MessageSlots.Field × ClosureProgram.Binding)
  slotsOK : CheckPlans.annotate (ClosureProgram.field (toInput s) items)
    (fields s) = some slots

def Assembly.program {s : Authoring} {items : List OptionTrees.Item}
    (a : Assembly s items) : ClosureProgram.Program :=
  ⟨items,a.entry,a.enums,a.messages,a.slots⟩

/-- Source-level legality.  Imports, extension compatibility and singleton
    binding are exactly `OptionTrees.Valid`; host capacity and intent
    well-formedness are independent checks; interpretation success is not
    mentioned. -/
def Legal (s : Authoring) : Prop :=
  (∀ x ∈ s.intents, AuthorFields.Legal s.environment x) ∧
  (∀ x ∈ s.intents,
    ∀ a ∈ Spellings.printSlot (Types.author x.element
      (AuthorFields.term s.environment x)),
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        (s.fileOf x.field.id)
        (s.spellOf x.field.id (Spellings.label a)) = [Spellings.label a]) ∧
  MessageSlots.ready (fields s) s.groups = true ∧
  (MessageSlots.groupIds (MessageSlots.collect (fields s))).Nodup ∧
  ∃ items : List OptionTrees.Item,
    OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requests s) items ∧
    SchemaOwners.closed s.source items = true ∧
    ∃ a : Assembly s items,
      ImportRanks.ClosedDAG
        (LinkedSchema.graph s.source (Assembly.program a)) ∧
      LinkedSchema.dispatch (toInput s) (Assembly.program a) = true ∧
      OrderedGroups.verified s.source (Assembly.program a) = true ∧
      ∀ g ∈ ChoiceUse.allGroups s.source,
        ∃ b, ChoiceUse.check (toInput s) (Assembly.program a) s.choice g = some b

theorem assemble_of_assembly (s : Authoring) (items : List OptionTrees.Item)
    (a : Assembly s items) :
    AuthorLegal.assemble (toInput s) items = some (Assembly.program a) := by
  have he : CheckPlans.annotate (ClosureProgram.enumerationUse items)
      (toInput s).source.enums = some a.enums := by
    simpa only [toInput] using a.enumsOK
  have hm : CheckPlans.annotate (ClosureProgram.message items)
      (toInput s).source.messages = some a.messages := by
    simpa only [toInput] using a.messagesOK
  have hs : CheckPlans.annotate (ClosureProgram.field (toInput s) items)
      (ClosureProgram.fields (toInput s).source) = some a.slots := by
    simpa only [toInput,fields] using a.slotsOK
  unfold AuthorLegal.assemble
  have hd : (toInput s).depth = s.environment.depth := rfl
  rw [hd,a.entryOK,he,hm,hs]
  rfl

theorem certify_of_legal (s : Authoring) (h : Legal s) :
    OptionTrees.certify s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requests s) =
      some (Classical.choose h.2.2.2.2) :=
  (OptionTrees.certified _ _ _ _ _ _).mpr
    (Classical.choose_spec h.2.2.2.2).1

theorem groupBounds_of_checks (i : ClosureProgram.Input) (p : ClosureProgram.Program)
    (e : ChoiceUse.Evidence) (gs : List ChoiceUse.Group)
    (h : ∀ g ∈ gs, ∃ b, ChoiceUse.check i p e g = some b) :
    ∃ bounds, AuthorLegal.groupBounds i p e gs = some bounds := by
  induction gs with
  | nil => exact ⟨[],rfl⟩
  | cons g gs ih =>
    obtain ⟨b,hb⟩ := h g (by simp)
    obtain ⟨bounds,hbounds⟩ := ih (fun x hx => h x (List.mem_cons_of_mem _ hx))
    exact ⟨(g,b) :: bounds,by simp [AuthorLegal.groupBounds,hb,hbounds]⟩

/-- The upstream construction: every legal source authoring produces an
    `AuthorLegal.Author` satisfying the independent legality predicate. -/
theorem toAuthor_legal (s : Authoring) (h : Legal s) :
    AuthorLegal.Legal (toAuthor s) := by
  rcases h with
    ⟨hintents,hspell,hhost,hreal,items,hvalid,hclosed,a,hdag,hdisp,horder,hchecks⟩
  have hcert : OptionTrees.certify s.source.graph
      (ImportRanks.rank s.source.graph) s.source.root s.environment.depth
      (requests s) = some items :=
    (OptionTrees.certified _ _ _ _ _ _).mpr hvalid
  have hassemble := assemble_of_assembly s items a
  obtain ⟨bounds,hbounds⟩ := groupBounds_of_checks (toInput s)
    (Assembly.program a) s.choice (ChoiceUse.allGroups s.source) hchecks
  unfold AuthorLegal.Legal
  dsimp only [toAuthor,toInput,fields] at *
  rw [hcert]
  dsimp only
  rw [hassemble]
  dsimp only
  refine ⟨hclosed,hdag,hdisp,horder,?_⟩
  rw [hbounds]
  trivial

/-- Every legal source authoring has a unique admitted interpretation,
    and its faithful printed spelling admits the same schema. -/
theorem contract (s : Authoring) (h : Legal s) :
    (∃ sch : LinkedSchema.Schema,
      LinkedSchema.interpret (toInput s) s.choice = some sch) ∧
    (∀ sch t : LinkedSchema.Schema,
      LinkedSchema.interpret (toInput s) s.choice = some sch →
      LinkedSchema.interpret (toInput s) s.choice = some t → sch = t) ∧
    (∃ (sch : LinkedSchema.Schema) (xs : List OptionTrees.Request),
      LinkedSchema.interpret (toInput s) s.choice = some sch ∧
      LinkedSchema.interpret {toInput s with requests := xs} s.choice = some sch) := by
  have hc := A2Contract.author_contract (toAuthor s)
  obtain ⟨hiff,huniq,hrej,hspell⟩ := hc
  have hl := toAuthor_legal s h
  exact ⟨hiff.mp hl,
    fun sch t hs ht => huniq sch t hs ht,
    hspell hl⟩

theorem interpretation_exists (s : Authoring) (h : Legal s) :
    ∃ sch : LinkedSchema.Schema,
      LinkedSchema.interpret (toInput s) s.choice = some sch :=
  (contract s h).1

theorem interpretation_unique (s : Authoring) {sch t : LinkedSchema.Schema}
    (hs : LinkedSchema.interpret (toInput s) s.choice = some sch)
    (ht : LinkedSchema.interpret (toInput s) s.choice = some t) : sch = t :=
  A2Contract.legal_interpretation_unique (toAuthor s) hs ht

/-- Rejection of an illegal constructed author is exactly failure to
    publish an interpretation, using the existing `A2Contract` result. -/
theorem rejected (s : Authoring) (hn : ¬ AuthorLegal.Legal (toAuthor s)) :
    LinkedSchema.interpret (toInput s) s.choice = none :=
  A2Contract.illegal_rejected (toAuthor s) hn

/-- Reused option semantics over the generated request list: an option
    value is either the supplied default (absence) or a unique explicit
    assignment; two assignments to one key have no value. -/
theorem option_read_exact (s : Authoring) (h : Legal s)
    (key : OptionGroups.Key) (d : Option OptionTrees.Value)
    (y : Option OptionTrees.Value) :
    OptionGroups.readOne
        (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
        (requests s) key d = some y ↔
      ∃ items : List OptionTrees.Item,
        OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
          s.source.root s.environment.depth (requests s) items ∧
        OptionGroups.Binds
          (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
          (requests s) items ∧
        Declarations.Meaning d (OptionGroups.values key items) y := by
  simpa only [toAuthor,toInput] using
    A2Contract.legal_option_read_exact (toAuthor s) (toAuthor_legal s h) key d y

theorem option_read_unique (s : Authoring) (key : OptionGroups.Key)
    (d : Option OptionTrees.Value) {x y : Option OptionTrees.Value}
    (hx : OptionGroups.readOne
      (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      (requests s) key d = some x)
    (hy : OptionGroups.readOne
      (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      (requests s) key d = some y) : x = y :=
  AuthorLegal.optionRead_unique _ _ _ _ hx hy

theorem absent_default (syms : OptionGroups.Symbols) (key : OptionGroups.Key)
    (d : Option OptionTrees.Value) :
    OptionGroups.readOne syms [] key d = some d := by
  simp [OptionGroups.readOne,OptionGroups.bindAll,OptionGroups.values,
    Declarations.slot]

theorem explicit_override (syms : OptionGroups.Symbols)
    (raw : List (OptionGroups.Raw OptionTrees.Value))
    (items : List OptionTrees.Item) (key : OptionGroups.Key)
    (d : Option OptionTrees.Value) (x : OptionTrees.Value)
    (hb : OptionGroups.Binds syms raw items)
    (hvals : OptionGroups.values key items = [x]) :
    OptionGroups.readOne syms raw key d = some (some x) := by
  rw [OptionGroups.meaning_exact]
  exact ⟨items,hb,by rw [hvals]; exact Declarations.Meaning.given x⟩

/-- Two assigned values at the same option key are rejected by the
    existing collision theorem, independent of any default. -/
theorem option_collision (s : Authoring) (key : OptionGroups.Key)
    (d : Option OptionTrees.Value)
    {b x : OptionGroups.Bound OptionTrees.Value}
    {before middle after : List (OptionGroups.Bound OptionTrees.Value)}
    (hb : OptionGroups.Binds
      (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      (requests s) (before ++ b :: (middle ++ x :: after)))
    (hkey : b.key = key) (hkey' : x.key = key) :
    OptionGroups.readOne
      (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      (requests s) key d = none :=
  AuthorLegal.optionRead_collision _ _ _ _ hb hkey hkey'

/-- Range/default constraints compose by intersection, unchanged from
    the existing A2 contract. -/
theorem constraint_intersection (a b c d n : Nat) :
    (∃ lo hi, Declarations.narrow a b c d = some (lo,hi) ∧
      lo ≤ n ∧ n ≤ hi) ↔
    (a ≤ n ∧ n ≤ b) ∧ (c ≤ n ∧ n ≤ d) :=
  AuthorLegal.option_constraint_intersection a b c d n

/- Nonempty upstream witness: the existing `ClosureExamples.single`
   declaration is rebuilt with its field request generated from an
   `AuthorFields.Intent` rather than supplied directly. -/
def witnessEnv : AuthorFields.Environment :=
  ⟨5,fun _ => Operands.demo,fun _ _ => "",fun _ => 0,⟨[],[],[]⟩⟩

def witnessIntent : AuthorFields.Intent :=
  ⟨⟨7,2,"a".toList,.plain⟩,.unsigned 32 8 none,.singular⟩

def witnessAuthoring : Authoring :=
  { environment := witnessEnv
    source := ClosureExamples.source [⟨7,2,"a".toList,.plain⟩] []
    groups := []
    intents := [witnessIntent]
    declarationRequests := [ClosureExamples.root,ClosureExamples.sequence]
    fileOf := fun _ => 0
    location := fun _ => 3
    spellOf := fun _ e => if e = .bits then 3 else 0
    packages := fun _ => [1]
    entry := Operands.demo
    entryKeys := []
    sites := fun _ => NativeFields.demo
    externalUse := fun _ => none
    contracts := []
    choice := ClosureExamples.evidence }

theorem witness_intent_requests :
    intentRequests witnessAuthoring witnessIntent = [ClosureExamples.width 7] := by
  simp [intentRequests,atomRequest,witnessAuthoring,witnessIntent,witnessEnv,
    AuthorFields.term,AuthorFields.spellUse,Types.author,Types.spell,
    Spellings.printSlot,PrimitiveOptions.serialize,PrimitiveOptions.payload,
    Spellings.label,Vocabulary.extensionSpec,ClosureExamples.width]

theorem witness_requests :
    requests witnessAuthoring = ClosureExamples.single.requests := by
  change [ClosureExamples.root,ClosureExamples.sequence] ++
    [witnessIntent].flatMap (intentRequests witnessAuthoring) =
    [ClosureExamples.root,ClosureExamples.sequence,ClosureExamples.width 7]
  simp [witness_intent_requests]

theorem witness_input : toInput witnessAuthoring = ClosureExamples.single := by
  unfold toInput witnessAuthoring
  rfl

theorem witness_author : toAuthor witnessAuthoring = AuthorLegal.witness := by
  simp only [toAuthor,AuthorLegal.witness,witness_input]
  rfl

theorem witness_intent_legal :
    AuthorFields.Legal witnessEnv witnessIntent := by
  refine ⟨?_,by decide,by decide,by decide,trivial,?_⟩
  · simp [witnessEnv,witnessIntent,FreshHosts.Fits,FreshHosts.available,
      Names.nameOK,Names.initial,Names.allowed]
  · exact DescriptorReady.generated witnessEnv (by decide) witnessIntent
      (by decide) (by decide) trivial

theorem witness_cert_isSome :
    (OptionTrees.certify (toInput witnessAuthoring).source.graph
      (ImportRanks.rank (toInput witnessAuthoring).source.graph)
      (toInput witnessAuthoring).source.root (toInput witnessAuthoring).depth
      (requests witnessAuthoring)).isSome = true := by
  rw [witness_input]
  decide

theorem witness_cert_exists :
    ∃ items : List OptionTrees.Item,
      OptionTrees.certify (toInput witnessAuthoring).source.graph
        (ImportRanks.rank (toInput witnessAuthoring).source.graph)
        (toInput witnessAuthoring).source.root (toInput witnessAuthoring).depth
        (requests witnessAuthoring) = some items :=
  Option.isSome_iff_exists.mp witness_cert_isSome

noncomputable def witnessItems : List OptionTrees.Item :=
  Classical.choose witness_cert_exists

theorem witness_cert :
    OptionTrees.certify (toInput witnessAuthoring).source.graph
      (ImportRanks.rank (toInput witnessAuthoring).source.graph)
      (toInput witnessAuthoring).source.root (toInput witnessAuthoring).depth
      (requests witnessAuthoring) = some witnessItems :=
  Classical.choose_spec witness_cert_exists

theorem witness_load_exists :
    ∃ p : ClosureProgram.Program,
      ClosureProgram.load (toInput witnessAuthoring) = some p := by
  have hpos : (LinkedSchema.interpret (toInput witnessAuthoring)
      (ClosureExamples.evidence)).isSome = true := by
    simpa only [witness_input] using ClosureExamples.positive
  unfold LinkedSchema.interpret at hpos
  cases h : ClosureProgram.load (toInput witnessAuthoring) with
  | none => simp [h] at hpos
  | some p => exact ⟨p,rfl⟩

noncomputable def witnessProgram : ClosureProgram.Program :=
  Classical.choose witness_load_exists

theorem witness_load :
    ClosureProgram.load (toInput witnessAuthoring) = some witnessProgram :=
  Classical.choose_spec witness_load_exists

noncomputable def witnessAssembly :
    Assembly witnessAuthoring witnessItems := by
  classical
  let p := witnessProgram
  have hp : ClosureProgram.load (toInput witnessAuthoring) = some p := witness_load
  have hI := (ClosureProgram.load_exact _ _).mp hp
  let r := Classical.choose hI.1
  have hv : OptionTrees.Valid witnessAuthoring.source.graph r
      witnessAuthoring.source.root witnessAuthoring.environment.depth
      (requests witnessAuthoring) p.items := Classical.choose_spec hI.1
  have hpentry := hI.2.2.1
  have hmapE := hI.2.2.2.1
  have hokE := hI.2.2.2.2.1
  have hmapM := hI.2.2.2.2.2.1
  have hokM := hI.2.2.2.2.2.2.1
  have hmapS := hI.2.2.2.2.2.2.2.1
  have hokS := hI.2.2.2.2.2.2.2.2
  have hvW : OptionTrees.Valid witnessAuthoring.source.graph
      (ImportRanks.rank witnessAuthoring.source.graph)
      witnessAuthoring.source.root witnessAuthoring.environment.depth
      (requests witnessAuthoring) witnessItems :=
    (OptionTrees.certified _ _ _ _ _ _).mp witness_cert
  have hitems : p.items = witnessItems :=
    (OptionTrees.unique hvW hv).symm
  rw [hitems] at hpentry hokE hokM hokS
  have he : CheckPlans.annotate
      (ClosureProgram.enumerationUse witnessItems)
      witnessAuthoring.source.enums = some p.enums :=
    (CheckPlans.aligned _ _ _).mpr ⟨hmapE,hokE⟩
  have hm : CheckPlans.annotate
      (ClosureProgram.message witnessItems)
      witnessAuthoring.source.messages = some p.messages :=
    (CheckPlans.aligned _ _ _).mpr
      ⟨hmapM,fun m hm => (MessageRules.prepare_exact _ _ _).mpr (hokM m hm)⟩
  have hs : CheckPlans.annotate
      (ClosureProgram.field (toInput witnessAuthoring) witnessItems)
      (fields witnessAuthoring) = some p.slots :=
    (CheckPlans.aligned _ _ _).mpr ⟨hmapS,hokS⟩
  exact
    { entry := p.entry
      entryOK := hpentry
      enums := p.enums
      enumsOK := he
      messages := p.messages
      messagesOK := hm
      slots := p.slots
      slotsOK := hs }

theorem witness_program_items : witnessProgram.items = witnessItems := by
  have hvW : OptionTrees.Valid witnessAuthoring.source.graph
      (ImportRanks.rank witnessAuthoring.source.graph)
      witnessAuthoring.source.root witnessAuthoring.environment.depth
      (requests witnessAuthoring) witnessItems :=
    (OptionTrees.certified _ _ _ _ _ _).mp witness_cert
  have hI := (ClosureProgram.load_exact _ _).mp witness_load
  let r := Classical.choose hI.1
  have hv : OptionTrees.Valid witnessAuthoring.source.graph r
      witnessAuthoring.source.root witnessAuthoring.environment.depth
      (requests witnessAuthoring) witnessProgram.items :=
    Classical.choose_spec hI.1
  exact (OptionTrees.unique hvW hv).symm

theorem witness_interpret_exists :
    ∃ sch : LinkedSchema.Schema,
      LinkedSchema.interpret (toInput witnessAuthoring)
        witnessAuthoring.choice = some sch := by
  have hpos : (LinkedSchema.interpret (toInput witnessAuthoring)
      witnessAuthoring.choice).isSome = true := by
    simpa only [witnessAuthoring,witness_input] using ClosureExamples.positive
  exact Option.isSome_iff_exists.mp hpos

noncomputable def witnessSchema : LinkedSchema.Schema :=
  Classical.choose witness_interpret_exists

theorem witness_interpret :
    LinkedSchema.interpret (toInput witnessAuthoring)
      witnessAuthoring.choice = some witnessSchema :=
  Classical.choose_spec witness_interpret_exists

theorem witness_schema_program : witnessSchema.program = witnessProgram := by
  have h := witness_interpret
  unfold LinkedSchema.interpret at h
  rw [witness_load] at h
  simp only [Option.bind_some] at h
  split at h
  · obtain ⟨bounds,hb,h⟩ := (Codebooks.mapped _ _ _).mp h
    exact (congrArg LinkedSchema.Schema.program h).symm
  · contradiction

theorem witnessAssembly_program :
    Assembly.program witnessAssembly = witnessProgram := by
  unfold Assembly.program witnessAssembly
  dsimp only
  cases h : witnessProgram with
  | mk items entry enums messages slots =>
    have hi : items = witnessItems := by
      have h' := witness_program_items
      rw [h] at h'
      simpa using h'
    subst items
    rfl

theorem witness_legal : Legal witnessAuthoring := by
  have hadm := (LinkedSchema.acceptance _ _ _).mp witness_interpret
  have hclosed : SchemaOwners.closed witnessAuthoring.source witnessItems = true := by
    have hc := hadm.1.2.1
    rw [witness_schema_program,witness_program_items] at hc
    exact hc
  have hdag : ImportRanks.ClosedDAG
      (LinkedSchema.graph witnessAuthoring.source witnessProgram) := by
    simpa only [witness_schema_program] using hadm.2.1
  have hdisp : LinkedSchema.dispatch (toInput witnessAuthoring)
      witnessProgram = true := by
    simpa only [witness_schema_program] using hadm.2.2.1
  have horder : OrderedGroups.verified witnessAuthoring.source
      witnessProgram = true := by
    simpa only [witness_schema_program] using hadm.2.2.2.1
  have hchecks : ∀ g ∈ ChoiceUse.allGroups witnessAuthoring.source,
      ∃ b, ChoiceUse.check (toInput witnessAuthoring) witnessProgram
        witnessAuthoring.choice g = some b := by
    intro g hg
    have hmap := hadm.2.2.2.2.1
    have hcheck := hadm.2.2.2.2.2
    obtain ⟨x,hx,hxg⟩ := List.mem_map.mp (by rw [hmap]; exact hg)
    refine ⟨x.2,?_⟩
    rw [← hxg,← witness_schema_program]
    exact hcheck x hx
  have hchecks' : ∀ g ∈ ChoiceUse.allGroups witnessAuthoring.source,
      ∃ b, ChoiceUse.check (toInput witnessAuthoring)
        (Assembly.program witnessAssembly) witnessAuthoring.choice g = some b := by
    intro g hg
    obtain ⟨b,hb⟩ := hchecks g hg
    exact ⟨b,by simpa only [witnessAssembly_program] using hb⟩
  have hspell : ∀ x ∈ witnessAuthoring.intents,
      ∀ a ∈ Spellings.printSlot (Types.author x.element
        (AuthorFields.term witnessAuthoring.environment x)),
        Imports.symbols witnessAuthoring.source.graph
          (ImportRanks.rank witnessAuthoring.source.graph)
          (witnessAuthoring.fileOf x.field.id)
          (witnessAuthoring.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a] := by
    intro x hx a ha
    have hx' : x = witnessIntent := by simpa [witnessAuthoring] using hx
    subst x
    simp [witnessIntent,AuthorFields.term,AuthorFields.spellUse,Types.author,
      Types.spell,Spellings.printSlot] at ha
    subst ha
    decide
  refine ⟨?_,hspell,by decide,by decide,witnessItems,?_,hclosed,witnessAssembly,
    hdag,hdisp,horder,hchecks'⟩
  · intro x hx
    have hx' : x = witnessIntent := by simpa [witnessAuthoring] using hx
    subst x
    exact witness_intent_legal
  · exact (OptionTrees.certified _ _ _ _ _ _).mp witness_cert

theorem witness_author_legal : AuthorLegal.Legal (toAuthor witnessAuthoring) :=
  toAuthor_legal witnessAuthoring witness_legal

theorem witness_interpretation :
    ∃ sch : LinkedSchema.Schema,
      LinkedSchema.interpret (toInput witnessAuthoring)
        witnessAuthoring.choice = some sch :=
  interpretation_exists witnessAuthoring witness_legal

theorem witness_exists : ∃ s : Authoring, Legal s :=
  ⟨witnessAuthoring,witness_legal⟩

theorem not_legal_of_certify_false (s : Authoring)
    (h : (OptionTrees.certify s.source.graph
      (ImportRanks.rank s.source.graph) s.source.root s.environment.depth
      (requests s)).isSome = false) : ¬ Legal s := by
  intro hl
  obtain ⟨items,hvalid,_,_⟩ := hl.2.2.2.2
  have hc : OptionTrees.certify s.source.graph
      (ImportRanks.rank s.source.graph) s.source.root s.environment.depth
      (requests s) = some items :=
    (OptionTrees.certified _ _ _ _ _ _).mpr hvalid
  rw [hc] at h
  simp at h

def duplicateAuthoring : Authoring :=
  { witnessAuthoring with
    intents := []
    declarationRequests := [ClosureExamples.root,ClosureExamples.sequence,
      AuthorLegal.duplicateRequest 7,AuthorLegal.duplicateRequest 7] }

def conflictAuthoring : Authoring :=
  { witnessAuthoring with
    intents := []
    declarationRequests := [ClosureExamples.root,ClosureExamples.sequence,
      AuthorLegal.duplicateRequest 7,AuthorLegal.conflictRequest 7 9] }

theorem duplicate_cert_false :
    (OptionTrees.certify duplicateAuthoring.source.graph
      (ImportRanks.rank duplicateAuthoring.source.graph)
      duplicateAuthoring.source.root duplicateAuthoring.environment.depth
      (requests duplicateAuthoring)).isSome = false := by
  decide

theorem conflict_cert_false :
    (OptionTrees.certify conflictAuthoring.source.graph
      (ImportRanks.rank conflictAuthoring.source.graph)
      conflictAuthoring.source.root conflictAuthoring.environment.depth
      (requests conflictAuthoring)).isSome = false := by
  decide

theorem duplicate_not_legal : ¬ Legal duplicateAuthoring :=
  not_legal_of_certify_false duplicateAuthoring duplicate_cert_false

theorem conflict_not_legal : ¬ Legal conflictAuthoring :=
  not_legal_of_certify_false conflictAuthoring conflict_cert_false

theorem duplicate_toAuthor :
    toAuthor duplicateAuthoring = AuthorLegal.duplicateAuthor := by
  rfl

theorem conflict_toAuthor :
    toAuthor conflictAuthoring = AuthorLegal.conflictAuthor := by
  rfl

theorem duplicate_rejected :
    ¬ Legal duplicateAuthoring ∧
    LinkedSchema.interpret (toInput duplicateAuthoring)
        duplicateAuthoring.choice = none ∧
    ¬ ∃ s : LinkedSchema.Schema,
      LinkedSchema.Admitted (toInput duplicateAuthoring)
        duplicateAuthoring.choice s := by
  have hnAL : ¬ AuthorLegal.Legal (toAuthor duplicateAuthoring) := by
    rw [duplicate_toAuthor]
    exact AuthorLegal.duplicate_rejected.1
  exact ⟨duplicate_not_legal,
    A2Contract.illegal_rejected (toAuthor duplicateAuthoring) hnAL,
    AuthorLegal.no_admitted_of_not_legal (toAuthor duplicateAuthoring) hnAL⟩

theorem conflict_rejected :
    ¬ Legal conflictAuthoring ∧
    LinkedSchema.interpret (toInput conflictAuthoring)
        conflictAuthoring.choice = none ∧
    ¬ ∃ s : LinkedSchema.Schema,
      LinkedSchema.Admitted (toInput conflictAuthoring)
        conflictAuthoring.choice s := by
  have hnAL : ¬ AuthorLegal.Legal (toAuthor conflictAuthoring) := by
    rw [conflict_toAuthor]
    exact AuthorLegal.conflict_rejected.1
  exact ⟨conflict_not_legal,
    A2Contract.illegal_rejected (toAuthor conflictAuthoring) hnAL,
    AuthorLegal.no_admitted_of_not_legal (toAuthor conflictAuthoring) hnAL⟩

/- Intent-request certification: the field-level requests generated from
   legal intents bind under the resolved imported symbols and are formed
   at the enclosing depth.  The supplied header declarations are kept as
   a separate prefix, so the remaining whole-list obligation is explicit. -/

theorem binds_append {s : OptionGroups.Symbols} {xs ys : List (OptionGroups.Raw α)}
    {as bs : List (OptionGroups.Bound α)}
    (hx : OptionGroups.Binds s xs as) (hy : OptionGroups.Binds s ys bs) :
    OptionGroups.Binds s (xs ++ ys) (as ++ bs) := by
  induction hx with
  | nil => exact hy
  | cons hn hh _ ih => exact .cons hn hh ih

theorem atomRequest_formed (s : Authoring) (owner : Nat)
    (a : Spellings.Atom Vocabulary.Tree)
    (hspell : Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
      (s.fileOf owner) (s.spellOf owner (Spellings.label a)) = [Spellings.label a])
    (hdesc : Printable.descriptor s.environment.depth
      (PrimitiveOptions.serialize a) = true) :
    OptionGroups.Binds (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      [atomRequest s owner a]
      [OptionGroups.assign (atomRequest s owner a) (Spellings.label a)] ∧
    OptionTrees.Formed s.environment.depth
      (OptionGroups.assign (atomRequest s owner a) (Spellings.label a)) := by
  have hhost : (OptionGroups.host (Spellings.label a)) = .field := by
    cases a <;> rfl
  have hbind : OptionGroups.Binds
      (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      [atomRequest s owner a]
      [OptionGroups.assign (atomRequest s owner a) (Spellings.label a)] :=
    .cons hspell hhost.symm .nil
  have htyped : Vocabulary.Typed s.environment.depth
      (Vocabulary.extensionSpec (Spellings.label a)).2.kind
      (PrimitiveOptions.payload a) := by
    have hd : Printable.descriptor s.environment.depth
        (PrimitiveOptions.serialize a) = true := hdesc
    simpa [Printable.descriptor,PrimitiveOptions.serialize] using
      (Vocabulary.typed_exact _ _ _).mp hd
  have hlocal : OptionTrees.localRule (Spellings.label a)
      (PrimitiveOptions.payload a) = true := by
    cases a <;> rfl
  refine ⟨hbind,?_⟩
  unfold OptionTrees.Formed
  dsimp only [OptionGroups.assign,atomRequest]
  refine ⟨?_,hlocal,htyped⟩
  rw [PrimitiveOptions.tag]
  cases a <;> rfl

theorem atomRequests_certified (s : Authoring) (owner : Nat)
    (as : List (Spellings.Atom Vocabulary.Tree))
    (hspell : ∀ a ∈ as,
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        (s.fileOf owner) (s.spellOf owner (Spellings.label a)) = [Spellings.label a])
    (hdesc : ∀ a ∈ as, Printable.descriptor s.environment.depth
      (PrimitiveOptions.serialize a) = true) :
    ∃ ys, OptionGroups.Binds
        (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
        (as.map (atomRequest s owner)) ys ∧
      ∀ y ∈ ys, OptionTrees.Formed s.environment.depth y := by
  induction as with
  | nil => exact ⟨[],.nil,by simp⟩
  | cons a as ih =>
    obtain ⟨hb,hformA⟩ := atomRequest_formed s owner a
      (hspell a (by simp))
      (hdesc a (by simp))
    obtain ⟨ys,hys,hform⟩ := ih
      (fun b hb => hspell b (by simp [hb]))
      (fun b hb => hdesc b (by simp [hb]))
    have hhost : (OptionGroups.host (Spellings.label a)) = .field := by
      cases a <;> rfl
    refine ⟨OptionGroups.assign (atomRequest s owner a) (Spellings.label a) :: ys,?_,
      ?_⟩
    · simpa [List.map_cons] using
        (OptionGroups.Binds.cons (x := atomRequest s owner a)
          (e := Spellings.label a) (xs := as.map (atomRequest s owner)) (ys := ys)
          (hspell a (by simp)) hhost.symm hys)
    · intro y hy
      rcases List.mem_cons.mp hy with rfl | hy'
      · exact hformA
      · exact hform y hy'

theorem intentRequests_certified (s : Authoring) (x : AuthorFields.Intent)
    (hlegal : AuthorFields.Legal s.environment x)
    (hspell : ∀ a ∈ Spellings.printSlot
      (Types.author x.element (AuthorFields.term s.environment x)),
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
        [Spellings.label a]) :
    ∃ ys, OptionGroups.Binds
        (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
        (intentRequests s x) ys ∧
      ∀ y ∈ ys, OptionTrees.Formed s.environment.depth y := by
  obtain ⟨_,_,_,_,_,hArm⟩ := hlegal
  apply atomRequests_certified s x.field.id
  · exact hspell
  · intro a ha
    have hem : PrimitiveOptions.serialize a ∈ (ArmLists.emit x.element
        (AuthorFields.term s.environment x)).options := by
      change PrimitiveOptions.serialize a ∈ ((Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x))).map
          PrimitiveOptions.serialize)
      exact List.mem_map.mpr ⟨a,ha,rfl⟩
    exact hArm (PrimitiveOptions.serialize a) (by simpa [ArmLists.emit] using hem)

theorem intentsRequests_certified (s : Authoring)
    (hlegal : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a]) :
    ∃ ys, OptionGroups.Binds
        (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
        (s.intents.flatMap (intentRequests s)) ys ∧
      ∀ y ∈ ys, OptionTrees.Formed s.environment.depth y := by
  let xs := s.intents
  have hlegal' : ∀ x ∈ xs, AuthorFields.Legal s.environment x := by
    simpa [xs] using hlegal
  have hspell' : ∀ x ∈ xs,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a] := by
    simpa [xs] using hspell
  change ∃ ys, OptionGroups.Binds
      (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      (xs.flatMap (intentRequests s)) ys ∧
    ∀ y ∈ ys, OptionTrees.Formed s.environment.depth y
  revert hlegal' hspell'
  induction xs with
  | nil => intro _ _; exact ⟨[],.nil,by simp⟩
  | cons x xs ih =>
    intro hlegal hspell
    obtain ⟨yx,hx,hfx⟩ := intentRequests_certified s x
      (hlegal x (by simp)) (hspell x (by simp))
    obtain ⟨ys,hys,hfys⟩ := ih
      (fun y hy => hlegal y (List.mem_cons_of_mem _ hy))
      (fun y hy => hspell y (List.mem_cons_of_mem _ hy))
    refine ⟨yx ++ ys,?_,?_⟩
    · simpa [List.flatMap_cons] using binds_append hx hys
    · intro y hy
      rcases List.mem_append.mp hy with hy' | hy'
      · exact hfx y hy'
      · exact hfys y hy'

theorem binds_split {s : OptionGroups.Symbols}
    {xs ys : List (OptionGroups.Raw α)} {zs : List (OptionGroups.Bound α)}
    (h : OptionGroups.Binds s (xs ++ ys) zs) :
    ∃ as bs, OptionGroups.Binds s xs as ∧ OptionGroups.Binds s ys bs ∧
      zs = as ++ bs := by
  induction xs generalizing zs with
  | nil => exact ⟨[],zs,.nil,h,rfl⟩
  | cons x xs ih =>
    cases h with
    | cons hn hh htail =>
      obtain ⟨as,bs,ha,hb,eq⟩ := ih htail
      exact ⟨OptionGroups.assign x _ :: as,bs,.cons hn hh ha,hb,by simp [eq]⟩

theorem requests_binds_of_header (s : Authoring)
    (hlegal : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    {header : List OptionTrees.Item}
    (hheader : OptionGroups.Binds
      (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      s.declarationRequests header)
    (hformed : ∀ y ∈ header, OptionTrees.Formed s.environment.depth y) :
    ∃ ys, OptionGroups.Binds
        (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
        (requests s) ys ∧
      ∀ y ∈ ys, OptionTrees.Formed s.environment.depth y := by
  obtain ⟨ys,hys,hform⟩ := intentsRequests_certified s hlegal hspell
  refine ⟨header ++ ys,?_ ,?_⟩
  · simpa [requests] using binds_append hheader hys
  · intro y hy
    rcases List.mem_append.mp hy with hy' | hy'
    · exact hformed y hy'
    · exact hform y hy'

theorem requests_valid_of_header (s : Authoring)
    (hlegal : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    (hver : Imports.verified s.source.graph
      (ImportRanks.rank s.source.graph) = true)
    (hroot : s.source.root ∈ s.source.graph.files)
    (hroutes : ∀ x ∈ requests s,
      Imports.Route s.source.graph .closure s.source.root x.file)
    {header ys : List OptionTrees.Item}
    (hheader : OptionGroups.Binds
      (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      s.declarationRequests header)
    (hformed : ∀ y ∈ header, OptionTrees.Formed s.environment.depth y)
    (hbinds : OptionGroups.Binds
      (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      (requests s) ys)
    (hnodup : (OptionTrees.singletonKeys ys).Nodup) :
    OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requests s) ys := by
  obtain ⟨as,bs,ha,hb,rfl⟩ := binds_split (xs := s.declarationRequests)
    (ys := s.intents.flatMap (intentRequests s)) hbinds
  have hheaderEq := OptionGroups.binding_unique ha hheader
  subst as
  obtain ⟨gs,hgs,hform⟩ := intentsRequests_certified s hlegal hspell
  have hgsEq := OptionGroups.binding_unique hb hgs
  subst bs
  refine ⟨hver,hroot,hroutes,binds_append hheader hb,hnodup,?_⟩
  intro y hy
  rcases List.mem_append.mp hy with hy' | hy'
  · exact hformed y hy'
  · exact hform y hy'

theorem annotate_of_each {α β : Type} (f : α → Option β) (xs : List α)
    (h : ∀ x ∈ xs, ∃ y, f x = some y) :
    ∃ ys, CheckPlans.annotate f xs = some ys := by
  induction xs with
  | nil => exact ⟨[],rfl⟩
  | cons x xs ih =>
    obtain ⟨y,hy⟩ := h x (by simp)
    obtain ⟨ys,hys⟩ := ih (fun z hz => h z (List.mem_cons_of_mem _ hz))
    refine ⟨(x,y) :: ys,?_⟩
    simp [CheckPlans.annotate,hy,hys]

theorem fields_annotate_of_field (s : Authoring) (items : List OptionTrees.Item)
    (h : ∀ f ∈ fields s, ∃ b, ClosureProgram.field (toInput s) items f = some b) :
    ∃ slots, CheckPlans.annotate (ClosureProgram.field (toInput s) items)
      (fields s) = some slots :=
  annotate_of_each _ _ h

theorem assembly_of_parts (s : Authoring) (items : List OptionTrees.Item)
    (entry : ProfileOptions.Profile)
    (hentry : ProfileOptions.select (ClosureProgram.profile (toInput s))
      s.environment.depth items = some entry)
    (henums : ∃ enums, CheckPlans.annotate (ClosureProgram.enumerationUse items)
      s.source.enums = some enums)
    (hmessages : ∃ messages, CheckPlans.annotate (ClosureProgram.message items)
      s.source.messages = some messages)
    (hfields : ∀ f ∈ fields s, ∃ b, ClosureProgram.field (toInput s) items f = some b) :
    ∃ a : Assembly s items, a.entry = entry ∧
      ∃ enums messages slots, a.enums = enums ∧ a.messages = messages ∧
        a.slots = slots ∧
        CheckPlans.annotate (ClosureProgram.enumerationUse items)
          s.source.enums = some enums ∧
        CheckPlans.annotate (ClosureProgram.message items)
          s.source.messages = some messages ∧
        CheckPlans.annotate (ClosureProgram.field (toInput s) items)
          (fields s) = some slots := by
  obtain ⟨enums,henums⟩ := henums
  obtain ⟨messages,hmessages⟩ := hmessages
  obtain ⟨slots,hslots⟩ := fields_annotate_of_field s items hfields
  exact ⟨⟨entry,hentry,enums,henums,messages,hmessages,slots,hslots⟩,
    rfl,enums,messages,slots,rfl,rfl,rfl,henums,hmessages,hslots⟩

/- Native-field admission from source-level intent correspondence. -/
def fieldIds (s : Authoring) : List Nat :=
  (fields s).map MessageSlots.Field.id

def IntentsMatch (s : Authoring) : Prop :=
  s.intents.Nodup ∧
  (∀ f ∈ fields s, ∃ x ∈ s.intents, x.field = f ∧
    ∀ y ∈ s.intents, y.field.id = f.id → y = x) ∧
  (∀ x ∈ s.intents, x.field ∈ fields s)

def SiteAt (s : Authoring) (x : AuthorFields.Intent) : Prop :=
  let t := Types.author x.element (AuthorFields.term s.environment x)
  let d := s.sites x.field.id
  d.owner = x.field.id ∧ d.carrier = t.options.carrier ∧ d.site = t.site ∧
    d.here = s.environment.operands x.field.id ∧
    d.minimum = s.environment.minimum x.field.id ∧
    (match x.field.role with | .optional _ => d.explicitPresence = true | _ => True)

def FieldsUnowned (s : Authoring) : Prop :=
  ∀ r ∈ s.declarationRequests, r.owner ∉ fieldIds s

def DeclaredFromSource (s : Authoring) (items : List OptionTrees.Item)
    (e : Types.Element) : Prop :=
  (∀ id, e = .message id → ∃ m ∈ s.source.messages, m.schema.id = id) ∧
  (∀ t w, e = .enumeration t w → ∃ en ∈ s.source.enums,
    EnumSources.extract en.decl items w = some t)

def atomItem (s : Authoring) (owner : Nat) (a : Spellings.Atom Vocabulary.Tree) :
    OptionTrees.Item :=
  OptionGroups.assign (atomRequest s owner a) (Spellings.label a)

theorem binds_filter_owner {α : Type} {s : OptionGroups.Symbols}
    {xs : List (OptionGroups.Raw α)} {ys : List (OptionGroups.Bound α)}
    (h : OptionGroups.Binds s xs ys) (n : Nat) :
    OptionGroups.Binds s
      (xs.filter fun x => decide (x.owner = n))
      (ys.filter fun y => decide (y.key.owner = n)) := by
  induction h with
  | nil => exact .nil
  | cons hn hh htail ih =>
    rename_i x e xs ys
    by_cases hx : decide (x.owner = n) = true
    · have hy : decide ((OptionGroups.assign x e).key.owner = n) = true := hx
      simp only [List.filter_cons,hx,hy]
      exact .cons hn hh ih
    · have hy : ¬ decide ((OptionGroups.assign x e).key.owner = n) = true := hx
      simp only [List.filter_cons,hx,hy]
      exact ih

theorem bindOne_atomRequest (s : Authoring) (owner : Nat)
    (a : Spellings.Atom Vocabulary.Tree)
    (hspell : Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
      (s.fileOf owner) (s.spellOf owner (Spellings.label a)) = [Spellings.label a]) :
    OptionGroups.bindOne (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      (atomRequest s owner a) = some (atomItem s owner a) := by
  have hhost : OptionGroups.host (Spellings.label a) = .field := by
    cases a <;> rfl
  simp [OptionGroups.bindOne,atomItem,OptionGroups.assign,atomRequest,hspell,hhost]

theorem bindAll_atomRequests (s : Authoring) (owner : Nat)
    (as : List (Spellings.Atom Vocabulary.Tree))
    (hspell : ∀ a ∈ as,
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        (s.fileOf owner) (s.spellOf owner (Spellings.label a)) = [Spellings.label a]) :
    OptionGroups.bindAll (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      (as.map (atomRequest s owner)) = some (as.map (atomItem s owner)) := by
  induction as with
  | nil => rfl
  | cons a as ih =>
    simp only [List.map_cons,OptionGroups.bindAll]
    rw [bindOne_atomRequest s owner a (hspell a (by simp))]
    rw [ih (fun b hb => hspell b (List.mem_cons_of_mem _ hb))]
    simp

theorem bindAll_intentRequests (s : Authoring) (x : AuthorFields.Intent)
    (hspell : ∀ a ∈ Spellings.printSlot
      (Types.author x.element (AuthorFields.term s.environment x)),
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
        [Spellings.label a]) :
    OptionGroups.bindAll (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      (intentRequests s x) =
      some ((Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x))).map
          (atomItem s x.field.id)) := by
  simpa [intentRequests] using bindAll_atomRequests s x.field.id
    (Spellings.printSlot (Types.author x.element (AuthorFields.term s.environment x))) hspell

theorem intentRequests_owner (s : Authoring) (x : AuthorFields.Intent) :
    ∀ r ∈ intentRequests s x, r.owner = x.field.id := by
  intro r hr
  unfold intentRequests at hr
  obtain ⟨a,ha,rfl⟩ := List.mem_map.mp hr
  rfl

theorem flatMap_eq_single {α β : Type} (xs : List α) (x : α) (f : α → List β)
    (hnd : xs.Nodup) (hx : x ∈ xs)
    (hzero : ∀ y ∈ xs, y ≠ x → f y = []) :
    xs.flatMap f = f x := by
  induction xs with
  | nil => simp at hx
  | cons a as ih =>
    have hnd' := List.nodup_cons.mp hnd
    by_cases ha : a = x
    · subst a
      have htail : as.flatMap f = [] := by
        rw [List.flatMap_eq_nil_iff]
        intro y hy
        have hne : y ≠ x := by
          intro hyx
          subst y
          exact hnd'.1 hy
        exact hzero y (List.mem_cons_of_mem _ hy) hne
      simp [List.flatMap_cons,htail]
    · have hxas : x ∈ as := by
        rcases List.mem_cons.mp hx with h | h
        · exact (ha h.symm).elim
        · exact h
      have hnil : f a = [] := hzero a (by simp) ha
      simp [List.flatMap_cons,hnil,ih hnd'.2 hxas
        (fun y hy hyx => hzero y (List.mem_cons_of_mem _ hy) hyx)]

theorem filter_flatMap_intentRequests (s : Authoring) (x : AuthorFields.Intent)
    (hx : x ∈ s.intents) (hnd : s.intents.Nodup)
    (huniq : ∀ y ∈ s.intents, y.field.id = x.field.id → y = x) :
    s.intents.flatMap (fun y => List.filter
      (fun r => decide (r.owner = x.field.id)) (intentRequests s y)) =
      intentRequests s x := by
  have hsingle := flatMap_eq_single s.intents x
    (fun y => List.filter (fun r => decide (r.owner = x.field.id)) (intentRequests s y))
    hnd hx
  have hzero : ∀ y ∈ s.intents, y ≠ x →
      List.filter (fun r => decide (r.owner = x.field.id)) (intentRequests s y) = [] := by
    intro y hy hne
    rw [List.filter_eq_nil_iff]
    intro r hr htrue
    have hro := intentRequests_owner s y r hr
    have hid : y.field.id = x.field.id := by
      rw [← hro]
      exact of_decide_eq_true htrue
    exact hne (huniq y hy hid)
  rw [hsingle hzero]
  apply List.filter_eq_self.mpr
  intro r hr
  rw [intentRequests_owner s x r hr]
  simp

theorem requests_filter_owner (s : Authoring) (x : AuthorFields.Intent)
    (hx : x ∈ s.intents) (hxfield : x.field ∈ fields s)
    (hnd : s.intents.Nodup)
    (huniq : ∀ y ∈ s.intents, y.field.id = x.field.id → y = x)
    (hu : FieldsUnowned s) :
    (requests s).filter (fun r => decide (r.owner = x.field.id)) =
      intentRequests s x := by
  unfold requests
  rw [List.filter_append]
  have hhead : s.declarationRequests.filter
      (fun r => decide (r.owner = x.field.id)) = [] := by
    rw [List.filter_eq_nil_iff]
    intro r hr htrue
    have hmem : x.field.id ∈ fieldIds s := List.mem_map.mpr ⟨x.field,hxfield,rfl⟩
    have howner : r.owner = x.field.id := of_decide_eq_true htrue
    exact hu r hr (by rw [howner]; exact hmem)
  rw [hhead,List.nil_append,List.filter_flatMap]
  exact filter_flatMap_intentRequests s x hx hnd huniq

theorem syntaxItems_atomItems (s : Authoring) (owner : Nat)
    (as : List (Spellings.Atom Vocabulary.Tree)) :
    NativeFields.syntaxItems (as.map (atomItem s owner)) =
      as.map PrimitiveOptions.serialize := by
  induction as with
  | nil => rfl
  | cons a as ih =>
    have hp : NativeFields.payload (Spellings.label a) = true := by
      cases a <;> rfl
    simp only [List.map_cons]
    unfold NativeFields.syntaxItems
    have hp2 : NativeFields.payload (atomItem s owner a).key.extensionId = true := by
      simpa [atomItem,OptionGroups.assign,atomRequest] using hp
    simp only [List.filter_cons]
    rw [if_pos hp2]
    simp only [List.map_cons]
    have htail : List.map (fun x => (x.key.extensionId, x.value.tree))
        (List.filter (fun x => NativeFields.payload x.key.extensionId)
          (List.map (atomItem s owner) as)) = List.map PrimitiveOptions.serialize as := by
      simpa [NativeFields.syntaxItems] using ih
    rw [htail]
    simp [atomItem,OptionGroups.assign,atomRequest,PrimitiveOptions.serialize]

theorem byOwner_items_exact (s : Authoring) (items : List OptionTrees.Item)
    (x : AuthorFields.Intent) (hx : x ∈ s.intents) (hm : IntentsMatch s)
    (hu : FieldsUnowned s)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requests s) items)
    (hspell : ∀ a ∈ Spellings.printSlot
      (Types.author x.element (AuthorFields.term s.environment x)),
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
        [Spellings.label a])
    (howner : (s.sites x.field.id).owner = x.field.id) :
    NativeFields.byOwner (s.sites x.field.id) items =
      (Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x))).map
          (atomItem s x.field.id) := by
  have hxfield : x.field ∈ fields s := hm.2.2 x hx
  have hnd : s.intents.Nodup := hm.1
  have huniq : ∀ y ∈ s.intents, y.field.id = x.field.id → y = x := by
    intro y hy hid
    obtain ⟨z,hz,hzf,huniq'⟩ := hm.2.1 x.field hxfield
    have hzx : x = z := huniq' x hx rfl
    exact (huniq' y hy hid).trans hzx.symm
  have hfilter := binds_filter_owner hv.2.2.2.1 x.field.id
  rw [requests_filter_owner s x hx hxfield hnd huniq hu] at hfilter
  have hb1 := (OptionGroups.binding_exact _ _ _).mp hfilter
  have hb2 := bindAll_intentRequests s x hspell
  have heq : items.filter (fun y => decide (y.key.owner = x.field.id)) =
      (Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x))).map
          (atomItem s x.field.id) := Option.some.inj (hb1.symm.trans hb2)
  simpa [NativeFields.byOwner,howner] using heq

theorem atomItems_group_nil (s : Authoring) (owner : Nat)
    (as : List (Spellings.Atom Vocabulary.Tree)) (e : OptionGroups.Extension)
    (h : ∀ a : Spellings.Atom Vocabulary.Tree, Spellings.label a ≠ e) :
    NativeFields.group e (as.map (atomItem s owner)) = [] := by
  rw [NativeFields.group,List.map_eq_nil_iff,List.filter_eq_nil_iff]
  intro y hy htrue
  obtain ⟨a,ha,rfl⟩ := List.mem_map.mp hy
  apply h a
  simpa [atomItem,OptionGroups.assign,atomRequest] using htrue

theorem payload_bodyAuthority (s : Authoring) (owner : Nat)
    (as : List (Spellings.Atom Vocabulary.Tree)) :
    NativeFields.bodyAuthority (as.map (atomItem s owner)) = true := by
  rw [NativeFields.bodyAuthority,List.all_eq_true]
  intro y hy
  obtain ⟨a,ha,rfl⟩ := List.mem_map.mp hy
  cases a <;> simp [Spellings.label,atomItem,OptionGroups.assign,atomRequest,OptionGroups.host]

theorem atomItems_meta_nil (s : Authoring) (owner : Nat)
    (as : List (Spellings.Atom Vocabulary.Tree)) :
    NativeFields.group .frame (as.map (atomItem s owner)) = [] ∧
    NativeFields.group .whenGuard (as.map (atomItem s owner)) = [] ∧
    NativeFields.group .deriveValue (as.map (atomItem s owner)) = [] ∧
    NativeFields.group .layout (as.map (atomItem s owner)) = [] := by
  refine ⟨?_,?_,?_,?_⟩
  · apply atomItems_group_nil s owner as .frame
    intro a; cases a <;> simp [Spellings.label]
  · apply atomItems_group_nil s owner as .whenGuard
    intro a; cases a <;> simp [Spellings.label]
  · apply atomItems_group_nil s owner as .deriveValue
    intro a; cases a <;> simp [Spellings.label]
  · apply atomItems_group_nil s owner as .layout
    intro a; cases a <;> simp [Spellings.label]

theorem components_intent (s : Authoring) (items : List OptionTrees.Item)
    (x : AuthorFields.Intent)
    (hby : NativeFields.byOwner (s.sites x.field.id) items =
      (Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x))).map
          (atomItem s x.field.id))
    (hlegal : AuthorFields.Legal s.environment x)
    (hsite : SiteAt s x) :
    let term := AuthorFields.term s.environment x
    let d := s.sites x.field.id
    ∃ b : NativeFields.Field,
      NativeFields.components d s.environment.depth (NativeFields.byOwner d items) b ∧
      b.element = x.element ∧ b.useSite = term ∧
      b.boundary = none ∧ b.whenGuard = none ∧ b.deriveValue = none ∧ b.position = none := by
  let term := AuthorFields.term s.environment x
  let d := s.sites x.field.id
  let slot := Types.author x.element term
  let as0 := Spellings.printSlot slot
  have hsite' : d.owner = x.field.id ∧
      d.carrier = slot.options.carrier ∧ d.site = slot.site ∧
      d.here = s.environment.operands x.field.id ∧
      d.minimum = s.environment.minimum x.field.id ∧
      (match x.field.role with | .optional _ => d.explicitPresence = true | _ => True) := by
    simpa [SiteAt,term,d,slot] using hsite
  rcases hsite' with ⟨_,hdcar,hdloc,hdhere,hdmin,_⟩
  have hby' : NativeFields.byOwner d items = as0.map (atomItem s x.field.id) := by
    simpa [d,as0,slot,term] using hby
  have hsyn : NativeFields.syntaxItems (NativeFields.byOwner d items) =
      as0.map PrimitiveOptions.serialize := by
    rw [hby']
    exact syntaxItems_atomItems s x.field.id as0
  obtain ⟨_,_,helem,huse,hpol,hArm⟩ := hlegal
  have huse' : Types.useOK term = true := by
    cases hp : x.placement with
    | inlineArm w c =>
      simp [term,AuthorFields.term,AuthorFields.spellUse,hp,Types.useOK] at huse ⊢
      exact huse
    | _ =>
      simp [term,AuthorFields.term,AuthorFields.spellUse,hp,Types.useOK]
  have hchecked : Printable.checkedSlot s.environment.depth d.carrier d.site
      (NativeFields.syntaxItems (NativeFields.byOwner d items)) =
        some (x.element, term) := by
    rw [hsyn,hdcar,hdloc]
    have hdec := ArmLists.slot_round s.environment.depth x.element term helem huse' hArm
    simpa [ArmLists.decode,ArmLists.emit,slot,as0,term] using hdec
  have hlist : ∃ rep, NativeFields.listRule d s.environment.depth term = some rep := by
    cases hp : x.placement with
    | repeated pol =>
      have hpol' := hpol
      simp only [AuthorFields.PolicyOK,hp] at hpol'
      obtain ⟨hleg,hmode,hlog,hbound⟩ := hpol'
      have hload := ListAuthor.accepted (s.environment.operands x.field.id)
        (s.environment.names x.field.id) pol s.environment.depth
        (s.environment.minimum x.field.id) hleg hmode hlog hbound
      refine ⟨some pol,?_⟩
      simp [NativeFields.listRule,term,AuthorFields.term,AuthorFields.spellUse,hp,
        hdhere,hdmin,hload]
    | singular =>
      exact ⟨none,by simp [NativeFields.listRule,term,AuthorFields.term,
        AuthorFields.spellUse,hp]⟩
    | inlineArm w c =>
      exact ⟨none,by simp [NativeFields.listRule,term,AuthorFields.term,
        AuthorFields.spellUse,hp]⟩
    | tableArm =>
      exact ⟨none,by simp [NativeFields.listRule,term,AuthorFields.term,
        AuthorFields.spellUse,hp]⟩
  let b : NativeFields.Field :=
    { element := x.element
      useSite := term
      repetition := Classical.choose hlist
      boundary := none
      whenGuard := none
      deriveValue := none
      position := none }
  have hrep : NativeFields.listRule d s.environment.depth b.useSite =
      some b.repetition := by
    dsimp only [b]
    exact Classical.choose_spec hlist
  have hmeta := atomItems_meta_nil s x.field.id as0
  have hframe : NativeFields.frame d s.environment.depth
      (NativeFields.byOwner d items) = some none := by
    simp only [NativeFields.frame,hby',hmeta.1,FrameRules.optional]
  have hguard : NativeFields.guard d s.environment.depth
      (NativeFields.byOwner d items) = some none := by
    simp only [NativeFields.guard,hby',hmeta.2.1,FrameRules.optional]
  have hderived : NativeFields.derived d s.environment.depth
      (NativeFields.byOwner d items) x.element = some none := by
    simp only [NativeFields.derived,hby',hmeta.2.2.1,FrameRules.optional]
  have hlayout : NativeFields.layout (NativeFields.byOwner d items) = some none := by
    simp only [NativeFields.layout,hby',hmeta.2.2.2,FrameRules.optional]
  refine ⟨b,⟨?_,?_,?_,?_,?_,?_⟩,rfl,rfl,rfl,rfl,rfl,rfl⟩
  · simpa [b] using hchecked
  · exact hrep
  · exact hframe
  · exact hguard
  · exact hderived
  · exact hlayout

theorem fits_of_compatible (f : MessageSlots.Field) (d : NativeFields.SiteInfo)
    (hown : d.owner = f.id)
    (hcomp : AuthorFields.compatible f.role d.site = true)
    (hpres : match f.role with | .optional _ => d.explicitPresence = true | _ => True) :
    ClosureProgram.fits f d = true := by
  cases hr : f.role <;> cases hs : d.site <;>
    simp_all [ClosureProgram.fits,AuthorFields.compatible]

theorem declared_of_source (s : Authoring) (items : List OptionTrees.Item)
    (x : AuthorFields.Intent) (h : DeclaredFromSource s items x.element) :
    ClosureProgram.declared s.source items x.element = true := by
  obtain ⟨hm,hen⟩ := h
  cases hx : x.element with
  | message id =>
    obtain ⟨m,hmem,hid⟩ := hm id hx
    simp only [ClosureProgram.declared,List.any_eq_true]
    exact ⟨m,hmem,by simp [hid]⟩
  | enumeration t w =>
    obtain ⟨en,hemem,hext⟩ := hen t w hx
    simp only [ClosureProgram.declared,List.any_eq_true]
    exact ⟨en,hemem,by simp [hext]⟩
  | _ => simp [ClosureProgram.declared]

theorem field_local (s : Authoring) (items : List OptionTrees.Item)
    (hm : IntentsMatch s) (hu : FieldsUnowned s)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requests s) items)
    (hintents : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    (hsite : ∀ x ∈ s.intents, SiteAt s x)
    (htype : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hext : ∀ x ∈ s.intents, s.externalUse x.field.id = none)
    (f : MessageSlots.Field) (hf : f ∈ fields s) :
    ∃ x ∈ s.intents, x.field = f ∧
      ∃ b : NativeFields.Field,
        ClosureProgram.field (toInput s) items f = some (.localBody b) ∧
        b.position = none ∧ b.boundary = none ∧ b.whenGuard = none ∧
        b.deriveValue = none := by
  obtain ⟨x,hx,hxf,huniq⟩ := hm.2.1 f hf
  have hlegal := hintents x hx
  have hlegalFull := hintents x hx
  obtain ⟨_,hrole,helem,huse,hpol,hArm⟩ := hlegal
  have hsitex := hsite x hx
  let term := AuthorFields.term s.environment x
  let slot := Types.author x.element term
  let d := s.sites x.field.id
  have hsite' : d.owner = x.field.id ∧
      d.carrier = slot.options.carrier ∧ d.site = slot.site ∧
      d.here = s.environment.operands x.field.id ∧
      d.minimum = s.environment.minimum x.field.id ∧
      (match x.field.role with | .optional _ => d.explicitPresence = true | _ => True) := by
    simpa [SiteAt,term,d,slot] using hsitex
  rcases hsite' with ⟨hdowner,hdcar,hdloc,hdhere,hdmin,hpres⟩
  have hby := byOwner_items_exact s items x hx hm hu hv (hspell x hx) hdowner
  have hby' : NativeFields.byOwner (s.sites x.field.id) items =
      (Spellings.printSlot (Types.author x.element term)).map
        (atomItem s x.field.id) := by
    simpa [d,slot,term] using hby
  obtain ⟨b,hcomp,hbel,hbus,hbnd,hwh,hder,hpos⟩ :=
    components_intent s items x hby' hlegalFull hsitex
  have hsiteEq : slot.site = (Types.author x.element x.placement).site := by
    cases hp : x.placement <;>
      simp [slot,term,AuthorFields.term,AuthorFields.spellUse,Types.author,hp]
  have hcomp' : AuthorFields.compatible x.field.role d.site = true := by
    rw [hdloc,hsiteEq]
    exact hrole
  have hfit := fits_of_compatible x.field d hdowner hcomp' hpres
  have hbody : NativeFields.bodyAuthority (NativeFields.byOwner d items) = true := by
    have hby : NativeFields.byOwner d items =
        (Spellings.printSlot slot).map (atomItem s x.field.id) := by
      simpa [d,slot,term] using
        byOwner_items_exact s items x hx hm hu hv (hspell x hx) hdowner
    rw [hby]
    exact payload_bodyAuthority s x.field.id _
  have hOK : NativeFields.localOK d b = true := by
    simp [NativeFields.localOK,hder,hpos]
  have hdecl := declared_of_source s items x (htype x hx)
  have hdeclb : ClosureProgram.declared (toInput s).source items b.element = true := by
    simpa [hbel] using hdecl
  have hfieldx : ClosureProgram.field (toInput s) items x.field = some (.localBody b) :=
    (ClosureProgram.local_exact (toInput s) items x.field b).mpr
      ⟨hfit,hext x hx,hbody,hcomp,hOK,hdeclb⟩
  refine ⟨x,hx,hxf,?_⟩
  rw [← hxf]
  exact ⟨b,hfieldx,hpos,hbnd,hwh,hder⟩

theorem fields_admitted_of_source (s : Authoring) (items : List OptionTrees.Item)
    (hm : IntentsMatch s) (hu : FieldsUnowned s)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requests s) items)
    (hintents : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    (hsite : ∀ x ∈ s.intents, SiteAt s x)
    (htype : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hext : ∀ x ∈ s.intents, s.externalUse x.field.id = none) :
    ∀ f ∈ fields s, ∃ b, ClosureProgram.field (toInput s) items f = some b := by
  intro f hf
  obtain ⟨x,hx,hxf,b,hfield,hpos,hbnd,hwh,hder⟩ :=
    field_local s items hm hu hv hintents hspell hsite htype hext f hf
  exact ⟨.localBody b,hfield⟩

theorem assembly_of_source (s : Authoring) (items : List OptionTrees.Item)
    (hm : IntentsMatch s) (hu : FieldsUnowned s)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requests s) items)
    (hintents : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    (hsite : ∀ x ∈ s.intents, SiteAt s x)
    (htype : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hext : ∀ x ∈ s.intents, s.externalUse x.field.id = none)
    (entry : ProfileOptions.Profile)
    (hentry : ProfileOptions.select (ClosureProgram.profile (toInput s))
      s.environment.depth items = some entry)
    (henums : ∃ enums, CheckPlans.annotate (ClosureProgram.enumerationUse items)
      s.source.enums = some enums)
    (hmessages : ∃ messages, CheckPlans.annotate (ClosureProgram.message items)
      s.source.messages = some messages) :
    ∃ a : Assembly s items, a.entry = entry ∧
      ∀ f ∈ fields s, ∃ b, ClosureProgram.field (toInput s) items f = some b := by
  have hfields := fields_admitted_of_source s items hm hu hv hintents hspell
    hsite htype hext
  obtain ⟨a,ha,enums,messages,slots,he,hm',hs,henums',hmessages',hslots'⟩ :=
    assembly_of_parts s items entry hentry henums hmessages hfields
  exact ⟨a,ha,hfields⟩

structure DelegateDecl where
  owner : Nat
  file : Nat
  location : Nat
  delegateSpelling : Nat
  frameSpelling : Nat
  use : DelegateRules.Use
  frameTree : Vocabulary.Tree

def delegateAtomItem (x : DelegateDecl) : OptionTrees.Item :=
  ⟨x.file,x.location,⟨x.owner,.delegate,[]⟩,
    ⟨51017,.atom (.name x.use.id.name)⟩⟩

def frameAtomItem (x : DelegateDecl) : OptionTrees.Item :=
  ⟨x.file,x.location,⟨x.owner,.frame,[]⟩,⟨51013,x.frameTree⟩⟩

def delegateRequests (x : DelegateDecl) : List OptionTrees.Request :=
  [⟨x.file,x.location,x.owner,.field,x.delegateSpelling,[],⟨51017,.atom (.name x.use.id.name)⟩⟩,
   ⟨x.file,x.location,x.owner,.field,x.frameSpelling,[],⟨51013,x.frameTree⟩⟩]

theorem delegateRequests_bind (sym : OptionGroups.Symbols) (x : DelegateDecl)
    (hdel : sym x.file x.delegateSpelling = [.delegate])
    (hframe : sym x.file x.frameSpelling = [.frame]) :
    OptionGroups.bindAll sym (delegateRequests x) =
      some [delegateAtomItem x,frameAtomItem x] := by
  simp [OptionGroups.bindAll,OptionGroups.bindOne,delegateRequests,
    delegateAtomItem,frameAtomItem,OptionGroups.assign,OptionGroups.host,hdel,hframe]

theorem delegate_items_site (d : NativeFields.SiteInfo) (n : Nat) (x : DelegateDecl)
    (hsite : d.site = .singular ∧ d.carrier = x.use.carrier ∧
      DelegateRules.Operation.decode ∈ x.use.required)
    (hframe : ∃ cs, x.frameTree = .node cs ∧
      FrameRules.load d.here n cs = some (FrameRules.Parameters.mk .rest none none none none)) :
    DelegateRules.site d n [delegateAtomItem x,frameAtomItem x] x.use = true := by
  obtain ⟨hs,hc,hr⟩ := hsite
  obtain ⟨cs,htree,hload⟩ := hframe
  have hnamed : DelegateRules.named
      (NativeFields.group .delegate [delegateAtomItem x,frameAtomItem x]) =
      some x.use.id.name := by
    simp [NativeFields.group,delegateAtomItem,frameAtomItem,DelegateRules.named]
  have hallowed : ([delegateAtomItem x,frameAtomItem x]).all
      DelegateRules.allowed = true := by
    simp [DelegateRules.allowed,delegateAtomItem,frameAtomItem]
  have hgroupFrame : NativeFields.group .frame
      [delegateAtomItem x,frameAtomItem x] = [.node cs] := by
    simp [NativeFields.group,delegateAtomItem,frameAtomItem,htree]
  have hframeVal : NativeFields.frame d n
      [delegateAtomItem x,frameAtomItem x] =
      some (some (FrameRules.Parameters.mk .rest none none none none)) := by
    simp [NativeFields.frame,hgroupFrame,FrameRules.optional,NativeFields.record,hload]
  have hframebind : ((NativeFields.frame d n
      [delegateAtomItem x,frameAtomItem x]).bind id).isSome = true := by
    rw [hframeVal]
    rfl
  simp [DelegateRules.site,hs,hc,hr,hnamed,hallowed,hframebind]

theorem delegate_items_link (d : NativeFields.SiteInfo) (n : Nat) (x : DelegateDecl)
    (cs : List DelegateRules.Contract) (c : DelegateRules.Contract)
    (hsite : d.site = .singular ∧ d.carrier = x.use.carrier ∧
      DelegateRules.Operation.decode ∈ x.use.required)
    (hframe : ∃ ys, x.frameTree = .node ys ∧
      FrameRules.load d.here n ys =
        some (FrameRules.Parameters.mk .rest none none none none))
    (hresolve : DelegateRules.resolve cs x.use = some c) :
    DelegateRules.link d n [delegateAtomItem x,frameAtomItem x] cs x.use = some c := by
  have hsiteOK := delegate_items_site d n x hsite hframe
  simp [DelegateRules.link,hsiteOK,hresolve]

theorem field_delegate_of_link (s : Authoring) (items : List OptionTrees.Item)
    (f : MessageSlots.Field) (x : DelegateDecl) (c : DelegateRules.Contract)
    (hfit : ClosureProgram.fits f (s.sites f.id) = true)
    (hext : s.externalUse f.id = some x.use)
    (hby : NativeFields.byOwner (s.sites f.id) items =
      [delegateAtomItem x,frameAtomItem x])
    (hsite : (s.sites f.id).site = .singular ∧
      (s.sites f.id).carrier = x.use.carrier ∧
      DelegateRules.Operation.decode ∈ x.use.required)
    (hframe : ∃ ys, x.frameTree = .node ys ∧
      FrameRules.load (s.sites f.id).here s.environment.depth ys =
        some (FrameRules.Parameters.mk .rest none none none none))
    (hresolve : DelegateRules.resolve s.contracts x.use = some c) :
    ClosureProgram.field (toInput s) items f = some (.delegated c) := by
  have hlink : DelegateRules.link (s.sites f.id) s.environment.depth
      (NativeFields.byOwner (s.sites f.id) items) s.contracts x.use = some c := by
    rw [hby]
    exact delegate_items_link (s.sites f.id) s.environment.depth x s.contracts c
      hsite hframe hresolve
  unfold ClosureProgram.field
  dsimp only [toInput]
  simp [hfit,hext,hlink]

def requestsWithDelegates (s : Authoring) (delegates : List DelegateDecl) :
    List OptionTrees.Request :=
  requests s ++ delegates.flatMap delegateRequests

theorem delegateRequests_owner (x : DelegateDecl) :
    ∀ r ∈ delegateRequests x, r.owner = x.owner := by
  intro r hr
  simp [delegateRequests] at hr
  rcases hr with rfl | rfl <;> rfl

theorem requests_filter_other_none (s : Authoring) (owner : Nat)
    (hu : FieldsUnowned s)
    (hfield : owner ∈ fieldIds s)
    (hdisj : ∀ y ∈ s.intents, y.field.id ≠ owner) :
    (requests s).filter (fun r => decide (r.owner = owner)) = [] := by
  unfold requests
  rw [List.filter_append]
  have hhead : s.declarationRequests.filter
      (fun r => decide (r.owner = owner)) = [] := by
    rw [List.filter_eq_nil_iff]
    intro r hr htrue
    have howner : r.owner = owner := of_decide_eq_true htrue
    exact hu r hr (by rw [howner]; exact hfield)
  rw [hhead,List.nil_append,List.filter_flatMap]
  rw [List.flatMap_eq_nil_iff]
  intro y hy
  rw [List.filter_eq_nil_iff]
  intro r hr htrue
  have hro := intentRequests_owner s y r hr
  have : y.field.id = owner := by
    rw [← hro]
    exact of_decide_eq_true htrue
  exact (hdisj y hy) this

theorem byOwner_delegate_items (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item) (x : DelegateDecl) (hx : x ∈ delegates)
    (hnd : delegates.Nodup)
    (huniq : ∀ y ∈ delegates, y.owner = x.owner → y = x)
    (hfield : x.owner ∈ fieldIds s)
    (hu : FieldsUnowned s)
    (hdisj : ∀ y ∈ s.intents, y.field.id ≠ x.owner)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hdel : Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
      x.file x.delegateSpelling = [.delegate])
    (hframe : Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
      x.file x.frameSpelling = [.frame])
    (howner : (s.sites x.owner).owner = x.owner) :
    NativeFields.byOwner (s.sites x.owner) items =
      [delegateAtomItem x,frameAtomItem x] := by
  have hfull := hv.2.2.2.1
  have hfilt := binds_filter_owner hfull x.owner
  have hbase := requests_filter_other_none s x.owner hu hfield hdisj
  have hsingle := flatMap_eq_single delegates x
    (fun y => List.filter (fun r => decide (r.owner = x.owner))
      (delegateRequests y)) hnd hx
  have hzero : ∀ y ∈ delegates, y ≠ x →
      List.filter (fun r => decide (r.owner = x.owner)) (delegateRequests y) = [] := by
    intro y hy hne
    rw [List.filter_eq_nil_iff]
    intro r hr htrue
    have hro := delegateRequests_owner y r hr
    have heq : y.owner = x.owner := by
      rw [← hro]
      exact of_decide_eq_true htrue
    exact hne (huniq y hy heq)
  have hdelFilter : List.filter (fun r => decide (r.owner = x.owner))
      (delegateRequests x) = delegateRequests x := by
    apply List.filter_eq_self.mpr
    intro r hr
    rw [delegateRequests_owner x r hr]
    simp
  have hreq : (requestsWithDelegates s delegates).filter
      (fun r => decide (r.owner = x.owner)) = delegateRequests x := by
    unfold requestsWithDelegates
    rw [List.filter_append,hbase,List.nil_append,List.filter_flatMap,hsingle hzero]
    exact hdelFilter
  rw [hreq] at hfilt
  have hb1 := (OptionGroups.binding_exact _ _ _).mp hfilt
  have hb2 := delegateRequests_bind _ x hdel hframe
  have heq := Option.some.inj (hb1.symm.trans hb2)
  simpa [NativeFields.byOwner,howner] using heq

theorem field_delegate_of_valid (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item) (x : DelegateDecl) (hx : x ∈ delegates)
    (hnd : delegates.Nodup)
    (huniq : ∀ y ∈ delegates, y.owner = x.owner → y = x)
    (hfield : x.owner ∈ fieldIds s)
    (hu : FieldsUnowned s)
    (hdisj : ∀ y ∈ s.intents, y.field.id ≠ x.owner)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hdel : Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
      x.file x.delegateSpelling = [.delegate])
    (hframeSpell : Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
      x.file x.frameSpelling = [.frame])
    (hsiteOwner : (s.sites x.owner).owner = x.owner)
    (f : MessageSlots.Field) (hfid : f.id = x.owner)
    (hfit : ClosureProgram.fits f (s.sites f.id) = true)
    (hext : s.externalUse f.id = some x.use)
    (hsite : (s.sites f.id).site = .singular ∧
      (s.sites f.id).carrier = x.use.carrier ∧
      DelegateRules.Operation.decode ∈ x.use.required)
    (hframe : ∃ ys, x.frameTree = .node ys ∧
      FrameRules.load (s.sites f.id).here s.environment.depth ys =
        some (FrameRules.Parameters.mk .rest none none none none))
    (hresolve : DelegateRules.resolve s.contracts x.use = some c) :
    ∃ c : DelegateRules.Contract,
      ClosureProgram.field (toInput s) items f = some (.delegated c) := by
  have hby := byOwner_delegate_items s delegates items x hx hnd huniq hfield hu hdisj
    hv hdel hframeSpell hsiteOwner
  refine ⟨c,?_⟩
  have hby' : NativeFields.byOwner (s.sites f.id) items =
      [delegateAtomItem x,frameAtomItem x] := by
    rw [hfid]
    exact hby
  exact field_delegate_of_link s items f x c hfit hext hby' hsite hframe hresolve

theorem delegate_items_formed (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item) (x : DelegateDecl) (hx : x ∈ delegates)
    (hnd : delegates.Nodup)
    (huniq : ∀ y ∈ delegates, y.owner = x.owner → y = x)
    (hfield : x.owner ∈ fieldIds s)
    (hu : FieldsUnowned s)
    (hdisj : ∀ y ∈ s.intents, y.field.id ≠ x.owner)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hdel : Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
      x.file x.delegateSpelling = [.delegate])
    (hframe : Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
      x.file x.frameSpelling = [.frame])
    (howner : (s.sites x.owner).owner = x.owner) :
    OptionTrees.Formed s.environment.depth (delegateAtomItem x) ∧
    OptionTrees.Formed s.environment.depth (frameAtomItem x) := by
  have hby := byOwner_delegate_items s delegates items x hx hnd huniq hfield hu hdisj
    hv hdel hframe howner
  have hmem : ∀ y, y ∈ NativeFields.byOwner (s.sites x.owner) items →
      y ∈ items := by
    intro y hy
    exact (List.mem_filter.mp hy).1
  have hform := hv.2.2.2.2.2
  refine ⟨hform _ (hmem _ ?_),hform _ (hmem _ ?_)⟩
  · rw [hby]; simp
  · rw [hby]; simp

theorem requestsWithDelegates_valid_of_parts (s : Authoring)
    (delegates : List DelegateDecl) (items delItems : List OptionTrees.Item)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requests s) items)
    (hdelBinds : OptionGroups.Binds
      (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph))
      (delegates.flatMap delegateRequests) delItems)
    (hroutesDel : ∀ x ∈ delegates.flatMap delegateRequests,
      Imports.Route s.source.graph .closure s.source.root x.file)
    (hformedDel : ∀ y ∈ delItems, OptionTrees.Formed s.environment.depth y)
    (hnodup : (OptionTrees.singletonKeys (items ++ delItems)).Nodup) :
    OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth
      (requestsWithDelegates s delegates) (items ++ delItems) := by
  obtain ⟨hver,hroot,hroutes,hbinds,_,hformed⟩ := hv
  unfold requestsWithDelegates
  refine ⟨hver,hroot,?_ ,binds_append hbinds hdelBinds,hnodup,?_⟩
  · intro x hx
    rcases List.mem_append.mp hx with h | h
    · exact hroutes x h
    · exact hroutesDel x h
  · intro y hy
    rcases List.mem_append.mp hy with h | h
    · exact hformed y h
    · exact hformedDel y h

theorem delegateAtomItem_formed (n : Nat) (x : DelegateDecl)
    (hname : x.use.id.name ≠ "") :
    OptionTrees.Formed (n+1) (delegateAtomItem x) := by
  unfold OptionTrees.Formed
  refine ⟨rfl,?_,?_⟩
  · simp [OptionTrees.localRule,delegateAtomItem,hname]
  · change Vocabulary.Typed (n+1) .text (.atom (.name x.use.id.name))
    exact Vocabulary.Typed.leaf rfl

theorem frameAtomItem_formed (depth : Nat) (x : DelegateDecl)
    (htyped : Vocabulary.Typed depth (.obj .frame) x.frameTree) :
    OptionTrees.Formed depth (frameAtomItem x) := by
  unfold OptionTrees.Formed
  refine ⟨rfl,?_,?_⟩
  · simp [OptionTrees.localRule,frameAtomItem]
  · simpa [frameAtomItem] using htyped

theorem delegate_items_formed_of_data (n : Nat) (x : DelegateDecl)
    (hname : x.use.id.name ≠ "")
    (htyped : Vocabulary.Typed (n+1) (.obj .frame) x.frameTree) :
    OptionTrees.Formed (n+1) (delegateAtomItem x) ∧
    OptionTrees.Formed (n+1) (frameAtomItem x) :=
  ⟨delegateAtomItem_formed n x hname,frameAtomItem_formed (n+1) x htyped⟩

theorem delegates_binds (sym : OptionGroups.Symbols) (delegates : List DelegateDecl)
    (h : ∀ d ∈ delegates,
      sym d.file d.delegateSpelling = [.delegate] ∧
      sym d.file d.frameSpelling = [.frame]) :
    OptionGroups.Binds sym (delegates.flatMap delegateRequests)
      (delegates.flatMap fun d => [delegateAtomItem d,frameAtomItem d]) := by
  induction delegates with
  | nil => exact .nil
  | cons d ds ih =>
    have hd := h d (by simp)
    have hhead : OptionGroups.Binds sym (delegateRequests d)
        [delegateAtomItem d,frameAtomItem d] :=
      (OptionGroups.binding_exact sym (delegateRequests d)
        [delegateAtomItem d,frameAtomItem d]).mpr
          (delegateRequests_bind sym d hd.1 hd.2)
    have htail := ih (fun y hy => h y (List.mem_cons_of_mem _ hy))
    simpa [List.flatMap_cons] using binds_append hhead htail

theorem delegates_items_formed (n : Nat) (delegates : List DelegateDecl)
    (hname : ∀ d ∈ delegates, d.use.id.name ≠ "")
    (htyped : ∀ d ∈ delegates,
      Vocabulary.Typed (n+1) (.obj .frame) d.frameTree) :
    ∀ y ∈ delegates.flatMap (fun d => [delegateAtomItem d,frameAtomItem d]),
      OptionTrees.Formed (n+1) y := by
  intro y hy
  rw [List.mem_flatMap] at hy
  obtain ⟨d,hd,hy'⟩ := hy
  have hf := delegate_items_formed_of_data n d (hname d hd) (htyped d hd)
  rcases List.mem_cons.mp hy' with rfl | hy''
  · exact hf.1
  · rcases List.mem_cons.mp hy'' with rfl | hnil
    · exact hf.2
    · simp at hnil

theorem requestsWithDelegates_valid_of_data (s : Authoring)
    (delegates : List DelegateDecl) (items : List OptionTrees.Item) (n : Nat)
    (hdepth : s.environment.depth = n+1)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requests s) items)
    (hspell : ∀ d ∈ delegates,
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        d.file d.delegateSpelling = [.delegate] ∧
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        d.file d.frameSpelling = [.frame])
    (hname : ∀ d ∈ delegates, d.use.id.name ≠ "")
    (htyped : ∀ d ∈ delegates,
      Vocabulary.Typed (n+1) (.obj .frame) d.frameTree)
    (hroutesDel : ∀ x ∈ delegates.flatMap delegateRequests,
      Imports.Route s.source.graph .closure s.source.root x.file)
    (hnodup : (OptionTrees.singletonKeys
      (items ++ delegates.flatMap (fun d => [delegateAtomItem d,frameAtomItem d]))).Nodup) :
    OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth
      (requestsWithDelegates s delegates)
      (items ++ delegates.flatMap (fun d => [delegateAtomItem d,frameAtomItem d])) := by
  have hbind := delegates_binds
    (Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)) delegates hspell
  have hform : ∀ y ∈ delegates.flatMap (fun d => [delegateAtomItem d,frameAtomItem d]),
      OptionTrees.Formed s.environment.depth y := by
    intro y hy
    rw [hdepth]
    exact delegates_items_formed n delegates hname htyped y hy
  exact requestsWithDelegates_valid_of_parts s delegates items
    (delegates.flatMap fun d => [delegateAtomItem d,frameAtomItem d])
    hv hbind hroutesDel hform hnodup

theorem resolve_name_nonempty {cs : List DelegateRules.Contract}
    {u : DelegateRules.Use} {c : DelegateRules.Contract}
    (h : DelegateRules.resolve cs u = some c) : u.id.name ≠ "" := by
  have hs := ((DelegateRules.selected cs u c).mp h).2
  simp only [DelegateRules.safe,Bool.and_eq_true,decide_eq_true_eq] at hs
  exact hs.1.1.1.1

theorem frameTree_typed_of_load (d : NativeFields.SiteInfo) (n : Nat)
    (x : DelegateDecl) (ys : List Expressions.Child) (p : FrameRules.Parameters)
    (htree : x.frameTree = .node ys)
    (hload : FrameRules.load d.here n ys = some p) :
    Vocabulary.Typed n (.obj .frame) x.frameTree := by
  have hl := (FrameRules.load_exact d.here n ys p).mp hload
  rw [htree]
  exact hl.1

def toInputDelegates (s : Authoring) (delegates : List DelegateDecl) :
    ClosureProgram.Input :=
  { toInput s with requests := requestsWithDelegates s delegates }

def toAuthorDelegates (s : Authoring) (delegates : List DelegateDecl) :
    AuthorLegal.Author :=
  ⟨toInputDelegates s delegates,s.choice⟩

structure AssemblyDelegated (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item) where
  entry : ProfileOptions.Profile
  entryOK : ProfileOptions.select
    (ClosureProgram.profile (toInputDelegates s delegates))
    s.environment.depth items = some entry
  enums : List (SchemaOwners.Enumeration × Types.EnumTable)
  enumsOK : CheckPlans.annotate (ClosureProgram.enumerationUse items)
    s.source.enums = some enums
  messages : List (SchemaOwners.Message × MessageRules.Plan)
  messagesOK : CheckPlans.annotate (ClosureProgram.message items)
    s.source.messages = some messages
  slots : List (MessageSlots.Field × ClosureProgram.Binding)
  slotsOK : CheckPlans.annotate
    (ClosureProgram.field (toInputDelegates s delegates) items)
    (fields s) = some slots

def AssemblyDelegated.program {s : Authoring} {delegates : List DelegateDecl}
    {items : List OptionTrees.Item} (a : AssemblyDelegated s delegates items) :
    ClosureProgram.Program :=
  ⟨items,a.entry,a.enums,a.messages,a.slots⟩

def assemblyDelegated_of_assembly (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item) (a : Assembly s items) :
    AssemblyDelegated s delegates items := by
  refine ⟨a.entry,?_ ,a.enums,?_ ,a.messages,?_ ,a.slots,?_⟩
  · simpa [toInputDelegates,ClosureProgram.profile,toInput] using a.entryOK
  · simpa [toInputDelegates,toInput] using a.enumsOK
  · simpa [toInputDelegates,toInput] using a.messagesOK
  · simpa [toInputDelegates,toInput] using a.slotsOK

theorem toAuthorDelegates_legal (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hclosed : SchemaOwners.closed s.source items = true)
    (a : AssemblyDelegated s delegates items)
    (hdag : ImportRanks.ClosedDAG
      (LinkedSchema.graph s.source (AssemblyDelegated.program a)))
    (hdisp : LinkedSchema.dispatch (toInputDelegates s delegates)
      (AssemblyDelegated.program a) = true)
    (horder : OrderedGroups.verified s.source (AssemblyDelegated.program a) = true)
    (hchecks : ∀ g ∈ ChoiceUse.allGroups s.source,
      ∃ b, ChoiceUse.check (toInputDelegates s delegates)
        (AssemblyDelegated.program a) s.choice g = some b) :
    AuthorLegal.Legal (toAuthorDelegates s delegates) := by
  have hcert : OptionTrees.certify s.source.graph
      (ImportRanks.rank s.source.graph) s.source.root s.environment.depth
      (requestsWithDelegates s delegates) = some items :=
    (OptionTrees.certified _ _ _ _ _ _).mpr hv
  have hentry : ProfileOptions.select
      (ClosureProgram.profile (toInputDelegates s delegates))
      (toInputDelegates s delegates).depth items = some a.entry := by
    simpa [toInputDelegates,toInput] using a.entryOK
  have henums : CheckPlans.annotate (ClosureProgram.enumerationUse items)
      (toInputDelegates s delegates).source.enums = some a.enums := by
    simpa [toInputDelegates,toInput] using a.enumsOK
  have hmess : CheckPlans.annotate (ClosureProgram.message items)
      (toInputDelegates s delegates).source.messages = some a.messages := by
    simpa [toInputDelegates,toInput] using a.messagesOK
  have hslots : CheckPlans.annotate
      (ClosureProgram.field (toInputDelegates s delegates) items)
      (ClosureProgram.fields (toInputDelegates s delegates).source) = some a.slots := by
    simpa [toInputDelegates,toInput,fields] using a.slotsOK
  have hassemble : AuthorLegal.assemble (toInputDelegates s delegates) items =
      some (AssemblyDelegated.program a) := by
    unfold AuthorLegal.assemble AssemblyDelegated.program
    rw [hentry,henums,hmess,hslots]
    rfl
  obtain ⟨bounds,hbounds⟩ := groupBounds_of_checks
    (toInputDelegates s delegates) (AssemblyDelegated.program a) s.choice
    (ChoiceUse.allGroups s.source) hchecks
  unfold AuthorLegal.Legal
  dsimp only [toAuthorDelegates,toInputDelegates,toInput,fields] at *
  rw [hcert]
  dsimp only
  rw [hassemble]
  dsimp only
  refine ⟨hclosed,hdag,hdisp,horder,?_⟩
  rw [hbounds]
  trivial

theorem byOwner_local_items_exact (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item) (x : AuthorFields.Intent) (hx : x ∈ s.intents)
    (hxfield : x.field ∈ fields s) (hnd : s.intents.Nodup)
    (huniq : ∀ y ∈ s.intents, y.field.id = x.field.id → y = x)
    (hu : FieldsUnowned s)
    (hdisjDel : ∀ d ∈ delegates, d.owner ≠ x.field.id)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hspell : ∀ a ∈ Spellings.printSlot
      (Types.author x.element (AuthorFields.term s.environment x)),
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
        [Spellings.label a])
    (howner : (s.sites x.field.id).owner = x.field.id) :
    NativeFields.byOwner (s.sites x.field.id) items =
      (Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x))).map
          (atomItem s x.field.id) := by
  have hfull := hv.2.2.2.1
  have hfilt := binds_filter_owner hfull x.field.id
  have hbase := requests_filter_owner s x hx hxfield hnd huniq hu
  have hdel : (delegates.flatMap delegateRequests).filter
      (fun r => decide (r.owner = x.field.id)) = [] := by
    rw [List.filter_flatMap,List.flatMap_eq_nil_iff]
    intro d hd
    rw [List.filter_eq_nil_iff]
    intro r hr htrue
    have hro := delegateRequests_owner d r hr
    have heq : d.owner = x.field.id := by
      rw [← hro]
      exact of_decide_eq_true htrue
    exact hdisjDel d hd heq
  have hreq : (requestsWithDelegates s delegates).filter
      (fun r => decide (r.owner = x.field.id)) = intentRequests s x := by
    unfold requestsWithDelegates
    rw [List.filter_append,hbase,hdel,List.append_nil]
  rw [hreq] at hfilt
  have hb1 := (OptionGroups.binding_exact _ _ _).mp hfilt
  have hb2 := bindAll_intentRequests s x hspell
  have heq : items.filter (fun y => decide (y.key.owner = x.field.id)) =
      (Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x))).map
          (atomItem s x.field.id) := Option.some.inj (hb1.symm.trans hb2)
  simpa [NativeFields.byOwner,howner] using heq

theorem field_local_with_delegates (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item)
    (hnd : s.intents.Nodup)
    (huniq : ∀ x ∈ s.intents, ∀ y ∈ s.intents,
      y.field.id = x.field.id → y = x)
    (hcoverLocal : ∀ f ∈ fields s, s.externalUse f.id = none →
      ∃ x ∈ s.intents, x.field = f)
    (hintentsFields : ∀ x ∈ s.intents, x.field ∈ fields s)
    (hu : FieldsUnowned s)
    (hdisjDel : ∀ x ∈ s.intents, ∀ d ∈ delegates, d.owner ≠ x.field.id)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hintents : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    (hsite : ∀ x ∈ s.intents, SiteAt s x)
    (htype : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hlocalUse : ∀ x ∈ s.intents, s.externalUse x.field.id = none)
    (f : MessageSlots.Field) (hf : f ∈ fields s)
    (hfext : s.externalUse f.id = none) :
    ∃ x ∈ s.intents, x.field = f ∧
      ∃ b : NativeFields.Field,
        ClosureProgram.field (toInput s) items f = some (.localBody b) ∧
        b.position = none ∧ b.boundary = none ∧ b.whenGuard = none ∧
        b.deriveValue = none ∧ b.element = x.element := by
  obtain ⟨x,hx,hxf⟩ := hcoverLocal f hf hfext
  have hxfield : x.field ∈ fields s := hintentsFields x hx
  have hlegal := hintents x hx
  have hlegalFull := hintents x hx
  obtain ⟨_,hrole,helem,huse,hpol,hArm⟩ := hlegal
  have hsitex := hsite x hx
  let term := AuthorFields.term s.environment x
  let slot := Types.author x.element term
  let d := s.sites x.field.id
  have hsite' : d.owner = x.field.id ∧
      d.carrier = slot.options.carrier ∧ d.site = slot.site ∧
      d.here = s.environment.operands x.field.id ∧
      d.minimum = s.environment.minimum x.field.id ∧
      (match x.field.role with | .optional _ => d.explicitPresence = true | _ => True) := by
    simpa [SiteAt,term,d,slot] using hsitex
  rcases hsite' with ⟨hdowner,hdcar,hdloc,hdhere,hdmin,hpres⟩
  have hby := byOwner_local_items_exact s delegates items x hx hxfield hnd
    (huniq x hx) hu (hdisjDel x hx) hv (hspell x hx) hdowner
  have hby' : NativeFields.byOwner (s.sites x.field.id) items =
      (Spellings.printSlot (Types.author x.element term)).map
        (atomItem s x.field.id) := by
    simpa [d,slot,term] using hby
  obtain ⟨b,hcomp,hbel,hbus,hbnd,hwh,hder,hpos⟩ :=
    components_intent s items x hby' hlegalFull hsitex
  have hsiteEq : slot.site = (Types.author x.element x.placement).site := by
    cases hp : x.placement <;>
      simp [slot,term,AuthorFields.term,AuthorFields.spellUse,Types.author,hp]
  have hcomp' : AuthorFields.compatible x.field.role d.site = true := by
    rw [hdloc,hsiteEq]
    exact hrole
  have hfit := fits_of_compatible x.field d hdowner hcomp' hpres
  have hbody : NativeFields.bodyAuthority (NativeFields.byOwner d items) = true := by
    rw [hby']
    exact payload_bodyAuthority s x.field.id _
  have hOK : NativeFields.localOK d b = true := by
    simp [NativeFields.localOK,hder,hpos]
  have hdecl := declared_of_source s items x (htype x hx)
  have hdeclb : ClosureProgram.declared (toInput s).source items b.element = true := by
    simpa [hbel] using hdecl
  have hfieldx : ClosureProgram.field (toInput s) items x.field = some (.localBody b) :=
    (ClosureProgram.local_exact (toInput s) items x.field b).mpr
      ⟨hfit,hlocalUse x hx,hbody,hcomp,hOK,hdeclb⟩
  refine ⟨x,hx,hxf,?_⟩
  rw [← hxf]
  exact ⟨b,hfieldx,hpos,hbnd,hwh,hder,hbel⟩

theorem field_toInputDelegates (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item) (f : MessageSlots.Field) :
    ClosureProgram.field (toInputDelegates s delegates) items f =
      ClosureProgram.field (toInput s) items f := by
  unfold ClosureProgram.field toInputDelegates toInput
  rfl

theorem fields_admitted_mixed (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item)
    (hnd : s.intents.Nodup)
    (huniq : ∀ x ∈ s.intents, ∀ y ∈ s.intents,
      y.field.id = x.field.id → y = x)
    (hintentsFields : ∀ x ∈ s.intents, x.field ∈ fields s)
    (hcoverLocal : ∀ f ∈ fields s, s.externalUse f.id = none →
      ∃ x ∈ s.intents, x.field = f)
    (hu : FieldsUnowned s)
    (hdisjDel : ∀ x ∈ s.intents, ∀ d ∈ delegates, d.owner ≠ x.field.id)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hintents : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    (hsite : ∀ x ∈ s.intents, SiteAt s x)
    (htype : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hlocalUse : ∀ x ∈ s.intents, s.externalUse x.field.id = none)
    (hdelegateCover : ∀ f ∈ fields s, ∀ u,
      s.externalUse f.id = some u → ∃ d ∈ delegates, d.owner = f.id ∧ d.use = u)
    (hdelNodup : delegates.Nodup)
    (hdelUniq : ∀ x ∈ delegates, ∀ y ∈ delegates, y.owner = x.owner → y = x)
    (hdelField : ∀ d ∈ delegates, d.owner ∈ fieldIds s)
    (hdelDisjLocal : ∀ d ∈ delegates, ∀ x ∈ s.intents, x.field.id ≠ d.owner)
    (hdelSpell : ∀ d ∈ delegates,
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        d.file d.delegateSpelling = [.delegate] ∧
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        d.file d.frameSpelling = [.frame])
    (hdelSiteOwner : ∀ d ∈ delegates, (s.sites d.owner).owner = d.owner)
    (hdelFits : ∀ d ∈ delegates, ∀ f ∈ fields s, f.id = d.owner →
      ClosureProgram.fits f (s.sites f.id) = true)
    (hdelSite : ∀ d ∈ delegates,
      (s.sites d.owner).site = .singular ∧
      (s.sites d.owner).carrier = d.use.carrier ∧
      DelegateRules.Operation.decode ∈ d.use.required)
    (hdelFrame : ∀ d ∈ delegates, ∃ ys, d.frameTree = .node ys ∧
      FrameRules.load (s.sites d.owner).here s.environment.depth ys =
        some (FrameRules.Parameters.mk .rest none none none none))
    (hdelResolve : ∀ d ∈ delegates, ∃ c,
      DelegateRules.resolve s.contracts d.use = some c) :
    ∀ f ∈ fields s, ∃ b : ClosureProgram.Binding,
      ClosureProgram.field (toInput s) items f = some b ∧
      (∀ body, b = .localBody body → body.position = none ∧
        body.boundary = none ∧ body.whenGuard = none ∧ body.deriveValue = none) := by
  intro f hf
  cases huse : s.externalUse f.id with
  | none =>
    obtain ⟨x,hx,hxf,b,hfield,hpos,hbnd,hwh,hder,hbel⟩ :=
      field_local_with_delegates s delegates items hnd huniq hcoverLocal
        hintentsFields hu hdisjDel hv hintents hspell hsite htype hlocalUse f hf huse
    refine ⟨.localBody b,hfield,?_⟩
    intro body hbody
    injection hbody with hb
    subst body
    exact ⟨hpos,hbnd,hwh,hder⟩
  | some u =>
    obtain ⟨d,hd,hdid,hdu⟩ := hdelegateCover f hf u huse
    have hfid : f.id = d.owner := hdid.symm
    obtain ⟨c,hc⟩ := hdelResolve d hd
    have hext : s.externalUse f.id = some d.use := by
      rw [huse,hdu]
    have hfit := hdelFits d hd f hf hfid
    have hsiteD : (s.sites f.id).site = .singular ∧
        (s.sites f.id).carrier = d.use.carrier ∧
        DelegateRules.Operation.decode ∈ d.use.required := by
      simpa [hfid] using hdelSite d hd
    have hframeD : ∃ ys, d.frameTree = .node ys ∧
        FrameRules.load (s.sites f.id).here s.environment.depth ys =
          some (FrameRules.Parameters.mk .rest none none none none) := by
      simpa [hfid] using hdelFrame d hd
    obtain ⟨c',hfieldDel⟩ := field_delegate_of_valid s delegates items d hd
      hdelNodup (hdelUniq d hd) (hdelField d hd) hu (hdelDisjLocal d hd) hv
      (hdelSpell d hd).1 (hdelSpell d hd).2 (hdelSiteOwner d hd) f hfid
      hfit hext hsiteD hframeD hc
    refine ⟨.delegated c',hfieldDel,?_⟩
    intro body hbody
    cases hbody

theorem assemblyDelegated_of_parts (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item)
    (entry : ProfileOptions.Profile)
    (hentry : ProfileOptions.select (ClosureProgram.profile (toInputDelegates s delegates))
      s.environment.depth items = some entry)
    (henums : ∃ enums, CheckPlans.annotate (ClosureProgram.enumerationUse items)
      s.source.enums = some enums)
    (hmessages : ∃ messages, CheckPlans.annotate (ClosureProgram.message items)
      s.source.messages = some messages)
    (hfields : ∀ f ∈ fields s, ∃ b, ClosureProgram.field (toInput s) items f = some b) :
    ∃ a : AssemblyDelegated s delegates items, a.entry = entry := by
  obtain ⟨enums,henums⟩ := henums
  obtain ⟨messages,hmessages⟩ := hmessages
  obtain ⟨slots,hslots⟩ := annotate_of_each
    (ClosureProgram.field (toInputDelegates s delegates) items) (fields s) (by
      intro f hf
      obtain ⟨b,hb⟩ := hfields f hf
      exact ⟨b, by rw [field_toInputDelegates]; exact hb⟩)
  exact ⟨⟨entry,hentry,enums,henums,messages,hmessages,slots,hslots⟩,rfl⟩

theorem delegate_items_formed_of_resolved (n : Nat) (x : DelegateDecl)
    (d : NativeFields.SiteInfo) (ys : List Expressions.Child)
    (p : FrameRules.Parameters) (cs : List DelegateRules.Contract)
    (c : DelegateRules.Contract)
    (hresolve : DelegateRules.resolve cs x.use = some c)
    (htree : x.frameTree = .node ys)
    (hload : FrameRules.load d.here (n+1) ys = some p) :
    OptionTrees.Formed (n+1) (delegateAtomItem x) ∧
    OptionTrees.Formed (n+1) (frameAtomItem x) :=
  delegate_items_formed_of_data n x (resolve_name_nonempty hresolve)
    (frameTree_typed_of_load d (n+1) x ys p htree hload)

theorem assemblyDelegated_of_mixed (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item)
    (hnd : s.intents.Nodup)
    (huniq : ∀ x ∈ s.intents, ∀ y ∈ s.intents,
      y.field.id = x.field.id → y = x)
    (hintentsFields : ∀ x ∈ s.intents, x.field ∈ fields s)
    (hcoverLocal : ∀ f ∈ fields s, s.externalUse f.id = none →
      ∃ x ∈ s.intents, x.field = f)
    (hu : FieldsUnowned s)
    (hdisjDel : ∀ x ∈ s.intents, ∀ d ∈ delegates, d.owner ≠ x.field.id)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hintents : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    (hsite : ∀ x ∈ s.intents, SiteAt s x)
    (htype : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hlocalUse : ∀ x ∈ s.intents, s.externalUse x.field.id = none)
    (hdelegateCover : ∀ f ∈ fields s, ∀ u,
      s.externalUse f.id = some u → ∃ d ∈ delegates, d.owner = f.id ∧ d.use = u)
    (hdelNodup : delegates.Nodup)
    (hdelUniq : ∀ x ∈ delegates, ∀ y ∈ delegates, y.owner = x.owner → y = x)
    (hdelField : ∀ d ∈ delegates, d.owner ∈ fieldIds s)
    (hdelDisjLocal : ∀ d ∈ delegates, ∀ x ∈ s.intents, x.field.id ≠ d.owner)
    (hdelSpell : ∀ d ∈ delegates,
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        d.file d.delegateSpelling = [.delegate] ∧
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        d.file d.frameSpelling = [.frame])
    (hdelSiteOwner : ∀ d ∈ delegates, (s.sites d.owner).owner = d.owner)
    (hdelFits : ∀ d ∈ delegates, ∀ f ∈ fields s, f.id = d.owner →
      ClosureProgram.fits f (s.sites f.id) = true)
    (hdelSite : ∀ d ∈ delegates,
      (s.sites d.owner).site = .singular ∧
      (s.sites d.owner).carrier = d.use.carrier ∧
      DelegateRules.Operation.decode ∈ d.use.required)
    (hdelFrame : ∀ d ∈ delegates, ∃ ys, d.frameTree = .node ys ∧
      FrameRules.load (s.sites d.owner).here s.environment.depth ys =
        some (FrameRules.Parameters.mk .rest none none none none))
    (hdelResolve : ∀ d ∈ delegates, ∃ c,
      DelegateRules.resolve s.contracts d.use = some c)
    (entry : ProfileOptions.Profile)
    (hentry : ProfileOptions.select
      (ClosureProgram.profile (toInputDelegates s delegates))
      s.environment.depth items = some entry)
    (henums : ∃ enums, CheckPlans.annotate (ClosureProgram.enumerationUse items)
      s.source.enums = some enums)
    (hmessages : ∃ messages, CheckPlans.annotate (ClosureProgram.message items)
      s.source.messages = some messages) :
    ∃ a : AssemblyDelegated s delegates items, a.entry = entry :=
  assemblyDelegated_of_parts s delegates items entry hentry henums hmessages
    (fun f hf => by
      obtain ⟨b,hb,_⟩ := fields_admitted_mixed s delegates items hnd huniq
        hintentsFields hcoverLocal hu hdisjDel hv hintents hspell hsite htype
        hlocalUse hdelegateCover hdelNodup hdelUniq hdelField hdelDisjLocal
        hdelSpell hdelSiteOwner hdelFits hdelSite hdelFrame hdelResolve f hf
      exact ⟨b,hb⟩)

theorem assemblyDelegated_unique {s : Authoring} {delegates : List DelegateDecl}
    {items : List OptionTrees.Item}
    (a b : AssemblyDelegated s delegates items) : a = b := by
  cases a with
  | mk ae aeOK aen aenOK am amOK asl aslOK =>
    cases b with
    | mk be beOK ben benOK bm bmOK bsl bslOK =>
      have he : ae = be := by
        rw [aeOK] at beOK
        exact Option.some.inj beOK
      have hen : aen = ben := by
        rw [aenOK] at benOK
        exact Option.some.inj benOK
      have hm : am = bm := by
        rw [amOK] at bmOK
        exact Option.some.inj bmOK
      have hsl : asl = bsl := by
        rw [aslOK] at bslOK
        exact Option.some.inj bslOK
      subst he
      subst hen
      subst hm
      subst hsl
      rfl

theorem scan_true_of_group_none (pos : Option Nat)
    (xs : List LayoutRules.Slot)
    (h : ∀ x ∈ xs, x.options.group = none) :
    OrderedGroups.scan pos xs = true := by
  induction xs generalizing pos with
  | nil => rfl
  | cons x xs ih =>
    rw [OrderedGroups.scan]
    have hx := h x (by simp)
    simp [OrderedGroups.validHead,hx]
    exact ih (OrderedGroups.advance pos x)
      (fun y hy => h y (List.mem_cons_of_mem x hy))

theorem verified_delegates_of_shapes (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item) (a : AssemblyDelegated s delegates items)
    (hpos : ∀ (f : MessageSlots.Field) (b : NativeFields.Field),
      f ∈ fields s →
      ClosureProgram.field (toInputDelegates s delegates) items f =
        some (.localBody b) → b.position = none) :
    OrderedGroups.verified s.source (AssemblyDelegated.program a) = true := by
  unfold OrderedGroups.verified
  apply List.all_eq_true.mpr
  intro m hm
  apply scan_true_of_group_none
  intro x hx
  simp only [OrderedGroups.stream,List.mem_map] at hx
  obtain ⟨pair,hpair,rfl⟩ := hx
  rcases pair with ⟨f,b⟩
  have hslotProg : (f,b) ∈ (AssemblyDelegated.program a).slots :=
    (List.mem_filter.mp hpair).1
  have hslot : (f,b) ∈ a.slots := by
    simpa [AssemblyDelegated.program] using hslotProg
  have hann := (CheckPlans.aligned
    (ClosureProgram.field (toInputDelegates s delegates) items)
    (fields s) a.slots).mp a.slotsOK
  have hfield := hann.2 (f,b) hslot
  have hfmem : f ∈ fields s := by
    have hm : f ∈ a.slots.map Prod.fst := List.mem_map.mpr ⟨(f,b),hslot,rfl⟩
    simpa [hann.1] using hm
  cases b with
  | delegated c =>
    simp [OrderedGroups.project,OrderedGroups.blank]
  | localBody body =>
    have hp := hpos f body hfmem hfield
    simp [OrderedGroups.project,OrderedGroups.blank,hp]

theorem verified_delegates_of_mixed (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item)
    (hnd : s.intents.Nodup)
    (huniq : ∀ x ∈ s.intents, ∀ y ∈ s.intents,
      y.field.id = x.field.id → y = x)
    (hintentsFields : ∀ x ∈ s.intents, x.field ∈ fields s)
    (hcoverLocal : ∀ f ∈ fields s, s.externalUse f.id = none →
      ∃ x ∈ s.intents, x.field = f)
    (hu : FieldsUnowned s)
    (hdisjDel : ∀ x ∈ s.intents, ∀ d ∈ delegates, d.owner ≠ x.field.id)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hintents : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    (hsite : ∀ x ∈ s.intents, SiteAt s x)
    (htype : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hlocalUse : ∀ x ∈ s.intents, s.externalUse x.field.id = none)
    (hdelegateCover : ∀ f ∈ fields s, ∀ u,
      s.externalUse f.id = some u → ∃ d ∈ delegates, d.owner = f.id ∧ d.use = u)
    (hdelNodup : delegates.Nodup)
    (hdelUniq : ∀ x ∈ delegates, ∀ y ∈ delegates, y.owner = x.owner → y = x)
    (hdelField : ∀ d ∈ delegates, d.owner ∈ fieldIds s)
    (hdelDisjLocal : ∀ d ∈ delegates, ∀ x ∈ s.intents, x.field.id ≠ d.owner)
    (hdelSpell : ∀ d ∈ delegates,
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        d.file d.delegateSpelling = [.delegate] ∧
      Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
        d.file d.frameSpelling = [.frame])
    (hdelSiteOwner : ∀ d ∈ delegates, (s.sites d.owner).owner = d.owner)
    (hdelFits : ∀ d ∈ delegates, ∀ f ∈ fields s, f.id = d.owner →
      ClosureProgram.fits f (s.sites f.id) = true)
    (hdelSite : ∀ d ∈ delegates,
      (s.sites d.owner).site = .singular ∧
      (s.sites d.owner).carrier = d.use.carrier ∧
      DelegateRules.Operation.decode ∈ d.use.required)
    (hdelFrame : ∀ d ∈ delegates, ∃ ys, d.frameTree = .node ys ∧
      FrameRules.load (s.sites d.owner).here s.environment.depth ys =
        some (FrameRules.Parameters.mk .rest none none none none))
    (hdelResolve : ∀ d ∈ delegates, ∃ c,
      DelegateRules.resolve s.contracts d.use = some c)
    (a : AssemblyDelegated s delegates items) :
    OrderedGroups.verified s.source (AssemblyDelegated.program a) = true := by
  apply verified_delegates_of_shapes s delegates items a
  intro f b hfmem hfield
  rw [field_toInputDelegates] at hfield
  obtain ⟨b',hfield',hshape⟩ := fields_admitted_mixed s delegates items hnd huniq
    hintentsFields hcoverLocal hu hdisjDel hv hintents hspell hsite htype hlocalUse
    hdelegateCover hdelNodup hdelUniq hdelField hdelDisjLocal hdelSpell
    hdelSiteOwner hdelFits hdelSite hdelFrame hdelResolve f hfmem
  have hb : b' = .localBody b := by
    rw [hfield'] at hfield
    exact Option.some.inj hfield
  subst b'
  exact (hshape b rfl).1

theorem local_slot_element_of_mixed (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item)
    (hnd : s.intents.Nodup)
    (huniq : ∀ x ∈ s.intents, ∀ y ∈ s.intents,
      y.field.id = x.field.id → y = x)
    (hcoverLocal : ∀ f ∈ fields s, s.externalUse f.id = none →
      ∃ x ∈ s.intents, x.field = f)
    (hintentsFields : ∀ x ∈ s.intents, x.field ∈ fields s)
    (hu : FieldsUnowned s)
    (hdisjDel : ∀ x ∈ s.intents, ∀ d ∈ delegates, d.owner ≠ x.field.id)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hintents : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    (hsite : ∀ x ∈ s.intents, SiteAt s x)
    (htype : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hlocalUse : ∀ x ∈ s.intents, s.externalUse x.field.id = none)
    (a : AssemblyDelegated s delegates items)
    (f : MessageSlots.Field) (b : NativeFields.Field)
    (hslot : (f,.localBody b) ∈ a.slots) :
    ∃ x ∈ s.intents, x.field = f ∧ b.element = x.element := by
  have hann := (CheckPlans.aligned
    (ClosureProgram.field (toInputDelegates s delegates) items)
    (fields s) a.slots).mp a.slotsOK
  have hfieldDel := hann.2 (f,.localBody b) hslot
  have hfield : ClosureProgram.field (toInput s) items f =
      some (.localBody b) := by
    simpa [field_toInputDelegates] using hfieldDel
  have hfmem : f ∈ fields s := by
    have hm : f ∈ a.slots.map Prod.fst := List.mem_map.mpr
      ⟨(f,.localBody b),hslot,rfl⟩
    simpa [hann.1] using hm
  have hcomp : NativeFields.components (s.sites f.id) s.environment.depth
      (NativeFields.byOwner (s.sites f.id) items) b := by
    rcases (ClosureProgram.local_exact (toInput s) items f b).mp hfield with
      ⟨_,_,_,hc,_,_⟩
    exact hc
  have hext : s.externalUse f.id = none := by
    rcases (ClosureProgram.local_exact (toInput s) items f b).mp hfield with
      ⟨_,he,_,_,_,_⟩
    exact he
  obtain ⟨x,hx,hxf,b',hfield',_,_,_,_,hbel⟩ :=
    field_local_with_delegates s delegates items hnd huniq hcoverLocal
      hintentsFields hu hdisjDel hv hintents hspell hsite htype hlocalUse f hfmem hext
  have hcomp' : NativeFields.components (s.sites f.id) s.environment.depth
      (NativeFields.byOwner (s.sites f.id) items) b' := by
    rcases (ClosureProgram.local_exact (toInput s) items f b').mp hfield' with
      ⟨_,_,_,hc,_,_⟩
    exact hc
  have hres1 : NativeFields.resolved (s.sites f.id) s.environment.depth
      (NativeFields.byOwner (s.sites f.id) items) = some b :=
    (NativeFields.resolved_exact (s.sites f.id) s.environment.depth
      (NativeFields.byOwner (s.sites f.id) items) b).mpr hcomp
  have hres2 : NativeFields.resolved (s.sites f.id) s.environment.depth
      (NativeFields.byOwner (s.sites f.id) items) = some b' :=
    (NativeFields.resolved_exact (s.sites f.id) s.environment.depth
      (NativeFields.byOwner (s.sites f.id) items) b').mpr hcomp'
  have hb : b = b' := by
    rw [hres1] at hres2
    exact Option.some.inj hres2
  rw [hb]
  exact ⟨x,hx,hxf,hbel⟩

def MessageOrder (s : SchemaOwners.Source)
    (ints : List AuthorFields.Intent) : Prop :=
  ∃ rank : Nat → Nat,
    ∀ m ∈ s.messages, ∀ f ∈ m.schema.fields, ∀ x ∈ ints,
      x.field = f → ∀ t, x.element = .message t → rank t < rank m.schema.id

theorem closedDAG_of_imports_verified (g : Imports.Graph) (r : Nat → Nat)
    (hv : Imports.verified g r = true) :
    ImportRanks.ClosedDAG g := by
  intro x hx e he
  exact ⟨((Imports.verified_exact g r).mp hv x hx e he).1,
    Imports.import_acyclic hv hx he⟩

theorem graph_verified_of_order (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item) (a : AssemblyDelegated s delegates items)
    (hdecl : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hlocal : ∀ (f : MessageSlots.Field) (b : NativeFields.Field),
      (f,.localBody b) ∈ a.slots →
        ∃ x ∈ s.intents, x.field = f ∧ b.element = x.element)
    (horder : MessageOrder s.source s.intents) :
    ∃ r, Imports.verified
      (LinkedSchema.graph s.source (AssemblyDelegated.program a)) r = true := by
  obtain ⟨rank,hrank⟩ := horder
  refine ⟨rank,?_⟩
  apply List.all_eq_true.mpr
  intro x hx
  apply List.all_eq_true.mpr
  intro e he
  simp only [Bool.and_eq_true,decide_eq_true_eq]
  have hx' := hx
  simp only [LinkedSchema.graph,List.mem_map] at hx'
  obtain ⟨m,hm,hmx⟩ := hx'
  have he' := he
  simp only [LinkedSchema.graph,List.mem_flatMap] at he'
  obtain ⟨m2,hm2,he2⟩ := he'
  have hm2id : m2.schema.id = x := by
    by_cases hc : m2.schema.id = x
    · exact hc
    · rw [if_neg hc] at he2
      exact (List.not_mem_nil he2).elim
  rw [if_pos hm2id] at he2
  simp only [LinkedSchema.edges,List.mem_flatMap] at he2
  obtain ⟨slot,hslot,he3⟩ := he2
  rcases slot with ⟨f,bind⟩
  have hfmem : f ∈ m2.schema.fields := by
    by_cases hc : f ∈ m2.schema.fields
    · exact hc
    · rw [if_neg hc] at he3
      exact (List.not_mem_nil he3).elim
  rw [if_pos hfmem] at he3
  cases bind with
  | delegated c =>
    simp [LinkedSchema.child] at he3
  | localBody b =>
    have hslotA : (f,.localBody b) ∈ a.slots := by
      simpa [AssemblyDelegated.program] using hslot
    obtain ⟨xi,hxi,hxif,hbelem⟩ := hlocal f b hslotA
    simp only [LinkedSchema.child] at he3
    cases hb : b.element with
    | message target =>
      simp [hb] at he3
      have hxiElem : xi.element = .message target :=
        hbelem.symm.trans hb
      obtain ⟨m',hm',hm'id⟩ := (hdecl xi hxi).1 target hxiElem
      have htargetMem : target ∈
          (LinkedSchema.graph s.source (AssemblyDelegated.program a)).files := by
        simp only [LinkedSchema.graph,List.mem_map]
        exact ⟨m',hm',hm'id⟩
      have hlt : rank target < rank x := by
        have hlt0 := hrank m2 hm2 f hfmem xi hxi hxif target hxiElem
        simpa [hm2id] using hlt0
      rw [he3]
      exact ⟨htargetMem,hlt⟩
    | _ =>
      simp [hb] at he3

theorem closedDAG_of_order (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item) (a : AssemblyDelegated s delegates items)
    (hdecl : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hlocal : ∀ (f : MessageSlots.Field) (b : NativeFields.Field),
      (f,.localBody b) ∈ a.slots →
        ∃ x ∈ s.intents, x.field = f ∧ b.element = x.element)
    (horder : MessageOrder s.source s.intents) :
    ImportRanks.ClosedDAG
      (LinkedSchema.graph s.source (AssemblyDelegated.program a)) := by
  obtain ⟨r,hv⟩ := graph_verified_of_order s delegates items a hdecl hlocal horder
  exact closedDAG_of_imports_verified _ r hv

theorem closedDAG_of_mixed (s : Authoring) (delegates : List DelegateDecl)
    (items : List OptionTrees.Item)
    (hnd : s.intents.Nodup)
    (huniq : ∀ x ∈ s.intents, ∀ y ∈ s.intents,
      y.field.id = x.field.id → y = x)
    (hcoverLocal : ∀ f ∈ fields s, s.externalUse f.id = none →
      ∃ x ∈ s.intents, x.field = f)
    (hintentsFields : ∀ x ∈ s.intents, x.field ∈ fields s)
    (hu : FieldsUnowned s)
    (hdisjDel : ∀ x ∈ s.intents, ∀ d ∈ delegates, d.owner ≠ x.field.id)
    (hv : OptionTrees.Valid s.source.graph (ImportRanks.rank s.source.graph)
      s.source.root s.environment.depth (requestsWithDelegates s delegates) items)
    (hintents : ∀ x ∈ s.intents, AuthorFields.Legal s.environment x)
    (hspell : ∀ x ∈ s.intents,
      ∀ a ∈ Spellings.printSlot
        (Types.author x.element (AuthorFields.term s.environment x)),
        Imports.symbols s.source.graph (ImportRanks.rank s.source.graph)
          (s.fileOf x.field.id) (s.spellOf x.field.id (Spellings.label a)) =
          [Spellings.label a])
    (hsite : ∀ x ∈ s.intents, SiteAt s x)
    (htype : ∀ x ∈ s.intents, DeclaredFromSource s items x.element)
    (hlocalUse : ∀ x ∈ s.intents, s.externalUse x.field.id = none)
    (a : AssemblyDelegated s delegates items)
    (horder : MessageOrder s.source s.intents) :
    ImportRanks.ClosedDAG
      (LinkedSchema.graph s.source (AssemblyDelegated.program a)) := by
  apply closedDAG_of_order s delegates items a htype
  · intro f b hslot
    exact local_slot_element_of_mixed s delegates items hnd huniq hcoverLocal
      hintentsFields hu hdisjDel hv hintents hspell hsite htype hlocalUse a f b hslot
  · exact horder

def FieldFileAgrees (s : Authoring) : Prop :=
  ∀ m ∈ s.source.messages, ∀ f ∈ m.schema.fields, s.fileOf f.id = m.file

def DelegateFileAgrees (s : Authoring) (d : DelegateDecl) : Prop :=
  ∀ m ∈ s.source.messages, d.owner ∈ m.schema.fields.map (fun f => f.id) →
    d.file = m.file

def ClaimsDistinct (s : SchemaOwners.Source) : Prop :=
  ((SchemaOwners.claims s).map SchemaOwners.Claim.owner).Nodup ∧
    (s.messages.map SchemaOwners.Message.qualified).Nodup

def ClaimsInClosure (s : SchemaOwners.Source) : Prop :=
  ∀ c ∈ SchemaOwners.claims s, c.file ∈ SchemaOwners.fileSet s

theorem expected_atomItem (s : Authoring) (owner : Nat)
    (a : Spellings.Atom Vocabulary.Tree) :
    SchemaOwners.expected (atomItem s owner a) =
      ⟨owner,s.fileOf owner,.field⟩ := by
  cases a <;>
    simp [SchemaOwners.expected,atomItem,atomRequest,Spellings.label,
      OptionGroups.assign,OptionGroups.host,Vocabulary.extensionSpec]

theorem expected_delegateAtomItem (x : DelegateDecl) :
    SchemaOwners.expected (delegateAtomItem x) = ⟨x.owner,x.file,.field⟩ := by
  simp [SchemaOwners.expected,delegateAtomItem,OptionGroups.host]

theorem expected_frameAtomItem (x : DelegateDecl) :
    SchemaOwners.expected (frameAtomItem x) = ⟨x.owner,x.file,.field⟩ := by
  simp [SchemaOwners.expected,frameAtomItem,OptionGroups.host]

theorem expected_atomItem_mem_claims (s : Authoring)
    (hfile : FieldFileAgrees s) (owner : Nat)
    (hf : owner ∈ fieldIds s)
    (a : Spellings.Atom Vocabulary.Tree) :
    SchemaOwners.expected (atomItem s owner a) ∈ SchemaOwners.claims s.source := by
  unfold fieldIds at hf
  simp only [List.mem_map] at hf
  obtain ⟨f,hf,hfid⟩ := hf
  have hf' : f ∈ ClosureProgram.fields s.source := by simpa [fields] using hf
  simp only [ClosureProgram.fields,List.mem_flatMap] at hf'
  obtain ⟨m,hm,hfm⟩ := hf'
  have hmfile := hfile m hm f hfm
  rw [expected_atomItem,← hfid,hmfile]
  simp only [SchemaOwners.claims,SchemaOwners.body,
    List.mem_append,List.mem_flatMap,List.mem_cons,List.mem_map]
  left; right
  refine ⟨m,hm,?_⟩
  right; right
  exact ⟨f,hfm,rfl⟩

theorem expected_delegateAtomItem_mem_claims (s : Authoring) (d : DelegateDecl)
    (hf : d.owner ∈ fieldIds s)
    (hfile : DelegateFileAgrees s d) :
    SchemaOwners.expected (delegateAtomItem d) ∈ SchemaOwners.claims s.source := by
  unfold fieldIds at hf
  simp only [List.mem_map] at hf
  obtain ⟨f,hf,hfid⟩ := hf
  have hf' : f ∈ ClosureProgram.fields s.source := by simpa [fields] using hf
  simp only [ClosureProgram.fields,List.mem_flatMap] at hf'
  obtain ⟨m,hm,hfm⟩ := hf'
  have hmfile := hfile m hm (List.mem_map.mpr ⟨f,hfm,hfid⟩)
  rw [expected_delegateAtomItem,← hfid,hmfile]
  simp only [SchemaOwners.claims,SchemaOwners.body,
    List.mem_append,List.mem_flatMap,List.mem_cons,List.mem_map]
  left; right
  refine ⟨m,hm,?_⟩
  right; right
  exact ⟨f,hfm,rfl⟩

theorem expected_frameAtomItem_mem_claims (s : Authoring) (d : DelegateDecl)
    (hf : d.owner ∈ fieldIds s)
    (hfile : DelegateFileAgrees s d) :
    SchemaOwners.expected (frameAtomItem d) ∈ SchemaOwners.claims s.source := by
  rw [expected_frameAtomItem]
  have h := expected_delegateAtomItem_mem_claims s d hf hfile
  rw [expected_delegateAtomItem] at h
  exact h

theorem closed_of_attribution (s : SchemaOwners.Source)
    (items : List OptionTrees.Item)
    (hd : ClaimsDistinct s)
    (hfiles : ClaimsInClosure s)
    (hattr : ∀ y ∈ items, SchemaOwners.expected y ∈ SchemaOwners.claims s) :
    SchemaOwners.closed s items = true := by
  rw [SchemaOwners.scope]
  exact ⟨hd.1,hd.2,hfiles,hattr⟩

theorem messageOrder_of_no_refs (s : SchemaOwners.Source)
    (ints : List AuthorFields.Intent)
    (h : ∀ x ∈ ints, ∀ t, x.element ≠ .message t) :
    MessageOrder s ints := by
  refine ⟨fun _ => 0,?_⟩
  intro m hm f hf x hx hxf t hxt
  exact (h x hx t hxt).elim

theorem dispatch_of_root (i : ClosureProgram.Input) (p : ClosureProgram.Program)
    (d : TextLookup.Decl) (h : p.entry.selected = .root d) :
    LinkedSchema.dispatch i p = true := by
  simp [LinkedSchema.dispatch,h]

theorem dispatch_of_dispatch (i : ClosureProgram.Input) (p : ClosureProgram.Program)
    (mode : ChoiceSources.KindOf) (t : ObjectSets.Table)
    (h : p.entry.selected = .dispatch mode t)
    (hkeys : i.entryKeys = KeySpace.domain t.widths) :
    LinkedSchema.dispatch i p = true := by
  simp [LinkedSchema.dispatch,h,hkeys]
