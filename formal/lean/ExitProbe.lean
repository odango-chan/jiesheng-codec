import BoundExit

namespace ExitProbe
open Budget CallWire C2Evidence Vocabulary

/- The fixed decoder consumes one ignored octet, then a retained
   one-bit member at offset nine. Its staged slot is the input to
   the repeated view. The test is supplied as source syntax. -/
def root : StateAt :=
  ⟨1,16,⟨[],100,(fun _ => none),[],[],(⟨[0,64],[]⟩,fun _ _ => false)⟩,initial⟩

def site : Located.Site := ⟨1,2,3,[4],[],5,none,some 0,some 1⟩

def items (facts : C2Gate.Facts) : Downward.Slot Bits :=
  match facts.slots 1 with
  | some bs => .many [⟨some 1,none,1,9,.skip 1 2⟩,⟨some 1,none,9,10,.keep bs⟩]
  | none => .unavailable

def literal (i : Located.Site) : Tree → Except Verdict.Fault Bool
  | .node [(5,.atom (.boolean b))] => .ok b
  | _ => .error (.missing i)

def env : ProofBind.Env Bits where
  ctx := ExitTests.sample
  whereAt _ _ := site
  input _ i facts :=
    ⟨⟨i,[],(fun _ f => if f = 1 then items facts else .unavailable),
      (fun m w _ => .ask w fun _ => .stop (literal w m.parameter.test)),
      (fun t _ => .ask i fun _ => .stop (literal i t))⟩,1,fun _ _ => 1⟩
  spec _ i _ := ⟨fun t _ => literal i t,fun m w _ => literal w m.parameter.test⟩
  correct _ _ _ := ⟨fun _ _ => rfl,fun _ _ _ => rfl⟩
  other _ _ := none

def header : Receivers.Header := ⟨some 1,1,10,none⟩

def allow : ReplayGate.Permit :=
  ⟨site,100,[],Receivers.samplePolicy,2,0,header,
    ⟨Receivers.stamp Receivers.samplePolicy 0 2 header,41,7,.fieldStart⟩,123⟩

def upper := ExitTests.bin 1 ExitTests.countLeaf (.node [(3,.atom (.unsigned 1))])

def both : Tree :=
  let test := ExitTests.bin 1 (.node [(3,.atom (.unsigned 0))]) ExitTests.countLeaf
  .node [(6,.atom (.code 4)),(10,ExitTests.bin 2 test test)]

def trial (t : Tree) (permit : ReplayGate.Permit) : BoundExit.Scope Bits :=
  ⟨env,false,[.node [(1,.atom (.name "rx")),(4,t)]],site,
    [(site,.segment (.bits 6 (List.replicate 8 false))),(site,.segment (.bits 1 [true]))],
    .exactEnd,permit⟩

/- `items[]` denotes the repeated declaration at message index 1 whose
   field id is 8. Downward paths encode declaration indices and 1-based
   occurrence ordinals, so the retained second occurrence is [1,2]. -/
def witness : Located.Site := {site with path := [1,2],pos := some 9}

theorem coordinate :
    MatchPaths.resolve ExitTests.sample.schema 0 "items[]".toList = some (1,1) ∧
    (SourceDecl.exampleSource.field ⟨1⟩).name = 8 := by decide

def diagnostic (t : Tree) :=
  let p := trial t allow
  (ProofBind.load p.env p.sending p.tests).map fun rs =>
    publish 100 (BoundExit.raw (fun _ => 64) 0 p root rs)

def expected (pair : Option (Located.Site × Located.Site)) :
    CallStack.Diagnostic × Option Detail :=
  (⟨.invalidCondition 3 9,100,[]⟩,some (.done (.error (.violation site witness pair))))

theorem excess : diagnostic upper = some (.error (expected none)) := rfl

theorem forbidden : diagnostic both = some (.error (expected (some (witness,witness)))) := rfl

def recover (a : ReplayGate.Permit) :=
  match BoundExit.run (fun _ => 64) 0 (trial upper a) root with
  | some (.omitted s x e) =>
      some (s.pos,s.cap,s.staged.facts 1,s.book.current .input,x,e)
  | _ => none

theorem rollback :
    recover allow = some (10,16,none,2,⟨some 2,some 1,1,10,.skip 13 7⟩,
      .done (.error (.violation site witness none))) := rfl

theorem wrong_source :
    recover {allow with event := {allow.event with source := 42}} = none := rfl

end ExitProbe
