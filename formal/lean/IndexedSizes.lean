import ActualSizes

namespace IndexedSizes
open WireShapes ActualSizes

/- JR-P2, JS-P3/4. Split the parent group at one physical ordinal.
   Retain the alternatives on both sides and test the selected
   observation of that item only. A missing parent or ordinal is
   neither a forced nor a suppressed child. -/
structure Query where
  keyWidth : Nat
  value : Nat
  yes : Form
  no : Form
  ordinal : Nat
  wanted : Bool
  countWidth : Nat
  logical : Nat
  rows : List Mapped.Row

def branch (q : Query) := Form.guardKey 0 q.value q.yes q.no
def parent (q : Query) := Form.bindKey q.keyWidth (branch q)
def full (q : Query) := Form.count q.countWidth q.logical q.rows (parent q)

def matchesKey (q : Query) : Parts → Bool
  | [] => false
  | k :: _ => decide (observe k = q.value) == q.wanted

abbrev Split := Mapped.Row × Group × Parts × Group

def trials (q : Query) : List Split :=
  let pool := runs [] (parent q)
  q.rows.flatMap fun row =>
    if row.logical = q.logical ∧ Fits q.countWidth row.code ∧ q.ordinal < row.physical then
      (many pool q.ordinal).flatMap fun left =>
        (pool.filter (matchesKey q)).flatMap fun x =>
          (many pool (row.physical-(q.ordinal+1))).map fun right => (row,left,x,right)
    else []

def Replay (q : Query) (row : Mapped.Row) (left : Group) (x : Parts) (right : Group) : Prop :=
  row ∈ q.rows ∧ row.logical = q.logical ∧ Fits q.countWidth row.code ∧
  left.length = q.ordinal ∧ (left ++ x :: right).length = row.physical ∧
  (∀ y ∈ left ++ x :: right, Legal [] (parent q) y) ∧ matchesKey q x = true

theorem trials_iff (q : Query) (r : Mapped.Row) (l : Group) (x : Parts) (s : Group) :
    (r,l,x,s) ∈ trials q ↔ Replay q r l x s := by
  unfold trials
  dsimp only
  constructor
  · intro h
    obtain ⟨row,mem,rest⟩ := List.mem_flatMap.mp h
    split at rest
    · rename_i active
      obtain ⟨left,before,inside⟩ := List.mem_flatMap.mp rest
      obtain ⟨item,test,after⟩ := List.mem_flatMap.mp inside
      obtain ⟨right,suffix,eq⟩ := List.mem_map.mp after
      simp only [Prod.mk.injEq] at eq
      obtain ⟨rfl,rfl,rfl,rfl⟩ := eq
      obtain ⟨len,all⟩ := (many_iff _ _ _).mp before
      obtain ⟨n,tail⟩ := (many_iff _ _ _).mp suffix
      obtain ⟨here,chosen⟩ := List.mem_filter.mp test
      refine ⟨mem,active.1,active.2.1,len,?_,?_,chosen⟩
      · have pos := active.2.2
        rw [List.length_append,List.length_cons]; omega
      · intro y hy
        apply (runs_iff _ _ _).mp
        rcases List.mem_append.mp hy with pre | post
        · exact all y pre
        · rcases List.mem_cons.mp post with rfl | rest
          · exact here
          · exact tail y rest
    · contradiction
  · rintro ⟨mem,log,fit,pos,total,all,chosen⟩
    rw [List.length_append,List.length_cons] at total
    apply List.mem_flatMap.mpr
    refine ⟨r,mem,?_⟩
    rw [if_pos (show r.logical = q.logical ∧ Fits q.countWidth r.code ∧
      q.ordinal < r.physical from ⟨log,fit,by omega⟩)]
    refine List.mem_flatMap.mpr ⟨l,(many_iff _ _ _).mpr ⟨pos,?_⟩,
      List.mem_flatMap.mpr ⟨x,List.mem_filter.mpr ⟨?_,chosen⟩,
        List.mem_map.mpr ⟨s,(many_iff _ _ _).mpr ⟨by omega,?_⟩,rfl⟩⟩⟩
    · exact fun y hy => (runs_iff _ _ _).mpr (all y (List.mem_append.mpr (Or.inl hy)))
    · exact (runs_iff _ _ _).mpr (all x (List.mem_append.mpr (Or.inr (by simp))))
    · exact fun y hy => (runs_iff _ _ _).mpr (all y (List.mem_append.mpr
        (Or.inr (List.mem_cons_of_mem _ hy))))

