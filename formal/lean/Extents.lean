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

def repeated (n : Nat) (a : Shape W) : Shape W := product (List.replicate n a)

theorem repeated_emits (w : W) (n : Nat) (a : Shape W) (parts : List Bits)
    (length : parts.length = n) (each : ∀ x ∈ parts, Emits w a x) :
    Emits w (repeated n a) parts.flatten := by
  induction parts generalizing n with
  | nil =>
      cases n with
      | zero =>
          simpa [repeated,product] using
            (Emits.atom (w := w) (members := fun _ => [[]]) (x := []) (by simp))
      | succ n => simp at length
  | cons x xs ih =>
      cases n with
      | zero => simp at length
      | succ n =>
          have hlen : xs.length = n := by simpa using length
          have hx : Emits w a x := each x (by simp)
          have hxs : ∀ y ∈ xs, Emits w a y := fun y hy => each y (by simp [hy])
          simpa [repeated,product,List.replicate_succ] using
            (Emits.pair hx (ih n hlen hxs))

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

theorem repeated_reconstruct (w : W) (n : Nat) (a : Shape W) (wire : Bits)
    (ok : Emits w (repeated n a) wire) :
    ∃ parts : List Bits, parts.length = n ∧ parts.flatten = wire ∧
      ∀ x ∈ parts, Emits w a x := by
  obtain ⟨parts,length,flat,each⟩ :=
    reconstruct w (List.replicate n a) wire (by simpa [repeated] using ok)
  refine ⟨parts,by simpa using length,flat,?_⟩
  intro x hx
  obtain ⟨i,hi,rfl⟩ := List.mem_iff_getElem.mp hx
  have hin : i < n := by
    have hlen : parts.length = n := by simpa using length
    omega
  have hia : (List.replicate (n := n) (a := a))[i]? = some a := by
    simp [hin]
  obtain ⟨y,hy,hya⟩ := each i a hia
  rw [List.getElem?_eq_getElem hi] at hy
  have hity : parts[i] = y := Option.some.inj hy
  rw [hity]
  exact hya

theorem joint_controls :
    let p : Shape Bool := .atom (fun _ => [[true,false]])
    let x := Shape.guard id p
    let y := Shape.guard Bool.not p
    let worlds := [true,false]
    exactSet worlds x = [2] ∧ exactSet worlds y = [2] ∧
    exactSet worlds (.pair x y) = [] ∧
    exactSet worlds (.alt x (.pair y y)) = [2,4] ∧
    exactSet worlds (.within 3 (.alt x (.pair y y))) = [2] := by decide

/- JS-P3 / EX-P2. A key contains all shared observations, including
   occurrence identity and selector. The parent owns only its own bits.
   Inactive parents produce no observations here. An active parent with
   no child extends without consulting the child universe. Its missing
   child remains distinct from a present child of width zero. -/
variable {P C K : Type}

inductive Extension (cs : List C) (key : C → K) (k : K) (child : Shape C) :
    Bool → Option Bits → Prop where
  | absent : Extension cs key k child false none
  | present {c x} : c ∈ cs → key c = k → Emits c child x →
      Extension cs key k child true (some x)

def choices [DecidableEq K] (cs : List C) (key : C → K) (k : K) (child : Shape C)
    (enabled : Bool) : List (Option Nat) :=
  if enabled then
    (exactSet (cs.filter fun c => decide (key c = k)) child).map some
  else [none]

theorem choices_exact [DecidableEq K] (cs : List C) (key : C → K) (k : K)
    (child : Shape C) (enabled : Bool) (n : Option Nat) :
    n ∈ choices cs key k child enabled ↔
      ∃ y, Extension cs key k child enabled y ∧ y.map List.length = n := by
  constructor
  · intro h
    cases enabled with
    | false =>
      have e : n = none := by simpa [choices] using h
      exact ⟨none,.absent,e.symm⟩
    | true =>
      rw [choices,if_pos rfl] at h
      obtain ⟨m,hm,rfl⟩ := List.mem_map.mp h
      obtain ⟨c,hc,x,hx,rfl⟩ := (exact_iff _ _ _).mp hm
      obtain ⟨mem,agree⟩ := List.mem_filter.mp hc
      exact ⟨some x,.present mem (of_decide_eq_true agree) hx,rfl⟩
  · rintro ⟨y,ext,rfl⟩
    cases ext with
    | absent => simp [choices]
    | @present c x mem agree hx =>
      rw [choices,if_pos rfl]
      exact List.mem_map.mpr ⟨x.length,(exact_iff _ _ _).mpr
        ⟨c,List.mem_filter.mpr ⟨mem,decide_eq_true agree⟩,x,hx,rfl⟩,rfl⟩

structure Use (P C K : Type) where
  parents : List P
  children : List C
  live : P → Bool
  enabled : P → Bool
  parentKey : P → K
  childKey : C → K
  parent : Shape P
  child : Shape C

