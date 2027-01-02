import Dispatch
import Comparisons
import Metered
import Spend

namespace Located
open Budget Funding Prefixes

/- §§5.5, 6.1, 7. The natural in a primitive cost record is
   a local projection. A public refusal comes from this annotated
   schedule, before touching the continuation. -/
structure Site where
  stage : Nat
  operation : Nat
  owner : Nat
  source : List Nat
  path : List Nat
  phase : Nat
  row : Option Nat
  test : Option Nat
  pos : Option Nat
  deriving DecidableEq

structure Tick where
  whereAt : Site
  cost : Event

inductive Plan (V D : Type) where
  | done (r : Except D V)
  | action (t : Tick) (k : Unit → Plan V D)

variable {V D : Type}

inductive Exit (V D : Type) where
  | done (r : Except D V)
  | refused (i : Site) (d : Dim)

def run (lim : Vector) : Book → Plan V D → Book × Exit V D
  | b,.done r => (b,.done r)
  | b,.action e k =>
    match scan lim (release b e.cost) e.cost.demand order with
    | some d => (release b e.cost,.refused e.whereAt d)
    | none => run lim (next b e.cost) (k ())

def trace : Plan V D → List Tick × Except D V
  | .done r => ([],r)
  | .action e k => let rest := trace (k ()); (e :: rest.1,rest.2)

def erase : Plan V D → Program V D
  | .done (.ok v) => .accept v
  | .done (.error d) => .reject d
  | .action e k => .pay e.cost (fun _ => erase (k ()))

theorem projection (a : Plan V D) :
    reference (erase a) = ((trace a).1.map Tick.cost,(trace a).2) := by
  induction a with
  | done r => cases r <;> rfl
  | action e k ih => simp only [erase,reference,trace,ih,List.map_cons]

theorem common (lim : Vector) (b t : Book) (a : Plan V D) (r : Except D V) :
    run lim b a = (t,.done r) ↔ actual lim b (erase a) = (t,.result r) := by
  induction a generalizing b with
  | done v => cases v <;> simp [run,erase,actual]
  | action e k ih =>
    rw [run,erase,actual]
    cases scan lim (release b e.cost) e.cost.demand order with
    | some => simp
    | none => exact ih () _

theorem full (lim : Vector) (b t : Book) (a : Plan V D) (r : Except D V) :
    run lim b a = (t,.done r) ↔
      (∀ d, required b ((trace a).1.map Tick.cost) d ≤ lim d) ∧
      finish b ((trace a).1.map Tick.cost) = t ∧ (trace a).2 = r := by
  rw [common,result_iff,projection]

def Cut (lim : Vector) (b t : Book) (i : Site) (d : Dim) (xs : List Tick) :=
  ∃ pre e post, xs = pre ++ e :: post ∧
    (∀ k, required b (pre.map Tick.cost) k ≤ lim k) ∧
    t = release (finish b (pre.map Tick.cost)) e.cost ∧
    e.whereAt = i ∧ scan lim t e.cost.demand order = some d

theorem denied (lim : Vector) (b t : Book) (a : Plan V D) (i : Site) (d : Dim) :
    run lim b a = (t,.refused i d) ↔ Cut lim b t i d (trace a).1 := by
  induction a generalizing b with
  | done r => simp [run,Cut,trace]
  | action e k ih =>
    rw [run,trace]
    constructor
    · cases h : scan lim (release b e.cost) e.cost.demand order with
      | some dim =>
        intro fail
        obtain ⟨rfl,he⟩ := Prod.mk.inj fail
        obtain ⟨rfl,rfl⟩ := Exit.refused.inj he
        exact ⟨[],e,(trace (k ())).1,rfl,fun _ => Nat.zero_le _,rfl,rfl,h⟩
      | none =>
        intro fail
        obtain ⟨xs,f,ys,eq,fit,last,loc,no⟩ := (ih () _).mp fail
        exact ⟨e :: xs,f,ys,by simp [eq],fun j => Nat.max_le.mpr
          ⟨(grant _ _ _).mp h j,fit j⟩,last,loc,no⟩
    · rintro ⟨xs,f,ys,eq,fit,last,loc,no⟩
      cases xs with
      | nil =>
        obtain ⟨rfl,_⟩ := List.cons.inj eq
        change t = release b _ at last
        subst t
        subst i
        rw [no]
      | cons g gs =>
        obtain ⟨rfl,rest⟩ := List.cons.inj eq
        have go := (grant lim (release b e.cost) e.cost.demand).mpr
          (fun j => (Nat.max_le.mp (fit j)).1)
        rw [go]
        exact (ih () _).mpr ⟨gs,f,ys,rest,fun j => (Nat.max_le.mp (fit j)).2,last,loc,no⟩

