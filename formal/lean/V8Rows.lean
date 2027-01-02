import RolesV8
import ConditionsV8
import MessageSlots
import CheckPlans

namespace V8Rows
open RolesV8 Expansion Templates

/- A2-COMMON-004. The typed table fragment of one v8 closure.
   Normalize against the same host position, rule, source and target
   in both directions. Keep all raw citations, even those redundant
   after narrowing. Descriptor order counts each real group once. -/
structure Position where
  owner : Nat
  ordinal : Nat
  field : MessageSlots.Field
  deriving DecidableEq

def locate (owner : Nat) : Nat → List MessageSlots.Slot → List Position
  | _,[] => []
  | n,s :: xs => ((MessageSlots.flatten s).map (Position.mk owner n)) ++ locate owner (n+1) xs

theorem in_order (owner n : Nat) (xs : List MessageSlots.Slot) :
    (locate owner n xs).map Position.field = xs.flatMap MessageSlots.flatten := by
  induction xs generalizing n with
  | nil => rfl
  | cons x xs ih =>
    rw [locate,List.map_append,ih,List.flatMap_cons]
    have same (fs : List MessageSlots.Field) :
        (fs.map (Position.mk owner n)).map Position.field = fs := by
      induction fs with
      | nil => rfl
      | cons f fs ht =>
        change f :: (fs.map (Position.mk owner n)).map Position.field = _
        rw [ht]
    rw [same]

theorem grouped (owner n : Nat) (c : MessageSlots.Choice) (xs : List MessageSlots.Slot) :
    locate owner n (.choice c :: xs) =
    c.arms.map (Position.mk owner n) ++ locate owner (n+1) xs := by rfl

inductive Kind where
  | ie | layout | delegated
  deriving DecidableEq

structure Key where
  version : Nat
  owner : Nat
  member : MessageSlots.Field
  typeId : Nat
  kind : Kind
  deriving DecidableEq

structure Definition where
  key : Key
  source : Origin
  bitWidth : Option Nat
  whole : Range
  limit : Nat
  deriving DecidableEq

structure Book where
  registry : ConditionsV8.Registry
  definitions : List Definition

structure Call where
  source : Origin
  typeId : Nat
  kind : Kind
  marks : List Mark
  commonSource : Option Origin
  hints : Hints
  unit : Derivation.UnitOf
  explicitOrder : Option Nat
  deriving DecidableEq

def key (s : Position) (c : Call) : Key := ⟨8,s.owner,s.field,c.typeId,c.kind⟩

def candidates (g : Book) (s : Position) (c : Call) :=
  g.definitions.filter fun d => decide (d.key = key s c)

def pick (g : Book) (s : Position) (c : Call) :=
  match c.commonSource,candidates g s c with
  | none,[d] => some d
  | _,_ => none

theorem pick_exact (g : Book) (s : Position) (c : Call) (d : Definition) :
    pick g s c = some d ↔ c.commonSource = none ∧ candidates g s c = [d] := by
  unfold pick
  cases c.commonSource with
  | some o => simp
  | none =>
    cases candidates g s c with
    | nil => simp
    | cons x xs => cases xs <;> simp

def target (s : Position) : ConditionsV8.Target := ⟨s.owner,s.field.tag⟩

def order (s : Position) (c : Call) := c.explicitOrder.getD s.ordinal

structure Full where
  site : Position
  source : Call
  moduleSource : Origin
  intrinsic : Definition
  index : Nat
  role : Templates.Role
  form : Form
  args : Parameters
  frame : Geometry
  conditions : ConditionsV8.Pair
  effective : Range
  deriving DecidableEq

def row (g : Book) (s : Position) (c : Call) :=
  (pick g s c).bind fun d =>
    match classify true c.marks with
    | some (.framed role form args) =>
      (derive d.bitWidth form c.hints).bind fun frame =>
      (ConditionsV8.bind g.registry (target s) args.identifier).bind fun conditions =>
      let limit := capacity frame d.limit
      if 0 < order s c ∧ (frame.lengthBits ≠ 0 → c.unit = .octets) then
        (meet d.whole c.unit args limit).map
          (Full.mk s c g.registry.moduleSource d (order s c) role form args frame conditions)
      else none
    | _ => none

