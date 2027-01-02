import NestedItems

namespace NestedProof
open NestedItems Receivers Budget

/- NI-P18. Evidence independent of the executor. Preserve the ordered
   prefix when descending or ignoring. The child starts with fresh
   ranks and must consume precisely the declared body. The new parent
   entry is appended only after committing that child's evidence. -/
def Framed (d : Family) (wire : TypedBody.Bits) (path : Path) (p cap k : Nat)
    (h : Header) : Prop :=
  h = ItemHeaders.observed (d path).framing wire p ∧ p < h.body ∧ h.body ≤ h.stop ∧
    h.stop + k * minimum d path ≤ cap ∧ h.stop ≤ wire.length

def Omitted (d : Family) (wire : TypedBody.Bits) (path : Path) (p : Nat)
    (xs : List Entry) (h : Header) (field : Option Nat) (rule reason : Nat) : Prop :=
  classify (scopedPolicy d path) p h xs = .skip field rule reason ∨
  ∃ (f : Nat) (e : LocalEvent) (err : Error) (es : List Prefixes.Event),
    field = some f ∧ (d path).children f = none ∧
    classify (scopedPolicy d path) p h xs = .select f ∧ e.reason = reason ∧
    Authorized (scopedPolicy d path) xs.length f h e err rule ∧
    TypedBody.First (leaf d wire path xs.length f h) ((d path).table f) h.body [] e err es

inductive Trace (d : Family) (wire : TypedBody.Bits) :
    Path → Nat → Nat → Nat → List Entry → ResultList → Prop where
  | done {path p cap xs} :
      p ≤ cap → Trace d wire path cap p 0 xs (p,xs)
  | ignored {path p cap xs k h field rule reason out} :
      Framed d wire path p cap k h → Omitted d wire path p xs h field rule reason →
      Trace d wire path cap h.stop k (xs ++ [⟨field,h.key,p,h.stop,.skip rule reason⟩]) out →
      Trace d wire path cap p (k+1) xs out
  | kept {path p cap xs k h f v out} :
      Framed d wire path p cap k h → classify (scopedPolicy d path) p h xs = .select f →
      (d path).children f = none →
      (Funding.reference (TypedBody.run (leaf d wire path xs.length f h) ()
        ((d path).table f) h.body [])).2 = .ok (h.stop,v,()) →
      Trace d wire path cap h.stop k (xs ++ [⟨some f,h.key,p,h.stop,.keep (.fields v)⟩]) out →
      Trace d wire path cap p (k+1) xs out
  | nested {path p cap xs k h f count entries out} :
      Framed d wire path p cap k h → classify (scopedPolicy d path) p h xs = .select f →
      (d path).children f = some count →
      Trace d wire (nextPath path xs.length f) h.stop h.body count [] (h.stop,entries) →
      Trace d wire path cap h.stop k
        (xs ++ [⟨some f,h.key,p,h.stop,.keep (.children (nextPath path xs.length f) entries)⟩]) out →
      Trace d wire path cap p (k+1) xs out

theorem local_source (d : Family) (wire : TypedBody.Bits) (path : Path)
    (sub : Option (Path → Local)) (i f : Nat) (h : Header) (e : LocalEvent) (err : Error)
    (bad : (Funding.reference (localBody d wire path sub i f h)).2 =
      .error (.localSyntax e err)) :
    (d path).children f = none ∧
    ∃ es, TypedBody.First (leaf d wire path i f h) ((d path).table f) h.body [] e err es := by
  cases mode : (d path).children f with
  | none =>
    simp only [localBody,mode,adapt_ref] at bad
    refine ⟨rfl,?_⟩
    split at bad
    · contradiction
    · rename_i cause ret
      have same : cause = .localSyntax e err := Except.error.inj bad
      subst cause
      refine ⟨(Funding.reference (TypedBody.run (leaf d wire path i f h) ()
        ((d path).table f) h.body [])).1,(TypedBody.first_iff _ () _ _ _ _ _ _).mp ?_⟩
      rw [← ret]
  | some count =>
    cases sub with
    | none => simp [localBody,mode,Funding.reference] at bad
    | some make =>
      simp only [localBody,mode,adapt_ref] at bad
      split at bad <;> simp at bad

