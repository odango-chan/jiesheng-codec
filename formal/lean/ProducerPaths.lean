import Rebound

namespace ProducerPaths
open Rebound ClosureProgram InstanceReads IndexedSites

/- The physical event table is keyed by the selected dispatch row,
   tuple, operation, root, complete occurrence prefix, field identity
   and phase. The local numeric event is only a component of that key. -/
structure Key where
  dispatch : Option (String × ObjectRows.Key)
  root : Nat
  sending : Bool
  owner : Path
  field : Nat
  activation : Bool
  event : Nat
  deriving DecidableEq

def target (c : Operands.Site) (counts : Counts) (calls : Path) (b : Operands.Binding) :=
  if b.activation then
    InstanceReads.read (physical c counts) (Operands.present c) c.root calls c.dict b.spelling
  else IndexedRefs.locate c counts calls b

def address (r : CallPaths.Route) (send : Bool) (b : Operands.Binding) (t : Target) : Key :=
  ⟨r.dispatch,r.root,send,t.owner,t.field,b.activation,b.event⟩

def resolveKey (r : CallPaths.Route) (send : Bool) (c : Operands.Site)
    (counts : Counts) (calls : Path) (b : Operands.Binding) :=
  (target c counts calls b).map (address r send b)

theorem resolve_target {i : Input} {a : Schedule} {ev : ChoiceUse.Evidence} {z : Resolution}
    (ok : checked i a ev = some z) {r : CallPaths.Route}
    (hr : CallPaths.Required i z.schema.program r) (send : Bool) (u : SourceDecl.Use)
    (counts : Counts) (calls : Path) (fs : List Cursor) (same : r.calls = calls.map Prod.fst)
    (h : let c := atUse i z.schema.program a r send u
         Active (physical c counts) (Operands.present c) ⟨r.root,[]⟩ calls fs)
    (t : Vocabulary.Tree) (q : Expressions.Result)
    (typed : Expressions.analyze (atUse i z.schema.program a r send u) i.depth t = some q)
    (b : Operands.Binding) (mem : Expressions.Need.field b ∈ q.needs) :
    let c := atUse i z.schema.program a r send u
    ∃ x, target c counts calls b = some x ∧ x.field = b.occurrence ∧
      ∃ p : Names.Path, Names.render p = b.spelling ∧ ∃ pre post suffix : Path,
        calls = pre ++ post ∧ post.length = p.up ∧ x.owner = pre ++ suffix ∧
        ∀ part ∈ suffix, part.2 = 0 := by
  dsimp only
  cases act : b.activation with
  | false =>
    simp only [target,act,Bool.false_eq_true,if_false]
    exact physical_ref ok hr send u counts calls fs same h t q typed b mem act
  | true =>
    have good := ((resolution _ _ _ _).mp ok).1
    have covered := use_coverage good hr send
    simp only [SchemaReads.covers,Bool.and_eq_true,decide_eq_true_eq] at covered
    let c := atUse i z.schema.program a r send u
    have hd : (c.dict.map Prod.fst).Nodup := covered.1.2.1
    unfold Expressions.analyze at typed
    split at typed
    · obtain ⟨word,found⟩ := SchemaEvents.trace c _ _ _ hd typed b mem
      rw [act] at found
      have eq := Operands.spelling c word b true found
      subst word
      change (Operands.activationPath c b.spelling).map
        (Operands.decision c b.spelling) = some b at found
      obtain ⟨id,hit,value⟩ := (Codebooks.mapped _ _ _).mp found
      have idEq : id = b.occurrence := congrArg Operands.Binding.occurrence value
      subst id
      simp only [target,act,if_true]
      exact indexed_activation good hr send u counts calls fs b.spelling b.occurrence same h hit
    · contradiction

theorem key_exact {r : CallPaths.Route} {send : Bool} {c : Operands.Site}
    {counts : Counts} {calls : Path} {b : Operands.Binding} {x : Target}
    (h : target c counts calls b = some x) (field : x.field = b.occurrence) :
    resolveKey r send c counts calls b =
      some ⟨r.dispatch,r.root,send,x.owner,b.occurrence,b.activation,b.event⟩ := by
  simp [resolveKey,h,address,field]

theorem owner_separation (r : CallPaths.Route) (send : Bool) (a b : Operands.Binding)
    (x y : Target) (different : x.owner ≠ y.owner) :
    address r send a x ≠ address r send b y :=
  fun eq => different (congrArg Key.owner eq)

theorem physical_examples :
    let r : CallPaths.Route := ⟨0,[],0,none⟩
    let site := IndexedRefs.siblings
    let read := fun w => (Operands.bind site w false).bind
      (resolveKey r false site (fun _ _ => 0) [])
    read "left.x".toList = some ⟨none,0,false,[(0,0)],2,false,0⟩ ∧
    read "right.x".toList = some ⟨none,0,false,[(1,0)],2,false,0⟩ := by decide

end ProducerPaths
