import GroupRun

namespace Inventory
open GroupRun Coverage Sequences GroupMask Members

/- The independent inventory is the ordered list of declarations,
   including constants and explicit spares. Every successful group
   carries one contribution per declaration, in the same order.
   Relate it to the original member, before flattening for transfer. -/
def conforms (d : Direction) (c : Cell) (x : List Bool) : Prop :=
  x.length = c.width ∧ match d with
    | .input => c.test x = true
    | .output => c.supply = some x

def Aligned (d : Direction) : Spec → Parts → Prop
  | [],[] => True
  | c :: cs,x :: xs => conforms d c x ∧ Aligned d cs xs
  | _,_ => False

def side : Mode → Direction
  | .write => .output
  | .read _ => .input

theorem match_cells (lim : Budget.Vector) (p : Nat) (m : Mode) (cs : Spec)
    (s t : Index) (xs : Parts) (ok : run (checks lim p m cs) s = .ok t xs) :
    Aligned (side m) cs xs := by
  induction cs generalizing s xs with
  | nil =>
    change Result.ok (D := Members.Fault) s [] = Result.ok t xs at ok
    rw [← (Result.ok.inj ok).2]
    exact True.intro
  | cons c cs ih =>
    change Sequences.bind (Members.job lim p m c s) (run (checks lim p m cs)) = .ok t xs at ok
    obtain ⟨u,ys,zs,head,tail,rfl⟩ := (bind_ok_iff _ _ _ _).mp ok
    obtain ⟨_,bits,good,_,rfl⟩ := (one _ _ _ _ _ _ _).mp head
    refine ⟨?_,ih _ _ tail⟩
    cases m with
    | write => exact ⟨((supplied _ _ _).mp good).2,((supplied _ _ _).mp good).1⟩
    | read word =>
      obtain ⟨fit,rfl,valid⟩ := (subview _ _ _ _).mp good
      refine ⟨?_,valid⟩
      rw [List.length_take,List.length_drop]
      omega

theorem contributions (lim : Budget.Vector) (m : Nat) (d : Direction)
    (cs : Spec) (s t : St) (log : List GroupRun.Event)
    (ok : GroupRun.job lim m d cs s = .ok t log) :
    ∃ xs, log = [xs] ∧ Aligned d cs xs ∧ Frame d s t xs.flatten := by
  cases d with
  | input =>
    obtain ⟨xs,rfl,_,_,frame⟩ := receive _ _ _ _ _ _ ok
    refine ⟨xs,rfl,?_,frame⟩
    change GroupRun.read lim m cs s = _ at ok
    unfold GroupRun.read at ok
    split at ok
    · contradiction
    · split at ok
      · contradiction
      · rename_i v ys good
        obtain rfl := (List.cons.inj (Result.ok.inj ok).2).1
        exact match_cells _ _ _ _ _ _ _ good
  | output =>
    obtain ⟨xs,rfl,_,_,frame⟩ := send _ _ _ _ _ _ ok
    refine ⟨xs,rfl,?_,frame⟩
    change write lim m cs s = _ at ok
    unfold write at ok
    split at ok
    · contradiction
    · unfold assemble at ok
      split at ok
      · contradiction
      · rename_i v ys good
        split at ok
        · contradiction
        · obtain rfl := (List.cons.inj (Result.ok.inj ok).2).1
          exact match_cells _ _ _ _ _ _ _ good

def spans (p : Nat) : Spec → List PlacementProof.FieldRange
  | [] => []
  | c :: cs => ⟨p,c.width⟩ :: spans (p+c.width) cs

theorem declared (p : Nat) (d : Direction) (cs : Spec) (xs : Parts)
    (ok : Aligned d cs xs) :
    ranges p xs = spans p cs ∧ xs.flatten.length = width cs := by
  induction cs generalizing p xs with
  | nil =>
    cases xs with
    | nil => exact ⟨rfl,rfl⟩
    | cons => contradiction
  | cons c cs ih =>
    cases xs with
    | nil => simp [Aligned] at ok
    | cons x xs =>
      obtain ⟨⟨len,_⟩,rest⟩ := ok
      obtain ⟨eq,size⟩ := ih (p+c.width) xs rest
      simp [ranges,spans,len,eq,size,width]

theorem located (d : Direction) (pre post : Spec) (c : Cell) (xs : Parts)
    (ok : Aligned d (pre ++ c :: post) xs) :
    ∃ a x b, xs = a ++ x :: b ∧ a.flatten.length = width pre ∧
      conforms d c x ∧ b.flatten.length = width post := by
  induction pre generalizing xs with
  | nil =>
    cases xs with
    | nil => simp [Aligned] at ok
    | cons x xs => exact ⟨[],x,xs,rfl,rfl,ok.1,(declared 0 _ _ _ ok.2).2⟩
  | cons h pre ih =>
    cases xs with
    | nil => simp [Aligned] at ok
    | cons y ys =>
      obtain ⟨a,x,b,rfl,size,valid,len⟩ := ih ys ok.2
      have n := ok.1.1
      exact ⟨y :: a,x,b,rfl,by simp [width,n,size],valid,len⟩

theorem fixed_span (d : Direction) (pre post : Spec) (site : FieldRun.Site)
    (bits : List Bool) (xs : Parts) (ok : Aligned d (pre ++ fixed site bits :: post) xs) :
    Atomic.view xs.flatten (width pre) bits.length = some bits := by
  obtain ⟨a,x,b,rfl,size,valid,_⟩ := located _ _ _ _ _ ok
  have eq : bits = x := by
    cases d with
    | input => exact of_decide_eq_true valid.2
    | output => exact Option.some.inj valid.2
  subst x
  rw [List.flatten_append,List.flatten_cons,← size,← List.append_assoc]
  exact SharedWord.subword _ _ _

theorem removed (p : Nat) (pre post : Spec) (c : Cell) (d : Direction) (xs : Parts)
    (mutant : Aligned d (pre ++ post) xs) :
    ranges p xs ≠ spans p (pre ++ c :: post) := by
  have count : ∀ (q : Nat) (cs : Spec), (spans q cs).length = cs.length := by
    intro q cs
    induction cs generalizing q with
    | nil => rfl
    | cons x xs ih => simp [spans,ih]
  rw [(declared p _ _ _ mutant).1]
  intro eq
  have len := congrArg List.length eq
  simp [count] at len

theorem ownership (lim : Budget.Vector) (m : Nat) (d : Direction)
    (cs : Spec) (s t : St) (log : List GroupRun.Event)
    (ok : GroupRun.job lim m d cs s = .ok t log) :
    t.pos = s.pos + width cs ∧ (∀ i, s.pos ≤ i → i < t.pos →
      ∃ j, Masks.Claims (spans s.pos cs) i j ∧
        ∀ k, Masks.Claims (spans s.pos cs) i k → k = j) ∧
    (∀ i, i < s.pos ∨ t.pos ≤ i →
      Adjacent.At t.staged.data i = Adjacent.At s.staged.data i) := by
  obtain ⟨xs,_,aligned,_,⟨pos,_,_,_,away⟩,_,_⟩ := contributions _ _ _ _ _ _ _ ok
  obtain ⟨eq,len⟩ := declared s.pos _ _ _ aligned
  refine ⟨by rw [pos,len],?_,away⟩
  rw [← eq,pos]
  exact fun _ lo hi => Masks.ownership (layout _ _) lo hi

end Inventory
