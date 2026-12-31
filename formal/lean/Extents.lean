import Counted

namespace Extents

/- A3-COMMON-015. Fix the direction and complete valuation W. It carries
   lexical instance identities, guards, selector facts, actual field
   measurements and any external membership evidence shared by factors.
   An atomic family lists independently realizable wire fragments given
   that valuation. Unsupported results are absent. Shared bits occur in
   their single physical owner's fragment. Exactness is relative to those
   families and a complete valuation, never to unrelated marginals. -/
abbrev Bits := List Bool

inductive Shape (W : Type) where
  | atom (members : W → List Bits)
  | pair (a b : Shape W)
  | alt (a b : Shape W)
  | guard (enabled : W → Bool) (body : Shape W)
  | within (cap : Nat) (body : Shape W)

variable {W : Type}

inductive Emits (w : W) : Shape W → Bits → Prop where
  | atom {members : W → List Bits} {x : Bits} : x ∈ members w → Emits w (.atom members) x
  | pair {a b x y} : Emits w a x → Emits w b y → Emits w (.pair a b) (x ++ y)
  | left {a b x} : Emits w a x → Emits w (.alt a b) x
  | right {a b x} : Emits w b x → Emits w (.alt a b) x
  | active {g : W → Bool} {a : Shape W} {x : Bits} : g w = true → Emits w a x → Emits w (.guard g a) x
  | fit {n : Nat} {a : Shape W} {x : Bits} : Emits w a x → x.length ≤ n → Emits w (.within n a) x

def sizes (w : W) : Shape W → List Nat
  | .atom members => (members w).map List.length
  | .pair a b => (sizes w a).flatMap fun p => (sizes w b).map (fun q => p+q)
  | .alt a b => sizes w a ++ sizes w b
  | .guard g a => if g w then sizes w a else []
  | .within cap a => (sizes w a).filter (fun n => decide (n ≤ cap))

theorem covers (w : W) (a : Shape W) (x : Bits) (h : Emits w a x) :
    x.length ∈ sizes w a := by
  induction h with
  | atom h => exact List.mem_map.mpr ⟨_,h,rfl⟩
  | pair _ _ ha hb =>
    rw [sizes,List.length_append]
    exact List.mem_flatMap.mpr ⟨_,ha,List.mem_map.mpr ⟨_,hb,rfl⟩⟩
  | left _ h => exact List.mem_append_left _ h
  | right _ h => exact List.mem_append_right _ h
  | active hg _ h => simpa [sizes,hg] using h
  | fit _ hn h => exact List.mem_filter.mpr ⟨h,decide_eq_true hn⟩

theorem realize (w : W) (a : Shape W) (n : Nat) (h : n ∈ sizes w a) :
    ∃ x, Emits w a x ∧ x.length = n := by
  induction a generalizing n with
  | atom members =>
    rw [sizes] at h
    obtain ⟨x,hm,he⟩ := List.mem_map.mp h
    exact ⟨x,.atom hm,he⟩
  | pair a b ih jh =>
    rw [sizes] at h
    obtain ⟨p,hp,hq⟩ := List.mem_flatMap.mp h
    obtain ⟨q,hm,rfl⟩ := List.mem_map.mp hq
    obtain ⟨x,hx,ex⟩ := ih p hp
    obtain ⟨y,hy,ey⟩ := jh q hm
    exact ⟨x ++ y,.pair hx hy,by rw [List.length_append,ex,ey]⟩
  | alt a b ih jh =>
    rw [sizes] at h
    cases List.mem_append.mp h with
    | inl hm =>
      obtain ⟨x,hx,e⟩ := ih n hm
      exact ⟨x,.left hx,e⟩
    | inr hm =>
      obtain ⟨x,hx,e⟩ := jh n hm
      exact ⟨x,.right hx,e⟩
  | guard g a ih =>
    rw [sizes] at h
    split at h
    · rename_i hg
      obtain ⟨x,hx,e⟩ := ih n h
      exact ⟨x,.active hg hx,e⟩
    · contradiction
  | within cap a ih =>
    rw [sizes] at h
    obtain ⟨hm,hc⟩ := List.mem_filter.mp h
    obtain ⟨x,hx,e⟩ := ih n hm
    exact ⟨x,.fit hx (by rw [e]; exact of_decide_eq_true hc),e⟩

