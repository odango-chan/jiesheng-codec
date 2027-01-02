import LinkedSchema

namespace ProgramSpelling
open OptionGroups OptionTrees Imports ClosureProgram LinkedSchema

/- A2-COMMON-001/002. The model retains resolved option records and
   provenance. The printed source needs a real file-visible spelling
   for every extension. Choose a token from the pinned declarations,
   never an unqualified fallback. Text escaping and actual descriptor
   extraction are separate. -/
def resolves (g : Graph) (y : Item) (token : Nat) :=
  symbols g (ImportRanks.rank g) y.file token = [y.key.extensionId]

def pick (p : Nat → Bool) : List Nat → Nat
  | [] => 0
  | t :: ts => if p t then t else pick p ts

theorem picked (p : Nat → Bool) (ts : List Nat) (h : ∃ t ∈ ts, p t = true) :
    p (pick p ts) = true := by
  induction ts with
  | nil => simp at h
  | cons t ts ih =>
    rw [pick]
    split
    · assumption
    · rename_i bad
      obtain ⟨x,m,ok⟩ := h
      rcases List.mem_cons.mp m with he | rest
      · subst x; contradiction
      · exact ih ⟨x,rest,ok⟩

def spell (g : Graph) (y : Item) : Request :=
  let tokens := g.declarations.flatMap Definition.spellings
  let token := pick (fun t => decide (symbols g (ImportRanks.rank g) y.file t =
    [y.key.extensionId])) tokens
  ⟨y.file,y.location,y.key.owner,host y.key.extensionId,token,y.key.path,y.value⟩

theorem visible_name (g : Graph) (y : Item) (h : ∃ t, resolves g y t) :
    resolves g y (spell g y).spelling := by
  let p := fun t => decide (symbols g (ImportRanks.rank g) y.file t = [y.key.extensionId])
  obtain ⟨t,ht⟩ := h
  unfold resolves at ht
  have mem : y.key.extensionId ∈ symbols g (ImportRanks.rank g) y.file t := by
    rw [ht]
    exact .head _
  unfold symbols at mem
  obtain ⟨d,hd,_⟩ := List.mem_map.mp mem
  obtain ⟨m,valid⟩ := List.mem_filter.mp hd
  simp only [Bool.and_eq_true,decide_eq_true_eq] at valid
  have token : t ∈ g.declarations.flatMap Definition.spellings :=
    List.mem_flatMap.mpr ⟨d,m,valid.1⟩
  have ok : p t = true := by simp only [p,decide_eq_true_eq]; exact ht
  have chosen := picked p _ ⟨t,token,ok⟩
  simp only [p,decide_eq_true_eq] at chosen
  exact chosen