def Meaning (g : Book) (s : Position) (c : Call) (y : Full) :=
  y.site = s ∧ y.source = c ∧ y.moduleSource = g.registry.moduleSource ∧
  c.commonSource = none ∧ candidates g s c = [y.intrinsic] ∧
  y.index = order s c ∧ 0 < y.index ∧
  classify true c.marks = some (.framed y.role y.form y.args) ∧
  derive y.intrinsic.bitWidth y.form c.hints = some y.frame ∧
  (y.frame.lengthBits ≠ 0 → c.unit = .octets) ∧
  ConditionsV8.Valid g.registry (target s) y.args.identifier y.conditions ∧
  meet y.intrinsic.whole c.unit y.args (capacity y.frame y.intrinsic.limit) = some y.effective

theorem row_exact (g : Book) (s : Position) (c : Call) (y : Full) :
    row g s c = some y ↔ Meaning g s c y := by
  unfold row
  constructor
  · intro h
    obtain ⟨d,hd,h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨one,found⟩ := (pick_exact _ _ _ _).mp hd
    split at h
    · rename_i role form args marked
      obtain ⟨f,hf,h⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨p,hp,h⟩ := Option.bind_eq_some_iff.mp h
      dsimp only at h
      split at h
      · rename_i ok
        obtain ⟨r,hr,rfl⟩ := (Codebooks.mapped _ _ _).mp h
        exact ⟨rfl,rfl,rfl,one,found,rfl,ok.1,marked,hf,ok.2,
          (ConditionsV8.exact_binding _ _ _ _).mp hp,hr⟩
      · contradiction
    · contradiction
  · rcases y with ⟨site,source,modSrc,d,n,role,form,args,f,p,r⟩
    intro h
    unfold Meaning at h
    dsimp only at h
    obtain ⟨rfl,rfl,rfl,one,found,rfl,positive,marked,hf,unit,hp,hr⟩ := h
    have hd := (pick_exact g _ _ d).mpr ⟨one,found⟩
    have cond := (ConditionsV8.exact_binding _ _ _ _).mpr hp
    simp [hd,marked,hf,positive,cond,hr]
    exact unit

theorem intrinsic {g : Book} {s : Position} {c : Call} {y : Full}
    (h : row g s c = some y) :
    y.intrinsic ∈ g.definitions ∧ y.intrinsic.key = key s c := by
  have eq := ((row_exact _ _ _ _).mp h).2.2.2.2.1
  have m : y.intrinsic ∈ candidates g s c := by rw [eq]; exact List.mem_cons_self
  exact ⟨(List.mem_filter.mp m).1,of_decide_eq_true (List.mem_filter.mp m).2⟩

theorem accepts {g : Book} {s : Position} {c : Call} {y : Full}
    (h : row g s c = some y) (n : Nat) :
    let cap := capacity y.frame y.intrinsic.limit
    contains y.effective n ↔ y.intrinsic.whole.unit = c.unit ∧ contains y.intrinsic.whole n ∧
      y.args.lower.getD 0 ≤ n ∧ n ≤ y.args.upper.getD cap ∧ n ≤ cap := by
  obtain ⟨_,_,_,_,_,_,_,_,_,_,_,hr⟩ := (row_exact _ _ _ _).mp h
  dsimp only
  rw [← exact_set,hr]
  simp

def program (g : Book) (owner : Nat) (fields : List MessageSlots.Field) (calls : Nat → Call) :=
  CheckPlans.annotate (fun s => row g s (calls s.field.id))
    (locate owner 1 (MessageSlots.collect fields))

theorem joint (g : Book) (owner : Nat) (fields : List MessageSlots.Field)
    (calls : Nat → Call) (ys : List (Position × Full)) :
    program g owner fields calls = some ys ↔
    ys.map Prod.fst = locate owner 1 (MessageSlots.collect fields) ∧
    ∀ p ∈ ys, Meaning g p.1 (calls p.1.field.id) p.2 := by
  simp only [program,CheckPlans.aligned,row_exact]

theorem ordered {g : Book} {owner : Nat} {fields : List MessageSlots.Field}
    {calls : Nat → Call} {ys : List (Position × Full)} (h : program g owner fields calls = some ys) :
    (ys.map Prod.fst).map Position.field = fields := by
  rw [((joint _ _ _ _ _).mp h).1,in_order,MessageSlots.reconstruct]

end V8Rows
