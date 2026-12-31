import Inventory
import MaskMatch

namespace Components
open Primitive ObjectRows GroupRun Coverage Inventory BitSlice

/- JR-P3. One binding fixes operation, path, direction, revision,
   component order and table. Context columns are resolved before
   inspecting the saved word. A missing slice invalidates the key. -/
inductive Column where
  | context (n : Nat)
  | field (offset width : Nat)
  deriving DecidableEq

def get (word : List Bool) : Column → Option Nat
  | .context n => some n
  | .field i w => if w > 0 then (Atomic.view word i w).map be else none

def key (word : List Bool) : List Column → Option Key
  | [] => some []
  | c :: cs => (get word c).bind fun n => (key word cs).map (List.cons n)

def Corresponds (word : List Bool) : List Column → Key → Prop
  | [],[] => True
  | c :: cs,x :: xs => get word c = some x ∧ Corresponds word cs xs
  | _,_ => False

theorem complete (word : List Bool) (cs : List Column) (k : Key) :
    key word cs = some k ↔ Corresponds word cs k := by
  induction cs generalizing k with
  | nil => cases k <;> simp [key,Corresponds]
  | cons c cs ih =>
    cases k <;> simp [key,Option.bind_eq_some_iff,Option.map_eq_some_iff,Corresponds,← ih,and_assoc]

theorem member (d : Direction) (pre post : Spec) (c : Members.Cell)
    (xs : GroupMask.Parts) (good : Aligned d (pre ++ c :: post) xs) (pos : 0 < c.width) :
    ∃ x, conforms d c x ∧
      get xs.flatten (.field (Members.width pre) c.width) = some (be x) ∧
      SharedWord.extract (be xs.flatten) c.width (Members.width post) xs.flatten.length =
        some (be x) := by
  obtain ⟨a,x,b,rfl,size,valid,len⟩ := located _ _ _ _ _ good
  refine ⟨x,valid,?_⟩
  rw [get,if_pos pos,List.flatten_append,List.flatten_cons,← List.append_assoc,
    ← size,← len,← valid.1,SharedWord.subword]
  exact ⟨rfl,SharedWord.extract_exact _ _ _ (by rw [valid.1]; exact pos)⟩

theorem unchanged (a b : List Bool) (cs : List Column)
    (same : ∀ c ∈ cs, get a c = get b c) : key a cs = key b cs := by
  induction cs with
  | nil => rfl
  | cons c cs ih =>
    obtain ⟨h,t⟩ := List.forall_mem_cons.mp same
    rw [key,key,h,ih t]

variable {X : Type}

def readKey (cols : List Column) (spec : Spec) (s t : St) :=
  key (slice t.staged.data s.pos (Members.width spec)) cols

theorem observed (lim : Budget.Vector) (m : Nat) (d : Direction) (spec : Spec)
    (s t : St) (xs : GroupMask.Parts) (cols : List Column)
    (ok : job lim m d spec s = .ok t [xs]) :
    readKey cols spec s t = key xs.flatten cols ∧ Aligned d spec xs := by
  obtain ⟨ys,eq,good,_,_,_,bits⟩ := contributions _ _ _ _ _ _ _ ok
  obtain rfl := (List.cons.inj eq).1
  rw [readKey,← (declared s.pos d spec _ good).2,bits]
  exact ⟨rfl,good⟩

theorem stable (lim : Budget.Vector) (m : Nat) (spec spec' : Spec)
    (s t u v : St) (xs ys : GroupMask.Parts) (cols : List Column)
    (sent : job lim m .output spec s = .ok t [xs])
    (read : job lim m .input spec' u = .ok v [ys])
    (same : ∀ c ∈ cols, get xs.flatten c = get ys.flatten c)
    (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X)) (a b : Entry X)
    (l : lookup ws rs fb (readKey cols spec s t) = .chosen a)
    (r : lookup ws rs fb (readKey cols spec' u v) = .chosen b) :
    a = b ∧ ∃ k, Corresponds ys.flatten cols k ∧
      within ws k = true ∧ EffectiveRow rs fb k a := by
  rw [(observed _ _ _ _ _ _ _ _ sent).1,unchanged _ _ _ same] at l
  rw [(observed _ _ _ _ _ _ _ _ read).1] at r
  refine ⟨Answer.chosen.inj (l.symm.trans r),?_⟩
  cases h : key ys.flatten cols with
  | none => rw [h] at l; contradiction
  | some k =>
    rw [h] at l
    exact ⟨k,(complete _ _ _).mp h,(lookup_exact _ _ _ _ _).mp l⟩

/- Unique mode uses positions, even when two occurrences name the
   same target. Priority mode uses the ordered effective row above. -/
def conflict (dom : List Key) (a b : List Test) : Bool :=
  !(MaskMatch.collisions dom a b).isEmpty

theorem both (dom : List Key) (a b : List Test) :
    conflict dom a b = true ↔ ∃ k ∈ dom, matchesKey a k ∧ matchesKey b k := by
  have eq : conflict dom a b = true ↔ MaskMatch.collisions dom a b ≠ [] := by
    unfold conflict
    cases MaskMatch.collisions dom a b <;> simp
  rw [eq,Ne,MaskMatch.disjoint]
  simp

theorem lost_column (word : List Bool) (pre post : List Column) (c : Column)
    (k : Key) (ok : key word (pre ++ post) = some k) :
    ¬ Corresponds word (pre ++ c :: post) k := by
  have size : ∀ cs ks, Corresponds word cs ks → cs.length = ks.length := by
    intro cs
    induction cs with
    | nil => intro ks; cases ks <;> simp [Corresponds]
    | cons a cs ih =>
      intro ks
      cases ks with
      | nil => simp [Corresponds]
      | cons x ks => exact fun h => congrArg Nat.succ (ih _ h.2)
  intro full
  have h := size _ _ ((complete _ _ _).mp ok)
  have h' := size _ _ full
  simp only [List.length_append,List.length_cons] at h h'
  omega

theorem controls :
    let cols := [Column.context 7,.field 0 1,.field 1 1]
    key [false,false,true] cols = some [7,0,0] ∧
    key [false,true,true] cols = some [7,0,1] ∧
    key [false,true,false] cols = some [7,0,1] ∧
    key [false] cols = none ∧
    key [false,true] [.context 8,.field 0 1,.field 1 1] = some [8,0,1] ∧
    conflict [[7,0,0],[7,0,1]] [⟨7,15⟩,⟨0,1⟩,⟨0,1⟩] [⟨7,15⟩,⟨0,1⟩,⟨1,1⟩] = false ∧
    conflict [[7,0,0],[7,0,1]] [⟨7,15⟩,⟨0,1⟩,⟨0,0⟩] [⟨7,15⟩,⟨0,1⟩,⟨1,1⟩] = true := by
  decide

end Components
