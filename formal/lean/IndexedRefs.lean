import IndexedSites

namespace IndexedRefs
open InstanceReads Operands IndexedSites

/- A2-COMMON-003. An ordinary REF keeps its spelling alongside
   the resolved source identity. Instantiate that dependency by
   the actual incoming path, including traversal-selected ordinals. -/
def check (a : Site) (t : Nat) : Lexical.Check :=
  ⟨a.src,a.activation,.value t,a.consumer,a.rank⟩

theorem enter_value {a : Site} {counts : Counts} {start : Cursor} {path : Path}
    {fs : List Cursor} (h : Active (physical a counts) (present a) start path fs) (t : Nat) :
    Active (physical a counts) (check a t) start path fs := by
  induction h with
  | here => exact .here
  | next step _ ih => exact .next step ih

theorem typed {a : Site} {f i t : Nat} {keys : List Nat}
    (readOK : SourceDecl.Read a.src a.consumer a.rank f keys i)
    (shape : (a.src.field ⟨i⟩).shape = .scalar t) :
    Lexical.Typed (check a t) f keys i := by
  induction readOK with
  | last one ready =>
    refine .last one ready ?_
    simp [check,shape,Lexical.compatible]
  | next one ready child _ ih => exact .more one ready child (ih shape)

def typeOf (a : Site) (id : Nat) :=
  match (a.src.field ⟨id⟩).shape with
  | .scalar t => t
  | _ => 0

def locate (a : Site) (counts : Counts) (calls : Path) (b : Binding) :=
  InstanceReads.read (physical a counts) (check a (typeOf a b.occurrence))
    a.root calls a.dict b.spelling

theorem anchored_ref {a : Site} {counts : Counts} {calls : Path}
    {fs : List Cursor} {word : Names.Word} {b : Binding}
    (hd : (a.dict.map Prod.fst).Nodup)
    (h : Active (physical a counts) (present a) ⟨a.root,[]⟩ calls fs)
    (same : a.calls = calls.map Prod.fst) (found : bind a word false = some b) :
    ∃ t, locate a counts calls b = some t ∧ t.field = b.occurrence ∧
      ∃ p : Names.Path, Names.render p = word ∧ ∃ pre post suffix : Path,
        calls = pre ++ post ∧ post.length = p.up ∧ t.owner = pre ++ suffix ∧
        ∀ q ∈ suffix, q.2 = 0 := by
  obtain ⟨i,completed,d,scalarOK,rfl⟩ := (ref_exact _ _ _ hd).mp found
  obtain ⟨p,hp,keys,hk,bases,hb,f,hf,hr⟩ := completed
  have shape : (a.src.field ⟨i⟩).shape = .scalar (typeOf a i) := by
    cases hs : (a.src.field ⟨i⟩).shape with
    | scalar => rw [typeOf,hs] <;> rfl
    | _ => simp [scalar,hs] at scalarOK
  have stack := (Lexical.stack_exact _ _ _ _ _).mpr hb
  rw [same,frames h] at stack
  have eq := Option.some.inj stack
  subst bases
  rw [List.getElem?_map] at hf
  obtain ⟨cursor,atCursor,rfl⟩ := (Codebooks.mapped _ _ _).mp hf
  have reached := (Lexical.seek_exact _ _ _ _).mpr (typed (a := a) hr shape)
  rw [← erased (check a (typeOf a i)) cursor keys] at reached
  obtain ⟨target,down,id⟩ := (Codebooks.mapped _ _ _).mp reached
  have visit := (active_exact _ _ _ _ _).mpr (enter_value h (typeOf a i))
  have read : InstanceReads.read (physical a counts) (check a (typeOf a i)) a.root
      calls a.dict word = some target := by
    simp only [InstanceReads.read,Option.bind_eq_some_iff]
    exact ⟨p,(Names.exact_spelling _ _).mpr hp,keys,(TextLookup.tokenized _ _ _ hd).mpr hk,
      fs,visit,cursor,atCursor,down⟩
  exact ⟨target,read,id,AncestorFrames.actual_path hd read⟩

def siblings : Site :=
  let src := {demo.src with
    members := fun f => if f.index = 0 then [⟨0⟩,⟨1⟩] else [⟨2⟩]
    field := fun i => if i.index = 1 then ⟨8,[3],.message ⟨1⟩,[],0⟩ else demo.src.field i}
  {demo with src := src,dict := [("left".toList,7),("right".toList,8),("x".toList,9)]}

theorem siblings_distinct :
    let l := bind siblings "left.x".toList false
    let r := bind siblings "right.x".toList false
    let owner := fun b => locate siblings (fun _ _ => 0) [] b
    l ≠ r ∧ l.bind owner = some ⟨2,[(0,0)]⟩ ∧ r.bind owner = some ⟨2,[(1,0)]⟩ := by decide

end IndexedRefs
