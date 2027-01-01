import Types

namespace Expansion
open Types

/- A2-COMMON-004. A single typed fact per use, supplied explicitly or
   recovered by exact version, owner, field number and role. No search by
   carrier type. Source occurrence and rule locations survive expansion.
   The parameters π and σ carry the ordered list policy and all remaining
   typed data unchanged. This proof concerns substitutions for the element
   type. It does not infer or validate any other omitted fact. -/
structure Address where
  version : Nat
  owner : Nat
  field : Nat
  role : Nat
  deriving DecidableEq

structure Origin where
  file : Nat
  path : List Nat
  deriving DecidableEq

structure Fact where
  source : Origin
  value : Element
  deriving DecidableEq

structure Rule where
  site : Address
  fact : Fact

structure Call (π σ : Type) where
  site : Address
  source : Origin
  carrier : Carrier
  supplied : Option Fact
  useSite : Use π
  context : σ

structure Located (α σ : Type) where
  site : Address
  source : Origin
  authority : Origin
  context : σ
  body : α

variable {π σ : Type}

abbrev Written (π σ : Type) := Located (Slot π) σ
abbrev Decl (π σ : Type) := Located (Element × Use π) σ

def suppliedBy (rules : List Rule) (x : Call π σ) : List Fact :=
  x.supplied.toList ++ ((rules.filter (fun t => decide (t.site = x.site))).map Rule.fact)

def expand (rules : List Rule) (x : Call π σ) : Option (Written π σ) :=
  match suppliedBy rules x with
  | [d] =>
    if (spell d.value).carrier = x.carrier ∧ legal d.value = true ∧ useOK x.useSite = true then
      some ⟨x.site,x.source,d.source,x.context,author d.value x.useSite⟩
    else none
  | _ => none

def parse (x : Written π σ) : Option (Decl π σ) :=
  (readSlot x.body).map fun b => ⟨x.site,x.source,x.authority,x.context,b⟩

inductive Denotes (rules : List Rule) (x : Call π σ) : Decl π σ → Prop
  | unique {d : Fact} : suppliedBy rules x = [d] → (spell d.value).carrier = x.carrier →
      legal d.value = true → useOK x.useSite = true →
      Denotes rules x ⟨x.site,x.source,d.source,x.context,d.value,x.useSite⟩

theorem conflicting_sources (rs : List Rule) (x : Call π σ) (d : Fact)
    (hs : x.supplied = some d) (r : Rule) (hr : r ∈ rs) (he : r.site = x.site) :
    expand rs x = none := by
  have hm : r ∈ rs.filter (fun t => decide (t.site = x.site)) :=
    List.mem_filter.mpr ⟨hr,by simp [he]⟩
  unfold expand suppliedBy
  rw [hs]
  cases h : rs.filter (fun t => decide (t.site = x.site)) with
  | nil => rw [h] at hm; contradiction
  | cons => rfl

theorem expansion_exact (rs : List Rule) (x : Call π σ) (y : Decl π σ) :
    (expand rs x).bind parse = some y ↔ Denotes rs x y := by
  constructor
  · intro h
    cases hs : suppliedBy rs x with
    | nil => simp [expand,hs] at h
    | cons d ds =>
      cases ds with
      | cons => simp [expand,hs] at h
      | nil =>
        by_cases ok : (spell d.value).carrier = x.carrier ∧ legal d.value = true ∧ useOK x.useSite = true
        · obtain ⟨hc,hl,hu⟩ := ok
          have hy : (⟨x.site,x.source,d.source,x.context,d.value,x.useSite⟩ : Decl π σ) = y := by
            simpa [expand,hs,hc,hl,hu,parse,faithful_slot _ _ hl hu] using h
          subst y
          exact .unique hs hc hl hu
        · simp [expand,hs,ok] at h
  · intro h
    cases h with
    | unique hs hc hl hu => simp [expand,hs,hc,hl,hu,parse,faithful_slot _ _ hl hu]

theorem declaration_unique {rs : List Rule} {x : Call π σ} {a b : Decl π σ}
    (ha : Denotes rs x a) (hb : Denotes rs x b) : a = b :=
  Option.some.inj (((expansion_exact _ _ _).mpr ha).symm.trans ((expansion_exact _ _ _).mpr hb))

