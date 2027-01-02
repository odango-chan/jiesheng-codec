import ListOptions
import Printable

namespace ListAuthor
open ListOptions Vocabulary Expressions FrameRules

/- A2-COMMON-002. Generate the SEQUENCE_OF aggregate from a stop,
   value bounds, progress policy and ordered count relation. Names
   come from the enclosing use, not a retained source tree. -/
abbrev Naming := Operands.Binding → String

def countTerm (names : Naming) : ListOptions.Count → Tree
  | .fixed n => .node [(2,.atom (.unsigned n))]
  | .takePrefix w => .node [(1,.atom (.unsigned w))]
  | .viaField b _ => .node [(3,.atom (.name (names b)))]

def sentinel (s : Sentinel) : Tree :=
  .node ([(1,.atom (.unsigned s.width)),(2,.atom (.unsigned s.value))] ++
    s.parent.toList.map fun b => (3,.atom (.boolean b)))

def signal (names : Naming) : Stop → Child
  | .counted c => (2,countTerm names c)
  | .untilEnd => (3,.atom (.boolean true))
  | .terminator m => (4,sentinel m)

def stopOK (a : Operands.Site) (names : Naming) : Stop → Prop
  | .counted (.takePrefix w) => 1 ≤ w ∧ w ≤ 64
  | .counted (.viaField b w) => unsigned a (names b) = some (b,w)
  | _ => True

theorem stop_round (a : Operands.Site) (names : Naming) (s : Stop)
    (h : stopOK a names s) : stop a [signal names s] = some s := by
  cases s with
  | counted c =>
    cases c with
    | fixed => rfl
    | takePrefix w =>
      have bound : 1 ≤ w ∧ w ≤ 64 := h
      simp [signal,countTerm,stop,count,bound]
    | viaField b w =>
      have ref : unsigned a (names b) = some (b,w) := h
      simp [signal,countTerm,stop,count,ref]
  | untilEnd => rfl
  | terminator m =>
    rcases m with ⟨w,v,b⟩
    cases b <;> rfl

def mapRow (r : Mapped.Row) : Tree :=
  .node [(1,.atom (.unsigned r.code)),(2,.atom (.unsigned r.physical)),
    (3,.atom (.unsigned r.logical))]

theorem map_round (xs : List Mapped.Row) : rows (xs.map mapRow) = some xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    rw [List.map_cons,mapRow,rows,ih] <;> rfl

def sizeTerms : Option Types.BoundRule → List Tree
  | none => []
  | some (.fixed n) => [.node [(1,PrimitiveOptions.literal false n)]]
  | some (.range l r) => [.node [(2,.node (PrimitiveOptions.fieldsOf false l r))]]

def block (i : Nat) (ts : List Tree) : List Child := ts.map (fun t => (i,t))

theorem size_round (s : Option Types.BoundRule) (h : Types.sizeOK s = true) :
    PrimitiveOptions.unpackSize (.node (block 1 (sizeTerms s))) = some s := by
  have eq : Tree.node (block 1 (sizeTerms s)) = PrimitiveOptions.packSize s := by
    cases s with
    | none => rfl
    | some b => cases b <;> rfl
  rw [eq]
  apply PrimitiveOptions.size_round
  rintro b rfl
  exact Printable.unsigned_range (2^64 - 1) b h

def numberTerm (n : Nat) : Tree := .atom (.unsigned n)
def flagTerm (b : Bool) : Tree := .atom (.boolean b)
def nameTerm (ns : Naming) (p : Operands.Binding × Nat) : Tree := .atom (.name (ns p.1))

def render (names : Naming) (p : Policy) :=
  block 1 (sizeTerms p.size) ++ [signal names p.mode] ++
  block 5 (p.cap.toList.map numberTerm) ++ block 6 (p.below.toList.map numberTerm) ++
  block 7 (p.allow.toList.map flagTerm) ++ block 8 (p.mapping.map mapRow) ++
  block 9 (p.logical.toList.map (nameTerm names))

def select (k : Nat → Bool) (xs : List Child) := xs.filter (fun x => k x.1)

theorem append (k : Nat → Bool) (xs ys : List Child) :
    select k (xs ++ ys) = select k xs ++ select k ys := by simp [select]

theorem select_block (k : Nat → Bool) (i : Nat) (ts : List Tree) :
    select k (block i ts) = if k i then block i ts else [] := by
  induction ts with
  | nil => simp [select,block]
  | cons t ts ih =>
    change ((i,t) :: block i ts).filter (fun x => k x.1) = _
    unfold select at ih
    rw [List.filter_cons,ih]
    cases hk : k i <;> rfl

