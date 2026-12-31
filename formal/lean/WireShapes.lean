import JointSizes

namespace WireShapes
open MeasuredRows

/- JS-P3, JR-P2, EX-P2, NI-P20/24/29. An independently generated
   finite fragment for Encode. Each bundle is an ordered partition
   of the actual wire, including carriers. A counted or exhausted
   parent materializes one subderivation per physical occurrence.
   Zero width is allowed under Count and forbidden under Exhaust. -/
abbrev Bits := List Bool
abbrev Parts := List Bits
abbrev Group := List Parts

def extent (xs : Parts) := xs.flatten.length

def many (pool : List Parts) : Nat → List Group
  | 0 => [[]]
  | n+1 => pool.flatMap fun x => (many pool n).map (x :: ·)

theorem many_iff (pool : List Parts) (n : Nat) (xs : Group) :
    xs ∈ many pool n ↔ xs.length = n ∧ ∀ x ∈ xs, x ∈ pool := by
  induction n generalizing xs with
  | zero => cases xs <;> simp [many]
  | succ n ih =>
    cases xs with
    | nil => simp [many]
    | cons x xs =>
      rw [List.forall_mem_cons]
      simp only [many,List.mem_flatMap,List.mem_map,List.cons.injEq,List.length_cons,
        Nat.succ.injEq,ih]
      constructor
      · rintro ⟨a,ha,l,⟨len,all⟩,rfl,rfl⟩
        exact ⟨len,ha,all⟩
      · rintro ⟨len,h,all⟩
        exact ⟨x,h,xs,⟨len,all⟩,rfl,rfl⟩

theorem sum (xs : Group) : (xs.map extent).sum = extent xs.flatten := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    rw [List.map_cons,List.sum_cons,ih]
    simp [extent]

theorem counted (xs : Group) (a p suffix cap : Nat) (fits : p + extent xs.flatten + suffix ≤ cap)
    (minimum : ∀ x ∈ xs, a ≤ extent x) :
    Counted.walk cap suffix a p xs.length (xs.map extent) = some (p+extent xs.flatten) := by
  apply (Counted.walk_exact _ _ _ _ _ _ _).mpr
  rw [List.length_map,sum]
  refine ⟨rfl,?_,fits,rfl⟩
  intro w member
  obtain ⟨x,h,rfl⟩ := List.mem_map.mp member
  exact minimum x h

/- The residual decreases at every nonempty predecessor, including
   its last step to zero. No occurrence or suffix is fabricated. -/
def Drain : Nat → Group → Prop
  | r, [] => r = 0
  | r, x :: xs => 0 < extent x ∧ extent x ≤ r ∧
      r-extent x < r ∧ Drain (r-extent x) xs

theorem drain_iff (r : Nat) (xs : Group) :
    Drain r xs ↔ extent xs.flatten = r ∧ ∀ x ∈ xs, 0 < extent x := by
  induction xs generalizing r with
  | nil => simp [Drain,extent,eq_comm]
  | cons x xs ih =>
    have len : extent (x :: xs).flatten = extent x + extent xs.flatten := by simp [extent]
    rw [Drain,ih,len,List.forall_mem_cons]
    constructor
    · rintro ⟨h,fit,_,last,tail⟩
      exact ⟨by omega,h,tail⟩
    · rintro ⟨eq,h,tail⟩
      exact ⟨h,by omega,by omega,by omega,tail⟩

def fills (pool : List Parts) (cap : Nat) : List Group :=
  ((List.range (cap+1)).flatMap (many pool)).filter fun xs =>
    decide (extent xs.flatten ≤ cap) && xs.all (fun x => decide (0 < extent x))