def joined [DecidableEq K] (u : Use P C K) : List (K × Nat × Option Nat) :=
  (u.parents.filter u.live).flatMap fun p =>
    (sizes p u.parent).flatMap fun m =>
      (choices u.children u.childKey (u.parentKey p) u.child (u.enabled p)).map
        fun n => (u.parentKey p,m,n)

theorem joined_exact [DecidableEq K] (u : Use P C K) (k : K) (m : Nat) (n : Option Nat) :
    (k,m,n) ∈ joined u ↔
      ∃ p ∈ u.parents, u.live p = true ∧ u.parentKey p = k ∧
        ∃ x y, Emits p u.parent x ∧ Extension u.children u.childKey k u.child (u.enabled p) y ∧
          x.length = m ∧ y.map List.length = n := by
  constructor
  · intro h
    obtain ⟨p,hp,hm⟩ := List.mem_flatMap.mp h
    obtain ⟨mem,live⟩ := List.mem_filter.mp hp
    obtain ⟨a,ha,hb⟩ := List.mem_flatMap.mp hm
    obtain ⟨b,choice,eq⟩ := List.mem_map.mp hb
    obtain ⟨rfl,rfl,rfl⟩ : u.parentKey p = k ∧ a = m ∧ b = n := by
      simpa only [Prod.mk.injEq] using eq
    obtain ⟨x,hx,ex⟩ := realize _ _ _ ha
    obtain ⟨y,hy,ey⟩ := (choices_exact _ _ _ _ _ _).mp choice
    exact ⟨p,mem,live,rfl,x,y,hx,hy,ex,ey⟩
  · rintro ⟨p,mem,live,rfl,x,y,hx,hy,rfl,rfl⟩
    exact List.mem_flatMap.mpr ⟨p,List.mem_filter.mpr ⟨mem,live⟩,
      List.mem_flatMap.mpr ⟨x.length,covers _ _ _ hx,
        List.mem_map.mpr ⟨y.map List.length,(choices_exact _ _ _ _ _ _).mpr ⟨y,hy,rfl⟩,rfl⟩⟩⟩

theorem exclude_polarity [DecidableEq K] (u : Use P C K) (k : K) (wanted : Bool)
    (bound : List (K × Nat × Option Nat)) (over : ∀ r ∈ joined u, r ∈ bound)
    (reject : ∀ m n, (k,m,n) ∈ bound → n.isSome ≠ wanted)
    (p : P) (mem : p ∈ u.parents) (live : u.live p = true) (key : u.parentKey p = k)
    (x : Bits) (hx : Emits p u.parent x) (y : Option Bits)
    (hy : Extension u.children u.childKey k u.child (u.enabled p) y) :
    u.enabled p ≠ wanted := by
  have h := (joined_exact u k x.length (y.map List.length)).mpr
    ⟨p,mem,live,key,x,y,hx,hy,rfl,rfl⟩
  have pol : (y.map List.length).isSome = u.enabled p := by
    generalize u.enabled p = b at hy ⊢
    cases hy <;> rfl
  rw [← pol]
  exact reject _ _ (over _ h)

def totals [DecidableEq K] (u : Use P C K) : List Nat :=
  (joined u).map fun r => r.2.1 + r.2.2.getD 0

theorem total_exact [DecidableEq K] (u : Use P C K) (n : Nat) :
    n ∈ totals u ↔
      ∃ p ∈ u.parents, u.live p = true ∧
        ∃ x y, Emits p u.parent x ∧ Extension u.children u.childKey
          (u.parentKey p) u.child (u.enabled p) y ∧ (x ++ y.getD []).length = n := by
  constructor
  · intro h
    obtain ⟨⟨k,m,j⟩,mem,rfl⟩ := List.mem_map.mp h
    obtain ⟨p,hp,live,rfl,x,y,hx,hy,rfl,rfl⟩ := (joined_exact _ _ _ _).mp mem
    exact ⟨p,hp,live,x,y,hx,hy,by cases y <;> simp⟩
  · rintro ⟨p,hp,live,x,y,hx,hy,rfl⟩
    exact List.mem_map.mpr ⟨(u.parentKey p,x.length,y.map List.length),
      (joined_exact _ _ _ _).mpr ⟨p,hp,live,rfl,x,y,hx,hy,rfl,rfl⟩,by cases y <;> simp⟩

theorem absent_controls :
    let empty : Shape Bool := .atom fun _ => [[]]
    let u : Use Bool Bool Bool := ⟨[true,false],[true],fun _ => true,id,id,id,empty,empty⟩
    joined u = [(true,0,some 0),(false,0,none)] ∧ totals u = [0,0] ∧
    joined {u with childKey := Bool.not} = [(false,0,none)] ∧
    joined {u with live := id, children := [false]} = [] ∧
    joined {u with live := fun _ => false} = [] := by decide

end Extents
