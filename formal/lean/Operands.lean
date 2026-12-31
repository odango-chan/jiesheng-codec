import TextLookup

namespace Operands
open Names TextLookup SourceDecl

/- A2-COMMON-003. Each context is a resolved use, direction and
   feasible activation branch. The interned type table comes from
   element interpretation. REF accesses a completed scalar and
   PRESENT its activation decision. There is no caller namespace. -/
inductive Domain where
  | u | s | b
  deriving DecidableEq

def promote : Types.Element → Option Domain
  | .unsigned _ _ _ | .enumeration _ _ => some .u
  | .signed _ _ _ _ => some .s
  | .boolean _ => some .b
  | _ => none

structure Site where
  dict : Dictionary
  src : Source
  root : Nat
  calls : List Nat
  consumer : Use
  rank : Nat → Nat
  activation : Nat → Lexical.Activation
  types : Nat → Option Types.Element

def present (a : Site) : Lexical.Check :=
  ⟨a.src,a.activation,.present,a.consumer,a.rank⟩

def descend (a : Site) (s : Word) :=
  (parse s).bind fun p => (intern a.dict (p.names.1 :: p.names.2)).bind fun ks =>
    (Lexical.stack a.src a.consumer.active a.root a.calls).bind fun fs =>
      Declarations.resolve (environment a.src a.consumer a.rank) fs p.up ks

def Completed (a : Site) (s : Word) (i : Nat) :=
  ∃ p : Path, (safe p.names = true ∧ render p = s) ∧
    ∃ ks, Tokens a.dict (p.names.1 :: p.names.2) ks ∧
    ∃ fs, Lexical.Chain a.src a.consumer.active a.root a.calls fs ∧
    ∃ f, fs[p.up]? = some f ∧ Read a.src a.consumer a.rank f ks i

theorem complete (a : Site) (s : Word) (i : Nat) (hd : (a.dict.map Prod.fst).Nodup) :
    descend a s = some i ↔ Completed a s i := by
  simp only [descend,Option.bind_eq_some_iff,exact_spelling,tokenized _ _ _ hd,
    Lexical.stack_exact,resolve_source,Completed]

def scalar (a : Site) (i : Nat) : Option Domain :=
  match (a.src.field ⟨i⟩).shape with
  | .scalar id =>
    (a.types id).bind (fun e => if Types.legal e then promote e else none)
  | _ => none

structure Binding where
  occurrence : Nat
  location : List Nat
  activation : Bool
  event : Nat
  domain : Domain
  deriving DecidableEq

def value (a : Site) (i : Nat) (t : Domain) : Binding :=
  let d := a.src.field ⟨i⟩
  ⟨i,d.location,false,d.producer,t⟩

def decision (a : Site) (i : Nat) : Binding :=
  ⟨i,(a.src.field ⟨i⟩).location,true,(a.activation i).event,.b⟩

def bind (a : Site) (s : Word) (activation : Bool) : Option Binding :=
  if activation then
    (pathRead a.dict (present a) a.root a.calls s).map (decision a)
  else (descend a s).bind fun i => (scalar a i).map (value a i)

theorem ref_exact (a : Site) (s : Word) (b : Binding) (hd : (a.dict.map Prod.fst).Nodup) :
    bind a s false = some b ↔
      ∃ i, Completed a s i ∧ ∃ t, scalar a i = some t ∧ value a i t = b := by
  change ((descend a s).bind fun i => (scalar a i).map (value a i)) = some b ↔ _
  simp only [Option.bind_eq_some_iff,complete _ _ _ hd,Codebooks.mapped]

theorem producer (a : Site) (s : Word) (b : Binding) (act : Bool)
    (hd : (a.dict.map Prod.fst).Nodup) (h : bind a s act = some b) :
    a.rank b.event < a.rank a.consumer.event ∧ b.activation = act ∧
    b.location = (a.src.field ⟨b.occurrence⟩).location := by
  cases act with
  | false =>
    obtain ⟨i,hc,t,_,rfl⟩ := (ref_exact a s b hd).mp h
    obtain ⟨_,_,_,_,_,_,_,_,hr⟩ := hc
    exact ⟨(value_available hr).1,rfl,rfl⟩
  | true =>
    change (pathRead a.dict (present a) a.root a.calls s).map (decision a) = some b at h
    obtain ⟨i,hi,rfl⟩ := (Codebooks.mapped _ _ _).mp h
    obtain ⟨_,_,_,_,_,_,_,_,hr⟩ := (read_exact _ _ _ _ _ _ hd).mp hi
    exact ⟨(Lexical.type_and_event hr).2,rfl,rfl⟩

theorem rejects_container (a : Site) (s : Word) (i : Nat)
    (hi : descend a s = some i)
    (h : ∀ t, (a.src.field ⟨i⟩).shape ≠ .scalar t) : bind a s false = none := by
  cases he : (a.src.field ⟨i⟩).shape with
  | scalar t => exact False.elim (h t he)
  | message => simp [bind,hi,scalar,he]
  | repeated => simp [bind,hi,scalar,he]

def demo : Site :=
  ⟨[("child".toList,7),("value".toList,9),("items".toList,8)],
   exampleSource,0,[],⟨[4],2⟩,id,fun _ => ⟨0,[]⟩,
   fun t => if t = 3 then some (.signed 32 4 true (.fixed (-1))) else none⟩

theorem operand_controls :
    bind demo "child.value".toList false = some ⟨2,[9,2],false,0,.s⟩ ∧
    bind demo "child".toList true = some ⟨0,[9],true,0,.b⟩ ∧
    bind demo "child".toList false = none ∧ bind demo "items".toList false = none ∧
    bind {demo with consumer := ⟨[],1⟩} "child.value".toList false = none ∧
    bind {demo with consumer := ⟨[],1⟩} "child".toList true ≠ none ∧
    promote (.enumeration ⟨1,true,[(1,5)]⟩ 3) = some .u := by decide

end Operands