theorem fills_iff (pool : List Parts) (cap : Nat) (xs : Group) :
    xs ∈ fills pool cap ↔ (∀ x ∈ xs, x ∈ pool) ∧
      extent xs.flatten ≤ cap ∧ Drain (extent xs.flatten) xs := by
  rw [drain_iff]
  simp only [fills,List.mem_filter,List.mem_flatMap,List.mem_range,many_iff,
    Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true]
  constructor
  · rintro ⟨⟨_,_,_,mem⟩,ok,positive⟩
    exact ⟨mem,ok,True.intro,positive⟩
  · rintro ⟨mem,ok,_,positive⟩
    have cnt := Counted.minimum_sum (xs.map extent) 1 (by
      intro w hw
      obtain ⟨x,h,rfl⟩ := List.mem_map.mp hw
      exact positive x h)
    rw [List.length_map,Nat.mul_one,sum] at cnt
    exact ⟨⟨xs.length,by omega,rfl,mem⟩,ok,positive⟩

/- The declaration contains no acceptance callback. The key is the
   unsigned interpretation of the actual emitted prefix. Sibling calls
   inherit only the enclosing observations. A missing key blocks both
   branches. Plain absence is distinct from an active empty leaf.
   Rows are an admitted structural count mapping, not SIZE checks. -/
inductive Form where
  | absent
  | blocked
  | raw (widths : List Nat)
  | pair (left right : Form)
  | bindKey (width : Nat) (body : Form)
  | guardKey (level value : Nat) (yes no : Form)
  | check (id low high : Nat) (body : Form)
  | frame (width scale : Nat) (body : Form)
  | count (width logical : Nat) (rows : List Mapped.Row) (item : Form)
  | exhaust (capacity : Nat) (item : Form)

def msb : ScalarOrder.Order := ⟨false,false⟩
def code (w v : Nat) := ScalarOrder.digits msb w v
def observe (x : Bits) := ScalarOrder.number msb x

def Fits (w v : Nat) := 0 < w ∧ w ≤ 64 ∧ v < 2^w
instance (w v : Nat) : Decidable (Fits w v) := by unfold Fits; infer_instance

def Frame (w u : Nat) (x : Parts) :=
  0 < u ∧ extent x % u = 0 ∧ Fits w (extent x / u)
instance (w u : Nat) (x : Parts) : Decidable (Frame w u x) := by unfold Frame; infer_instance

def pack (w u : Nat) (x : Parts) : Parts := code w (extent x / u) :: x

def runs (keys : List Nat) : Form → List Parts
  | .absent => [[]]
  | .blocked => []
  | .raw ws => (ws.flatMap words).map (fun x => [x])
  | .pair a b => (runs keys a).flatMap fun x => (runs keys b).map (x ++ ·)
  | .bindKey w a => (words w).flatMap fun k => (runs (observe k :: keys) a).map (k :: ·)
  | .guardKey j v a b =>
    match keys[j]? with
    | none => []
    | some k => if k = v then runs keys a else runs keys b
  | .check _ lo hi a => (runs keys a).filter fun x => decide (lo ≤ extent x ∧ extent x ≤ hi)
  | .frame w u a => ((runs keys a).filter fun x => decide (Frame w u x)).map (pack w u)
  | .count w l rows a =>
    rows.flatMap fun r =>
      if r.logical = l ∧ Fits w r.code then
        (many (runs keys a) r.physical).map fun xs => code w r.code :: xs.flatten
      else []
  | .exhaust cap a => (fills (runs keys a) cap).map List.flatten

/- Independent finite derivation. The occurrence clauses quantify
   over predecessor groups and their actual widths. -/
def Legal (keys : List Nat) : Form → Parts → Prop
  | .absent, x => x = []
  | .blocked, _ => False
  | .raw ws, x => ∃ b : Bits, b.length ∈ ws ∧ [b] = x
  | .pair a b, x => ∃ l, Legal keys a l ∧ ∃ r, Legal keys b r ∧ l ++ r = x
  | .bindKey w a, x => ∃ k : Bits, k.length = w ∧
      ∃ y, Legal (observe k :: keys) a y ∧ k :: y = x
  | .guardKey j v a b, x =>
    match keys[j]? with
    | none => False
    | some k => if k = v then Legal keys a x else Legal keys b x
  | .check _ lo hi a, x => Legal keys a x ∧ lo ≤ extent x ∧ extent x ≤ hi
  | .frame w u a, x => ∃ y, (Legal keys a y ∧ Frame w u y) ∧ pack w u y = x
  | .count w l rows a, x =>
    ∃ r ∈ rows, r.logical = l ∧ Fits w r.code ∧ ∃ xs : Group,
      xs.length = r.physical ∧ (∀ y ∈ xs, Legal keys a y) ∧ code w r.code :: xs.flatten = x
  | .exhaust cap a, x =>
    ∃ xs : Group, ((∀ y ∈ xs, Legal keys a y) ∧ extent xs.flatten ≤ cap ∧
      Drain (extent xs.flatten) xs) ∧ xs.flatten = x

