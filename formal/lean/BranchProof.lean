import BoundaryOrder

namespace BranchProof
open BranchFacts Expressions Vocabulary

/- Static authorization of all syntactic REF/PRESENT dependencies of
   an inferred expression, even at arbitrary operator depth. The checks
   propagate the current path facts; no global ranking is assumed. -/
def permits (gate : Permit) (facts : List Tree) (b : Operands.Binding) :=
  ∃ extra, gate (extra ++ facts) b = true

def checkArgs (check : List Tree → Tree → Bool) (facts : List Tree)
    (op : Nat) (args : List Tree) :=
  match op,args with
  | 2,[l,r] => check facts l && check (positive true l ++ facts) r
  | 3,[l,r] => check facts l && check (positive false l ++ facts) r
  | 10,[c,l,r] => check facts c && check (positive true c ++ facts) l &&
      check (positive false c ++ facts) r
  | _,_ => args.all (check facts)

theorem checked_child (check : List Tree → Tree → Bool) (facts : List Tree)
    (op : Nat) (args : List Tree) (h : checkArgs check facts op args = true)
    (x : Tree) (hx : x ∈ args) : ∃ extra, check (extra ++ facts) x = true := by
  unfold checkArgs at h
  split at h
  · simp only [Bool.and_eq_true] at h
    simp at hx
    rcases hx with rfl | rfl
    · exact ⟨[],h.1⟩
    · exact ⟨_,h.2⟩
  · simp only [Bool.and_eq_true] at h
    simp at hx
    rcases hx with rfl | rfl
    · exact ⟨[],h.1⟩
    · exact ⟨_,h.2⟩
  · simp only [Bool.and_eq_true] at h
    simp at hx
    rcases hx with rfl | rfl | rfl
    · exact ⟨[],h.1.1⟩
    · exact ⟨_,h.1.2⟩
    · exact ⟨_,h.2⟩
  · exact ⟨[],List.all_eq_true.mp h x hx⟩

def checkLeaf (gate : Permit) (facts : List Tree) (a : Operands.Site) (l : Leaf) :=
  match l with
  | .ref word act => (Operands.bind a word act).any (gate facts)
  | _ => true

theorem term (gate : Permit) (facts : List Tree) (a : Operands.Site) (l : Leaf)
    (r : Result) (h : resolve a l = some r) (ok : checkLeaf gate facts a l = true)
    (b : Operands.Binding) (hb : Need.field b ∈ r.needs) : permits gate facts b := by
  cases l with
  | ref word act =>
    obtain ⟨x,hx,rfl⟩ := (Codebooks.mapped _ _ _).mp h
    have eq : b = x := by simpa using hb
    subst b
    rw [checkLeaf,hx] at ok
    exact ⟨[],ok⟩
  | probe =>
    rw [resolve] at h
    split at h
    · cases h; simp at hb
    · contradiction
  | constant => cases h; simp at hb
  | remaining => cases h; simp at hb

theorem all_reads (gate : Permit) (a : Operands.Site) (n : Nat) (facts : List Tree)
    (t : Tree) (r : Result) (h : infer a n t = some r) (ok : valid gate a n facts t = true)
    (b : Operands.Binding) (hb : Need.field b ∈ r.needs) : permits gate facts b := by
  induction n generalizing facts t r with
  | zero => contradiction
  | succ n ih =>
    cases t with
    | atom => contradiction
    | node cs =>
      rw [infer] at h
      simp only [ne_eq,decide_not] at h
      rw [valid] at ok
      simp only [ne_eq,decide_not] at ok
      cases head : classify (cs.filter fun p => !decide (p.1 = 10)) with
      | invalid => simp [head,combine] at h
      | term p =>
        rw [head,combine] at h
        split at h
        · obtain ⟨l,hl,hr⟩ := Option.bind_eq_some_iff.mp h
          simp only [head,hl] at ok
          cases l <;> exact term gate facts a _ _ hr ok b hb
        · contradiction
      | op k =>
        rw [head,combine] at h
        obtain ⟨args,ha,hr⟩ := Option.bind_eq_some_iff.mp h
        rw [((op_exact _ _ _).mp hr).2] at hb
        obtain ⟨x,hx,mem⟩ := List.mem_flatMap.mp hb
        obtain ⟨u,hu,hi⟩ := SchemaEvents.member _ _ _ ha x hx
        rw [head] at ok
        obtain ⟨extra,he⟩ := checked_child (valid gate a n) facts k (values cs 10) ok u hu
        obtain ⟨more,hg⟩ := ih _ _ _ hi he mem
        exact ⟨more ++ extra,by rw [List.append_assoc]; exact hg⟩

theorem formula (gate : Permit) (a : Operands.Site) (n : Nat) (t : Tree) (r : Result)
    (h : analyze a n t = some r) (ok : ReadOrder.formula gate a n t = true)
    (b : Operands.Binding) (hb : Need.field b ∈ r.needs) : ∃ facts, gate facts b = true := by
  unfold analyze at h
  split at h
  · simp only [ReadOrder.formula,Bool.and_eq_true] at ok
    obtain ⟨_,allowed⟩ := all_reads gate a n [] t r h ok.2 b hb
    exact ⟨_,allowed⟩
  · contradiction

end BranchProof
