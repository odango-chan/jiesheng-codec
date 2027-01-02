import Sequences

namespace Budget

/- §§7.1–3. For peak dimensions current tracks live units. For all
   others it tracks cumulative usage. A caller supplies the full demand
   before effects, after identifying newly covered physical octets. -/
inductive Dim where
  | descriptor | input | output | depth | instances | steps | allocation | live
  deriving DecidableEq

def order : List Dim :=
  [.descriptor,.input,.output,.depth,.instances,.steps,.allocation,.live]

theorem complete (d : Dim) : d ∈ order := by cases d <;> decide

def peak : Dim → Bool
  | .depth | .live => true
  | _ => false

abbrev Vector := Dim → Nat
structure Book where
  current : Vector
  high : Vector
  held : Vector

structure Demand where
  debit : Vector
  reserve : Vector

def need (s : Book) (a : Demand) (d : Dim) : Nat :=
  let total := s.current d + s.held d + a.debit d + a.reserve d
  if peak d then max (s.high d) total else total

def fits (limit : Vector) (s : Book) (a : Demand) (d : Dim) : Bool :=
  decide ((peak d = true → s.high d ≤ limit d) ∧
    s.current d ≤ limit d ∧ s.held d ≤ limit d - s.current d ∧
    a.debit d ≤ limit d - s.current d - s.held d ∧
    a.reserve d ≤ limit d - s.current d - s.held d - a.debit d)

theorem fits_exact (limit : Vector) (s : Book) (a : Demand) (d : Dim) :
    fits limit s a d = true ↔ need s a d ≤ limit d := by
  unfold fits need
  cases h : peak d <;> simp <;> omega

def scan (limit : Vector) (s : Book) (a : Demand) : List Dim → Option Dim
  | [] => none
  | d :: ds => if fits limit s a d then scan limit s a ds else some d

theorem scan_ok (lim : Vector) (s : Book) (a : Demand) (ds : List Dim) :
    scan lim s a ds = none ↔ ∀ d ∈ ds, need s a d ≤ lim d := by
  induction ds with
  | nil => simp [scan]
  | cons d ds ih =>
    rw [scan, List.forall_mem_cons]
    by_cases h : need s a d ≤ lim d <;> simp [fits_exact,h,ih]

theorem grant (lim : Vector) (s : Book) (a : Demand) :
    scan lim s a order = none ↔ ∀ d, need s a d ≤ lim d := by
  rw [scan_ok]
  exact ⟨fun h d => h d (complete d), fun h d _ => h d⟩

theorem first_denied (lim : Vector) (s : Book) (a : Demand) (ds : List Dim) (d : Dim)
    (h : scan lim s a ds = some d) :
    ∃ front back, ds = front ++ d :: back ∧
      (∀ k ∈ front, need s a k ≤ lim k) ∧ lim d < need s a d := by
  induction ds with
  | nil => contradiction
  | cons i ds ih =>
    rw [scan] at h
    split at h
    · rename_i yes
      obtain ⟨before,after,rfl,ok,bad⟩ := ih h
      exact ⟨i :: before,after,rfl,List.forall_mem_cons.mpr
        ⟨(fits_exact _ _ _ _).mp yes,ok⟩,bad⟩
    · rename_i no
      obtain rfl := Option.some.inj h
      exact ⟨[],ds,rfl,by simp,Nat.lt_of_not_ge (mt (fits_exact _ _ _ _).mpr no)⟩

def commit (s : Book) (a : Demand) : Book where
  current d := s.current d + a.debit d
  high d := if peak d then max (s.high d) (s.current d + a.debit d) else s.high d
  held d := s.held d + a.reserve d

def charge (lim : Vector) (s : Book) (a : Demand) : Book × Option Dim :=
  match scan lim s a order with
  | none => (commit s a, none)
  | some d => (s, some d)

theorem atomic_denial {lim : Vector} {s : Book} {a : Demand} {d : Dim}
    (h : (charge lim s a).2 = some d) :
    (charge lim s a).1 = s ∧ ∃ front back, order = front ++ d :: back ∧
      (∀ k ∈ front, need s a k ≤ lim k) ∧ lim d < need s a d := by
  cases e : scan lim s a order with
  | none => simp [charge,e] at h
  | some k =>
    have eq : k = d := by simpa [charge,e] using h
    subst k
    exact ⟨by simp [charge,e],first_denied _ _ _ _ _ e⟩

theorem within {lim : Vector} {s : Book} {a : Demand}
    (h : scan lim s a order = none) (d : Dim) :
    (commit s a).current d + (commit s a).held d ≤ lim d ∧
    (peak d = true → (commit s a).high d ≤ lim d) := by
  have ok := (grant _ _ _).mp h d
  unfold need at ok
  simp only [commit]
  cases e : peak d <;> simp [e] at ok ⊢ <;> omega

def zero : Vector := fun _ => 0

def initial : Book := ⟨zero,zero,zero⟩

theorem simultaneous :
    let req : Demand := ⟨fun _ => 1, zero⟩
    scan zero initial req order = some .descriptor ∧
    scan (fun _ => 1) initial req order = none ∧
    (charge zero initial req).1.current .steps = 0 := by decide

end Budget