theorem runs_iff (a : Form) (keys : List Nat) (x : Parts) :
    x ∈ runs keys a ↔ Legal keys a x := by
  induction a generalizing x keys with
  | absent => simp [runs,Legal]
  | blocked => simp [runs,Legal]
  | raw ws =>
    simp only [runs,Legal,List.mem_map,List.mem_flatMap,word_iff]
    constructor
    · rintro ⟨b,⟨_,hw,rfl⟩,rfl⟩
      exact ⟨b,hw,rfl⟩
    · rintro ⟨b,hw,rfl⟩
      exact ⟨b,⟨_,hw,rfl⟩,rfl⟩
  | pair a b ha hb => simp only [runs,Legal,List.mem_flatMap,List.mem_map,ha,hb]
  | bindKey w a ih => simp only [runs,Legal,List.mem_flatMap,List.mem_map,word_iff,ih]
  | guardKey j v a b ha hb =>
    cases h : keys[j]? with
    | none => simp [runs,Legal,h]
    | some k =>
      by_cases eq : k = v
      · simp [runs,Legal,h,eq,ha]
      · simp [runs,Legal,h,eq,hb]
  | check i lo hi a ih =>
    simp only [runs,Legal,List.mem_filter,decide_eq_true_eq,ih]
  | frame w u a ih =>
    simp only [runs,Legal,List.mem_map,List.mem_filter,decide_eq_true_eq,ih]
  | count w l rows a ih =>
    rw [runs,Legal,List.mem_flatMap]
    constructor
    · rintro ⟨r,mem,got⟩
      split at got
      · rename_i guard
        obtain ⟨xs,h,rfl⟩ := List.mem_map.mp got
        obtain ⟨len,all⟩ := (many_iff _ _ _).mp h
        exact ⟨r,mem,guard.1,guard.2,xs,len,fun y hy => (ih _ _).mp (all y hy),rfl⟩
      · contradiction
    · rintro ⟨r,mem,log,fit,xs,len,all,rfl⟩
      refine ⟨r,mem,?_⟩
      rw [if_pos (And.intro log fit)]
      exact List.mem_map.mpr ⟨xs,(many_iff _ _ _).mpr
        ⟨len,fun y hy => (ih _ _).mpr (all y hy)⟩,rfl⟩
  | exhaust cap a ih =>
    simp only [runs,Legal,List.mem_map,fills_iff,ih]

/- Remove all uses of one proof premise, including those below
   choices and repetitions. Structural carrier limits remain present.
   A check is never folded into primitive generation or a callback. -/
def erase (target : Nat) : Form → Form
  | .absent => .absent
  | .blocked => .blocked
  | .raw ws => .raw ws
  | .pair a b => .pair (erase target a) (erase target b)
  | .bindKey w a => .bindKey w (erase target a)
  | .guardKey j v a b => .guardKey j v (erase target a) (erase target b)
  | .check i lo hi a =>
    if i = target then erase target a else .check i lo hi (erase target a)
  | .frame w u a => .frame w u (erase target a)
  | .count w l rows a => .count w l rows (erase target a)
  | .exhaust cap a => .exhaust cap (erase target a)

def sizes (target : Nat) (a : Form) := (runs [] (erase target a)).map extent

theorem projection (target n : Nat) (a : Form) :
    n ∈ sizes target a ↔ ∃ x, Legal [] (erase target a) x ∧ extent x = n := by
  simp only [sizes,List.mem_map,runs_iff]

theorem changed (target lo hi low high : Nat) (a : Form) :
    erase target (.check target lo hi a) = erase target (.check target low high a) := by
  simp [erase]

end WireShapes
