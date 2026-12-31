import SchemaReads

namespace SchemaEvents
open ClosureProgram SchemaReads Expressions SourceDecl

/- A2-COMMON-003. Recover the source name for every ordinary field
   dependency, then prove that the declaration exists and that the
   correct value or decision producer precedes this exact use. -/
def Traced (a : Operands.Site) (r : Result) :=
  ∀ b, Need.field b ∈ r.needs → ∃ word, Operands.bind a word b.activation = some b

theorem traced_leaf (a : Operands.Site) (l : Leaf) (r : Result)
    (hd : (a.dict.map Prod.fst).Nodup) (h : resolve a l = some r) : Traced a r := by
  cases l with
  | ref word act =>
    obtain ⟨b,hb,rfl⟩ := (Codebooks.mapped _ _ _).mp h
    intro x hx
    have eq : x = b := by simpa using hx
    subst x
    exact ⟨word,by rw [(Operands.producer _ _ _ _ hd hb).2.1]; exact hb⟩
  | probe =>
    rw [resolve] at h
    split at h
    · cases h; simp [Traced]
    · contradiction
  | constant => cases h; simp [Traced]
  | remaining => cases h; simp [Traced]

theorem member (f : Vocabulary.Tree → Option Result) (ts : List Vocabulary.Tree)
    (xs : List Result) (h : collect f ts = some xs) (x : Result) (hx : x ∈ xs) :
    ∃ t ∈ ts, f t = some x := by
  induction ts generalizing xs with
  | nil =>
    have eq : [] = xs := Option.some.inj h
    simp [← eq] at hx
  | cons t ts ih =>
    rw [collect] at h
    obtain ⟨r,hr,ht⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨rs,hs,rfl⟩ := (Codebooks.mapped _ _ _).mp ht
    rcases List.mem_cons.mp hx with he | hm
    · subst x; exact ⟨t,.head _,hr⟩
    · obtain ⟨y,hy,good⟩ := ih rs hs hm
      exact ⟨y,.tail _ hy,good⟩

theorem step (a : Operands.Site) (hd : (a.dict.map Prod.fst).Nodup)
    (f : Vocabulary.Tree → Option Result) (good : ∀ t r, f t = some r → Traced a r)
    (ts : List Vocabulary.Tree) (op : Head) (r : Result)
    (h : combine a f ts op = some r) : Traced a r := by
  cases op with
  | invalid => simp [combine] at h
  | term =>
    rw [combine] at h
    split at h
    · obtain ⟨l,_,hl⟩ := Option.bind_eq_some_iff.mp h
      exact traced_leaf a l r hd hl
    · contradiction
  | op code =>
    rw [combine] at h
    obtain ⟨args,ha,hb⟩ := Option.bind_eq_some_iff.mp h
    intro b hm
    rw [((op_exact _ _ _).mp hb).2] at hm
    obtain ⟨x,hx,hy⟩ := List.mem_flatMap.mp hm
    obtain ⟨t,_,ht⟩ := member f ts args ha x hx
    exact good t x ht b hy

theorem trace (a : Operands.Site) (n : Nat) (t : Vocabulary.Tree) (r : Result)
    (hd : (a.dict.map Prod.fst).Nodup) (h : infer a n t = some r) : Traced a r := by
  induction n generalizing t r with
  | zero => simp [infer] at h
  | succ n ih =>
    cases t with
    | atom => simp [infer] at h
    | node xs =>
      rw [infer] at h
      exact step a hd _ ih _ _ _ h

theorem declared_activation {i : Input} {p : Program} {e : Events} {root : Nat}
    {calls : List Nat} {u : Use} {f id : Nat} {ks : List Nat}
    (h : Lexical.Typed (Operands.present (site i p e root calls u)) f ks id) :
    (∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = id) ∧
    ∀ g ∈ (e.activation id).guards, g ∈ u.active := by
  induction h with
  | @last f k id hc ha _ =>
    let c := Operands.present (site i p e root calls u)
    have hm : id ∈ candidates (Lexical.terminal c) f k := by rw [hc]; exact .head _
    obtain ⟨a,ha₁,he⟩ := List.mem_map.mp (List.mem_filter.mp hm).1
    cases a with
    | mk idx =>
      change idx = id at he
      subst idx
      obtain ⟨m,m₁,_,d,hd,eq⟩ := (membership i.source f id).mp ha₁
      exact ⟨⟨m,m₁,d,hd,eq⟩,ha.2⟩
  | more _ _ _ _ ih => exact ih

theorem decision_origin {i : Input} {p : Program} {e : Events} {root : Nat} {calls : List Nat}
    {u : Use} {word : Names.Word} {b : Operands.Binding} (ok : covers p e = true)
    (h : Operands.bind (site i p e root calls u) word true = some b) :
    (∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = b.occurrence) ∧
    b.event = (e.activation b.occurrence).event ∧ b.domain = .b ∧
    ∀ g ∈ (e.activation b.occurrence).guards, g ∈ u.active := by
  simp only [covers,Bool.and_eq_true,decide_eq_true_eq] at ok
  let a := site i p e root calls u
  change (TextLookup.pathRead a.dict (Operands.present a) root calls word).map
    (Operands.decision a) = some b at h
  obtain ⟨id,hi,rfl⟩ := (Codebooks.mapped _ _ _).mp h
  obtain ⟨_,_,_,_,_,_,_,_,hr⟩ :=
    (TextLookup.read_exact a.dict (Operands.present a) root calls word id ok.1.2.1).mp hi
  obtain ⟨decl,guards⟩ := declared_activation (i := i) (p := p) (e := e) hr
  exact ⟨decl,rfl,rfl,guards⟩

theorem dependency {i : Input} {p : Program} {e : Events} {root : Nat} {calls : List Nat}
    {u : Use} {n : Nat} {t : Vocabulary.Tree} {r : Result} (hp : Interprets i p)
    (ok : covers p e = true) (h : analyze (site i p e root calls u) n t = some r)
    (b : Operands.Binding) (mem : Need.field b ∈ r.needs) :
    (∃ word, Operands.bind (site i p e root calls u) word b.activation = some b) ∧
    e.rank b.event < e.rank u.event ∧
    (∃ m ∈ i.source.messages, ∃ d ∈ m.schema.fields, d.id = b.occurrence) ∧
    (b.activation = true → b.event = (e.activation b.occurrence).event ∧ b.domain = .b) ∧
    (b.activation = false → ∃ (d : MessageSlots.Field) (body : NativeFields.Field),
      d.id = b.occurrence ∧ field i p.items d = some (.localBody body) ∧
      Types.legal body.element = true ∧ Operands.promote body.element = some b.domain) := by
  have hd : ((site i p e root calls u).dict.map Prod.fst).Nodup := by
    simp only [covers,Bool.and_eq_true,decide_eq_true_eq] at ok
    exact ok.1.2.1
  have earlier := (checked_tree _ _ _ _ hd h).2 b mem
  unfold analyze at h
  split at h
  · obtain ⟨word,hw⟩ := trace _ _ _ _ hd h b mem
    refine ⟨⟨word,hw⟩,earlier,?_⟩
    cases act : b.activation with
    | true =>
      rw [act] at hw
      obtain ⟨decl,ev,dom,_⟩ := decision_origin ok hw
      exact ⟨decl,fun _ => ⟨ev,dom⟩,by intro bad; contradiction⟩
    | false =>
      rw [act] at hw
      obtain ⟨_,_,decl,body⟩ := ref_origin hp ok hw
      exact ⟨decl,by intro bad; contradiction,fun _ => body⟩
  · contradiction

end SchemaEvents
