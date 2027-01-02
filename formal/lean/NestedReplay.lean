import NestedProof

namespace NestedReplay
open NestedItems Receivers NestedProof Budget

/- Converse for a physically available parent and functional
   authorization table. The required depth and budget are outputs.
   They need not be chosen by the producer of the evidence. -/
def Unique (d : Family) : Prop :=
  ∀ path, (((d path).policy.localRules).map Prod.fst).Nodup

theorem authorized_row (key : Signature) (rule : Nat) (rows : List (Signature × Nat))
    (unique : (rows.map Prod.fst).Nodup) (mem : (key,rule) ∈ rows) :
    lookup key rows = some rule := by
  induction rows with
  | nil => contradiction
  | cons x xs ih =>
    obtain ⟨other,n⟩ := x
    rw [List.map_cons,List.nodup_cons] at unique
    rw [lookup]
    rcases List.mem_cons.mp mem with eq | later
    · obtain ⟨rfl,rfl⟩ := Prod.mk.inj eq
      simp
    · have diff : key ≠ other := by
        intro same
        subst other
        exact unique.1 (List.mem_map.mpr ⟨(key,rule),later,rfl⟩)
      exact (if_neg diff).trans (ih unique.2 later)

theorem permit (d : Family) (unique : Unique d) (path : Path)
    (i f : Nat) (h : Header) (e : LocalEvent) (err : Error) (rule : Nat)
    (ok : Authorized (scopedPolicy d path) i f h e err rule) :
    permission (scopedPolicy d path) i f h e err = some rule := by
  obtain ⟨same,pos,code,rfl,place,mem⟩ := ok
  have valid : located h e.location pos = true := by
    cases k : e.location <;> simp [located,k] at place ⊢ <;> exact place
  rw [permission,if_pos ⟨same,valid⟩]
  exact authorized_row _ _ _ (unique path) mem

def sub (d : Family) (wire : TypedBody.Bits) : Nat → Option (Path → Local)
  | 0 => none
  | n+1 => some (build d wire n)

theorem unfold_site (d : Family) (wire : TypedBody.Bits) (depth : Nat) (path : Path) :
    build d wire depth path = layer d wire path (sub d wire depth) := by
  cases depth <;> rfl

def Feasible (d : Family) (wire : TypedBody.Bits) (path : Path)
    (cap p count : Nat) (xs : List Entry) (out : ResultList) : Prop :=
  ∃ bound, ∀ depth, bound ≤ depth → ∃ es,
    Walk (build d wire depth path) cap (minimum d path) count xs.length p xs out es

theorem ready (d : Family) (wire : TypedBody.Bits) (path : Path) (p cap k : Nat)
    (h : Header) (frame : Framed d wire path p cap k h) (avail : cap ≤ wire.length) :
    ∃ q, Counted.ceiling p cap 0 k (minimum d path) = some q ∧
      minimum d path ≤ q-p ∧ p + minimum d path ≤ h.stop ∧ h.stop ≤ q ∧
      (Funding.reference (ItemHeaders.frame (d path).framing (d path).fresh
        (wire.take q) p q)).2 = .ok h := by
  obtain ⟨rfl,_,inner,reserve,_⟩ := frame
  let fmt := (d path).framing
  let q := cap - k * minimum d path
  let h := ItemHeaders.observed fmt wire p
  have last : h.stop ≤ q := Nat.le_sub_of_add_le reserve
  have phys : q ≤ wire.length := Nat.le_trans (Nat.sub_le _ _) avail
  have len : ItemHeaders.sizeAt fmt p + fmt.size.width ≤ q := Nat.le_trans inner last
  have key : p + fmt.key.width ≤ q := Nat.le_trans (Nat.le_add_right _ fmt.size.width) len
  have body : p + minimum d path = h.body :=
    (Nat.add_assoc p fmt.key.width fmt.size.width).symm
  have fits : p + minimum d path ≤ h.stop := Nat.le_trans (Nat.le_of_eq body) inner
  have sum : q + k * minimum d path + 0 = cap := by
    have enough : k * minimum d path ≤ cap := Nat.le_trans (Nat.le_add_left _ _) reserve
    unfold q
    omega
  refine ⟨q,(Counted.ceiling_exact _ _ _ _ _ _).mpr ⟨by omega,sum⟩,by omega,fits,last,?_⟩
  apply (ItemHeaders.framed_iff _ _ _ _ _ _).mpr
  have same : ItemHeaders.observed fmt (wire.take q) p = h := by
    unfold ItemHeaders.observed
    rw [ItemHeaders.clipped _ _ _ _ key,ItemHeaders.clipped _ _ _ _ len]
    rfl
  refine ⟨by rw [List.length_take,Nat.min_eq_left phys]; exact Nat.le_refl _,?_,same.symm⟩
  exact Nat.le_trans (Nat.le_of_eq (congrArg Header.stop same)) last

