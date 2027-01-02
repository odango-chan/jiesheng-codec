import UseControls

namespace RouteExamples
open UseControls ClosureExamples Rebound

/- A2-COMMON-003. Reuse the same repeated data declaration twice.
   Parent M binds n at field 7, while parent L binds n at field 12.
   The schedule seed always uses M. Inspect the returned plans. -/
def count : OptionTrees.Request :=
  ⟨0,7,9,.field,7,[],⟨51007,.node [(2,.node [(3,.atom (.name "../n"))])]⟩⟩

def data : MessageSlots.Field := ⟨9,1,"data".toList,.plain⟩

def shared : ClosureProgram.Input :=
  let i := input true
  let ms := (messages true).map fun m =>
    if m.schema.id = 3 then msg 3 "L" (⟨12,2,"n".toList,.plain⟩ :: m.schema.fields) else m
  {i with
    source := {i.source with messages := ms}
    site := fun n => if n = 9 then {site n with site := .repeated} else site n
    requests := [root,sequence,{sequence with owner := 2},{sequence with owner := 3},
      width 7,repeatOnce,width 9,count,width 12]}

def readParent (calls : List Nat) (send : Bool) :=
  (checked shared (schedule 1 1) evidence).bind fun z =>
    match z.member ⟨1,calls,2,none⟩ send data with
    | some (.localBody b) =>
      b.repetition.bind fun p =>
        match p.mode with
        | .counted (.viaField ref _) => some ref.occurrence
        | _ => none
    | _ => none

theorem first_parent : readParent [8] true = some 7 := by decide

theorem second_parent : readParent [10,11] true = some 12 := by decide

theorem incoming : readParent [10,11] false = some 12 := by decide

end RouteExamples
