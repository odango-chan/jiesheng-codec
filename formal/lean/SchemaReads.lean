import ClosureProgram

namespace SchemaReads
open ClosureProgram SourceDecl

/- A2-COMMON-003. Construct the actual lexical member, scalar and
   child tables from the interpreted declarations. One instantiation
   is for one call path and its event schedule. The event and branch
   labels remain scheduling evidence. Unresolved IDs have no scalar
   type and cannot be made readable by an event certificate. -/
structure Events where
  dictionary : TextLookup.Dictionary
  origin : Nat → List Nat
  guards : Nat → List Nat
  producer : Nat → Nat
  activation : Nat → Lexical.Activation
  rank : Nat → Nat

abbrev Slot := MessageSlots.Field × ClosureProgram.Binding

def owner (x : Slot) := x.1.id

def covers (p : Program) (e : Events) :=
  decide ((p.slots.map owner).Nodup ∧ (e.dictionary.map Prod.fst).Nodup ∧
    (e.dictionary.map Prod.snd).Nodup) &&
  p.slots.all fun x => decide (x.1.name ∈ e.dictionary.map Prod.fst)

def token (e : Events) (w : Names.Word) :=
  ((Codebooks.findBy Prod.fst e.dictionary w).map Prod.snd).getD 0

theorem names {p : Program} {e : Events} (h : covers p e = true) (x : Slot)
    (hx : x ∈ p.slots) (w : Names.Word) (k : Nat) (hw : (w,k) ∈ e.dictionary) :
    token e x.1.name = k ↔ x.1.name = w := by
  simp only [covers,Bool.and_eq_true,List.all_eq_true,decide_eq_true_eq] at h
  obtain ⟨⟨s,n⟩,hm,eq⟩ := List.mem_map.mp (h.2 x hx)
  change s = x.1.name at eq
  subst s
  have t := (Codebooks.search Prod.fst e.dictionary _ _ h.1.2.1).mpr ⟨hm,rfl⟩
  rw [token,t]
  change n = k ↔ _
  constructor
  · intro hk
    subst k
    have a := (Codebooks.search Prod.snd e.dictionary n _ h.1.2.2).mpr ⟨hm,rfl⟩
    have b := (Codebooks.search Prod.snd e.dictionary n _ h.1.2.2).mpr ⟨hw,rfl⟩
    exact congrArg Prod.fst (Option.some.inj (a.symm.trans b))
  · rintro rfl
    have b := (Codebooks.search Prod.fst e.dictionary _ _ h.1.2.1).mpr ⟨hw,rfl⟩
    exact congrArg Prod.snd (Option.some.inj (t.symm.trans b))

def slot (p : Program) (id : Nat) := Codebooks.findBy owner p.slots id

def element (p : Program) (id : Nat) : Option Types.Element :=
  match slot p id with
  | some (_,.localBody b) => some b.element
  | _ => none

def shape (id : Nat) : ClosureProgram.Binding → Shape
  | .delegated _ => .scalar id
  | .localBody b =>
    match b.useSite,b.element with
    | .repeated _,_ => .repeated id
    | _,.message t => .message ⟨t⟩
    | _,_ => .scalar id

def node (p : Program) (e : Events) (id : FieldId) : Field :=
  let i := id.index
  match slot p i with
  | none => ⟨0,e.origin i,.scalar i,e.guards i,e.producer i⟩
  | some x => ⟨token e x.1.name,e.origin i,shape i x.2,e.guards i,e.producer i⟩

def members (s : SchemaOwners.Source) (f : FrameId) :=
  s.messages.flatMap fun m =>
    if m.schema.id = f.index then m.schema.fields.map fun x => FieldId.mk x.id else []

def lexical (i : Input) (p : Program) (e : Events) : Source :=
  ⟨members i.source,node p e⟩

def site (i : Input) (p : Program) (e : Events) (root : Nat) (calls : List Nat) (u : Use) :
    Operands.Site :=
  ⟨e.dictionary,lexical i p e,root,calls,u,e.rank,e.activation,element p⟩

theorem membership (s : SchemaOwners.Source) (f id : Nat) :
    FieldId.mk id ∈ members s ⟨f⟩ ↔
    ∃ m ∈ s.messages, m.schema.id = f ∧ ∃ d ∈ m.schema.fields, d.id = id := by
  rw [members,List.mem_flatMap]
  constructor
  · rintro ⟨m,hm,h⟩
    split at h
    · rename_i eq
      obtain ⟨d,hd,he⟩ := List.mem_map.mp h
      exact ⟨m,hm,eq,d,hd,FieldId.mk.inj he⟩
    · contradiction
  · rintro ⟨m,hm,eq,d,hd,rfl⟩
    exact ⟨m,hm,by simp only [eq,ite_true]; exact List.mem_map.mpr ⟨d,hd,rfl⟩⟩

theorem present_in_source {i : Input} {p : Program} {e : Events} {u : Use} {f id : Nat}
    {ks : List Nat} (h : Read (lexical i p e) u e.rank f ks id) :
    ∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = id := by
  induction h with
  | @last f k id hc _ =>
    have hm : id ∈ candidates (lexical i p e) f k := by rw [hc]; exact .head _
    obtain ⟨a,ha,he⟩ := List.mem_map.mp (List.mem_filter.mp hm).1
    cases a with
    | mk idx =>
      change idx = id at he
      subst idx
      obtain ⟨m,m₁,_,d,hd,eq⟩ := (membership i.source f id).mp ha
      exact ⟨m,m₁,d,hd,eq⟩
  | next _ _ _ _ ih => exact ih