def Sound (d : Family) (wire : TypedBody.Bits) (sites : Path → Local) : Prop :=
  ∀ path cap count p out es, Walk (sites path) cap (minimum d path) count 0 p [] out es →
    Trace d wire path cap p count [] out

theorem layer_sound (d : Family) (wire : TypedBody.Bits) (sub : Option (Path → Local))
    (smaller : ∀ make, sub = some make → Sound d wire make) :
    Sound d wire (fun path => layer d wire path sub) := by
  intro path cap count p out es walk
  have general : ∀ k i u xs result costs,
      Walk (layer d wire path sub) cap (minimum d path) k i u xs result costs →
      Trace d wire path cap u k xs result := by
    intro k i u xs result costs steps
    induction steps with
    | done fit => exact .done fit
    | @step k i u q xs result tail receipt ceil _ tr _ _ ih =>
      obtain ⟨index,h,head,_,eff⟩ := tr
      change i = xs.length at index
      subst i
      obtain ⟨same,lo,hi,limit,avail⟩ :=
        ItemHeaders.measured (d path).framing (d path).fresh wire u q h head
      have space := ((Counted.ceiling_exact _ _ _ _ _ _).mp ceil).2
      have frame : Framed d wire path u cap k h :=
        ⟨same,lo,hi,by omega,by omega⟩
      change Effect (layer d wire path sub) xs.length u h ()
        (classify (scopedPolicy d path) u h xs) receipt at eff
      generalize picked : classify (scopedPolicy d path) u h xs = route at eff
      cases eff with
      | bypass => exact .ignored frame (Or.inl picked) ih
      | @recover f e err rule bad allow _ =>
        obtain ⟨mode,es',first⟩ := local_source d wire path sub xs.length f h e err bad
        exact .ignored frame (Or.inr ⟨f,e,err,es',rfl,mode,picked,rfl,
          syntax_only _ _ _ _ _ _ _ allow,first⟩) ih
      | @accept f v b ok =>
        change (Funding.reference (localBody d wire path sub xs.length f h)).2 =
          .ok (h.stop,v,b) at ok
        cases mode : (d path).children f with
        | none =>
          simp only [localBody,mode,adapt_ref] at ok
          split at ok
          · rename_i data ret
            obtain ⟨q',values,_⟩ := data
            obtain ⟨rfl,eq⟩ := Prod.mk.inj (Except.ok.inj ok)
            have sameValue : Value.fields values = v := (Prod.mk.inj eq).1
            subst v
            exact .kept frame picked mode ret ih
          · contradiction
        | some n =>
          cases availSub : sub with
          | none => simp [localBody,mode,availSub,Funding.reference] at ok
          | some make =>
            simp only [localBody,mode,availSub,adapt_ref] at ok
            split at ok
            · rename_i data ret
              obtain ⟨q',items⟩ := data
              obtain ⟨rfl,eq⟩ := Prod.mk.inj (Except.ok.inj ok)
              have sameValue : Value.children (nextPath path xs.length f) items = v :=
                (Prod.mk.inj eq).1
              subst v
              refine Trace.nested frame picked mode ?_ ih
              let path' := nextPath path xs.length f
              let prog := repeatList (make path') h.stop (minimum d path') n 0 h.body []
              apply smaller make availSub path' h.stop n h.body _ (Funding.reference prog).1
              apply (walk_iff _ _ _ _ _ _ _ _ _).mp
              rw [← ret]
            · contradiction
  exact general _ _ _ _ _ _ walk

theorem all_depths (d : Family) (wire : TypedBody.Bits) (depth : Nat) :
    Sound d wire (build d wire depth) := by
  induction depth with
  | zero =>
    exact layer_sound d wire none (by intro make h; contradiction)
  | succ n ih =>
    apply layer_sound d wire (some (build d wire n))
    intro make eq
    obtain rfl := Option.some.inj eq
    exact ih

def Progress (cap p count : Nat) (xs : List Entry) (out : ResultList) : Prop :=
  p + count ≤ out.1 ∧ out.1 ≤ cap ∧
    ∃ items, out.2 = xs ++ items ∧ items.length = count ∧
      Mapped.contiguous p items = true ∧
      out.1 = p + (MappedRun.widths items).sum

