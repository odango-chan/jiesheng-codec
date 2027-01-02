import PairRules
import Projection
import PaidEmission

namespace OrderKeys
open Occurrences Located Verdict

/- RV-04. The identified C6 list has already completed in a C2
   frame. Index its physical ledger before choosing the projection.
   For output recompute all starts from the new measured words.
   Keys are the selected physical keys, including skipped headers.
   A missing key in the required view is unavailable. -/
variable {V : Type}

def atItem (owner : Site) (i p : Nat) :=
  {owner with path := owner.path ++ [i],pos := some p}

def retained (physical : Bool) (x : Item V) : Bool :=
  match x.action with
  | .keep _ => true
  | .skip _ _ => physical

def point (r : Site) (x : Nat × Item V) :=
  x.2.key.map fun k => (atItem r x.1 x.2.start,k)

def read (r : Site) (physical : Bool) : Nat → List (Item V) → Option (List (Site × Nat))
  | _,[] => some []
  | i,x :: xs =>
    if retained physical x then do
      let key ← x.key
      let rest ← read r physical (i+1) xs
      return (atItem r i x.start,key) :: rest
    else read r physical (i+1) xs

theorem ordered (r : Site) (physical : Bool) (i : Nat) (xs : List (Item V)) :
    read r physical i xs =
      ((indexed i xs).filter (fun x => retained physical x.2)).mapM (point r) := by
  induction xs generalizing i with
  | nil => rfl
  | cons x xs ih =>
    cases keep : retained physical x with
    | false => simp [indexed,read,keep,ih]
    | true =>
      cases key : x.key <;>
        simp [indexed,read,keep,point,key,ih,List.mapM_cons]

abbrev Write := Projection.Write Emission.Plan

def lengthOf (x : Write) := (Emission.widths x.value).sum

def positions : Nat → List Write → List (Item Emission.Plan)
  | _,[] => []
  | p,x :: xs =>
    ⟨some x.field,x.key,p,p+lengthOf x,.keep x.value⟩ :: positions (p+lengthOf x) xs

def output : List Write → Emission.Plan
  | [] => .empty
  | x :: xs => .seq x.value (output xs)

theorem placed (p n : Nat) (xs : List Write) (x : Write) (nth : xs[n]? = some x) :
    let q := p + ((xs.take n).map lengthOf).sum
    (positions p xs)[n]? = some ⟨some x.field,x.key,q,q+lengthOf x,.keep x.value⟩ := by
  induction xs generalizing p n with
  | nil => simp at nth
  | cons y ys ih =>
    cases n with
    | zero =>
      obtain rfl := Option.some.inj nth
      rfl
    | succ n =>
      have recEq := ih (p+lengthOf y) n nth
      simpa [positions,Nat.add_assoc] using recEq

theorem written (r : Site) (cap : Nat) (xs : List Write)
    (s t : PaidEmission.Output) (ts : List Tick)
    (ok : PaidEmission.Written r cap (output xs) s t ts) :
    t.pos = s.pos + (xs.map lengthOf).sum ∧
    ∀ (n : Nat) (x : Write), xs[n]? = some x →
      ∃ (a b : PaidEmission.Output) (ys : List Tick), (positions s.pos xs)[n]? =
        some ⟨some x.field,x.key,a.pos,b.pos,.keep x.value⟩ ∧
        PaidEmission.Written r cap x.value a b ys := by
  induction xs generalizing s ts with
  | nil =>
    obtain ⟨_,_,rfl,_⟩ := ok
    exact ⟨rfl,by simp⟩
  | cons x xs ih =>
    obtain ⟨u,ys,zs,front,back,_⟩ := ok
    have pos : u.pos = s.pos + lengthOf x :=
      (Emission.measured (PaidEmission.content _ _ _ _ _ _ front)).2.1
    obtain ⟨last,each⟩ := ih u zs back
    refine ⟨?_,?_⟩
    · rw [last,pos,List.map_cons,List.sum_cons,Nat.add_assoc]
    intro n y nth
    cases n with
    | zero =>
      obtain rfl := Option.some.inj nth
      exact ⟨s,u,ys,by rw [pos]; rfl,front⟩
    | succ n =>
      obtain ⟨a,b,us,place,inside⟩ := each n y nth
      exact ⟨a,b,us,by rw [positions,← pos]; exact place,inside⟩

inductive Stage (V : Type) where
  | incoming (history : List (Item V))
  | sending (start : Nat) (proposed : List Write)

def select (r : Site) : Stage V → ExitInputs.Projection → Option (List (Site × Nat))
  | .incoming xs,.framed => read r true 0 xs
  | .incoming xs,.effective => read r false 0 xs
  | .sending p xs,.emitted => read r true 0 (positions p xs)
  | _,_ => none

def facts (r : Site) (id : Nat) (s : Stage V) : PairRules.Facts :=
  ⟨fun view i => if i = id then select r s view else none,fun _ => (r,none)⟩

def runRule (r : Site) (id : Nat) (s : Stage V) (mode : ExitInputs.KindOf)
    (a b : Nat) (view : ExitInputs.Projection) :=
  PairRules.bind (facts r id s) (fun i _ => .stop (.error (.missing i))) r
    (.ordered mode id a b view)

theorem cuts (r : Site) (id : Nat) (s : Stage V) (mode : ExitInputs.KindOf)
    (a b : Nat) (view : ExitInputs.Projection) :
    result (runRule r id s mode a b view) = .ok () ↔
      ∃ xs, select r s view = some xs ∧
        Pairs.AllCuts (mode == .adjacent) a b false (xs.map Prod.snd) := by
  cases h : select r s view with
  | none => simp [runRule,PairRules.bind,facts,h,result]
  | some xs =>
    have known : (facts r id s).key view id = some xs := by simp [facts,h]
    rw [runRule,(PairRules.projection _ _ _ _ _ _ _ _ _ known).1]
    simp

def keep (k p : Nat) : Item Unit := ⟨some 7,some k,p,p+8,.keep ()⟩
def dropKey (k p : Nat) : Item Unit := ⟨some 7,some k,p,p+8,.skip 5 2⟩

theorem controls :
    let r := PairRules.source 3
    let aob := Stage.incoming [keep 1 0,dropKey 4 8,keep 2 16]
    let ab := Stage.incoming [keep 1 0,dropKey 2 8]
    let check := fun s view => result (runRule (V := Unit) r 7 s .followed 1 2 view)
    check aob .framed = .error (.violation r (atItem r 0 0) none) ∧
    check aob .effective = .ok () ∧
    check ab .framed = .ok () ∧
    check ab .effective = .error (.violation r (atItem r 0 0) none) ∧
    check (.incoming [keep 2 0]) .framed = .ok () ∧
    check aob .emitted = .error (.missing r) ∧
    check (.sending 24 [⟨7,some 1,.empty⟩]) .emitted =
      .error (.violation r (atItem r 0 24) none) :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

end OrderKeys
