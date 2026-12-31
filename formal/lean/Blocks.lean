import Trailers

namespace Blocks
open Decomposition Octets

/- §12.42 OC-P5, UB-P4 and QC-P4. One active block per scoped
   occurrence, after guard evaluation. A pinned stop comes from
   independent evidence. Only a last active block can inherit the
   remaining exact region without an independently known suffix.
   Empty payloads have no artificial element. -/
structure Block where
  occurrence : List Nat
  stop : Option Nat
  members : List Shape
  trailers : List Nat

def layout : List Shape → Shape
  | [] => .absent
  | x :: xs => .pair x (layout xs)

structure Result where
  occurrence : List Nat
  entered : Nat
  returned : Nat
  limit : Nat
  content : Trace
  selected : List Nat
  trailer : Trace
  deriving DecidableEq

def limit (e : Nat) (rest : List Block) (b : Block) : Option Nat :=
  match b.stop,rest with
  | none,[] => some e
  | none,_ :: _ => none
  | some q,_ => if q ≤ e then some q else none

theorem owner (e q : Nat) (rest : List Block) (b : Block) :
    limit e rest b = some q ↔
      q ≤ e ∧ (b.stop = some q ∨ (b.stop = none ∧ rest = [] ∧ q = e)) := by
  unfold limit
  cases h : b.stop with
  | none => cases rest <;> simp [eq_comm] <;> omega
  | some n =>
    cases rest <;> simp <;> split <;> simp_all

def execute (bs : Bytes) (e : Nat) : List Block → Nat → Option (List Result)
  | [],p => if p = e ∧ e ≤ bs.length*8 then some [] else none
  | b :: rest,p => do
    let q ← limit e rest b
    let (x,m) ← parse bs (layout b.members) p q
    let (ws,y) ← Trailers.close bs b.trailers m q
    let ys ← execute bs e rest q
    return ⟨b.occurrence,p,m,q,x,ws,y⟩ :: ys

inductive Path (bs : Bytes) (e : Nat) : List Block → Nat → List Result → Prop
  | done : e ≤ bs.length*8 → Path bs e [] e []
  | next {b : Block} {rest p m q x ws y ys} : q ≤ e →
      (b.stop = some q ∨ (b.stop = none ∧ rest = [] ∧ q = e)) →
      Reads bs (layout b.members) p x m →
      (∃ leftover, b.trailers = ws ++ leftover) → (∀ w ∈ ws, 0 < w) →
      Reads bs (Trailers.fixed ws) m y q →
      Path bs e rest q ys →
      Path bs e (b :: rest) p (⟨b.occurrence,p,m,q,x,ws,y⟩ :: ys)

theorem physical (bs : Bytes) (e : Nat) (blocks : List Block) (p : Nat) (xs : List Result) :
    execute bs e blocks p = some xs ↔ Path bs e blocks p xs := by
  constructor
  · induction blocks generalizing p xs with
    | nil =>
      rw [execute]
      split
      · rename_i endPos
        obtain ⟨rfl,he⟩ := endPos
        intro h
        obtain rfl := Option.some.inj h
        exact .done he
      · intro h; contradiction
    | cons b rest ih =>
      intro h
      rw [execute] at h
      obtain ⟨q,hq,tail⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨⟨x,m⟩,body,afterBody⟩ := Option.bind_eq_some_iff.mp tail
      obtain ⟨⟨ws,y⟩,last,afterClose⟩ := Option.bind_eq_some_iff.mp afterBody
      obtain ⟨ys,k,eq⟩ := Option.bind_eq_some_iff.mp afterClose
      have eq' : (⟨b.occurrence,p,m,q,x,ws,y⟩ : Result) :: ys = xs := Option.some.inj eq
      subst xs
      obtain ⟨bound,own⟩ := (owner _ _ _ _).mp hq
      obtain ⟨pre,pos,tr⟩ := (Trailers.exit_exact _ _ _ _ _ _).mp last
      exact .next bound own (sound _ _ _ _ _ _ body).1 pre pos tr (ih _ _ k)
  · intro ok
    induction ok with
    | done h => simp [execute,h]
    | @next b rest p m q x ws y ys bound own body pre pos last _ ih =>
      have hl := (owner e q rest b).mpr ⟨bound,own⟩
      have le := extent last
      have read := complete body q (by omega)
      have ht := (Trailers.exit_exact _ _ _ _ _ _).mpr ⟨pre,pos,last⟩
      simp [execute,hl,read,ht,ih]

theorem conservation {bs : Bytes} {e p : Nat} {blocks : List Block} {xs : List Result}
    (h : Path bs e blocks p xs) :
    xs.map Result.occurrence = blocks.map Block.occurrence ∧
    p + (xs.map (fun x => x.returned-x.entered + x.selected.sum)).sum = e ∧
    e ≤ bs.length*8 := by
  induction h with
  | done h => exact ⟨rfl,rfl,h⟩
  | next _ _ body _ _ last _ ih =>
    have le := extent body
    have endPos := Trailers.conserved last
    simp only [List.map_cons,List.sum_cons,ih.1]
    exact ⟨rfl,by omega,ih.2.2⟩

theorem once {bs : Bytes} {e p : Nat} {blocks : List Block} {xs : List Result}
    (ids : (blocks.map Block.occurrence).Nodup) (ok : execute bs e blocks p = some xs) :
    (xs.map Result.occurrence).Nodup ∧
      ∀ k, k ∈ xs.map Result.occurrence ↔ k ∈ blocks.map Block.occurrence := by
  rw [(conservation ((physical _ _ _ _ _).mp ok)).1]
  exact ⟨ids,fun _ => Iff.rfl⟩

theorem controls :
    let a : Block := ⟨[1],some 0,[],[8]⟩
    let b : Block := ⟨[2],none,[],[8]⟩
    (execute [3#8] 8 [a,b] 0).map (List.map Result.occurrence) = some [[1],[2]] ∧
    execute [3#8] 8 [{a with stop := none},b] 0 = none ∧
    execute [] 8 [a,b] 0 = none ∧
    (execute [] 0 [a,b] 0).map (List.map Result.occurrence) = some [[1],[2]] := by decide

end Blocks