theorem resolvable_of_unique_visible
    {g : Graph} {y : Item} (hg : ImportRanks.ClosedDAG g)
    (hy : y.file ∈ g.files) (hd : g.declarations.Nodup)
    (h : ∃ d ∈ g.declarations, d.extensionId = y.key.extensionId ∧
      ∃ t ∈ d.spellings, Imports.Route g .visible y.file d.file ∧
        (∀ d', Imports.VisibleToken g y.file t d' → d' = d)) :
    ∃ t, resolves g y t := by
  obtain ⟨d,hdmem,hext,t,ht,hr,uniq⟩ := h
  have hv := (ImportRanks.rank_exact g).mpr hg
  have uniqueVisible : ∀ d₁ d₂, Imports.VisibleToken g y.file t d₁ →
      Imports.VisibleToken g y.file t d₂ → d₁ = d₂ := by
    intro d₁ d₂ h₁ h₂
    exact (uniq d₁ h₁).trans (uniq d₂ h₂).symm
  have hsym := (Imports.symbols_eq_singleton_iff_unique_visible hv hy hd).mpr
    ⟨⟨d,⟨hdmem,ht,hr⟩,hext⟩,uniqueVisible⟩
  exact ⟨t,hsym⟩

theorem spell_all (g : Graph) (ys : List Item) (h : ∀ y ∈ ys, ∃ t, resolves g y t) :
    Binds (symbols g (ImportRanks.rank g)) (ys.map (spell g)) ys := by
  induction ys with
  | nil => exact .nil
  | cons y ys ih =>
    obtain ⟨ok,rest⟩ := List.forall_mem_cons.mp h
    exact .cons (x := spell g y) (e := y.key.extensionId) (visible_name g y ok) rfl (ih rest)

theorem original_names (g : Graph) (xs : List Request) (ys : List Item)
    (h : Binds (symbols g (ImportRanks.rank g)) xs ys) :
    ∀ y ∈ ys, ∃ t, resolves g y t := by
  induction h with
  | nil => simp
  | @cons x e xs ys ok _ _ ih =>
    exact List.forall_mem_cons.mpr ⟨⟨x.spelling,ok⟩,ih⟩

def writable (i : Input) (p : Program) :=
  ImportRanks.ClosedDAG i.source.graph ∧ i.source.root ∈ i.source.graph.files ∧
  (∀ y ∈ p.items, ∃ t, resolves i.source.graph y t) ∧
  (singletonKeys p.items).Nodup ∧ ∀ y ∈ p.items, Formed i.depth y

def Declared (g : Graph) (y : Item) : Prop :=
  ∃ d ∈ g.declarations, d.extensionId = y.key.extensionId ∧
    ∃ t ∈ d.spellings, Imports.Route g .visible y.file d.file ∧
      ∀ d', Imports.VisibleToken g y.file t d' → d' = d

theorem writable_of_declared (i : Input) (p : Program)
    (dag : ImportRanks.ClosedDAG i.source.graph)
    (root : i.source.root ∈ i.source.graph.files)
    (hd : i.source.graph.declarations.Nodup)
    (files : ∀ y ∈ p.items, y.file ∈ i.source.graph.files)
    (names : ∀ y ∈ p.items, Declared i.source.graph y)
    (hdkeys : (singletonKeys p.items).Nodup)
    (formed : ∀ y ∈ p.items, Formed i.depth y) :
    writable i p := by
  refine ⟨dag,root,?_,hdkeys,formed⟩
  intro y hy
  exact resolvable_of_unique_visible dag (files y hy) hd (names y hy)

def print (i : Input) (p : Program) := p.items.map (spell i.source.graph)

theorem reconstruct (i : Input) (p : Program) (h : writable i p)
    (scope : SchemaOwners.closed i.source p.items = true) :
    Valid i.source.graph (ImportRanks.rank i.source.graph) i.source.root
      i.depth (print i p) p.items := by
  obtain ⟨dag,root,names,hd,ok⟩ := h
  have verifiedGraph := (ImportRanks.rank_exact _).mpr dag
  refine ⟨verifiedGraph,root,?_,spell_all _ _ names,hd,ok⟩
  intro x hx
  obtain ⟨y,m,rfl⟩ := List.mem_map.mp hx
  obtain ⟨_,_,files,claims⟩ := (SchemaOwners.scope _ _).mp scope
  exact ((SchemaOwners.files _ verifiedGraph root _).mp (files _ (claims _ m))).2

theorem spellable (i : Input) (p : Program) (h : Interprets i p) : writable i p := by
  obtain ⟨r,ok⟩ := h.1
  have dag := (ImportRanks.rank_exact _).mp ((certified _ _ _ _ _ _).mp
    (ImportRanks.canonical ok)).1
  have hv := independent_rank ((ImportRanks.rank_exact _).mpr dag) ok
  exact ⟨dag,ok.2.1,original_names _ _ _ hv.2.2.2.1,ok.2.2.2.2⟩

def model (i : Input) (a : ChoiceUse.Evidence) (s : Schema) :=
  let p := s.program
  writable i p ∧ SchemaOwners.closed i.source p.items = true ∧
  ProfileOptions.select (profile i) i.depth p.items = some p.entry ∧
  p.enums.map Prod.fst = i.source.enums ∧
  (∀ e ∈ p.enums, enumerationUse p.items e.1 = some e.2) ∧
  p.messages.map Prod.fst = i.source.messages ∧
  (∀ m ∈ p.messages, MessageRules.Admitted m.1.schema p.items m.2) ∧
  p.slots.map Prod.fst = fields i.source ∧
  (∀ x ∈ p.slots, field i p.items x.1 = some x.2) ∧
  ImportRanks.ClosedDAG (graph i.source p) ∧ dispatch i p = true ∧ OrderedGroups.verified i.source p = true ∧
  s.groups.map Prod.fst = ChoiceUse.allGroups i.source ∧
  ∀ x ∈ s.groups, ChoiceUse.check i p a x.1 = some x.2

theorem print_correct (i : Input) (a : ChoiceUse.Evidence) (s : Schema) (h : model i a s) :
    interpret {i with requests := print i s.program} a = some s := by
  apply (acceptance _ _ _).mpr
  obtain ⟨ready,scope,ep,en,ev,mn,mv,fn,fv,rest⟩ := h
  exact ⟨⟨⟨_,reconstruct i s.program ready scope⟩,scope,ep,en,ev,mn,mv,fn,fv⟩,rest⟩

theorem existence (i : Input) (a : ChoiceUse.Evidence) (s : Schema) :
    model i a s ↔ ∃ xs, interpret {i with requests := xs} a = some s := by
  constructor
  · intro h
    exact ⟨_,print_correct _ _ _ h⟩
  · rintro ⟨xs,h⟩
    obtain ⟨hp,rest⟩ := (acceptance _ _ _).mp h
    have w := spellable _ _ hp
    obtain ⟨_,scope,ep,en,ev,mn,mv,fn,fv⟩ := hp
    exact ⟨w,scope,ep,en,ev,mn,mv,fn,fv,rest⟩

theorem model_of_admitted (i : Input) (a : ChoiceUse.Evidence) (s : Schema)
    (h : LinkedSchema.Admitted i a s) : model i a s := by
  obtain ⟨hp,dag,disp,order,gmap,gcheck⟩ := h
  have w := spellable i s.program hp
  exact ⟨w,hp.2.1,hp.2.2.1,hp.2.2.2.1,hp.2.2.2.2.1,
    hp.2.2.2.2.2.1,hp.2.2.2.2.2.2.1,hp.2.2.2.2.2.2.2.1,hp.2.2.2.2.2.2.2.2,
    dag,disp,order,gmap,gcheck⟩

theorem reconstruct_admitted (i : Input) (a : ChoiceUse.Evidence) (s : Schema)
    (h : LinkedSchema.Admitted i a s) :
    ∃ xs, interpret {i with requests := xs} a = some s :=
  (existence i a s).mp (model_of_admitted i a s h)

end ProgramSpelling
