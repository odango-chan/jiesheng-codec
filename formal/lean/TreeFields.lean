import TreeWidths
import ListOptions

namespace TreeFields
open Vocabulary Types Spellings PrimitiveOptions TreeWidths

/- A2-COMMON-001/002. Prove descriptor acceptance from the legal
   element. The only additional tree is the supplied SEQUENCE_OF
   policy. The repeated-use corollary requires actual list checking. -/
theorem host_width (c w : Nat) (ok : widthOK c w = true) : 1 ≤ w ∧ w ≤ 64 := by
  simp only [widthOK,decide_eq_true_eq] at ok
  omega

theorem bits (e : Element) (n : Nat) (h : legal e = true)
    (hb : (spell e).bits = some n) : n < 2^32 := by
  cases e with
  | unsigned c w b =>
    have eq : w = n := Option.some.inj hb
    simp only [legal,Bool.and_eq_true] at h
    have hw := host_width c w h.1
    omega
  | signed c w s b =>
    have eq : w = n := Option.some.inj hb
    simp only [legal,Bool.and_eq_true] at h
    have hw := host_width c w h.1
    omega
  | enumeration t w =>
    have eq : w = n := Option.some.inj hb
    simp only [legal,Bool.and_eq_true,decide_eq_true_eq] at h
    omega
  | boolean =>
    have eq : 1 = n := Option.some.inj hb
    omega
  | _ => simp [spell] at hb

theorem integer (n : Nat) (e : Element) (r : IntegerRule) (h : legal e = true)
    (hr : (spell e).integer = some r) :
    Typed (n+4) (.obj .integer) (packInteger r) := by
  cases e with
  | unsigned c w b =>
    cases b with
    | none => simp [spell] at hr
    | some x =>
      have eq : IntegerRule.unsigned x = r := Option.some.inj hr
      subst r
      simp only [legal,Bool.and_eq_true] at h
      have hi := two_power w 64 (host_width c w h.1).2
      apply typed_integer n false 0 (2^w-1) x h.2
      intro v hlo hhi
      exact machine_size v hlo (by omega)
  | signed c w s b =>
    have eq : IntegerRule.signed b = r := Option.some.inj hr
    subst r
    simp only [legal,Bool.and_eq_true] at h
    have hw := host_width c w h.1
    have hi := two_power (w-1) 63 (by omega)
    apply typed_integer n true _ _ b h.2
    intro v hlo hhi
    change -(2^63 : Int) ≤ v ∧ v < 2^63
    omega
  | _ => simp [spell] at hr

theorem sized (e : Element) (o : Option BoundRule) (h : legal e = true)
    (hr : (spell e).bitString = some o ∨ (spell e).octetString = some o) :
    sizeOK o = true := by
  cases e with
  | bitValue b =>
    have eq : b = o := by simpa [spell] using hr
    subst b; exact h
  | octets b =>
    have eq : b = o := by simpa [spell] using hr
    subst b; exact h
  | fixedBits k =>
    have eq : some (BoundRule.fixed k) = o := by simpa [spell] using hr
    subst o; exact h
  | _ => simp [spell] at hr

def payloadOK (n : Nat) : Use Tree → Prop
  | .repeated p => Typed n (.obj .sequenceOf) p
  | _ => True

theorem case_code (e : Element) (u : Use Tree) (v : Nat)
    (hu : useOK u = true) (h : (author e u).caseCode = some v) : v < 2^64 := by
  cases u with
  | inlineArm w code =>
    have eq : code = v := Option.some.inj h
    subst v
    simp only [useOK,decide_eq_true_eq] at hu
    exact Nat.lt_of_lt_of_le hu.2.2 (Nat.pow_le_pow_right (by decide) hu.2.1)
  | _ => simp [author] at h

theorem payload_at (e : Element) (u : Use Tree) (n : Nat) (p : Tree)
    (ht : payloadOK n u) (hp : (author e u).sequenceOf = some p) :
    Typed n (.obj .sequenceOf) p := by
  cases u with
  | repeated x =>
    have he : x = p := Option.some.inj hp
    subst p; exact ht
  | _ => simp [author] at hp

theorem all_trees (n : Nat) (e : Element) (u : Use Tree)
    (h : legal e = true) (hu : useOK u = true) (ht : payloadOK (n+4) u) :
    ∀ a ∈ printSlot (author e u), Printable.descriptor (n+4) (serialize a) = true := by
  intro a ha
  have he : (author e u).options = spell e := by cases u <;> rfl
  simp only [printSlot,he,List.mem_append,List.mem_map,List.not_mem_nil,or_false] at ha
  rcases ha with hb | hb | hi | hs | ho | hp | hc
  · obtain ⟨w,hw,rfl⟩ := hb
    exact decide_eq_true (bits e w h (by simpa using hw))
  · obtain ⟨v,_,rfl⟩ := hb
    cases v <;> rfl
  · obtain ⟨i,hi,rfl⟩ := hi
    exact (typed_exact _ _ _).mpr (integer n e i h (by simpa using hi))
  · obtain ⟨s,hs,rfl⟩ := hs
    exact (typed_exact _ _ _).mpr
      (size n .bits s rfl (sized e s h (.inl (by simpa using hs))))
  · obtain ⟨o,ho,rfl⟩ := ho
    exact (typed_exact _ _ _).mpr
      (size n .octets o rfl (sized e o h (.inr (by simpa using ho))))
  · obtain ⟨p,hp,rfl⟩ := hp
    exact (typed_exact _ _ _).mpr (payload_at e u _ p ht (by simpa using hp))
  · obtain ⟨c,hc,rfl⟩ := hc
    exact decide_eq_true (case_code e u c hu (by simpa using hc))

theorem checked (n : Nat) (e : Element) (u : Use Tree)
    (h : legal e = true) (hu : useOK u = true) (ht : payloadOK (n+4) u) :
    ∃ xs, Printable.checkedSlot (n+4) (spell e).carrier (author e u).site xs = some (e,u) :=
  Printable.witness _ _ _ h hu (all_trees n e u h hu ht)

theorem repeated (n : Nat) (e : Element) (h : legal e = true)
    (a : Operands.Site) (minimum : Nat) (children : List Expressions.Child)
    (p : ListOptions.Policy)
    (hp : ListOptions.loadList a (n+4) minimum children = some p) :
    ∃ xs, Printable.checkedSlot (n+4) (spell e).carrier .repeated xs =
      some (e,.repeated (.node children)) := by
  exact checked n e (.repeated (.node children)) h rfl ((ListOptions.list_exact _ _ _ _ _).mp hp).1

end TreeFields
