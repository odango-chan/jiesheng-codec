import Aggregate
import ExitTests
import Downward

namespace MatchReach
open Verdict Located Downward

/- §4.3.2. A present value carries its original descent path.
   Each path component occupies two coordinates. Zero in the second
   coordinate denotes a singular edge. The indexed ledger is already
   staged by the body. Filtering never renumbers an occurrence. -/
variable {V : Type}

def encode : Downward.Path → List Nat
  | [] => []
  | (f,none) :: ps => f :: 0 :: encode ps
  | (f,some i) :: ps => f :: (i+1) :: encode ps

theorem unique (p q : Downward.Path) (eq : encode p = encode q) : p = q := by
  induction p generalizing q with
  | nil =>
    cases q with
    | nil => rfl
    | cons a => obtain ⟨_,i⟩ := a; cases i <;> contradiction
  | cons a ps ih =>
    obtain ⟨f,i⟩ := a
    cases q with
    | nil => cases i <;> contradiction
    | cons a qs =>
      obtain ⟨g,j⟩ := a
      have aux := ih qs
      cases i <;> cases j <;> simp [encode] at eq ⊢ <;> grind

def location (site : Site) (p : Downward.Path) : Site :=
  {site with path := site.path ++ encode p}

def inspect (s : Site) (path : Downward.Path) (f : Nat) :
    Nat → List (Occurrences.Item V) → Check (List (Downward.Path × V))
  | _,[] => .stop (.ok [])
  | i,x :: xs =>
    let p := path ++ [(f,some i)]
    .ask (Aggregate.tag (location s p) 8) fun _ =>
      match Projection.keepAt f (i,x) with
      | none => inspect s path f (i+1) xs
      | some (_,v) => seq (inspect s path f (i+1) xs) fun ys => .stop (.ok ((p,v) :: ys))

theorem ledger (s : Site) (path : Downward.Path) (f i : Nat) (xs : List (Occurrences.Item V)) :
    result (inspect s path f i xs) = .ok ((Projection.project f i xs).map fun z =>
      (path ++ [(f,some z.1)],z.2)) ∧
    (sites (inspect s path f i xs)).length = xs.length := by
  induction xs generalizing i with
  | nil => exact ⟨rfl,rfl⟩
  | cons x xs ih =>
    obtain ⟨h,k⟩ := ih (i+1)
    unfold Projection.project at h ⊢
    by_cases same : x.field = some f
    · cases hx : x.action <;>
        simp [inspect,result,sites,(sequence _ _).1,(sequence _ _).2,
          Occurrences.indexed,Projection.keepAt,same,hx,h,k,Except.bind]
    · simp [inspect,result,sites,Occurrences.indexed,Projection.keepAt,same,h,k]

def read (s : Site) (p : Downward.Path) (e : Edge) (slot : Slot V) :
    Check (List (Downward.Path × V)) :=
  let q := p ++ [(e.field,none)]
  match slot with
  | .many xs =>
    if e.repeated then inspect s p e.field 0 xs else .stop (.error (.missing (location s q)))
  | x =>
    match select p e x with
    | none => .stop (.error (.missing (location s q)))
    | some xs => .stop (.ok xs)

theorem lookup (s : Site) (p : Downward.Path) (e : Edge) (slot : Slot V) :
    (result (read s p e slot)).toOption = select p e slot := by
  cases slot with
  | many xs =>
    cases h : e.repeated <;>
      simp [read,h,select,(ledger s p e.field 0 xs).1,result,Except.toOption]
  | unavailable => rfl
  | absent => cases h : e.absentEmpty <;> simp [read,select,h,result,Except.toOption]
  | single v => cases h : e.repeated <;> simp [read,select,h,result,Except.toOption]

abbrev Point (V : Type) := Downward.Path × V

def join (f : Point V → Check (List (Point V))) : List (Point V) → Check (List (Point V))
  | [] => .stop (.ok [])
  | x :: xs => seq (f x) fun first =>
    seq (join f xs) fun rest => .stop (.ok (first ++ rest))

theorem joined (f : Point V → Check (List (Point V)))
    (g : Point V → Option (List (Point V))) (ok : ∀ x, (result (f x)).toOption = g x)
    (xs : List (Point V)) :
    (result (join f xs)).toOption = gather g xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    simp only [join,(sequence _ _).1,gather,← ok,← ih]
    cases result (f x) <;> cases result (join f xs) <;> rfl

def project (s : Site) (slots : V → Nat → Slot V) :
    List Edge → Point V → Check (List (Point V))
  | [],x => .stop (.ok [x])
  | e :: es,x =>
    .ask (Aggregate.tag (location s (x.1 ++ [(e.field,none)])) 7) fun _ =>
      seq (read s x.1 e (slots x.2 e.field)) (join (project s slots es))

theorem extraction (s : Site) (slots : V → Nat → Slot V) (edges : List Edge) (x : Point V) :
    (result (project s slots edges x)).toOption = walk slots edges x := by
  induction edges generalizing x with
  | nil => rfl
  | cons e es ih =>
    rw [project,result,(sequence _ _).1,walk,← lookup s]
    cases result (read s x.1 e (slots x.2 e.field)) with
    | error => rfl
    | ok ys => exact joined _ _ ih ys

end MatchReach