theorem extend (d : Family) (wire : TypedBody.Bits) (path : Path)
    (cap p k : Nat) (xs : List Entry) (out : ResultList) (h : Header) (x : Entry)
    (frame : Framed d wire path p cap k h) (avail : cap ≤ wire.length)
    (stop : x.stop = h.stop)
    (tail : Feasible d wire path cap h.stop k (xs ++ [x]) out)
    (bound : Nat)
    (head : ∀ depth, bound ≤ depth →
      Effect (build d wire depth path) xs.length p h ()
        (classify (scopedPolicy d path) p h xs) ⟨x,()⟩) :
    Feasible d wire path cap p (k+1) xs out := by
  obtain ⟨q,ceiling,room,progress,limit,ret⟩ := ready _ _ _ _ _ _ _ frame avail
  obtain ⟨n,later⟩ := tail
  refine ⟨max n bound,?_⟩
  intro depth enough
  obtain ⟨es,hist⟩ := later depth (by omega)
  have eff := head depth (by omega)
  have tr : Transition (build d wire depth path) xs.length p q ⟨xs,()⟩ ⟨x,()⟩ := by
    rw [unfold_site] at eff ⊢
    exact ⟨rfl,h,ret,⟨Nat.le_of_lt frame.2.1,frame.2.2.1,limit⟩,eff⟩
  rw [List.length_append,List.length_singleton,← stop] at hist
  exact ⟨_,Walk.step ceiling room tr (show p + minimum d path ≤ x.stop by omega) hist⟩

theorem feasible (d : Family) (wire : TypedBody.Bits) (unique : Unique d) (path : Path)
    (cap p k : Nat) (xs : List Entry) (out : ResultList)
    (tr : Trace d wire path cap p k xs out) (avail : cap ≤ wire.length) :
    Feasible d wire path cap p k xs out := by
  induction tr with
  | done fit => exact ⟨0,fun _ _ => ⟨[],.done fit⟩⟩
  | @ignored path p cap xs k h field rule reason out frame cause _ ih =>
    refine extend d wire path cap p k xs out h ⟨field,h.key,p,h.stop,.skip rule reason⟩
      frame avail rfl (ih avail) 0 ?_
    intro depth _
    have positive := Nat.lt_of_lt_of_le frame.2.1 frame.2.2.1
    rcases cause with ignored | ⟨f,e,err,es,rfl,mode,picked,rfl,auth,first⟩
    · rw [ignored]
      exact .bypass positive
    · have bad := (TypedBody.first_iff _ () _ _ _ _ _ _).mpr first
      rw [picked,unfold_site]
      refine Effect.recover (reason := e) (d := err) ?_ (permit _ unique _ _ _ _ _ _ _ auth) positive
      simp only [layer,localBody,mode,adapt_ref,bad,id_eq]
  | @kept path p cap xs k h f v out frame picked mode body _ ih =>
    refine extend d wire path cap p k xs out h ⟨some f,h.key,p,h.stop,.keep (.fields v)⟩
      frame avail rfl (ih avail) 0 ?_
    intro depth _
    rw [picked,unfold_site]
    apply Effect.accept
    simp only [layer,localBody,mode,adapt_ref,body]
  | @nested path p cap xs k h f count entries out frame picked mode _ _ child tail =>
    obtain ⟨n,inner⟩ := child frame.2.2.2.2
    refine extend d wire path cap p k xs out h
      ⟨some f,h.key,p,h.stop,.keep (.children (nextPath path xs.length f) entries)⟩
      frame avail rfl (tail avail) (n+1) ?_
    intro depth enough
    cases depth with
    | zero => omega
    | succ depth =>
      obtain ⟨es,hist⟩ := inner depth (by omega)
      have ret := (walk_iff _ _ _ _ _ _ _ _ _).mpr hist
      rw [picked,unfold_site]
      apply Effect.accept
      simp only [layer,localBody,mode,sub,adapt_ref,List.length_nil] at ret ⊢
      rw [ret] <;> rfl

theorem available (d : Family) (wire : TypedBody.Bits) (unique : Unique d)
    (path : Path) (p cap count : Nat) (out : ResultList) (avail : cap ≤ wire.length) :
    Trace d wire path cap p count [] out ↔
      ∃ depth lim t, Funding.actual lim initial (plan d wire depth path p cap count) =
        (t,.result (.ok out)) := by
  constructor
  · intro tr
    obtain ⟨n,run⟩ := feasible _ _ unique _ _ _ _ _ _ tr avail
    obtain ⟨es,hist⟩ := run n (Nat.le_refl _)
    exact ⟨n,Prefixes.required initial es,Prefixes.finish initial es,
      (funded _ _ _ _ _ _ _ _ _ _ _).mpr ⟨es,hist,fun _ => Nat.le_refl _,rfl⟩⟩
  · rintro ⟨depth,lim,t,ok⟩
    exact (NestedProof.authorized _ _ _ _ _ _ _ _ _ _ _ ok).1

end NestedReplay
