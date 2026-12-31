import V8Calls

namespace V8Controls
open V8Rows ConditionsV8 RolesV8

/- One owner and one typed declaration for all mutations, including
   actual v8 role binding, effective bounds and physical cursor. -/
def field : MessageSlots.Field := ⟨12,9,"body".toList,.plain⟩
def pos : Position := ⟨3,1,field⟩
def origin : Expansion.Origin := ⟨0,[2,4]⟩
def args : Templates.Parameters := ⟨none,some 0,some 14,some false⟩
def mark : Mark := ⟨origin,.framed .mandatory .lv args⟩
def occurrence : Call :=
  ⟨origin,70,.ie,[mark],none,⟨none,none,none,none,none⟩,.octets,none⟩
def clause : Row := ⟨target pos,some .send,0,⟨1,[4]⟩,.executable []⟩
def ruleData : Definition :=
  ⟨key pos occurrence,⟨2,[1]⟩,none,⟨.octets,2,2⟩,65535⟩
def book : Book := ⟨⟨8,⟨1,[1]⟩,[clause]⟩,[ruleData]⟩

def normal (c : Call) :=
  (row book pos c).map fun y =>
    (y.role,y.index,y.frame.lengthBits,y.effective,y.args.enabled,y.conditions.tx,y.conditions.rx)

theorem positive :
    normal occurrence = some (.mandatory,1,8,⟨.octets,2,2⟩,some false,some clause,none) ∧
    normal {occurrence with explicitOrder := some 6} =
      some (.mandatory,6,8,⟨.octets,2,2⟩,some false,some clause,none) ∧
    normal {occurrence with explicitOrder := some 0} = none := by
  exact ⟨rfl,rfl,rfl⟩

theorem conflicts :
    normal {occurrence with marks := [mark,⟨origin,.framed .optional .lv args⟩]} = none ∧
    normal {occurrence with commonSource := some origin} = none ∧
    normal {occurrence with unit := .bits} = none ∧
    normal {occurrence with kind := .delegated} = none ∧
    normal {occurrence with typeId := 71} = none ∧
    normal {occurrence with hints := {occurrence.hints with lengthBits := some 16}} = none ∧
    normal {occurrence with marks := [⟨origin,.framed .mandatory .lv
      {args with identifier := some 1}⟩]} = none ∧
    normal {occurrence with marks := [⟨origin,.framed .mandatory .lv
      {args with upper := some 1}⟩]} = none := by
  exact ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

theorem mutation :
    row {book with definitions := [ruleData,ruleData]} pos occurrence = none ∧
    row {book with registry := {book.registry with version := 7}} pos occurrence = none ∧
    row book {pos with owner := 4} occurrence = none ∧
    row book {pos with field := {field with role := .arm 3}} occurrence = none ∧
    row book {pos with field := {field with tag := 7}} occurrence = none := by decide

def boundary (defs : List Definition) (sending : Bool) (cap : Nat) :=
  (V8Calls.derive {book with definitions := defs} pos occurrence ⟨11,[2,0],sending⟩ 3 cap).map
    fun z => (z.child.start,z.child.endPos,z.child.authority,z.condition)

theorem fixed_extent :
    boundary [ruleData] true 19 = some (3,19,ruleData.source,some clause) ∧
    boundary [ruleData] false 19 = some (3,19,ruleData.source,none) ∧
    boundary [ruleData] false 18 = none ∧ boundary [] true 19 = none ∧
    boundary [ruleData,ruleData] true 19 = none ∧
    boundary [{ruleData with whole := ⟨.octets,2,3⟩}] true 27 = none ∧
    boundary [{ruleData with whole := ⟨.octets,3,3⟩}] true 27 =
      some (3,27,ruleData.source,some clause) := by
  exact ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

theorem position_order :
    let a : MessageSlots.Field := ⟨8,7,"a".toList,.arm 5⟩
    let b : MessageSlots.Field := ⟨9,1,"b".toList,.arm 5⟩
    let c : MessageSlots.Field := ⟨10,2,"c".toList,.plain⟩
    locate 3 1 (MessageSlots.collect [field,a,b,c]) =
      [⟨3,1,field⟩,⟨3,2,a⟩,⟨3,2,b⟩,⟨3,3,c⟩] := by decide

end V8Controls
