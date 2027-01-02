import ListShape
import DescriptorReady

namespace ListBounds
open ListAuthor ListOptions Vocabulary Expressions

/- The inequalities below concern author-level numbers, independent
   of descriptor arities, syntax, option order and the parser. -/
def Widths : Stop → Prop
  | .counted (.fixed m) => m < 2^64
  | .counted (.takePrefix w) => w < 2^32
  | .terminator m => m.width < 2^32 ∧ m.value < 2^64
  | _ => True

def RowFits (r : Mapped.Row) :=
  r.code < 2^64 ∧ r.physical < 2^64 ∧ r.logical < 2^64

def Bounds (p : Policy) :=
  Widths p.mode ∧ (∀ x, p.cap = some x → x < 2^64) ∧
  (∀ x, p.below = some x → x < 2^32) ∧ ∀ r ∈ p.mapping, RowFits r

theorem marker_tree (n : Nat) (s : Sentinel) (h : Widths (.terminator s)) :
    Typed (n+3) (.obj .marker) (sentinel s) := by
  obtain ⟨w,v,flag⟩ := s
  have ok : w < 2^32 ∧ v < 2^64 := h
  cases flag with
  | none =>
    apply Typed.record
    · exact (by decide : [1,2].Nodup)
    · exact Nat.zero_le _
    · intro p hp
      simp at hp
      rcases hp with rfl | rfl
      · exact Typed.leaf (decide_eq_true ok.1)
      · exact Typed.leaf (decide_eq_true ok.2)
  | some b =>
    apply Typed.record
    · exact (by decide : [1,2,3].Nodup)
    · exact Nat.zero_le _
    · intro p hp
      simp at hp
      rcases hp with rfl | rfl | rfl
      · exact Typed.leaf (decide_eq_true ok.1)
      · exact Typed.leaf (decide_eq_true ok.2)
      · exact Typed.leaf rfl

def ChildOK (n : Nat) (x : Child) := Typed (n+3) (member .sequenceOf x.1).kind x.2

theorem signal_tree (n : Nat) (ns : Naming) (s : Stop) (h : Widths s) :
    ChildOK n (signal ns s) := by
  unfold ChildOK
  cases s with
  | counted c =>
    cases c with
    | fixed m =>
      apply TreeBounds.singleton (n+2) .count 2 _
      exact Typed.leaf (decide_eq_true (show m < 2^64 from h))
    | takePrefix w =>
      apply TreeBounds.singleton (n+2) .count 1 _
      exact Typed.leaf (decide_eq_true (show w < 2^32 from h))
    | viaField b w =>
      apply TreeBounds.singleton (n+2) .count 3 _
      exact Typed.leaf rfl
  | untilEnd => exact Typed.leaf rfl
  | terminator s => exact marker_tree n s h

theorem size_tree (n : Nat) (s : Option Types.BoundRule) (h : Types.sizeOK s = true)
    (x : Child) (hx : x ∈ block 1 (sizeTerms s)) : ChildOK n x := by
  have eq : Tree.node (block 1 (sizeTerms s)) = PrimitiveOptions.packSize s := by
    cases s with
    | none => rfl
    | some b => cases b <;> rfl
  have typed := TreeBounds.size n .bits s rfl h
  rw [← eq] at typed
  cases typed with
  | record _ _ ready =>
    have ht := ready x hx
    obtain ⟨t,_,rfl⟩ := List.mem_map.mp hx
    exact ht

theorem row_tree (n : Nat) (r : Mapped.Row) (h : RowFits r) : ChildOK n (8,mapRow r) := by
  change Typed (n+3) (.obj .countRow) (mapRow r)
  apply Typed.record
  · exact (by decide : [1,2,3].Nodup)
  · exact Nat.zero_le _
  · intro p hp
    simp at hp
    rcases hp with rfl | rfl | rfl
    · exact Typed.leaf (decide_eq_true h.1)
    · exact Typed.leaf (decide_eq_true h.2.1)
    · exact Typed.leaf (decide_eq_true h.2.2)

