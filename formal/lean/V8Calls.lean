import V8Rows

namespace V8Calls
open V8Rows RolesV8

/- U1 NI-P2 and NI-P7. This substitution requires a fixed intrinsic
   boundary on the intended use. An accidental singleton due to a
   local constraint or to prefix capacity is insufficient. The old
   width is absent from every input to the derived computation. -/
structure Instance where
  region : Nat
  occurrence : List Nat
  sending : Bool

def roleCode : Templates.Role → Nat
  | .mandatory => 1
  | .conditional => 2
  | .optional => 3

def address (y : Full) (a : Instance) : Derivation.Key :=
  ⟨⟨8,y.site.owner,y.site.field.tag,roleCode y.role⟩,
    a.region,a.occurrence,y.source.unit,a.sending⟩

def fixed (y : Full) :=
  let r := y.intrinsic.whole
  if r.lo = r.hi ∧ y.effective.lo ≤ r.lo ∧ r.lo ≤ y.effective.hi then some r.lo else none

def authority (y : Full) (a : Instance) : Derivation.Rule :=
  ⟨address y a,y.intrinsic.source,fixed y,y.intrinsic.key.typeId,y.index⟩

structure Result where
  declaration : Full
  condition : Option ConditionsV8.Row
  child : Derivation.Call
  deriving DecidableEq

def derive (g : Book) (s : Position) (c : Call) (a : Instance) (p cap : Nat) :=
  (row g s c).bind fun y =>
    (Derivation.deriveCall [authority y a] (address y a) y.source.source p cap).map
      (Result.mk y (ConditionsV8.select a.sending y.conditions))

def Legacy (g : Book) (s : Position) (c : Call) (a : Instance) (p cap width : Nat)
    (z : Result) :=
  let y := z.declaration
  Meaning g s c y ∧ z.condition = ConditionsV8.select a.sending y.conditions ∧
  Derivation.Explicit [authority y a] (address y a) y.source.source p cap width z.child

theorem equivalent (g : Book) (s : Position) (c : Call) (a : Instance) (p cap width : Nat)
    (z : Result) :
    Legacy g s c a p cap width z ↔
    derive g s c a p cap = some z ∧ z.child.endPos = p + width := by
  constructor
  · rintro ⟨h,sel,old⟩
    have hy := (row_exact _ _ _ _).mpr h
    obtain ⟨call,eq⟩ := (Derivation.erase_extent _ _ _ _ _ _ _).mp old
    refine ⟨?_,eq⟩
    unfold derive
    apply Option.bind_eq_some_iff.mpr
    exact ⟨_,hy,(Codebooks.mapped _ _ _).mpr ⟨_,call,by rw [← sel]⟩⟩
  · rintro ⟨h,eq⟩
    obtain ⟨y,hy,map⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨d,hd,rfl⟩ := (Codebooks.mapped _ _ _).mp map
    exact ⟨(row_exact _ _ _ _).mp hy,rfl,(Derivation.erase_extent _ _ _ _ _ _ _).mpr ⟨hd,eq⟩⟩

theorem width_source {g : Book} {s : Position} {c : Call} {a : Instance} {p cap width : Nat}
    {z : Result} (h : Legacy g s c a p cap width z) :
    let y := z.declaration
    let r := y.intrinsic.whole
    r.lo = r.hi ∧ contains y.effective r.lo ∧ r.unit = c.unit ∧
      Frames.measure 0 width (Derivation.scale (address y a).unit) = some r.lo := by
  obtain ⟨hy,_,old⟩ := h
  obtain ⟨rule,n,hits,bound,measured⟩ := Derivation.measure_agrees old
  have singleton : Derivation.hits [authority z.declaration a] (address z.declaration a) =
      [authority z.declaration a] := by
    simp [Derivation.hits,authority]
  rw [singleton] at hits
  have he : authority z.declaration a = rule := (List.cons.inj hits).1
  subst rule
  change fixed z.declaration = some n at bound
  unfold fixed at bound
  dsimp only at bound
  split at bound
  · rename_i ok
    cases bound
    have admitted := (accepts ((row_exact _ _ _ _).mpr hy) _).mp ok.2
    exact ⟨ok.1,ok.2,admitted.1,measured⟩
  · contradiction

theorem changed {g : Book} {s : Position} {c : Call} {a : Instance} {p cap width : Nat}
    {z : Result} (h : Legacy g s c a p cap width z) (newWidth : Nat) (bad : width ≠ newWidth) :
    ¬ ∃ z', Legacy g s c a p cap newWidth z' := by
  rintro ⟨z',h'⟩
  obtain ⟨one,left⟩ := (equivalent _ _ _ _ _ _ _ _).mp h
  obtain ⟨two,right⟩ := (equivalent _ _ _ _ _ _ _ _).mp h'
  have eq := Option.some.inj (one.symm.trans two)
  subst z'
  omega

theorem observation {g : Book} {s : Position} {c : Call} {a : Instance} {p cap width : Nat}
    {z : Result} (h : Legacy g s c a p cap width z) {α : Type} (observe : Result → α) :
    (derive g s c a p cap).map observe = some (observe z) := by
  rw [((equivalent _ _ _ _ _ _ _ _).mp h).1] <;> rfl

end V8Calls
