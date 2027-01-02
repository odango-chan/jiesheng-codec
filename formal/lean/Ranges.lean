import Catalogue

namespace Ranges

/- Historical A2-COMMON-004, #28 UB-P2/P3, OC-P2 and CU-P1.
   Within one resolved group and direction, a block gives member
   endpoints and the first code. Members are PB numbers, never ordinals.
   The retained payload includes class, policy, bounds and provenance.
   The authorized member set need not be the whole group. -/
structure Block (α : Type) where
  first : Nat
  last : Nat
  base : Nat
  payload : α
  deriving DecidableEq

structure Row (α : Type) where
  tag : Nat
  code : Nat
  payload : α
  deriving DecidableEq

variable {α : Type}

def count (b : Block α) := b.last + 1 - b.first

def rows (b : Block α) : List (Row α) :=
  (List.range (count b)).map fun i => ⟨b.first+i,b.base+i,b.payload⟩

theorem exact_row (b : Block α) (r : Row α) :
    r ∈ rows b ↔ b.first ≤ r.tag ∧ r.tag ≤ b.last ∧
      r.code = b.base + (r.tag - b.first) ∧ r.payload = b.payload := by
  unfold rows
  rw [List.mem_map]
  constructor
  · rintro ⟨i,hi,rfl⟩
    rw [List.mem_range] at hi
    unfold count at hi
    change b.first ≤ b.first+i ∧ b.first+i ≤ b.last ∧
      b.base+i = b.base + (b.first+i-b.first) ∧ b.payload = b.payload
    exact ⟨by omega,by omega,by omega,rfl⟩
  · rintro ⟨hl,hu,hk,hp⟩
    refine ⟨r.tag-b.first,List.mem_range.mpr (by unfold count; omega),?_⟩
    rcases r with ⟨t,k,p⟩
    change b.first ≤ t at hl
    simp only [Row.mk.injEq]
    exact ⟨by omega,hk.symm,hp.symm⟩

def expansion (bs : List (Block α)) := bs.flatMap rows
def cost (bs : List (Block α)) := (bs.map count).sum

theorem budget_exact (bs : List (Block α)) :
    (expansion bs).length = cost bs := by
  induction bs with
  | nil => rfl
  | cons b bs ih =>
    unfold expansion cost at *
    simp only [List.flatMap_cons,List.length_append,List.map_cons,List.sum_cons,ih]
    simp [rows]

theorem append_order (xs ys : List (Block α)) :
    expansion (xs ++ ys) = expansion xs ++ expansion ys := by
  simp [expansion]

def Ready (cap : Nat) (bs : List (Block α)) : Prop :=
  ∀ b ∈ bs, b.first ≤ b.last ∧ b.base < cap ∧ b.last - b.first < cap - b.base

def Fits (owners : List Nat) (rs : List (Row α)) : Prop :=
  (rs.map Row.code).Nodup ∧ (∀ r ∈ rs, r.tag ∈ owners) ∧
    ∀ t ∈ owners, t ∈ rs.map Row.tag

def build (owners : List Nat) (cap budget : Nat) (bs : List (Block α)) :=
  if decide (cost bs ≤ budget) &&
    bs.all (fun b => decide (b.first ≤ b.last ∧ b.base < cap ∧ b.last - b.first < cap - b.base)) then
    let rs := expansion bs
    if decide (rs.map Row.code).Nodup && rs.all (fun r => decide (r.tag ∈ owners)) &&
        owners.all (fun t => decide (t ∈ rs.map Row.tag)) then some rs else none
  else none

theorem build_exact (owners : List Nat) (cap budget : Nat)
    (bs : List (Block α)) (rs : List (Row α)) :
    build owners cap budget bs = some rs ↔
      cost bs ≤ budget ∧ Ready cap bs ∧ Fits owners rs ∧ expansion bs = rs := by
  unfold build
  simp only [Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true,Ready,Fits]
  split
  · rename_i pre
    split
    · rename_i post
      constructor
      · intro h
        have he := Option.some.inj h
        subst rs
        exact ⟨pre.1,pre.2,⟨post.1.1,post.1.2,post.2⟩,rfl⟩
      · exact fun h => congrArg some h.2.2.2
    · rename_i invalid
      constructor
      · intro h
        contradiction
      · rintro ⟨_,_,⟨hd,ho,hc⟩,rfl⟩
        exact False.elim (invalid ⟨⟨hd,ho⟩,hc⟩)
  · rename_i invalid
    constructor
    · intro h
      contradiction
    · exact fun h => False.elim (invalid ⟨h.1,h.2.1⟩)

theorem fitting_code {owners : List Nat} {cap budget : Nat}
    {bs : List (Block α)} {rs : List (Row α)} (h : build owners cap budget bs = some rs)
    {r : Row α} (hr : r ∈ rs) : r.code < cap := by
  obtain ⟨_,ready,_,rfl⟩ := (build_exact _ _ _ _ _).mp h
  obtain ⟨b,hb,hm⟩ := List.mem_flatMap.mp hr
  obtain ⟨_,h1,h2⟩ := ready b hb
  obtain ⟨_,hu,hk,_⟩ := (exact_row _ _).mp hm
  omega

theorem unique_key {owners : List Nat} {cap budget : Nat}
    {bs : List (Block α)} {rs : List (Row α)} (h : build owners cap budget bs = some rs)
    {x y : Row α} (hx : x ∈ rs) (hy : y ∈ rs) (same : x.code = y.code) : x = y :=
  Catalogue.injective_on_rows Row.code rs _ _
    ((build_exact _ _ _ _ _).mp h).2.2.1.1 hx hy same

theorem range_controls :
    let b : Block (Option Nat) := ⟨3,4,0,some 0⟩
    build [3,4] 2 2 [b] = some [⟨3,0,some 0⟩,⟨4,1,some 0⟩] ∧
    build [3] 2 2 [b] = none ∧ build [3,4,5] 2 3 [b] = none ∧
    build [3,4] 1 2 [b] = none ∧ build [3,4] 2 1 [b] = none ∧
    build [3,4] 2 4 [b,b] = none ∧ build [3,4] 2 2 [{b with last := 2}] = none := by decide

end Ranges