theorem prior_usage (lim : Vector) (b t : Book) (a : Plan V D) (i : Site) (d : Dim)
    (fail : run lim b a = (t,.refused i d)) :
    ∃ xs e ys, (trace a).1 = xs ++ e :: ys ∧
      e.whereAt = i ∧ Metered.usage t = Metered.usage (finish b (xs.map Tick.cost)) ∧
      (∀ k, required b (xs.map Tick.cost) k ≤ lim k) ∧
      scan lim t e.cost.demand order = some d := by
  obtain ⟨xs,e,ys,eq,fit,rfl,loc,no⟩ := (denied _ _ _ _ _ _).mp fail
  refine ⟨xs,e,ys,eq,loc,?_,fit,no⟩
  funext j
  cases m : peak j <;> simp [Metered.usage,release,m]

/- Fix the context once per active owner. Dispatch stores the
   source row. A comparison preserves both its ordinal in the
   scheduled comparison list and the physical return address. -/
def rows (ctx : Site) (k : ObjectRows.Key) (fb : Option (ObjectRows.Entry V)) :
    List (ObjectRows.Rule V) → Plan (ObjectRows.Entry V) Dispatch.Stop
  | [] => match fb with
    | none => .done (.error .unknown)
    | some e => .done (.ok e)
  | r :: rs => .action ⟨{ctx with row := some r.entry.id},Dispatch.cost r.entry.id⟩ fun _ =>
    if ObjectRows.tuple r.tests k then .done (.ok r.entry) else rows ctx k fb rs

theorem row_projection (ctx : Site) (k : ObjectRows.Key) (fb : Option (ObjectRows.Entry V))
    (rs : List (ObjectRows.Rule V)) :
    erase (rows ctx k fb rs) = Dispatch.search k fb rs := by
  induction rs with
  | nil => cases fb <;> rfl
  | cons r rs ih => cases h : ObjectRows.tuple r.tests k <;> simp [rows,Dispatch.search,h,erase,ih]

def checks (ctx : Site) (u : Comparisons.Exit V) : Nat → List Assertions.Span →
    Plan (Comparisons.Exit V) (Comparisons.Fault D)
  | _,[] => .done (.ok u)
  | n,x :: xs =>
    .action ⟨{ctx with test := some n,pos := some u.pos},Comparisons.charge u.pos⟩ fun _ =>
      if Assertions.verify x then checks ctx u (n+1) xs else .done (.error (.length x.site))

theorem check_projection (ctx : Site) (u : Comparisons.Exit V) (n : Nat)
    (xs : List Assertions.Span) :
    erase (checks (D := D) ctx u n xs) = Comparisons.compareAll u xs := by
  induction xs generalizing n with
  | nil => rfl
  | cons x xs ih =>
    cases h : Assertions.verify x <;> simp [checks,Comparisons.compareAll,h,erase,ih]

theorem separate_tests (ctx : Site) (u : Comparisons.Exit V) (n : Nat)
    (x : Assertions.Span) (xs : List Assertions.Span) :
    run zero initial (checks (D := D) ctx u n (x :: xs)) ≠
      run zero initial (checks (D := D) ctx u (n+1) (x :: xs)) := by
  have no : scan zero (release initial (Comparisons.charge u.pos))
      (Comparisons.charge u.pos).demand order = some .steps := by rfl
  simp [checks,run,no]

end Located
