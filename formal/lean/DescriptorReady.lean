import TreeBounds
import AuthorFields

namespace DescriptorReady
open Vocabulary Types PrimitiveOptions Spellings

/- A2-COMMON-002. Depth four is enough for all the primitive
   templates, including a SIZE containing a pair of endpoints. Only
   the separately generated SEQUENCE_OF aggregate can need more. -/
theorem power (n m : Nat) (h : n ≤ m) : (2 : Int)^n ≤ 2^m := by
  have positive (k : Nat) : 0 ≤ (2 : Int)^k := by
    induction k with
    | zero => decide
    | succ i ih =>
      rw [Int.pow_succ]
      omega
  induction m with
  | zero =>
    have hn : n = 0 := by omega
    subst n
    exact Int.le_refl _
  | succ m ih =>
    by_cases eq : n = m+1
    · subst n
      exact Int.le_refl _
    · have bound := ih (by omega)
      have pos := positive m
      rw [Int.pow_succ]
      omega

theorem size_limit (e : Element) (h : legal e = true) (w : Nat)
    (width : (spell e).bits = some w) : w ≤ 64 := by
  cases e with
  | boolean => simp [spell] at width; omega
  | enumeration =>
    simp only [legal,Bool.and_eq_true,decide_eq_true_eq] at h
    simp [spell] at width
    omega
  | unsigned | signed =>
    simp only [legal,Bool.and_eq_true,widthOK,decide_eq_true_eq] at h
    simp [spell] at width
    omega
  | _ => simp [spell] at width

theorem integer (n : Nat) (e : Element) (h : legal e = true) (r : IntegerRule)
    (rule : (spell e).integer = some r) :
    Typed (n+4) (.obj .integer) (packInteger r) := by
  apply TreeBounds.integer (n+1)
  cases e with
  | unsigned c w b =>
    cases b with
    | none => simp [spell] at rule
    | some x =>
      have eq : IntegerRule.unsigned x = r := Option.some.inj rule
      subst r
      have limit := size_limit (.unsigned c w (some x)) h w rfl
      have wide := power w 64 limit
      simp only [legal,Bool.and_eq_true] at h
      apply TreeBounds.within false 0 (2^w - 1) x h.2
      intro y lo hi
      change 0 ≤ y ∧ y < 2^64
      omega
  | signed c w s b =>
    have eq : IntegerRule.signed b = r := Option.some.inj rule
    subst r
    have limit := size_limit (.signed c w s b) h w rfl
    have wide := power (w-1) 63 (by omega)
    simp only [legal,Bool.and_eq_true] at h
    apply TreeBounds.within true (-(2^(w-1))) (2^(w-1)-1) b h.2
    intro y lo hi
    change -(2^63 : Int) ≤ y ∧ y < 2^63
    omega
  | _ => simp [spell] at rule

theorem bit_size (e : Element) (h : legal e = true) (o : Option BoundRule)
    (rule : (spell e).bitString = some o) : sizeOK o = true := by
  cases e with
  | fixedBits n =>
    have eq : some (BoundRule.fixed n) = o := Option.some.inj rule
    subst o
    exact h
  | bitValue b =>
    have eq : b = o := Option.some.inj rule
    subst o
    exact h
  | _ => simp [spell] at rule

theorem byte_size (e : Element) (h : legal e = true) (o : Option BoundRule)
    (rule : (spell e).octetString = some o) : sizeOK o = true := by
  cases e with
  | octets b =>
    have eq : b = o := Option.some.inj rule
    subst o
    exact h
  | _ => simp [spell] at rule

theorem code {e : Element} {u : Use Tree} (h : useOK u = true) (v : Nat)
    (hv : (author e u).caseCode = some v) : v < 2^64 := by
  cases u with
  | inlineArm w k =>
    have eq : k = v := Option.some.inj hv
    subst v
    simp only [useOK,decide_eq_true_eq] at h
    exact Nat.lt_of_lt_of_le h.2.2 (Nat.pow_le_pow_right (by decide) h.2.1)
  | _ => simp [author] at hv