theorem select_signal (k : Nat → Bool) (names : Naming) (m : Stop)
    (hk : k 2 = k 3) (hl : k 3 = k 4) :
    select k [signal names m] = if k 2 then [signal names m] else [] := by
  unfold select
  rw [List.filter_cons,List.filter_nil]
  cases m with
  | counted => rfl
  | untilEnd => rw [hk] <;> rfl
  | terminator => rw [hk,hl] <;> rfl

theorem block_values (i : Nat) (ts : List Tree) : (block i ts).map Prod.snd = ts := by
  induction ts with
  | nil => rfl
  | cons t ts ih =>
    change t :: (block i ts).map Prod.snd = _
    rw [ih]

theorem projected (names : Naming) (p : Policy) :
    let xs := render names p
    xs.filter (fun x => decide (2 ≤ x.1 ∧ x.1 ≤ 4)) = [signal names p.mode] ∧
    xs.filter (fun x => decide (x.1 = 1)) = block 1 (sizeTerms p.size) ∧
    values xs 5 = p.cap.toList.map numberTerm ∧
    values xs 6 = p.below.toList.map numberTerm ∧
    values xs 7 = p.allow.toList.map flagTerm ∧
    values xs 8 = p.mapping.map mapRow ∧
    values xs 9 = p.logical.toList.map (nameTerm names) := by
  have stopOnly : select (fun n => decide (2 ≤ n ∧ n ≤ 4)) (render names p) =
      [signal names p.mode] := by
    simp only [render,append,select_block,select_signal (fun n => decide (2 ≤ n ∧ n ≤ 4))
      names p.mode rfl rfl]
    simp
  have first : select (fun n => decide (n = 1)) (render names p) =
      block 1 (sizeTerms p.size) := by
    simp only [render,append,select_block,select_signal (fun n => decide (n = 1)) names p.mode rfl rfl]
    simp
  refine ⟨stopOnly,first,?_,?_,?_,?_,?_⟩
  · change (select (fun n => decide (n = 5)) (render names p)).map Prod.snd = _
    simp only [render,append,select_block,select_signal (fun n => decide (n = 5)) names p.mode rfl rfl]
    simp [block_values]
  · change (select (fun n => decide (n = 6)) (render names p)).map Prod.snd = _
    simp only [render,append,select_block,select_signal (fun n => decide (n = 6)) names p.mode rfl rfl]
    simp [block_values]
  · change (select (fun n => decide (n = 7)) (render names p)).map Prod.snd = _
    simp only [render,append,select_block,select_signal (fun n => decide (n = 7)) names p.mode rfl rfl]
    simp [block_values]
  · change (select (fun n => decide (n = 8)) (render names p)).map Prod.snd = _
    simp only [render,append,select_block,select_signal (fun n => decide (n = 8)) names p.mode rfl rfl]
    simp [block_values]
  · change (select (fun n => decide (n = 9)) (render names p)).map Prod.snd = _
    simp only [render,append,select_block,select_signal (fun n => decide (n = 9)) names p.mode rfl rfl]
    simp [block_values]

def logicalOK (a : Operands.Site) (ns : Naming) (p : Policy) :=
  ∀ x, p.logical = some x → unsigned a (ns x.1) = some x

theorem logical_round (a : Operands.Site) (ns : Naming) (p : Policy) (h : logicalOK a ns p) :
    optional (logicalRef a) (p.logical.toList.map (nameTerm ns)) = some p.logical := by
  cases he : p.logical with
  | none => rfl
  | some x =>
    change (unsigned a (ns x.1)).map some = some (some x)
    rw [h x he] <;> rfl

theorem recovered (a : Operands.Site) (ns : Naming) (p : Policy)
    (hs : Types.sizeOK p.size = true) (hm : stopOK a ns p.mode) (hl : logicalOK a ns p) :
    extractList a (render ns p) = some p := by
  obtain ⟨st,sz,c,b,f,m,l⟩ := projected ns p
  have natRound (x : Option Nat) :
      optional uint (x.toList.map numberTerm) = some x := by cases x <;> rfl
  have boolRound (x : Option Bool) :
      optional flag (x.toList.map flagTerm) = some x := by cases x <;> rfl
  unfold extractList
  rw [st,sz,c,b,f,m,l,stop_round _ _ _ hm,size_round _ hs,natRound,natRound,boolRound,
    map_round,logical_round _ _ _ hl] <;> rfl

theorem accepted (a : Operands.Site) (ns : Naming) (p : Policy) (depth minimum : Nat)
    (h : legal minimum p = true) (hm : stopOK a ns p.mode) (hl : logicalOK a ns p)
    (bounds : Typed depth (.obj .sequenceOf) (.node (render ns p))) :
    loadList a depth minimum (render ns p) = some p := by
  apply (list_exact _ _ _ _ _).mpr
  refine ⟨bounds,recovered _ _ _ ?_ hm hl,h⟩
  simp only [legal,Bool.and_eq_true] at h
  exact h.1.1

end ListAuthor
