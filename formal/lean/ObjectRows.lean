import Forward

namespace ObjectRows
open Decision Inverse

/- RV-06/07. One binding fixes revision, operation, lexical environment
   and ordered priorities. The payload predicate belongs to that row,
   not to another row with an equal target. The caller checks static
   mask shape, row IDs, complement cardinality and closure at Load. -/
abbrev Key := List Nat

structure Test where
  code : Nat
  mask : Nat

def tuple : List Test → Key → Bool
  | [],[] => true
  | c :: cs,x :: xs => ((x &&& c.mask) == c.code) && tuple cs xs
  | _,_ => false

def matchesKey : List Test → Key → Prop
  | [],[] => True
  | c :: cs,x :: xs => (x &&& c.mask) = c.code ∧ matchesKey cs xs
  | _,_ => False

theorem tuple_exact (cs : List Test) (k : Key) :
    tuple cs k = true ↔ matchesKey cs k := by
  induction cs generalizing k with
  | nil => cases k <;> simp [tuple,matchesKey]
  | cons c cs ih => cases k <;> simp [tuple,matchesKey,ih]

structure Entry (X : Type) where
  id : Nat
  owner : List Nat
  frame : Option Nat
  edge : Edge
  accepts : X → Prop

structure Rule (X : Type) where
  tests : List Test
  entry : Entry X

variable {X : Type}

def compile (r : Rule X) : Row Key (Entry X) :=
  ⟨r.entry.id,tuple r.tests,r.entry⟩

def first (k : Key) (rs : List (Rule X)) :=
  (select k (rs.map compile)).map Row.value

def Member (rs : List (Rule X)) (k : Key) (e : Entry X) : Prop :=
  ∃ pre r post, rs = pre ++ r :: post ∧
    (∀ a ∈ pre, ¬ matchesKey a.tests k) ∧ matchesKey r.tests k ∧ r.entry = e

theorem indexed (rs : List (Rule X)) (k : Key) (e : Entry X) :
    first k rs = some e ↔ Member rs k e := by
  constructor
  · induction rs with
    | nil => intro h; contradiction
    | cons a rs ih =>
      by_cases h : matchesKey a.tests k
      · intro ok
        have eq : a.entry = e := by simpa [first,compile,select,tuple_exact,h] using ok
        exact ⟨[],a,rs,rfl,by simp,h,eq⟩
      · intro ok
        have rest : first k rs = some e := by
          simpa [first,compile,select,tuple_exact,h] using ok
        obtain ⟨pre,r,post,rfl,no,yes,eq⟩ := ih rest
        exact ⟨a :: pre,r,post,rfl,List.forall_mem_cons.mpr ⟨h,no⟩,yes,eq⟩
  · rintro ⟨pre,r,post,rfl,no,yes,rfl⟩
    have skipped : ∀ x ∈ pre.map compile, x.test k = false := by
      intro x hx
      obtain ⟨a,ha,rfl⟩ := List.mem_map.mp hx
      simpa [compile,← tuple_exact] using no a ha
    rw [first,List.map_append,skip _ _ _ skipped,List.map_cons,select,
      if_pos (show (compile r).test k = true from (tuple_exact _ _).mpr yes)]
    rfl

theorem missing (rs : List (Rule X)) (k : Key) :
    first k rs = none ↔ ∀ r ∈ rs, ¬ matchesKey r.tests k := by
  simp [first,miss,compile,← tuple_exact]

def within : List Nat → Key → Bool
  | [],[] => true
  | w :: ws,x :: xs => decide (x < 2^w) && within ws xs
  | _,_ => false

inductive Answer (X : Type) where
  | unavailable
  | malformed
  | miss
  | chosen (e : Entry X)

def lookup (ws : List Nat) (rs : List (Rule X)) (fallback : Option (Entry X)) :
    Option Key → Answer X
  | none => .unavailable
  | some k =>
    if within ws k then
      match first k rs <|> fallback with
      | none => .miss
      | some e => .chosen e
    else .malformed

def EffectiveRow (rs : List (Rule X)) (fallback : Option (Entry X)) (k : Key)
    (e : Entry X) : Prop :=
  Member rs k e ∨ ((∀ r ∈ rs, ¬ matchesKey r.tests k) ∧ fallback = some e)

theorem lookup_exact (ws : List Nat) (rs : List (Rule X)) (fallback : Option (Entry X))
    (k : Key) (e : Entry X) :
    lookup ws rs fallback (some k) = .chosen e ↔
      within ws k = true ∧ EffectiveRow rs fallback k e := by
  simp only [lookup,EffectiveRow,← indexed,← missing]
  cases within ws k <;> cases first k rs <;> cases fallback <;> simp

