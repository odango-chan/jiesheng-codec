import LinkedSchema

namespace CallPaths
open ClosureProgram

/- AV-P1. The static address distinguishes repeated invocations by
   caller (and by dispatch entry), without unrolling item ordinals.
   The closure test is independent of the path enumeration depth:
   even an insufficient traversal budget cannot silently omit a use. -/
structure Route where
  root : Nat
  calls : List Nat
  frame : Nat
  dispatch : Option (String × ObjectRows.Key)
  deriving DecidableEq

structure Entry where
  root : Nat
  dispatch : Option (String × ObjectRows.Key)
  deriving DecidableEq

def hitsKey (ws : List Nat) (k : ObjectRows.Key) (row : RowOptions.Row) :=
  match TableKeys.ordinary ws row.key row.mask with
  | some ts => ObjectRows.tuple ts k
  | none => false

def entry (i : Input) (p : Program) (t : ObjectSets.Table) (k : ObjectRows.Key) :=
  let selected := t.ordered.find? (hitsKey t.widths k) <|> t.otherwiseRows.head?
  selected.bind fun row =>
    match row.target with
    | some (.entry s) =>
      (TextLookup.typeName i.source.graph (ImportRanks.rank i.source.graph) p.entry.file
        (i.source.messages.map SchemaOwners.declaration) s.toList).map
          fun d => Entry.mk d.identity (some (row.id,k))
    | _ => none

def roots (i : Input) (p : Program) : List Entry :=
  match p.entry.selected with
  | .root d => [⟨d.identity,none⟩]
  | .dispatch _ t => (KeySpace.domain t.widths).filterMap (entry i p t)

theorem dispatched {i : Input} {p : Program} {mode : ChoiceSources.KindOf}
    {t : ObjectSets.Table} (h : p.entry.selected = .dispatch mode t)
    {k : ObjectRows.Key} (ok : ObjectRows.within t.widths k = true)
    {e : Entry} (selected : entry i p t k = some e) : e ∈ roots i p := by
  unfold roots
  rw [h]
  exact List.mem_filterMap.mpr ⟨k,(KeySpace.covers _ _).mpr ok,selected⟩

theorem distinct_keys (root : Nat) (id : String) (a b : ObjectRows.Key) (diff : a ≠ b) :
    Entry.mk root (some (id,a)) ≠ Entry.mk root (some (id,b)) := by
  intro eq
  exact diff (Prod.mk.inj (Option.some.inj (Entry.mk.inj eq).2)).2

def extend (r : Route) (id t : Nat) : Route := ⟨r.root,r.calls ++ [id],t,r.dispatch⟩

def children (s : SchemaOwners.Source) (p : Program) (r : Route) : List Route :=
  s.messages.flatMap fun m => if m.schema.id = r.frame then
    p.slots.flatMap fun x => if x.1 ∈ m.schema.fields then
      match x.2 with
      | .delegated _ => []
      | .localBody b =>
        match b.element with
        | .message t => [extend r x.1.id t]
        | _ => []
    else []
  else []

def grow (s : SchemaOwners.Source) (p : Program) : Nat → Route → List Route
  | 0,r => [r]
  | n+1,r => r :: (children s p r).flatMap (grow s p n)

def start (id : Entry) : Route := ⟨id.root,[],id.root,id.dispatch⟩

def enumerate (i : Input) (p : Program) :=
  (roots i p).flatMap fun id => grow i.source p i.source.messages.length (start id)

def closed (i : Input) (p : Program) (visited : List Route) :=
  (roots i p).all (fun id => decide (start id ∈ visited)) &&
  visited.all fun r => (children i.source p r).all fun d => decide (d ∈ visited)

inductive Required (i : Input) (p : Program) : Route → Prop where
  | entry {id : Entry} : id ∈ roots i p → Required i p (start id)
  | child {r d : Route} :
    Required i p r → d ∈ children i.source p r → Required i p d

theorem complete {i : Input} {p : Program} {visited : List Route}
    (h : closed i p visited = true) {r : Route} (hr : Required i p r) :
    r ∈ visited := by
  simp only [closed,Bool.and_eq_true,List.all_eq_true,decide_eq_true_eq] at h
  induction hr with
  | entry he => exact h.1 _ he
  | child _ hd ih => exact h.2 _ ih _ hd

theorem use_child {i : Input} {p : Program} {r : Route} (hr : Required i p r)
    (m : SchemaOwners.Message) (hm : m ∈ i.source.messages) (frame : m.schema.id = r.frame)
    (f : MessageSlots.Field) (hf : f ∈ m.schema.fields)
    (b : NativeFields.Field) (slot : (f,.localBody b) ∈ p.slots)
    (t : Nat) (ht : b.element = .message t) :
    Required i p (extend r f.id t) := by
  apply Required.child hr
  apply List.mem_flatMap.mpr
  refine ⟨m,hm,?_⟩
  rw [if_pos frame]
  apply List.mem_flatMap.mpr
  exact ⟨(f,.localBody b),slot,by simp [hf,ht]⟩

end CallPaths
