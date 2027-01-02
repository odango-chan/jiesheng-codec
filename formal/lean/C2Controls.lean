import C2Members

namespace C2Controls
open C2Evidence CallWire

/- Controls for collisions at equal positions and equal last fields.
   Neither field is exported. A pair of empty sibling paths owns the
   same position and rule id but different witnesses and tests. -/
def site (i : Nat) : Located.Site :=
  ⟨1,2,3,[4,i],[i],5,none,some i,some 1⟩

def edge : Edges.Site := ⟨101,7,4,fun _ => none,fun _ => none⟩

def start (b : BitVec 8) : StateAt :=
  ⟨1,8,⟨[],100,(fun _ => none),[],[],(⟨[b],[]⟩,fun _ _ => false)⟩,Budget.initial⟩

def fields (first : Bool) : C2Node.Term :=
  .edge edge 3 [] (C2Scope.scope (site 0)
    [(site 1,.segment (.bits 11 [first])),(site 2,.segment (.bits 12 [true]))]
    .exactEnd [])

def expected (b : Bool) : List Value :=
  [.message 7 4 101 [.field 11 [b],.field 12 [true]]]

def valueAt (dir : Coverage.Direction) (b : BitVec 8) (first : Bool) :=
  publish 100 (observed (fun _ => 8) dir 0 (fields first) (start b))

theorem receive :
    valueAt .input 32 false = .ok (3,100,expected false) ∧
    valueAt .input 96 false = .ok (3,100,expected true) ∧
    valueAt .input 32 false ≠ valueAt .input 96 false := by
  have a : valueAt .input 32 false = .ok (3,100,expected false) := rfl
  have b : valueAt .input 96 false = .ok (3,100,expected true) := rfl
  exact ⟨a,b,by rw [a,b]; simp [expected]⟩

theorem send :
    valueAt .output 0 false = .ok (3,100,expected false) ∧
    valueAt .output 0 true = .ok (3,100,expected true) := ⟨rfl,rfl⟩

def rejected (i : Nat) : Verdict.Fault := .violation (site 9) (site i) none

def disallow (i : Nat) : C2Gate.Rule := fun _ =>
  .ask (site i) (fun _ => .stop (.error (rejected i)))

def checkAt (budget i : Nat) :=
  let p := C2Node.Term.edge edge 1 []
    (C2Scope.scope (site 9) [] .exactEnd [disallow i,disallow 8])
  publish 100 (observed (fun d => if d = .steps then budget else 8) .input 0 p (start 0))

def bad (i : Nat) : CallStack.Diagnostic × Option Detail :=
  (⟨.invalidCondition 3 1,101,[(7,4)]⟩,some (.done (.error (rejected i))))

def denied (i : Nat) : CallStack.Diagnostic × Option Detail :=
  (⟨.denied 1 .steps,101,[(7,4)]⟩,some (.refused (site i) .steps))

theorem witnesses :
    checkAt 2 0 = .error (bad 0) ∧ checkAt 2 1 = .error (bad 1) ∧
    checkAt 2 0 ≠ checkAt 2 1 := by
  have a : checkAt 2 0 = .error (bad 0) := rfl
  have b : checkAt 2 1 = .error (bad 1) := rfl
  exact ⟨a,b,by rw [a,b]; simp [bad,rejected,site]⟩

theorem refusals :
    checkAt 1 0 = .error (denied 0) ∧ checkAt 1 1 = .error (denied 1) ∧
    checkAt 1 0 ≠ checkAt 1 1 := by
  have a : checkAt 1 0 = .error (denied 0) := rfl
  have b : checkAt 1 1 = .error (denied 1) := rfl
  exact ⟨a,b,by rw [a,b]; simp [denied,site]⟩

def parentTest : C2Members.Rule := fun vs _ =>
  .ask (site 20) fun _ => .ask (site 21) fun _ => .ask (site 22) fun _ =>
    match vs with
    | [.message 7 4 101 [.field 11 [true],.field 12 [_]]] => .stop (.ok ())
    | _ => .stop (.error (rejected 20))

def accepted (b : BitVec 8) :=
  let out := C2Members.observed (fun _ => 16) .input 0 (site 30)
    [(site 31,fields false)] .giveBack [parentTest] (start b)
  publish 100 out

theorem parent_control :
    accepted 32 = .error (⟨.invalidCondition 3 1,100,[]⟩,some (.done (.error (rejected 20)))) ∧
    accepted 96 = .ok (3,100,expected true) := ⟨rfl,rfl⟩

end C2Controls