theorem lookup_malformed_iff (ws : List Nat) (rs : List (Rule X))
    (fallback : Option (Entry X)) (k : Key) :
    lookup ws rs fallback (some k) = .malformed ↔ within ws k = false := by
  unfold lookup
  by_cases h : within ws k = true
  · simp only [h,if_true]
    cases hf : first k rs <|> fallback <;> simp
  · have hf : within ws k = false := by
      cases hh : within ws k <;> simp_all
    simp [hf]

theorem lookup_miss_iff (ws : List Nat) (rs : List (Rule X))
    (fallback : Option (Entry X)) (k : Key) :
    lookup ws rs fallback (some k) = .miss ↔
      within ws k = true ∧ (∀ r ∈ rs, ¬ matchesKey r.tests k) ∧
        fallback = none := by
  unfold lookup
  by_cases h : within ws k = true
  · simp only [h,if_true]
    constructor
    · intro hm
      cases hfirst : first k rs with
      | none =>
        cases hfb : fallback with
        | none => exact ⟨trivial,(missing rs k).mp hfirst,rfl⟩
        | some e => simp [hfirst,hfb] at hm
      | some v => simp [hfirst] at hm
    · rintro ⟨_,hnone,hfb⟩
      have hfirst := (missing rs k).mpr hnone
      simp [hfirst,hfb]
  · have hf : within ws k = false := by
      cases hh : within ws k <;> simp_all
    simp [hf]

def Payload (x : X) (e : Entry X) : Prop :=
  (∃ a, e.edge.action = .value a) ∧ e.accepts x

def Relation (ws : List Nat) (rs : List (Rule X)) (fallback : Option (Entry X))
    (key : Option Key) (component : Option X) : Prop :=
  ∀ x, component = some x → ∃ k e, key = some k ∧ within ws k = true ∧
    EffectiveRow rs fallback k e ∧ Payload x e

