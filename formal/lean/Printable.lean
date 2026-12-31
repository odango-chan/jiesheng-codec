import PrimitiveOptions

namespace Printable
open PrimitiveOptions Spellings Types Vocabulary

/- A2-COMMON-001/002. Legality, not an extra user restriction,
   rules out negative endpoints in every unsigned syntax position. -/
theorem unsigned_range (hi : Int) (r : BoundRule) (ok : inDomain 0 hi r = true) :
    printable false r := by
  simp only [inDomain,decide_eq_true_eq] at ok
  cases r with
  | fixed n => exact Or.inr ok.2.1
  | range a b =>
    constructor
    · intro x hx
      subst a
      exact Or.inr ok.2.1
    · intro y hy
      subst b
      exact Or.inr (Int.le_trans ok.2.1 ok.2.2.1)

theorem integer (e : Element) (r : IntegerRule) (h : legal e = true)
    (hr : (spell e).integer = some r) : printInteger r := by
  cases e with
  | unsigned c w b =>
    cases b with
    | none => simp [spell] at hr
    | some x =>
      have eq : IntegerRule.unsigned x = r := Option.some.inj hr
      subst r
      simp only [legal,Bool.and_eq_true] at h
      exact unsigned_range _ _ h.2
  | signed c w s b =>
    have eq : IntegerRule.signed b = r := Option.some.inj hr
    subst r
    exact True.intro
  | _ => simp [spell] at hr

theorem bit_rule (e : Element) (o : Option BoundRule) (h : legal e = true)
    (hr : (spell e).bitString = some o) : ∀ r, o = some r → printable false r := by
  intro r eq
  subst o
  have ok : sizeOK (some r) = true := by
    cases e with
    | fixedBits n =>
      have eq : BoundRule.fixed n = r := Option.some.inj (Option.some.inj hr)
      subst r
      exact h
    | bitValue b =>
      have eq : b = some r := Option.some.inj hr
      subst b
      exact h
    | _ => simp [spell] at hr
  exact unsigned_range (2^64-1) r ok

theorem octet_rule (e : Element) (o : Option BoundRule) (h : legal e = true)
    (hr : (spell e).octetString = some o) : ∀ r, o = some r → printable false r := by
  intro r eq
  subst o
  cases e with
  | octets b =>
    have eq : b = some r := Option.some.inj hr
    subst b
    exact unsigned_range (2^64-1) r h
  | _ => simp [spell] at hr

theorem support (e : Element) (u : Use Tree) (h : legal e = true) :
    ∀ a ∈ printSlot (author e u), supported a := by
  intro a ha
  have he : (author e u).options = spell e := by cases u <;> rfl
  simp only [printSlot,he,List.mem_append,List.mem_map,List.not_mem_nil,or_false] at ha
  rcases ha with hb | hb | hi | hs | ho | hp | hc
  · obtain ⟨_,_,rfl⟩ := hb; exact True.intro
  · obtain ⟨_,_,rfl⟩ := hb; exact True.intro
  · obtain ⟨i,hi,rfl⟩ := hi
    exact integer e i h (by simpa using hi)
  · obtain ⟨s,hs,rfl⟩ := hs
    exact bit_rule e s h (by simpa using hs)
  · obtain ⟨o,ho,rfl⟩ := ho
    exact octet_rule e o h (by simpa using ho)
  · obtain ⟨_,_,rfl⟩ := hp; exact True.intro
  · obtain ⟨_,_,rfl⟩ := hc; exact True.intro

/- Only slot shape. This projection by itself does not inspect the
   syntax or semantic feasibility of a repeated payload. -/
theorem slot_witness (e : Element) (u : Use Tree) (h : legal e = true) (hu : useOK u = true) :
    ∃ xs, interpretSlot (spell e).carrier (author e u).site xs = some (e,u) := by
  have he : (author e u).options = spell e := by cases u <;> rfl
  rw [← he]
  exact ⟨_,tree_field e u h hu (support e u h)⟩

def descriptor (n : Nat) (item : SyntaxItem) :=
  check n (extensionSpec item.1).2.kind item.2

def checkedSlot (n : Nat) (c : Carrier) (site : Site) (xs : List SyntaxItem) :=
  if xs.all (descriptor n) then interpretSlot c site xs else none

theorem checked_exact (n : Nat) (c : Carrier) (site : Site)
    (xs : List SyntaxItem) (p : Element × Use Tree) :
    checkedSlot n c site xs = some p ↔
    (∀ x ∈ xs, Typed n (extensionSpec x.1).2.kind x.2) ∧ interpretSlot c site xs = some p := by
  have h : xs.all (descriptor n) = true ↔
      ∀ x ∈ xs, Typed n (extensionSpec x.1).2.kind x.2 := by
    simp only [List.all_eq_true,descriptor,typed_exact]
  rw [← h,checkedSlot]
  split
  · rename_i ok
    exact ⟨fun y => ⟨ok,y⟩,fun y => y.2⟩
  · rename_i bad
    constructor
    · intro hy; contradiction
    · intro hy; exact False.elim (bad hy.1)

theorem witness (n : Nat) (e : Element) (u : Use Tree)
    (h : legal e = true) (hu : useOK u = true)
    (trees : ∀ a ∈ printSlot (author e u), descriptor n (serialize a) = true) :
    ∃ xs, checkedSlot n (spell e).carrier (author e u).site xs = some (e,u) := by
  refine ⟨(printSlot (author e u)).map serialize, (checked_exact _ _ _ _ _).mpr ⟨?_,?_⟩⟩
  · intro x hx
    obtain ⟨a,ha,rfl⟩ := List.mem_map.mp hx
    exact (typed_exact _ _ _).mp (trees a ha)
  · have he : (author e u).options = spell e := by cases u <;> rfl
    rw [← he]
    exact tree_field e u h hu (support e u h)

theorem malformed_list :
    let t : Tree := .atom (.boolean true)
    let e : Element := .boolean none
    let u : Use Tree := .repeated t
    let xs := (printSlot (author e u)).map serialize
    useOK u = true ∧
    (interpretSlot .boolean .repeated xs).isSome = true ∧
    check 4 (.obj .sequenceOf) t = false ∧
    (checkedSlot 4 .boolean .repeated xs).isSome = false := by decide

end Printable
