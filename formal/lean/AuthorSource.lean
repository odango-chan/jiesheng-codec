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