theorem expand_none_iff (rs : List Rule) (x : Call π σ) :
    expand rs x = none ↔
      (∀ d, suppliedBy rs x ≠ [d]) ∨
      ∃ d, suppliedBy rs x = [d] ∧
        ¬((spell d.value).carrier = x.carrier ∧ legal d.value = true ∧
          useOK x.useSite = true) := by
  unfold expand
  by_cases hsingle : ∃ d, suppliedBy rs x = [d]
  · obtain ⟨d,hd⟩ := hsingle
    rw [hd]
    by_cases ok : (spell d.value).carrier = x.carrier ∧
        legal d.value = true ∧ useOK x.useSite = true
    · simp [ok]
    · simp [ok]
      intro hA hB
      cases hu : useOK x.useSite with
      | false => rfl
      | true => exact False.elim (ok ⟨hA,hB,hu⟩)
  · have hnone : (match suppliedBy rs x with
        | [d] => if (spell d.value).carrier = x.carrier ∧
            legal d.value = true ∧ useOK x.useSite = true
          then (some ⟨x.site,x.source,d.source,x.context,author d.value x.useSite⟩ :
            Option (Written π σ))
          else none
        | _ => none) = none := by
      cases hs : suppliedBy rs x with
      | nil => rfl
      | cons d ds =>
        cases ds with
        | nil => exact False.elim (hsingle ⟨d,hs⟩)
        | cons => rfl
    rw [hnone]
    simp only [true_iff]
    left
    intro d hd
    exact hsingle ⟨d,hd⟩

def sequence {α β : Type} (f : α → Option β) : List α → Option (List β)
  | [] => some []
  | a :: xs => do
    let b ← f a
    let bs ← sequence f xs
    return b :: bs

theorem sequence_fusion {α β γ : Type} (f : α → Option β) (g : β → Option γ)
    (xs : List α) :
    (sequence f xs).bind (sequence g) = sequence (fun a => (f a).bind g) xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    cases hf : f x with
    | none => simp [sequence,hf]
    | some b =>
      cases hs : sequence f xs <;> cases hg : g b <;> simp [sequence,hf,← ih,hs,hg]

theorem sequence_none_iff {α β : Type} (f : α → Option β) (xs : List α) :
    sequence f xs = none ↔ ∃ a ∈ xs, f a = none := by
  induction xs with
  | nil => simp [sequence]
  | cons a xs ih =>
    constructor
    · intro hn
      cases hf : f a with
      | none => exact ⟨a,by simp,hf⟩
      | some b =>
        cases hs : sequence f xs with
        | none =>
          obtain ⟨c,hc,hn'⟩ := ih.mp hs
          exact ⟨c,List.mem_cons_of_mem _ hc,hn'⟩
        | some ys => simp [sequence,hf,hs] at hn
    · rintro ⟨a',ha',hf⟩
      rcases List.mem_cons.mp ha' with rfl | htail
      · simp [sequence,hf]
      · cases ha : f a with
        | none => simp [sequence,ha]
        | some b =>
          have hz : sequence f xs = none := ih.mpr ⟨a',htail,hf⟩
          simp [sequence,ha,hz]

theorem sequence_first_none {α β : Type} (f : α → Option β) (xs : List α) :
    sequence f xs = none ↔
      ∃ pre a post, xs = pre ++ a :: post ∧
        (∀ x ∈ pre, ∃ y, f x = some y) ∧ f a = none := by
  induction xs with
  | nil => simp [sequence]
  | cons x xs ih =>
    cases hx : f x with
    | none =>
      constructor
      · intro _
        exact ⟨[],x,xs,rfl,by simp,hx⟩
      · intro _
        simp [sequence,hx]
    | some y =>
      have hseq : sequence f (x :: xs) = (sequence f xs).map (List.cons y) := by
        cases h : sequence f xs with
        | none => simp [sequence,hx,h]
        | some bs => simp [sequence,hx,h]
      rw [hseq]
      rw [show (sequence f xs).map (List.cons y) = none ↔ sequence f xs = none by
        cases sequence f xs <;> simp]
      rw [ih]
      constructor
      · rintro ⟨pre,a,post,eq,ok,bad⟩
        refine ⟨x :: pre,a,post,by simp [eq],?_,bad⟩
        intro z hz
        rcases List.mem_cons.mp hz with rfl | hz
        · exact ⟨y,hx⟩
        · exact ok z hz
      · rintro ⟨pre,a,post,eq,ok,bad⟩
        cases pre with
        | nil =>
          simp only [List.nil_append,List.cons.injEq] at eq
          obtain ⟨rfl,rfl⟩ := eq
          simp [hx] at bad
        | cons z zs =>
          simp only [List.cons_append,List.cons.injEq] at eq
          obtain ⟨rfl,rfl⟩ := eq
          refine ⟨zs,a,post,rfl,?_,bad⟩
          intro w hw
          exact ok w (List.mem_cons_of_mem _ hw)

inductive Program (rs : List Rule) : List (Call π σ) → List (Decl π σ) → Prop
  | nil : Program rs [] []
  | cons {x xs y ys} : Denotes rs x y → Program rs xs ys → Program rs (x :: xs) (y :: ys)