theorem promoted (i : Input) (p : Program) (e : Events) (root : Nat) (calls : List Nat)
    (u : Use) (id : Nat) (t : Operands.Domain) (ok : covers p e = true)
    (h : Operands.scalar (site i p e root calls u) id = some t) :
    ∃ d b, (d,.localBody b) ∈ p.slots ∧ d.id = id ∧
      shape id (.localBody b) = .scalar id ∧ Types.legal b.element = true ∧
      Operands.promote b.element = some t := by
  simp only [covers,Bool.and_eq_true,decide_eq_true_eq] at ok
  cases hs : slot p id with
  | none => simp [Operands.scalar,site,lexical,node,element,hs] at h
  | some x =>
    obtain ⟨mem,eq⟩ := (Codebooks.search owner p.slots id x ok.1.1).mp hs
    obtain ⟨d,b⟩ := x
    cases b with
    | delegated c => simp [Operands.scalar,site,lexical,node,shape,element,hs] at h
    | localBody b =>
      have form : ∀ code, shape id (.localBody b) = .scalar code → code = id := by
        intro code he
        rw [shape] at he
        split at he <;> first | contradiction | exact (Shape.scalar.inj he).symm
      simp only [Operands.scalar,site,lexical,node,hs] at h
      split at h
      · rename_i code hc
        have he := form code hc
        subst code
        simp only [element,hs] at h
        change (if Types.legal b.element then Operands.promote b.element else none) = some t at h
        split at h
        · rename_i legal
          exact ⟨d,b,mem,eq,hc,legal,h⟩
        · contradiction
      · contradiction

theorem ref_origin {i : Input} {p : Program} {e : Events} {root : Nat} {calls : List Nat}
    {u : Use} {word : Names.Word} {v : Operands.Binding}
    (hp : Interprets i p) (ok : covers p e = true)
    (h : Operands.bind (site i p e root calls u) word false = some v) :
    e.rank v.event < e.rank u.event ∧ v.activation = false ∧
    (∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = v.occurrence) ∧
    ∃ (d : MessageSlots.Field) (b : NativeFields.Field), d.id = v.occurrence ∧ field i p.items d = some (.localBody b) ∧
      Types.legal b.element = true ∧ Operands.promote b.element = some v.domain := by
  have valid := ok
  simp only [covers,Bool.and_eq_true,decide_eq_true_eq] at valid
  have event := Operands.producer (site i p e root calls u) word v false valid.1.2.1 h
  refine ⟨event.1,event.2.1,?_⟩
  obtain ⟨id,hc,t,ht,rfl⟩ := (Operands.ref_exact (site i p e root calls u) word v valid.1.2.1).mp h
  obtain ⟨_,_,_,_,_,_,_,_,path⟩ := hc
  obtain ⟨d,b,hm,eq,_,legal,domain⟩ := promoted i p e root calls u id t ok ht
  obtain ⟨_,_,_,_,_,_,_,_,all⟩ := hp
  exact ⟨present_in_source (i := i) (p := p) (e := e) path,d,b,eq,all _ hm,legal,domain⟩

theorem typed_present_source {i : Input} {p : Program} {e : Events}
    {root : Nat} {calls : List Nat} {u : Use} {f id : Nat} {ks : List Nat}
    (h : Lexical.Typed (Operands.present (site i p e root calls u)) f ks id) :
    ∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = id := by
  induction h with
  | @last f k id hc ha ht =>
      have eq : candidates (Lexical.terminal
          (Operands.present (site i p e root calls u))) f k =
          candidates (lexical i p e) f k := by
        simp only [candidates,Lexical.terminal,Lexical.finalSource,Operands.present,
          site,lexical,SourceDecl.membersOf]
      have hc' : candidates (lexical i p e) f k = [id] := by
        rw [← eq]
        exact hc
      have hm : id ∈ membersOf (lexical i p e) f := by
        have hmem : id ∈ candidates (lexical i p e) f k := by simp [hc']
        exact (List.mem_filter.mp hmem).1
      obtain ⟨fid,hfid,hid⟩ := List.mem_map.mp hm
      cases fid with
      | mk idx =>
          change idx = id at hid
          subst idx
          obtain ⟨m,hmem,eqf,d,hd,eqd⟩ := (membership i.source f id).mp hfid
          exact ⟨m,hmem,d,hd,eqd⟩
  | @more f k i child ks out hc ha hm _ ih =>
      exact ih

theorem present_origin {i : Input} {p : Program} {e : Events} {root : Nat} {calls : List Nat}
    {u : Use} {word : Names.Word} {v : Operands.Binding}
    (ok : covers p e = true)
    (h : Operands.bind (site i p e root calls u) word true = some v) :
    e.rank v.event < e.rank u.event ∧ v.activation = true ∧ v.spelling = word ∧
    (∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = v.occurrence) := by
  have valid := ok
  simp only [covers,Bool.and_eq_true,decide_eq_true_eq] at valid
  have hm : (Operands.activationPath (site i p e root calls u) word).map
      (Operands.decision (site i p e root calls u) word) = some v := by
    simpa [Operands.bind] using h
  obtain ⟨id,hid,rfl⟩ := (Codebooks.mapped _ _ _).mp hm
  obtain ⟨q,safe,ks,ht,fs,hchain,f,hf,typed⟩ :=
    (Operands.activation_exact (site i p e root calls u) word id valid.1.2.1).mp hid
  have event := (Lexical.type_and_event typed).2
  have source := typed_present_source typed
  exact ⟨event,rfl,rfl,source⟩

end SchemaReads