theorem absent (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (key : Option Key) (x : X) :
    Relation ws rs fb key none ∧ ¬ Relation ws rs fb none (some x) := by
  constructor
  · intro y h; contradiction
  · intro h
    obtain ⟨_,_,bad,_⟩ := h x rfl
    contradiction

theorem same_row (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (k : Key) (e : Entry X) (x : X) (hit : lookup ws rs fb (some k) = .chosen e) :
    Relation ws rs fb (some k) (some x) ↔ Payload x e := by
  constructor
  · intro h
    obtain ⟨k',a,key,fit,chosen,good⟩ := h x rfl
    obtain rfl := Option.some.inj key
    have eq := (lookup_exact ws rs fb k a).mpr ⟨fit,chosen⟩
    rw [hit] at eq
    obtain rfl := Answer.chosen.inj eq
    exact good
  · intro good y hy
    obtain rfl := Option.some.inj hy
    obtain ⟨fit,chosen⟩ := (lookup_exact _ _ _ _ _).mp hit
    exact ⟨k,e,rfl,fit,chosen,good⟩

/- Erase only payload constraints for the structural probe. Reattach
   the selected row before testing any payload constraint, even if
   multiple rows happen to name the same arm. -/
def bare (r : Rule X) : Row Key Edge :=
  ⟨r.entry.id,tuple r.tests,r.entry.edge⟩

def table (rs : List (Rule X)) (fb : Option (Entry X)) : Table Key :=
  ⟨rs.map bare,fb.map Entry.edge⟩

theorem structural (rs : List (Rule X)) (k : Key) :
    (select k (rs.map bare)).map Row.value = (first k rs).map Entry.edge := by
  induction rs with
  | nil => rfl
  | cons r rs ih =>
    rw [List.map_cons,select,first,List.map_cons,select]
    change (if tuple r.tests k then some (bare r) else select k (rs.map bare)).map _ =
      ((if tuple r.tests k then some (compile r) else select k (rs.map compile)).map _).map _
    cases tuple r.tests k
    · exact ih
    · rfl

theorem transfer (rs : List (Rule X)) (fb : Option (Entry X)) (k : Key) (edge : Edge) :
    Chosen (table rs fb) k edge ↔ ∃ e, EffectiveRow rs fb k e ∧ e.edge = edge := by
  rw [← chosen_exact]
  have h := structural rs k
  simp only [EffectiveRow,← indexed,← missing,table]
  cases a : select k (rs.map bare) <;> cases b : first k rs <;>
    simp [a,b] at h <;> simp [project,h]

theorem candidates (rs : List (Rule X)) (fb : Option (Entry X)) (dom : List Key)
    (request : Request Key) (evidence : Key → Bool) (k : Key) :
    k ∈ index (table rs fb) dom request evidence ↔ k ∈ dom ∧ evidence k = true ∧
      ∃ e, EffectiveRow rs fb k e ∧ permits request k e.edge = true := by
  rw [index_exact]
  constructor
  · rintro ⟨hd,hk,edge,sel,ok⟩
    obtain ⟨e,he,rfl⟩ := (transfer _ _ _ _).mp sel
    exact ⟨hd,hk,e,he,ok⟩
  · rintro ⟨hd,hk,e,he,ok⟩
    exact ⟨hd,hk,_,(transfer _ _ _ _).mpr ⟨e,he,rfl⟩,ok⟩

theorem paid_choice (rs : List (Rule X)) (fb : Option (Entry X)) (k : Key)
    (inv : Bool) (n left : Nat) (edge : Edge) :
    (Forward.forward (table rs fb) k inv n).result = .handoff k edge left ↔
      (∃ e, EffectiveRow rs fb k e ∧ e.edge = edge) ∧
      (visits k (rs.map bare)).length + left = n := by
  rw [Forward.delivered,transfer]
  rfl

def Send (rs : List (Rule X)) (fb : Option (Entry X)) (dom : List Key)
    (arm : Arm) (evidence : Key → Bool) (k : Key) (x : X) : Prop :=
  k ∈ dom ∧ evidence k = true ∧ ∃ e, EffectiveRow rs fb k e ∧
    permits (.data arm) k e.edge = true ∧ e.accepts x

theorem payload_after_choice (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (dom : List Key) (arm : Arm) (evidence : Key → Bool) (k : Key) (x : X)
    (fit : within ws k = true) :
    Send rs fb dom arm evidence k x ↔
      k ∈ index (table rs fb) dom (.data arm) evidence ∧
      Relation ws rs fb (some k) (some x) := by
  rw [candidates]
  constructor
  · rintro ⟨hd,hk,e,h,ok,yes⟩
    have sel := (lookup_exact ws rs fb k e).mpr ⟨fit,h⟩
    refine ⟨⟨hd,hk,e,h,ok⟩,(same_row _ _ _ _ _ _ sel).mpr ⟨?_,yes⟩⟩
    cases a : e.edge.action <;> simp [permits,a] at ok ⊢
  · rintro ⟨⟨hd,hk,e,h,ok⟩,rel⟩
    have sel := (lookup_exact ws rs fb k e).mpr ⟨fit,h⟩
    exact ⟨hd,hk,e,h,ok,((same_row _ _ _ _ _ _ sel).mp rel).2⟩

theorem send_exact (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (dom : List Key) (arm : Arm) (evidence : Key → Bool) (k : Key) (x : X)
    (fit : within ws k = true) :
    Send rs fb dom arm evidence k x ↔
      k ∈ index (table rs fb) dom (.data arm) evidence ∧
        ∃ e, lookup ws rs fb (some k) = .chosen e ∧ Payload x e := by
  rw [payload_after_choice ws rs fb dom arm evidence k x fit]
  constructor
  · rintro ⟨hidx,rel⟩
    have candidates' := hidx
    rw [candidates] at candidates'
    obtain ⟨_,_,e,he,_⟩ := candidates'
    have hit := (lookup_exact ws rs fb k e).mpr ⟨fit,he⟩
    exact ⟨hidx,e,hit,(same_row ws rs fb k e x hit).mp rel⟩
  · rintro ⟨hidx,e,hit,pay⟩
    exact ⟨hidx,(same_row ws rs fb k e x hit).mpr pay⟩

theorem object_correspondence (ws : List Nat) (rs : List (Rule X))
    (fb : Option (Entry X)) (dom : List Key) (arm : Arm)
    (evidence : Key → Bool) :
    (∀ k, lookup ws rs fb (some k) = .malformed ↔ within ws k = false) ∧
    (∀ k, lookup ws rs fb (some k) = .miss ↔
      within ws k = true ∧ (∀ r ∈ rs, ¬ matchesKey r.tests k) ∧ fb = none) ∧
    (∀ k e, lookup ws rs fb (some k) = .chosen e ↔
      within ws k = true ∧ EffectiveRow rs fb k e) ∧
    (∀ k x, within ws k = true →
      (Send rs fb dom arm evidence k x ↔
        k ∈ index (table rs fb) dom (.data arm) evidence ∧
          ∃ e, lookup ws rs fb (some k) = .chosen e ∧ Payload x e)) ∧
    (∀ k inv n left edge,
      (Forward.forward (table rs fb) k inv n).result = .handoff k edge left ↔
        (∃ e, EffectiveRow rs fb k e ∧ e.edge = edge) ∧
          (visits k (rs.map bare)).length + left = n) := by
  exact ⟨lookup_malformed_iff ws rs fb,lookup_miss_iff ws rs fb,
    lookup_exact ws rs fb,send_exact ws rs fb dom arm evidence,
    paid_choice rs fb⟩

def MaskFits : List Nat → List Test → Prop
  | [], [] => True
  | w :: ws, c :: cs => c.mask < 2^w ∧
      (c.code &&& c.mask) = c.code ∧ MaskFits ws cs
  | _, _ => False

def RowsFits (ws : List Nat) (rs : List (Rule X)) : Prop :=
  ∀ r ∈ rs, MaskFits ws r.tests

def IdsDistinct (rs : List (Rule X)) (fb : Option (Entry X)) : Prop :=
  (rs.map fun r => r.entry.id).Nodup ∧
    ∀ r ∈ rs, ∀ e, fb = some e → r.entry.id ≠ e.id

def DomainSound (ws : List Nat) (dom : List Key) : Prop :=
  ∀ k ∈ dom, within ws k = true

def EvidenceSound (ws : List Nat) (evidence : Key → Bool) : Prop :=
  ∀ k, evidence k = true → within ws k = true

def ArmBound (rs : List (Rule X)) (fb : Option (Entry X)) (arm : Arm) : Prop :=
  (∀ r ∈ rs, r.entry.edge.action = .value arm) ∧
    ∀ e, fb = some e → e.edge.action = .value arm

def WritableRows (rs : List (Rule X)) (fb : Option (Entry X)) : Prop :=
  (∀ r ∈ rs, r.entry.edge.writable = true) ∧
    ∀ e, fb = some e → e.edge.writable = true

def Admitted (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (dom : List Key) (arm : Arm) (evidence : Key → Bool) : Prop :=
  RowsFits ws rs ∧ IdsDistinct rs fb ∧
    DomainSound ws dom ∧ EvidenceSound ws evidence ∧ ArmBound rs fb arm

def SendAdmitted (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (dom : List Key) (arm : Arm) (evidence : Key → Bool) : Prop :=
  Admitted ws rs fb dom arm evidence ∧ WritableRows rs fb

theorem chosen_send_permits (ws : List Nat) (rs : List (Rule X))
    (fb : Option (Entry X)) (dom : List Key) (arm : Arm)
    (evidence : Key → Bool)
    (permit : Admitted ws rs fb dom arm evidence) (writes : WritableRows rs fb)
    (k : Key) (x : X) (e : Entry X)
    (hit : lookup ws rs fb (some k) = .chosen e) (pay : Payload x e) :
    permits (.data arm) k e.edge = true := by
  obtain ⟨_,_,_,_,bound⟩ := permit
  obtain ⟨rows,fallback⟩ := writes
  have eff := ((lookup_exact ws rs fb k e).mp hit).2
  obtain ⟨a,act⟩ := pay.1
  rcases eff with ⟨pre,r,post,eq,no,yes,entryEq⟩ | ⟨noneRows,fbEq⟩
  · have hm : r ∈ rs := by rw [eq]; simp
    have action := bound.1 r hm
    have wr := rows r hm
    rw [entryEq] at action wr
    rw [action] at act
    have eqArm : arm = a := Action.value.inj act
    subst a
    simp [permits,action,wr]
  · have action := bound.2 e fbEq
    have wr := fallback e fbEq
    rw [action] at act
    have eqArm : arm = a := Action.value.inj act
    subst a
    simp [permits,action,wr]

theorem admitted_send_exact (ws : List Nat) (rs : List (Rule X))
    (fb : Option (Entry X)) (dom : List Key) (arm : Arm)
    (evidence : Key → Bool)
    (permit : Admitted ws rs fb dom arm evidence) (k : Key) (x : X) :
    Send rs fb dom arm evidence k x ↔
      k ∈ index (table rs fb) dom (.data arm) evidence ∧
        ∃ e, lookup ws rs fb (some k) = .chosen e ∧ Payload x e := by
  have ev := permit.2.2.2.1
  constructor
  · intro hs
    have fit : within ws k = true := ev k hs.2.1
    exact (send_exact ws rs fb dom arm evidence k x fit).mp hs
  · rintro ⟨hidx,rest⟩
    have candidates' := hidx
    rw [candidates] at candidates'
    obtain ⟨_,hk,_,_,_⟩ := candidates'
    have fit : within ws k = true := ev k hk
    exact (send_exact ws rs fb dom arm evidence k x fit).mpr ⟨hidx,rest⟩

theorem admitted_object_correspondence (ws : List Nat) (rs : List (Rule X))
    (fb : Option (Entry X)) (dom : List Key) (arm : Arm)
    (evidence : Key → Bool)
    (permit : Admitted ws rs fb dom arm evidence) :
    (∀ k, lookup ws rs fb (some k) = .malformed ↔ within ws k = false) ∧
    (∀ k, lookup ws rs fb (some k) = .miss ↔
      within ws k = true ∧ (∀ r ∈ rs, ¬ matchesKey r.tests k) ∧ fb = none) ∧
    (∀ k e, lookup ws rs fb (some k) = .chosen e ↔
      within ws k = true ∧ EffectiveRow rs fb k e) ∧
    (∀ k x,
      (Send rs fb dom arm evidence k x ↔
        k ∈ index (table rs fb) dom (.data arm) evidence ∧
          ∃ e, lookup ws rs fb (some k) = .chosen e ∧ Payload x e)) ∧
    (∀ k inv n left edge,
      (Forward.forward (table rs fb) k inv n).result = .handoff k edge left ↔
        (∃ e, EffectiveRow rs fb k e ∧ e.edge = edge) ∧
          (visits k (rs.map bare)).length + left = n) := by
  refine ⟨lookup_malformed_iff ws rs fb,lookup_miss_iff ws rs fb,
    lookup_exact ws rs fb,?_,paid_choice rs fb⟩
  intro k x
  exact admitted_send_exact ws rs fb dom arm evidence permit k x

theorem lookup_chosen_unique (ws : List Nat) (rs : List (Rule X))
    (fb : Option (Entry X)) (k : Key) (e₁ e₂ : Entry X)
    (h₁ : lookup ws rs fb (some k) = .chosen e₁)
    (h₂ : lookup ws rs fb (some k) = .chosen e₂) : e₁ = e₂ := by
  rw [h₁] at h₂
  exact Answer.chosen.inj h₂

theorem chosen_edge_exact (ws : List Nat) (rs : List (Rule X))
    (fb : Option (Entry X)) (k : Key) (edge : Edge)
    (fit : within ws k = true) :
    Chosen (table rs fb) k edge ↔
      ∃ e, lookup ws rs fb (some k) = .chosen e ∧ e.edge = edge := by
  rw [transfer]
  constructor
  · rintro ⟨e,he,rfl⟩
    exact ⟨e,(lookup_exact ws rs fb k e).mpr ⟨fit,he⟩,rfl⟩
  · rintro ⟨e,hit,rfl⟩
    exact ⟨e,((lookup_exact ws rs fb k e).mp hit).2,rfl⟩

theorem admitted_object_closure (ws : List Nat) (rs : List (Rule X))
    (fb : Option (Entry X)) (dom : List Key) (arm : Arm)
    (evidence : Key → Bool) (permit : Admitted ws rs fb dom arm evidence) :
    (∀ k e₁ e₂, lookup ws rs fb (some k) = .chosen e₁ →
      lookup ws rs fb (some k) = .chosen e₂ → e₁ = e₂) ∧
    (∀ k ∈ dom, ∀ edge,
      Chosen (table rs fb) k edge ↔
        ∃ e, lookup ws rs fb (some k) = .chosen e ∧ e.edge = edge) := by
  constructor
  · intro k e₁ e₂ h₁ h₂
    exact lookup_chosen_unique ws rs fb k e₁ e₂ h₁ h₂
  · intro k hk edge
    have fit := permit.2.2.1 k hk
    exact chosen_edge_exact ws rs fb k edge fit

def row (id a b : Nat) : Rule Nat :=
  ⟨[⟨a,3⟩,⟨b,3⟩],⟨id,[7,0],none,⟨.value (.member 7 4),true,5⟩,fun v => v = id⟩⟩

theorem crossed :
    let rs := [row 1 0 0,row 2 1 1]
    first [0,1] rs = none ∧
    lookup [2,2] rs (some (row 3 2 2).entry) (some [4,4]) = .malformed ∧
    ¬ Relation [2,2] rs none (some [0,0]) (some 2) := by
  refine ⟨rfl,rfl,?_⟩
  have h : lookup [2,2] [row 1 0 0,row 2 1 1] none (some [0,0]) =
      .chosen (row 1 0 0).entry := rfl
  intro rel
  have bad : 2 = 1 := ((same_row _ _ _ _ _ 2 h).mp rel).2
  contradiction

end ObjectRows
