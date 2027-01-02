import LinkedSchema

namespace ClosureExamples
open OptionTrees ClosureProgram LinkedSchema

/- A2-COMMON-001/003. End-to-end controls for the static pass.
   .pkg.M has a locally visible profile, and either a native field,
   a real inline choice, or a self reference. Use only the imports,
   source sites, options and evidence below. -/
def descriptor : Imports.Graph :=
  ⟨[0],fun _ => [],[⟨0,[1],.profile⟩,⟨0,[2],.sequence⟩,⟨0,[3],.bits⟩,
    ⟨0,[4],.caseCode⟩,⟨0,[5],.choice⟩,⟨0,[6],.layout⟩]⟩

def root : Request :=
  ⟨0,1,0,.file,1,[],⟨51012,.node [(1,.atom (.name "RC1")),(2,.atom (.name ".pkg.M"))]⟩⟩
def sequence : Request := ⟨0,2,1,.message,2,[],⟨51001,.atom (.boolean true)⟩⟩
def width (id : Nat) : Request := ⟨0,3,id,.field,3,[],⟨51002,.atom (.unsigned 8)⟩⟩
def code (id k : Nat) : Request := ⟨0,4,id,.field,4,[],⟨51008,.atom (.unsigned k)⟩⟩
def choice : Request := ⟨0,5,6,.group,5,[],⟨51011,.node [(2,.atom (.unsigned 1))]⟩⟩

def evidence : ChoiceUse.Evidence :=
  ⟨fun _ => Operands.demo,fun _ => 8,fun _ => false,fun _ => false⟩

def source (fs : List MessageSlots.Field) (gs : List Nat) : SchemaOwners.Source :=
  let m := {MessageRules.sample with fields := fs, groups := gs}
  ⟨descriptor,0,id,[⟨0,("pkg".toList,["M".toList]),m⟩],[]⟩

def single : Input :=
  ⟨source [⟨7,2,"a".toList,.plain⟩] [],fun _ => [1],Operands.demo,[],
    fun _ => NativeFields.demo,fun _ => none,[],5,[root,sequence,width 7]⟩

def loop : Input :=
  {single with requests := [root,sequence], site := fun _ =>
    {NativeFields.demo with carrier := .message 1}}

theorem positive :
    (interpret single evidence).isSome = true := by decide

theorem recursive :
    (load loop).isSome = true ∧ (interpret loop evidence).isSome = false := by decide

theorem owner_controls :
    (interpret {single with requests := [root,sequence,width 9]} evidence).isSome = false ∧
    (interpret {single with requests := [root,sequence,width 7,width 7]} evidence).isSome = false ∧
    (interpret {single with requests := [root,width 7]} evidence).isSome = false := by decide

def inlineGroup (second : Nat) : Input :=
  let fields : List MessageSlots.Field :=
    [⟨7,9,"a".toList,.arm 6⟩,⟨8,4,"b".toList,.arm 6⟩]
  {single with
    source := source fields [6]
    site := fun id => {NativeFields.demo with owner := id,site := .realInline 1}
    requests := [root,choice,width 7,code 7 0,width 8,code 8 second]}

theorem inline_controls :
    (interpret (inlineGroup 1) evidence).isSome = true ∧
    (interpret (inlineGroup 0) evidence).isSome = false ∧
    (interpret (inlineGroup 2) evidence).isSome = false := by decide

def group (w : Nat) : Request :=
  ⟨0,6,7,.field,6,[],⟨51016,.node [(3,.atom (.unsigned w))]⟩⟩

theorem ordered_groups :
    let candidate := fun w => {single with requests := single.requests ++ [group w]}
    (load (candidate 7)).isSome = true ∧
    (interpret (candidate 7) evidence).isSome = false ∧
    (interpret (candidate 9) evidence).isSome = false ∧
    (interpret (candidate 8) evidence).isSome = true := by decide

end ClosureExamples