theorem primitive (n : Nat) (e : Element) (u : Use Tree) (he : legal e = true)
    (hu : useOK u = true)
    (hp : ∀ t, (author e u).sequenceOf = some t → Typed (n+4) (.obj .sequenceOf) t) :
    ArmLists.typed (n+4) e u := by
  intro x hx
  change x ∈ (printSlot (author e u)).map serialize at hx
  obtain ⟨a,ha,rfl⟩ := List.mem_map.mp hx
  apply (typed_exact _ _ _).mpr
  have hs : (author e u).options = spell e := by cases u <;> rfl
  simp only [printSlot,hs,List.mem_append,List.mem_map,List.not_mem_nil,or_false] at ha
  rcases ha with hb | hb | hi | hs | ho | hl | hc
  · obtain ⟨w,hw,rfl⟩ := hb
    have limit := size_limit e he w (by simpa using hw)
    change Typed (n+4) .u32 (.atom (.unsigned w))
    exact .leaf (decide_eq_true (show w < 2^32 by omega))
  · obtain ⟨b,_,rfl⟩ := hb
    cases b with
    | none =>
      change Typed (n+4) (.obj .boolean) (.node [])
      exact .record (by simp [singular]) (by simp [arms]) (by simp)
    | some b =>
      apply TreeBounds.singleton (n+3) .boolean 1 _
      exact .leaf rfl
  · obtain ⟨r,hr,rfl⟩ := hi
    exact integer n e he r (by simpa using hr)
  · obtain ⟨o,hb,rfl⟩ := hs
    exact TreeBounds.size n .bits o rfl (bit_size e he _ (by simpa using hb))
  · obtain ⟨o,hb,rfl⟩ := ho
    exact TreeBounds.size n .octets o rfl (byte_size e he _ (by simpa using hb))
  · obtain ⟨t,ht,rfl⟩ := hl
    exact hp t (by simpa using ht)
  · obtain ⟨v,hv,rfl⟩ := hc
    change Typed (n+4) .u64 (.atom (.unsigned v))
    exact .leaf (decide_eq_true (code (e := e) hu v (by simpa using hv)))

theorem generated (env : AuthorFields.Environment) (depth : 4 ≤ env.depth)
    (x : AuthorFields.Intent) (he : legal x.element = true) (hu : useOK x.placement = true)
    (hp : AuthorFields.PolicyOK env x.field.id x.placement) :
    ArmLists.typed env.depth x.element (AuthorFields.term env x) := by
  have same (u : Use ListOptions.Policy) :
      useOK (AuthorFields.spellUse (env.names x.field.id) u) = useOK u := by cases u <;> rfl
  have eq : env.depth = (env.depth-4)+4 := by omega
  rw [eq]
  apply primitive _ _ _ he ((same _).trans hu)
  intro t ht
  rw [← eq]
  unfold AuthorFields.term at ht
  generalize x.placement = u at ht hp
  cases u with
  | repeated p =>
    have h : Tree.node (ListAuthor.render (env.names x.field.id) p) = t := Option.some.inj ht
    subst t
    exact hp.2.2.2
  | _ => contradiction

def Allowed (env : AuthorFields.Environment) (x : AuthorFields.Intent) :=
  FreshHosts.Fits env.scope x.field ∧
  AuthorFields.compatible x.field.role (author x.element x.placement).site = true ∧
  legal x.element = true ∧ useOK x.placement = true ∧
  AuthorFields.PolicyOK env x.field.id x.placement

theorem compile (env : AuthorFields.Environment) (depth : 4 ≤ env.depth) (gs : List Nat)
    (xs : List AuthorFields.Intent) (h : ∀ x ∈ xs, Allowed env x)
    (host : MessageSlots.ready (xs.map AuthorFields.Intent.field) gs = true)
    (real : (MessageSlots.groupIds
      (MessageSlots.collect (xs.map AuthorFields.Intent.field))).Nodup) :
    AuthorFields.product env gs (xs.map (AuthorFields.write env)) = some xs := by
  apply AuthorFields.structural env gs xs _ host real
  intro x hx
  obtain ⟨free,place,elem,usage,policy⟩ := h x hx
  exact ⟨free,place,elem,usage,policy,generated env depth x elem usage policy⟩

end DescriptorReady