theorem advance (cap p k : Nat) (xs : List Entry) (out : ResultList) (x : Entry)
    (ih : Progress cap x.stop k (xs ++ [x]) out)
    (start : x.start = p) (pos : p < x.stop) :
    Progress cap p (k+1) xs out := by
  obtain ⟨low,high,items,eq,len,contig,widths⟩ := ih
  refine ⟨by omega,high,x :: items,by simpa using eq,by simp [len],?_,?_⟩
  · simp [Mapped.contiguous,start,Nat.le_of_lt pos,contig]
  · change out.1 = p + (((x.stop-x.start) :: MappedRun.widths items).sum)
    rw [List.sum_cons]
    omega

theorem progress (d : Family) (wire : TypedBody.Bits) (path : Path)
    (cap p k : Nat) (xs : List Entry) (out : ResultList)
    (tr : Trace d wire path cap p k xs out) : Progress cap p k xs out := by
  induction tr with
  | done fit => exact ⟨Nat.le_refl _,fit,[],by simp,rfl,rfl,rfl⟩
  | @ignored path p cap xs k h field rule reason out frame _ _ ih =>
    exact advance cap p k xs out ⟨field,h.key,p,h.stop,.skip rule reason⟩ ih rfl
      (Nat.lt_of_lt_of_le frame.2.1 frame.2.2.1)
  | @kept path p cap xs k h f v out frame _ _ _ _ ih =>
    exact advance cap p k xs out ⟨some f,h.key,p,h.stop,.keep (.fields v)⟩ ih rfl
      (Nat.lt_of_lt_of_le frame.2.1 frame.2.2.1)
  | @nested path p cap xs k h f count entries out frame _ _ _ _ _ ih =>
    exact advance cap p k xs out
      ⟨some f,h.key,p,h.stop,.keep (.children (nextPath path xs.length f) entries)⟩ ih rfl
      (Nat.lt_of_lt_of_le frame.2.1 frame.2.2.1)

theorem retained (xs ys : List Entry) :
    Occurrences.excluded (xs ++ ys) = Occurrences.excluded xs ++ Occurrences.excluded ys := by
  induction xs with
  | nil => rfl
  | cons x xs ih => cases h : x.action <;> simp [Occurrences.excluded,h,ih]

theorem earlier (d : Family) (wire : TypedBody.Bits) (path : Path)
    (cap p k : Nat) (xs : List Entry) (out : ResultList)
    (tr : Trace d wire path cap p k xs out) :
    ∃ items, out.2 = xs ++ items ∧ items.length = k ∧
      Occurrences.excluded out.2 = Occurrences.excluded xs ++ Occurrences.excluded items ∧
      Occurrences.kept out.2 = Occurrences.kept xs ++ Occurrences.kept items := by
  obtain ⟨_,_,items,eq,len,_⟩ := progress _ _ _ _ _ _ _ _ tr
  exact ⟨items,eq,len,by rw [eq,retained],by rw [eq,Occurrences.kept_append]⟩

theorem authorized (d : Family) (wire : TypedBody.Bits) (depth : Nat) (path : Path)
    (p cap count : Nat) (out : ResultList) (lim : Vector) (b t : Book)
    (ok : Funding.actual lim b (plan d wire depth path p cap count) =
      (t,.result (.ok out))) :
    Trace d wire path cap p count [] out ∧
    Progress cap p count [] out ∧ out.2.length = count ∧
    count = (Occurrences.kept out.2).length + (Occurrences.excluded out.2).length ∧
    Transaction.Keeps b t := by
  unfold plan at ok
  obtain ⟨es,hist,_,_⟩ := (funded _ _ _ _ _ _ _ _ _ _ _).mp ok
  have tr := all_depths d wire depth path cap count p out es hist
  have prog := progress _ _ _ _ _ _ _ _ tr
  obtain ⟨items,eq,len,_⟩ := prog.2.2
  have size : out.2.length = count := by rw [eq,List.nil_append,len]
  have keep := retains (plan d wire depth path p cap count) lim b
  unfold plan at keep
  rw [ok] at keep
  exact ⟨tr,prog,size,size.symm.trans (Occurrences.physical_count _),keep⟩

end NestedProof
