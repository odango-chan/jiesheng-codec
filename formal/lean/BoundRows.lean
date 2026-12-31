import Disposition
import Completions

namespace BoundRows
open ObjectRows Located Budget

/- REL-P1 and NI-P28. A known leading tuple can simplify a row's
   component predicate, but cannot drop a source visit. Even a row
   excluded by this prefix must still be visited in the right order.
   The specialized plan is entered only after the entire tuple has
   become available. An absent referencing component is a separate
   branch from a missing reference. -/
variable {X : Type}

def reduce : Key → List Test → Option (List Test)
  | [],cs => some cs
  | _ :: _,[] => none
  | n :: ns,t :: ts => if n &&& t.mask = t.code then reduce ns ts else none

def test (rest : Key) : Option (List Test) → Bool
  | none => false
  | some cs => tuple cs rest

theorem component (saved rest : Key) (ts : List Test) :
    test rest (reduce saved ts) = tuple ts (saved ++ rest) := by
  induction saved generalizing ts with
  | nil => rfl
  | cons n ns ih =>
    cases ts with
    | nil => rfl
    | cons t ts =>
      by_cases eq : n &&& t.mask = t.code
      · simpa [reduce,eq,tuple] using ih ts
      · simp [reduce,eq,tuple,test]

structure Slot (X : Type) where
  entry : Entry X
  residual : Option (List Test)

def specialize (saved : Key) (r : Rule X) : Slot X :=
  ⟨r.entry,reduce saved r.tests⟩

def plan (ctx : Site) (rest : Key) (fb : Option (Entry X)) :
    List (Slot X) → Plan (Entry X) Dispatch.Stop
  | [] => match fb with
    | none => .done (.error .unknown)
    | some e => .done (.ok e)
  | a :: xs =>
    .action ⟨{ctx with row := some a.entry.id},Dispatch.cost a.entry.id⟩ fun _ =>
      if test rest a.residual then .done (.ok a.entry) else plan ctx rest fb xs

theorem visits (ctx : Site) (saved rest : Key) (fb : Option (Entry X)) (rs : List (Rule X)) :
    plan ctx rest fb (rs.map (specialize saved)) = rows ctx (saved ++ rest) fb rs := by
  induction rs with
  | nil => cases fb <;> rfl
  | cons r rs ih =>
    simp only [List.map_cons,plan,rows,specialize,component,ih]

theorem funded (ctx : Site) (saved rest : Key) (fb : Option (Entry X))
    (rs : List (Rule X)) (lim : Vector) (b : Book) :
    run lim b (plan ctx rest fb (rs.map (specialize saved))) =
      run lim b (rows ctx (saved ++ rest) fb rs) := by
  rw [visits]

/- Component membership at an invocation is indexed by its physical
   path. Keep the row's lexical owner separate from that path. -/
abbrev Path := List (Nat × Nat)

structure Instance (X : Type) where
  whereAt : Path
  keys : Path → Option Key
  bodies : Path → Option X

def MemberAt (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (s : Instance X) : Prop :=
  Relation ws rs fb (s.keys s.whereAt) (s.bodies s.whereAt)

def evaluate (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (child : Entry X → X → Bool) (s : Instance X) :=
  match s.bodies s.whereAt with
  | none => true
  | some x =>
    match lookup ws rs fb (s.keys s.whereAt) with
    | .chosen e => match e.edge.action with
      | .value _ => child e x
      | _ => false
    | _ => false

theorem local_check (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (child : Entry X → X → Bool) (s : Instance X)
    (body : ∀ e x, child e x = true ↔ e.accepts x) :
    evaluate ws rs fb child s = true ↔ MemberAt ws rs fb s := by
  unfold MemberAt evaluate
  cases hx : s.bodies s.whereAt with
  | none => exact iff_of_true rfl (by intro z impossible; contradiction)
  | some x =>
    cases hk : s.keys s.whereAt with
    | none => exact iff_of_false (by simp [lookup]) (absent ws rs fb none x).2
    | some k =>
      cases sel : lookup ws rs fb (some k) with
      | chosen e =>
        rw [same_row _ _ _ _ _ _ sel]
        cases act : e.edge.action <;> simp [Payload,act,body]
      | miss | unavailable | malformed =>
        refine iff_of_false (by simp) ?_
        intro rel
        obtain ⟨q,e,key,valid,hit,_⟩ := rel x rfl
        obtain rfl := Option.some.inj key
        have ok := (lookup_exact _ _ _ _ _).mpr ⟨valid,hit⟩
        rw [sel] at ok
        contradiction

theorem isolated (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (child : Entry X → X → Bool) (s t : Instance X)
    (path : s.whereAt = t.whereAt) (key : s.keys s.whereAt = t.keys s.whereAt)
    (value : s.bodies s.whereAt = t.bodies s.whereAt) :
    evaluate ws rs fb child s = evaluate ws rs fb child t := by
  rw [evaluate,evaluate,key,value,path]

theorem supplied (ws : List Nat) (rs : List (Rule X)) (fb : Option (Entry X))
    (ctx : Site) (saved rest : Key) (e : Entry X) (x : X)
    (valid : within ws (saved ++ rest) = true)
    (lim : Vector) (b c : Book)
    (paid : run lim b (plan ctx rest fb (rs.map (specialize saved))) = (c,.done (.ok e))) :
    Relation ws rs fb (some (saved ++ rest)) (some x) ↔ Payload x e := by
  rw [funded,common,row_projection,Funding.result_iff,Dispatch.actual_rows] at paid
  have hit : EffectiveRow rs fb (saved ++ rest) e := by
    have ret := paid.2.2
    simp only [EffectiveRow,← indexed,← missing]
    cases h : first (saved ++ rest) rs with
    | some a =>
      simp [h] at ret
      exact Or.inl (congrArg some ret)
    | none =>
      cases f : fb with
      | none => simp [h,f] at ret
      | some a =>
        simp [h,f] at ret
        exact Or.inr ⟨rfl,congrArg some ret⟩
  exact same_row _ _ _ _ _ _ ((lookup_exact _ _ _ _ _).mpr ⟨valid,hit⟩)

def two (index : Nat) : Instance Nat :=
  ⟨[(7,index)],fun p => if p = [(7,1)] then some [0,1] else some [0,0],fun _ => some 1⟩

def payload (e : Entry Nat) (x : Nat) := decide (x = e.id)

theorem controls :
    let rs := [row 1 0 0,row 2 0 1]
    evaluate [1,1] rs none payload (two 0) = true ∧
    evaluate [1,1] rs none payload (two 1) = false ∧
    evaluate [1,1] rs none payload {two 1 with keys := fun _ => none} = false ∧
    evaluate [1,1] rs none payload {two 1 with keys := fun _ => none, bodies := fun _ => none} = true ∧
    (run (fun _ => 1) initial (plan Disposition.site [1] none
      (rs.map (specialize [0])))).2 =
      .refused {Disposition.site with row := some 2} .steps :=
  ⟨rfl,rfl,rfl,rfl,rfl⟩

end BoundRows