theorem descriptor (n : Nat) (ns : Naming) (p : Policy) (hs : Types.sizeOK p.size = true)
    (bounds : Bounds p) : Typed (n+4) (.obj .sequenceOf) (.node (render ns p)) := by
  apply Typed.record (ListShape.distinct ns p) (ListShape.single_arm ns p)
  intro x hx
  simp only [render,List.mem_append,List.mem_singleton,block] at hx
  rcases hx with (((((size | sig) | cap) | below) | flag) | rows) | logical
  · exact size_tree n p.size hs x size
  · subst x
    exact signal_tree n ns p.mode bounds.1
  · obtain ⟨t,ht,rfl⟩ := List.mem_map.mp cap
    obtain ⟨m,hm,rfl⟩ := List.mem_map.mp ht
    exact Typed.leaf (decide_eq_true (bounds.2.1 m (by simpa using hm)))
  · obtain ⟨t,ht,rfl⟩ := List.mem_map.mp below
    obtain ⟨m,hm,rfl⟩ := List.mem_map.mp ht
    exact Typed.leaf (decide_eq_true (bounds.2.2.1 m (by simpa using hm)))
  · obtain ⟨t,ht,rfl⟩ := List.mem_map.mp flag
    obtain ⟨_,_,rfl⟩ := List.mem_map.mp ht
    exact Typed.leaf rfl
  · obtain ⟨t,ht,rfl⟩ := List.mem_map.mp rows
    obtain ⟨r,hr,rfl⟩ := List.mem_map.mp ht
    exact row_tree n r (bounds.2.2.2 r hr)
  · obtain ⟨t,ht,rfl⟩ := List.mem_map.mp logical
    obtain ⟨_,_,rfl⟩ := List.mem_map.mp ht
    exact Typed.leaf rfl

def Condition (env : AuthorFields.Environment) (id : Nat) : Types.Use Policy → Prop
  | .repeated p =>
      legal (env.minimum id) p = true ∧ stopOK (env.operands id) (env.names id) p.mode ∧
      logicalOK (env.operands id) (env.names id) p ∧ Bounds p
  | _ => True

theorem admissible (env : AuthorFields.Environment) (id : Nat) (u : Types.Use Policy)
    (depth : 4 ≤ env.depth) (h : Condition env id u) : AuthorFields.PolicyOK env id u := by
  cases u with
  | repeated p =>
    obtain ⟨ok,st,lg,bounds⟩ := h
    refine ⟨ok,st,lg,?_⟩
    have eq : env.depth = (env.depth-4)+4 := by omega
    rw [eq]
    apply descriptor _ _ _ _ bounds
    simp only [legal,Bool.and_eq_true] at ok
    exact ok.1.1
  | _ => exact True.intro

def IntentOK (env : AuthorFields.Environment) (x : AuthorFields.Intent) :=
  FreshHosts.Fits env.scope x.field ∧
  AuthorFields.compatible x.field.role (Types.author x.element x.placement).site = true ∧
  Types.legal x.element = true ∧ Types.useOK x.placement = true ∧
  Condition env x.field.id x.placement

theorem product (env : AuthorFields.Environment) (depth : 4 ≤ env.depth) (gs : List Nat)
    (xs : List AuthorFields.Intent) (h : ∀ x ∈ xs, IntentOK env x)
    (host : MessageSlots.ready (xs.map AuthorFields.Intent.field) gs = true)
    (real : (MessageSlots.groupIds
      (MessageSlots.collect (xs.map AuthorFields.Intent.field))).Nodup) :
    AuthorFields.product env gs (xs.map (AuthorFields.write env)) = some xs := by
  apply DescriptorReady.compile env depth gs xs _ host real
  intro x hx
  obtain ⟨free,place,elem,usage,policy⟩ := h x hx
  exact ⟨free,place,elem,usage,admissible env _ _ depth policy⟩

theorem product_exact (env : AuthorFields.Environment) (depth : 4 ≤ env.depth)
    (gs : List Nat) (xs ys : List AuthorFields.Intent)
    (h : ∀ x ∈ xs, IntentOK env x) :
    AuthorFields.product env gs (xs.map (AuthorFields.write env)) = some ys ↔
      ys = xs ∧ MessageSlots.ready (xs.map AuthorFields.Intent.field) gs = true ∧
        (MessageSlots.groupIds
          (MessageSlots.collect (xs.map AuthorFields.Intent.field))).Nodup := by
  have legal : ∀ x ∈ xs, AuthorFields.Legal env x := by
    intro x hx
    obtain ⟨free,place,elem,usage,policy⟩ := h x hx
    have p := admissible env _ _ depth policy
    exact ⟨free,place,elem,usage,p,DescriptorReady.generated env depth x elem usage p⟩
  exact AuthorFields.product_exact env gs xs ys legal

end ListBounds