theorem program_exact (rs : List Rule) (xs : List (Call π σ)) (ys : List (Decl π σ)) :
    (sequence (expand rs) xs).bind (sequence parse) = some ys ↔ Program rs xs ys := by
  rw [sequence_fusion]
  constructor
  · induction xs generalizing ys with
    | nil =>
      intro h
      have eq : [] = ys := Option.some.inj h
      subst ys
      exact .nil
    | cons x xs ih =>
      intro h
      cases he : (expand rs x).bind parse with
      | none => simp [sequence,he] at h
      | some y =>
        cases ht : sequence (fun a => (expand rs a).bind parse) xs with
        | none => simp [sequence,he,ht] at h
        | some zs =>
          have eq : y :: zs = ys := by simpa [sequence,he,ht] using h
          subst ys
          exact .cons ((expansion_exact _ _ _).mp he) (ih zs ht)
  · intro h
    induction h with
    | nil => rfl
    | cons hd _ ih => simp [sequence,(expansion_exact _ _ _).mpr hd,ih]

theorem all_observations {rs : List Rule} {xs : List (Call π σ)} {ys : List (Decl π σ)}
    (h : Program rs xs ys) (observe : List (Decl π σ) → Prop) :
    (∃ zs, (sequence (expand rs) xs).bind (sequence parse) = some zs ∧ observe zs) ↔
      observe ys := by
  rw [(program_exact _ _ _).mpr h]
  simp

theorem program_none_iff (rs : List Rule) (xs : List (Call π σ)) :
    (sequence (expand rs) xs).bind (sequence parse) = none ↔
      ∃ x ∈ xs, expand rs x = none ∨
        ∃ y, expand rs x = some y ∧ parse y = none := by
  rw [sequence_fusion,sequence_none_iff]
  constructor
  · rintro ⟨x,hx,h⟩
    cases he : expand rs x with
    | none => exact ⟨x,hx,Or.inl he⟩
    | some y =>
      refine ⟨x,hx,Or.inr ⟨y,he,?_⟩⟩
      simpa [he] using h
  · rintro ⟨x,hx,h⟩
    refine ⟨x,hx,?_⟩
    rcases h with he | ⟨y,he,hp⟩
    · simp [he]
    · simp [he,hp]

theorem program_first_failure (rs : List Rule) (xs : List (Call π σ)) :
    (sequence (expand rs) xs).bind (sequence parse) = none ↔
      ∃ pre a post, xs = pre ++ a :: post ∧
        (∀ x ∈ pre, ∃ y, Denotes rs x y) ∧
        (expand rs a = none ∨ ∃ y, expand rs a = some y ∧ parse y = none) := by
  rw [sequence_fusion,sequence_first_none]
  constructor
  · rintro ⟨pre,a,post,eq,ok,bad⟩
    refine ⟨pre,a,post,eq,?_,?_⟩
    · intro x hx
      obtain ⟨y,hy⟩ := ok x hx
      exact ⟨y,(expansion_exact _ _ _).mp hy⟩
    · cases he : expand rs a with
      | none => left; rfl
      | some y =>
        right
        refine ⟨y,rfl,?_⟩
        simpa [he] using bad
  · rintro ⟨pre,a,post,eq,ok,bad⟩
    refine ⟨pre,a,post,eq,?_,?_⟩
    · intro x hx
      obtain ⟨y,hy⟩ := ok x hx
      exact ⟨y,(expansion_exact _ _ _).mpr hy⟩
    · rcases bad with he | ⟨y,he,hp⟩
      · simp [he]
      · simp [he,hp]

def exampleCall : Call Nat (Option Nat) :=
  ⟨⟨1,4,7,3⟩,⟨9,[7]⟩,.boolean,none,.singular,some 0⟩

def exampleRule : Rule :=
  ⟨exampleCall.site,⟨⟨11,[2,5]⟩,.boolean (some (some false))⟩⟩

theorem abbreviation_controls :
    (expand [exampleRule] exampleCall).isSome = true ∧
    (expand [] exampleCall).isSome = false ∧
    (expand [exampleRule,exampleRule] exampleCall).isSome = false ∧
    (expand [exampleRule] {exampleCall with supplied := some exampleRule.fact}).isSome = false ∧
    (expand [exampleRule] {exampleCall with site := ⟨2,4,7,3⟩}).isSome = false ∧
    (expand [exampleRule] {exampleCall with site := ⟨1,5,7,3⟩}).isSome = false ∧
    (expand [exampleRule] {exampleCall with site := ⟨1,4,7,2⟩}).isSome = false := by decide

end Expansion