def packed (q : Query) (r : Mapped.Row) (l : Group) (x : Parts) (s : Group) : Parts :=
  code q.countWidth r.code :: (l ++ x :: s).flatten

def offset (q : Query) (l : Group) := q.countWidth + extent l.flatten

theorem witness (q : Query) (r : Mapped.Row) (l : Group) (x : Parts) (s : Group)
    (mem : (r,l,x,s) ∈ trials q) :
    let root := packed q r l x s
    q.ordinal < r.physical ∧ l.length = q.ordinal ∧ Legal [] (full q) root ∧
    ∃ out, Placed out root ∧ observe (BitSlice.slice out 0 q.countWidth) = r.code ∧
      let keyBits := BitSlice.slice out (offset q l) q.keyWidth
      decide (observe keyBits = q.value) = q.wanted ∧
      ∃ y, x = keyBits :: y ∧ Legal [observe keyBits] (if q.wanted then q.yes else q.no) y := by
  obtain ⟨row,logical,fit,pos,len,all,matchKey⟩ := (trials_iff _ _ _ _ _).mp mem
  let root := packed q r l x s
  have allowed : Legal [] (full q) root := by
    rw [full,Legal]
    exact ⟨r,row,logical,fit,_,len,all,rfl⟩
  obtain ⟨out,stored⟩ := place root
  let pre := code q.countWidth r.code ++ l.flatten.flatten
  let post := s.flatten.flatten
  have storedItem : root.flatten = pre ++ (x.flatten ++ post) := by
    simp [root,packed,pre,post]
  have here := all x (List.mem_append.mpr (Or.inr (by simp)))
  obtain ⟨y,same,inside⟩ := key out root stored [] q.keyWidth (branch q)
    x here pre post storedItem
  have eq : pre.length = offset q l := by simp [pre,offset,code,extent,ScalarOrder.digits_width]
  rw [eq] at same inside
  rw [same,matchesKey] at matchKey
  have choice := beq_iff_eq.mp matchKey
  have observed := scalar out root stored _ _ fit [] (l ++ x :: s).flatten.flatten rfl
  dsimp only
  refine ⟨?_,pos,allowed,out,stored,observed,choice,y,same,?_⟩
  · rw [List.length_append,List.length_cons] at len
    omega
  · rw [branch,Legal] at inside
    rw [← choice]
    let k := observe (BitSlice.slice out (offset q l) q.keyWidth)
    change Legal [k] (if decide (k = q.value) then q.yes else q.no) y
    change (if k = q.value then Legal [k] q.yes y else Legal [k] q.no y) at inside
    by_cases h : k = q.value
    · rw [if_pos (decide_eq_true h)]
      rw [if_pos h] at inside
      exact inside
    · rw [if_neg (fun hit => h (of_decide_eq_true hit))]
      rw [if_neg h] at inside
      exact inside

theorem prune (q : Query) :
    trials q = [] ↔ ∀ r l x s, ¬ Replay q r l x s := by
  constructor
  · intro absent r l x s ok
    have h := (trials_iff _ _ _ _ _).mpr ok
    rw [absent] at h
    contradiction
  · intro absent
    apply List.eq_nil_iff_forall_not_mem.mpr
    rintro ⟨r,l,x,s⟩ mem
    exact absent _ _ _ _ ((trials_iff _ _ _ _ _).mp mem)

def tiny (wanted : Bool) : Query :=
  ⟨1,1,.raw [0],.blocked,0,wanted,2,1,[⟨3,1,1⟩]⟩

theorem controls :
    (trials (tiny true)).length = 1 ∧ trials (tiny false) = [] ∧
    trials {tiny true with ordinal := 1} = [] ∧
    trials {tiny true with rows := [⟨3,1,0⟩]} = [] ∧
    trials {tiny true with yes := .guardKey 0 0 .absent .blocked} = [] ∧
    trials {tiny true with yes := .blocked} = [] :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl⟩

end IndexedSizes
