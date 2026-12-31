import AncestorFrames
import Operands

namespace IndexedSites
open InstanceReads Operands

/- AV-P1. Static calls erase only execution ordinals. Descent still
   uses Lexical.seek on the original shape. The current item is chosen
   by traversal; every ancestor retains the exact occurrence prefix. -/
abbrev Counts := Path → Nat → Nat

def physical (a : Site) (counts : Counts) : Context := ⟨repeatedChild a,counts⟩

theorem next_frame {a : Site} {counts : Counts} {f g : Cursor} {i j : Nat}
    (h : enter (physical a counts) (present a) f i j = some g) :
    Lexical.canEnter (stackSource a) a.consumer.active f.frame i = true ∧
      ((stackSource a).field ⟨i⟩).shape = .message ⟨g.frame⟩ := by
  rw [enter] at h
  split at h
  · rename_i authorized
    refine ⟨authorized,?_⟩
    obtain ⟨t,ht,rfl⟩ := (Codebooks.mapped _ _ _).mp h
    change callShape a (a.src.field ⟨i⟩).shape = .message ⟨t⟩
    simp only [present,physical] at ht
    cases e : (a.src.field ⟨i⟩).shape with
    | scalar => simp [e] at ht
    | message m =>
      simp only [e] at ht
      split at ht
      · have eq := Option.some.inj ht
        subst t
        rfl
      · contradiction
    | repeated el =>
      simp only [e] at ht
      split at ht
      · simp [callShape,ht]
      · contradiction
  · contradiction

theorem frames {a : Site} {counts : Counts} {start : Cursor} {calls : Path}
    {fs : List Cursor} (h : Active (physical a counts) (present a) start calls fs) :
    Lexical.stack (stackSource a) a.consumer.active start.frame (calls.map Prod.fst) =
      some (fs.map Cursor.frame) := by
  induction h with
  | here => rfl
  | next he _ ih =>
    obtain ⟨enterOK,eq⟩ := next_frame he
    simp [Lexical.stack,enterOK,eq,SourceDecl.childOf,ih]

theorem activation (a : Site) (counts : Counts) (calls : Path) (word : Names.Word)
    (fs : List Cursor) (h : Active (physical a counts) (present a) ⟨a.root,[]⟩ calls fs)
    (same : a.calls = calls.map Prod.fst) :
    activationPath a word =
    (InstanceReads.read (physical a counts) (present a) a.root calls a.dict word).map
      Target.field := by
  have visible := frames h
  have actual := (active_exact _ _ _ _ _).mpr h
  unfold activationPath InstanceReads.read
  rw [same]
  cases Names.parse word with
  | none => rfl
  | some p =>
    have reduce {α β : Type} (x : α) (f : α → Option β) : (some x).bind f = f x := rfl
    simp only [reduce]
    cases TextLookup.intern a.dict (p.names.1 :: p.names.2) with
    | none => rfl
    | some keys =>
      change (Lexical.stack (stackSource a) a.consumer.active a.root (calls.map Prod.fst)).bind
        (fun bases => bases[p.up]?.bind fun f => Lexical.seek (present a) f keys) =
        ((walk (physical a counts) (present a) ⟨a.root,[]⟩ calls).bind
          (fun bases => bases[p.up]?.bind fun f => follow (present a) f keys)).map Target.field
      rw [visible,actual]
      change (fs.map Cursor.frame)[p.up]?.bind (fun f => Lexical.seek (present a) f keys) =
        (fs[p.up]?.bind (fun f => follow (present a) f keys)).map Target.field
      rw [List.getElem?_map]
      cases fs[p.up]? with
      | none => rfl
      | some f => exact (erased _ f keys).symm

theorem anchored {a : Site} {counts : Counts} {calls : Path} {word : Names.Word}
    {fs : List Cursor} {id : Nat} (hd : (a.dict.map Prod.fst).Nodup)
    (h : Active (physical a counts) (present a) ⟨a.root,[]⟩ calls fs)
    (same : a.calls = calls.map Prod.fst) (found : activationPath a word = some id) :
    ∃ t, InstanceReads.read (physical a counts) (present a) a.root calls a.dict word = some t ∧
      t.field = id ∧ ∃ p : Names.Path, Names.render p = word ∧ ∃ pre post suffix : Path,
        calls = pre ++ post ∧ post.length = p.up ∧ t.owner = pre ++ suffix ∧
        ∀ q ∈ suffix, q.2 = 0 := by
  rw [activation a counts calls word fs h same] at found
  obtain ⟨t,read,eq⟩ := (Codebooks.mapped _ _ _).mp found
  exact ⟨t,read,eq,AncestorFrames.actual_path hd read⟩

theorem indexed_controls :
    let a := repeatedDemo
    let e := physical a (fun _ _ => 2)
    let lookup := fun n => InstanceReads.read e (present a) 0 [(1,n)] a.dict
    lookup 0 "value".toList = some ⟨2,[(1,0)]⟩ ∧
    lookup 1 "value".toList = some ⟨2,[(1,1)]⟩ ∧
    lookup 1 "../child".toList = some ⟨0,[]⟩ ∧
    lookup 2 "../child".toList = none ∧
    lookup 1 "../items.value".toList = none := by decide

end IndexedSites
