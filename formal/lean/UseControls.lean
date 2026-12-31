import Rebound
import ClosureExamples

namespace UseControls
open OptionTrees ClosureProgram ClosureExamples Rebound

/- A repeated C inside M has a FRAME.LENGTH that reads ../n.
   A second call M -> L -> C cannot borrow n from M or choose the
   first call as a witness for all uses of C. The provisional pass
   is given the good context in every test. -/
def graph : Imports.Graph :=
  {descriptor with declarations := descriptor.declarations ++
    [⟨0,[7],.sequenceOf⟩,⟨0,[8],.frame⟩]}

def msg (i : Nat) (name : String) (fs : List MessageSlots.Field) : SchemaOwners.Message :=
  ⟨0,("pkg".toList,[name.toList]),{MessageRules.sample with id := i, fields := fs}⟩

def messages (shared : Bool) : List SchemaOwners.Message :=
  let extra : List MessageSlots.Field := if shared then [⟨10,3,"also".toList,.plain⟩] else []
  [msg 1 "M" ([⟨7,1,"n".toList,.plain⟩,⟨8,2,"items".toList,.plain⟩] ++ extra),
   msg 2 "C" [⟨9,1,"data".toList,.plain⟩]] ++
    (if shared then [msg 3 "L" [⟨11,1,"inner".toList,.plain⟩]] else [])

def repeatOnce : Request :=
  ⟨0,7,8,.field,7,[],⟨51007,.node [(2,.node [(2,.atom (.unsigned 1))])]⟩⟩

def boundary : Request :=
  ⟨0,8,9,.field,8,[],⟨51013,.node [(3,.node [(1,.atom (.name "../n"))])]⟩⟩

def site (i : Nat) : NativeFields.SiteInfo :=
  let d := {NativeFields.demo with owner := i}
  match i with
  | 8 => {d with site := .repeated, carrier := .message 2}
  | 10 => {d with carrier := .message 3}
  | 11 => {d with carrier := .message 2}
  | _ => d

def input (shared : Bool) : Input :=
  {single with
    source := ⟨graph,0,id,messages shared,[]⟩
    site := site
    requests := [root,sequence,{sequence with owner := 2},width 7,repeatOnce,width 9,boundary] ++
      (if shared then [{sequence with owner := 3}] else [])}

def events : SchemaReads.Events :=
  ⟨[("n".toList,7),("items".toList,8),("data".toList,9),("also".toList,10),("inner".toList,11)],
    fun n => [n],fun _ => [],fun _ => 0,fun _ => ⟨0,[]⟩,id⟩

def seed : Seed :=
  let useAt : Prebind.UseSite := ⟨1,[8],⟨[],1⟩⟩
  ⟨events,useAt,fun _ => useAt,fun _ _ => useAt,fun _ _ => useAt,fun _ => useAt⟩

def schedule (tx rx : Nat) : Schedule :=
  ⟨seed,fun _ send =>
    let u : SourceDecl.Use := ⟨[],if send then tx else rx⟩
    ⟨events,fun _ => u,fun _ => u,u,fun _ => u,fun _ _ _ => 1⟩⟩

def accepted (shared : Bool) (tx rx : Nat) :=
  (checked (input shared) (schedule tx rx) evidence).isSome

theorem repeated_parent : accepted false 1 1 = true := by decide

theorem early_send : accepted false 0 1 = false := by decide

theorem early_receive : accepted false 1 0 = false := by decide

theorem one_witness :
    let i := input true
    ((certify i.source.graph (ImportRanks.rank i.source.graph) i.source.root i.depth i.requests).bind
      fun ys => LinkedSchema.interpret (update i ys seed) (keys i ys seed evidence)).isSome = true := by
  decide

theorem both_required : accepted true 1 1 = false := by decide

def selfBoundary : Request :=
  {boundary with value := ⟨51013,.node [(3,.node [(1,.atom (.name "data"))])]⟩}

def selfRead : Input :=
  let i := input false
  {i with requests := i.requests.dropLast ++ [selfBoundary]}

theorem self_refused :
    (checked selfRead (schedule 1 1) evidence).isSome = false := by decide

def guarded (flag : Bool) : Input :=
  let i := input false
  let g := {graph with declarations := graph.declarations ++ [⟨0,[9],.whenGuard⟩]}
  let cond : Vocabulary.Tree := .node [(5,.atom (.boolean flag))]
  let guard : Request := ⟨0,9,7,.field,9,[],⟨51014,.node [(1,cond),(2,cond)]⟩⟩
  {i with source := {i.source with graph := g}, requests := i.requests ++ [guard]}

theorem guard_required :
    (checked (guarded true) (schedule 1 1) evidence).isSome = true ∧
    (checked (guarded false) (schedule 1 1) evidence).isSome = false := by decide

def conditionalRead (positive : Bool) : Input :=
  let i := guarded false
  let test : Vocabulary.Tree := .node [(2,.atom (.name "../n"))]
  let ref : Vocabulary.Tree := .node [(1,.atom (.name "../n"))]
  let one : Vocabulary.Tree := .node [(3,.atom (.unsigned 1))]
  let choice : Vocabulary.Tree := .node [(6,.atom (.code 10)),(10,test),
    (10,if positive then ref else one),(10,if positive then one else ref)]
  let replacement := {boundary with value := ⟨51013,.node [(3,choice)]⟩}
  {i with requests := i.requests.map (fun x => if x.spelling = 8 then replacement else x)}

theorem selected_branch :
    (checked (conditionalRead true) (schedule 1 1) evidence).isSome = true ∧
    (checked (conditionalRead false) (schedule 1 1) evidence).isSome = false := by decide

end UseControls