def exactSet (worlds : List W) (a : Shape W) :=
  worlds.flatMap fun w => sizes w a

theorem exact_iff (worlds : List W) (a : Shape W) (n : Nat) :
    n ∈ exactSet worlds a ↔ ∃ w ∈ worlds, ∃ x, Emits w a x ∧ x.length = n := by
  constructor
  · intro h
    obtain ⟨w,hw,hn⟩ := List.mem_flatMap.mp h
    exact ⟨w,hw,realize _ _ _ hn⟩
  · rintro ⟨w,hw,x,hx,rfl⟩
    exact List.mem_flatMap.mpr ⟨w,hw,covers _ _ _ hx⟩

/- Remove the premise under test before computing these bounds.
   An upper approximation can include extra members and gaps. -/
def maximum : List Nat → Nat
  | [] => 0
  | x :: xs => max x (maximum xs)

theorem upper (xs : List Nat) (n : Nat) (h : n ∈ xs) : n ≤ maximum xs := by
  induction xs with
  | nil => contradiction
  | cons x xs ih =>
    cases List.mem_cons.mp h with
    | inl eq => subst n; exact Nat.le_max_left _ _
    | inr hm => exact Nat.le_trans (ih hm) (Nat.le_max_right _ _)

theorem attained (xs : List Nat) (ne : xs ≠ []) : maximum xs ∈ xs := by
  induction xs with
  | nil => contradiction
  | cons x xs ih =>
    by_cases hx : maximum xs ≤ x
    · rw [maximum,Nat.max_eq_left hx]
      simp
    · have hn : xs ≠ [] := by
        rintro rfl
        exact hx (Nat.zero_le _)
      rw [maximum,Nat.max_eq_right (by omega)]
      exact List.mem_cons_of_mem _ (ih hn)

theorem witnessed_maximum (worlds : List W) (a : Shape W) (ne : exactSet worlds a ≠ []) :
    ∃ w ∈ worlds, ∃ x, Emits w a x ∧ x.length = maximum (exactSet worlds a) ∧
      ∀ v ∈ worlds, ∀ (y : Bits), Emits v a y → y.length ≤ x.length := by
  obtain ⟨w,hw,x,hx,e⟩ := (exact_iff worlds a _).mp (attained _ ne)
  refine ⟨w,hw,x,hx,e,?_⟩
  intro v hv y hy
  rw [e]
  exact upper _ _ ((exact_iff worlds a _).mpr ⟨v,hv,y,hy,rfl⟩)

def product : List (Shape W) → Shape W
  | [] => .atom (fun _ => [[]])
  | a :: rest => .pair a (product rest)

theorem reconstruct (w : W) (items : List (Shape W)) (wire : Bits)
    (ok : Emits w (product items) wire) :
    ∃ parts : List Bits, parts.length = items.length ∧ parts.flatten = wire ∧
      ∀ (i : Nat) a, items[i]? = some a → ∃ x, parts[i]? = some x ∧ Emits w a x := by
  induction items generalizing wire with
  | nil =>
    rw [product] at ok
    cases ok with
    | atom hm =>
      simp at hm
      subst wire
      exact ⟨[],rfl,rfl,by simp⟩
  | cons a rest ih =>
    rw [product] at ok
    cases ok with
    | @pair _ _ x y hx hy =>
      obtain ⟨parts,count,joined,each⟩ := ih y hy
      refine ⟨x :: parts,by simp [count],by simp [joined],?_⟩
      intro i b he
      cases i with
      | zero =>
        simp at he
        subst b
        exact ⟨x,rfl,hx⟩
      | succ i => exact each i b he

theorem joint_controls :
    let p : Shape Bool := .atom (fun _ => [[true,false]])
    let x := Shape.guard id p
    let y := Shape.guard Bool.not p
    let worlds := [true,false]
    exactSet worlds x = [2] ∧ exactSet worlds y = [2] ∧
    exactSet worlds (.pair x y) = [] ∧
    exactSet worlds (.alt x (.pair y y)) = [2,4] ∧
    exactSet worlds (.within 3 (.alt x (.pair y y))) = [2] := by decide

end Extents
