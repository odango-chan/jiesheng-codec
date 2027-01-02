import KeySpace
import Located

namespace Supply
open Located Budget ObjectRows

/- A-F1. A request distinguishes an owned, derivable component
   from a required supplied component, including explicit zero.
   Evidence expressions have their own ordered debits. A retained
   EMPTY key must be complete. The payload is inaccessible here. -/
inductive Source where
  | derive
  | require (site : Site) (value : Option Nat) (charge : Demand)

structure Column where
  width : Nat
  source : Source

inductive Shape where
  | value (arm : Inverse.Arm)
  | empty (id : Nat)
  | malformed

def widths (cs : List Column) := cs.map Column.width

def provide : Source → Option Nat
  | .derive => none
  | .require _ x _ => x

def retained (cs : List Column) := cs.mapM (fun c => provide c.source)

def agrees : List Column → Key → Bool
  | [],[] => true
  | c :: cs,k :: ks =>
    (match c.source with
      | .derive => true
      | .require _ x _ => decide (x = some k)) && agrees cs ks
  | _,_ => false

def Ready (c : Column) :=
  match c.source with
  | .derive => True
  | .require _ x _ => ∃ n, x = some n ∧ n < 2^c.width

def costs (c : Column) : List Tick :=
  match c.source with
  | .derive => []
  | .require i _ a => [⟨i,⟨i.pos.getD 0,zero,zero,a⟩⟩]

abbrev Request := Inverse.Request Key
abbrev Program (V : Type) := Plan V Dispatch.Stop

def shape (cs : List Column) : Shape → Program Request
  | .malformed => .done (.error .outOfDomain)
  | .value a => .done (.ok (.data a))
  | .empty i =>
    match retained cs with
    | none => .done (.error .unavailable)
    | some k => .done (.ok (.unit i k))

variable {V : Type}
def gather (last : Unit → Program V) : List Column → Program V
  | [] => last ()
  | c :: cs =>
    match c.source with
    | .derive => gather last cs
    | .require i value fee =>
      .action ⟨i,⟨i.pos.getD 0,zero,zero,fee⟩⟩ fun _ =>
        match value with
        | none => .done (.error .unavailable)
        | some n => if n < 2^c.width then gather last cs else .done (.error .outOfDomain)

def prepare (cs : List Column) : Shape → Program Request
  | .malformed => .done (.error .outOfDomain)
  | .value a => gather (fun _ => shape cs (.value a)) cs
  | .empty i => gather (fun _ => shape cs (.empty i)) cs

theorem gathered (last : Unit → Program V) (cs : List Column) (v : V) (xs : List Tick) :
    trace (gather last cs) = (xs,.ok v) ↔
      (∀ c ∈ cs, Ready c) ∧ ∃ ys, trace (last ()) = (ys,.ok v) ∧
        xs = cs.flatMap costs ++ ys := by
  induction cs generalizing xs with
  | nil => simp [gather]
  | cons c cs ih =>
    obtain ⟨w,src⟩ := c
    cases src with
    | derive => simp [gather,costs,Ready,ih]
    | require i value fee =>
      cases value with
      | none => simp [gather,Ready,trace]
      | some n =>
        by_cases h : n < 2^w
        · cases xs with
          | nil => simp [gather,trace,costs,h]
          | cons e xs =>
            let event : Tick := ⟨i,⟨i.pos.getD 0,zero,zero,fee⟩⟩
            let row : Column := ⟨w,.require i (some n) fee⟩
            have hd : Ready row := by
              change ∃ j, some n = some j ∧ j < 2^w
              exact ⟨n,rfl,h⟩
            simp only [gather,trace,if_pos h]
            constructor
            · intro yes
              obtain ⟨front,out⟩ := Prod.mk.inj yes
              obtain ⟨he,eq⟩ := List.cons.inj front
              obtain ⟨ok,ys,lastOk,join⟩ := (ih xs).mp (Prod.ext eq out)
              refine ⟨List.forall_mem_cons.mpr ⟨hd,ok⟩,ys,lastOk,?_⟩
              rw [List.flatMap_cons,List.append_assoc]
              change e :: xs = event :: (cs.flatMap costs ++ ys)
              rw [← he,join]
            · rintro ⟨ready,ys,lastOk,join⟩
              rw [List.flatMap_cons,List.append_assoc] at join
              change e :: xs = event :: (cs.flatMap costs ++ ys) at join
              obtain ⟨he,eq⟩ := List.cons.inj join
              have got := (ih xs).mpr ⟨(List.forall_mem_cons.mp ready).2,ys,lastOk,eq⟩
              rw [got,he]
        · simp [gather,h,trace,Ready]

def Requested (cs : List Column) (x : Shape) (r : Request) :=
  match x with
  | .malformed => False
  | .value a => r = Inverse.Request.data a
  | .empty i => ∃ k, retained cs = some k ∧ r = Inverse.Request.unit i k

theorem exact_request (cs : List Column) (x : Shape) (r : Request) (xs : List Tick) :
    trace (prepare cs x) = (xs,.ok r) ↔
      (∀ c ∈ cs, Ready c) ∧ Requested cs x r ∧ xs = cs.flatMap costs := by
  cases x with
  | malformed => simp [prepare,Requested,trace]
  | value a => rw [prepare,gathered]; simp [Requested,shape,trace,eq_comm,and_assoc]
  | empty i =>
    rw [prepare,gathered]
    cases h : retained cs <;> simp [Requested,shape,h,trace,eq_comm,and_assoc]

theorem absent (cs : List Column) (i : Site) (a : Demand) (w : Nat) (v : Unit → Program V)
    (lim : Vector) (b : Book) (go : scan lim b a order = none) :
    run lim b (gather v (⟨w,.require i none a⟩ :: cs)) =
      (commit b a,.done (.error .unavailable)) := by
  have eq : Prefixes.release b ⟨i.pos.getD 0,zero,zero,a⟩ = b :=
    Spend.unchanged _ _ (fun _ => ⟨rfl,rfl⟩)
  simp only [gather,run,eq,go,Prefixes.next]

theorem overflow (cs : List Column) (i : Site) (a : Demand) (w n : Nat) (v : Unit → Program V)
    (lim : Vector) (b : Book) (go : scan lim b a order = none) (bad : 2^w ≤ n) :
    run lim b (gather v (⟨w,.require i (some n) a⟩ :: cs)) =
      (commit b a,.done (.error .outOfDomain)) := by
  have eq : Prefixes.release b ⟨i.pos.getD 0,zero,zero,a⟩ = b :=
    Spend.unchanged _ _ (fun _ => ⟨rfl,rfl⟩)
  simp only [gather,run,eq,go,Prefixes.next,if_neg (Nat.not_lt.mpr bad)]

end Supply
