import GroupMask
import Access
import Decision

namespace SharedWord
open PlacementProof BitSlice Masks Primitive Access Sequences

/- §§4.4.4, 4.5.2. Use the saved transmitted word before any
   scalar conversion. A projected contribution is zero outside its
   primary mask, including positions observed but never written. -/
def selected (c : Column) (i : Nat) := (c[i]?.join).isSome
def contribution (c : Column) (i : Nat) := (c[i]?.join).getD false

theorem recover_mask (c : Column) (i : Nat) (bit : Bool)
    (ok : assemble c = some bit) :
    (bit && selected c i) = contribution c i := by
  unfold selected contribution
  cases eq : c[i]? with
  | none => simp
  | some b =>
    cases b with
    | none => simp
    | some b =>
      have mem : b ∈ c.filterMap id :=
        List.mem_filterMap.mpr ⟨some b,List.mem_of_getElem? eq,rfl⟩
      rw [(assemble_exact _ _).mp ok,List.mem_singleton] at mem
      subst b
      simp

theorem disjoint (c : Column) (i j : Nat) (bit : Bool)
    (ok : assemble c = some bit) (hi : selected c i = true) (hj : selected c j = true) :
    i = j := by
  have h := (assemble_exact _ _).mp ok
  clear ok
  unfold selected at hi hj
  induction c generalizing i j with
  | nil => simp at hi
  | cons x xs ih =>
    cases x with
    | none =>
      cases i with
      | zero => contradiction
      | succ i =>
        cases j with
        | zero => contradiction
        | succ j => exact congrArg Nat.succ (ih i j hi hj h)
    | some b =>
      change b :: xs.filterMap id = [bit] at h
      have empty := (List.cons.inj h).2
      have first : ∀ k, ((some b :: xs)[k]?.join).isSome = true → k = 0 := by
        intro k present
        cases k with
        | zero => rfl
        | succ k =>
          change (xs[k]?.join).isSome = true at present
          cases eq : xs[k]? with
          | none => rw [eq] at present; contradiction
          | some value =>
            cases value with
            | none => rw [eq] at present; contradiction
            | some value =>
              have m : value ∈ xs.filterMap id :=
                List.mem_filterMap.mpr ⟨some value,List.mem_of_getElem? eq,rfl⟩
              rw [empty] at m
              contradiction
      exact (first _ hi).trans (first _ hj).symm

theorem concatenate (xs ys : List Bool) :
    be (xs ++ ys) = be ys + 2^ys.length * be xs := by
  induction xs with
  | nil => simp [be]
  | cons b xs ih =>
    rw [List.cons_append,be,be,ih,List.length_append]
    cases b
    · simp
    · simp only [if_true,Nat.pow_add,Nat.mul_add]
      rw [Nat.mul_comm (2^xs.length) (2^ys.length)]
      omega

/- Shift the original word by the suffix width, then AND with the low
   width-bit mask. The precondition checks the field before extracting. -/
def extract (word width shift total : Nat) : Option Nat :=
  if width > 0 ∧ shift ≤ total ∧ width ≤ total-shift ∧ word < 2^total
    then some ((word >>> shift) &&& (2^width - 1))
    else none

theorem extract_exact (pre xs post : List Bool) (pos : xs.length > 0) :
    extract (be (pre ++ xs ++ post)) xs.length post.length (pre ++ xs ++ post).length =
      some (be xs) := by
  have bound := be_bound (pre ++ xs ++ post)
  rw [extract,if_pos ⟨pos,by simp only [List.length_append]; omega,
      by simp only [List.length_append]; omega,bound⟩,
    Nat.shiftRight_eq_div_pow,Nat.and_two_pow_sub_one_eq_mod,
    concatenate,Nat.add_mul_div_left _ _ (Nat.pow_pos (by decide)),
    Nat.div_eq_of_lt (be_bound post),Nat.zero_add,concatenate,
    Nat.add_mul_mod_self_left,Nat.mod_eq_of_lt (be_bound xs)]

theorem subword (pre xs post : List Bool) :
    Atomic.view (pre ++ xs ++ post) pre.length xs.length = some xs := by
  rw [Atomic.view,if_pos (by simp only [List.length_append]; omega),List.append_assoc]
  simp

variable {T : Type}

theorem stable_key (pre xs post other more : List Bool) (rows : List (Decision.Row Nat T))
    (a b : Decision.Row Nat T) (pos : xs.length > 0)
    (l : ∃ k, extract (be (pre ++ xs ++ post)) xs.length post.length
      (pre ++ xs ++ post).length = some k ∧ Decision.Effective k rows a)
    (r : ∃ k, extract (be (other ++ xs ++ more)) xs.length more.length
      (other ++ xs ++ more).length = some k ∧ Decision.Effective k rows b) : a = b := by
  rw [extract_exact _ _ _ pos] at l r
  obtain ⟨_,lh,la⟩ := l
  obtain ⟨_,rh,rb⟩ := r
  obtain rfl := Option.some.inj lh
  obtain rfl := Option.some.inj rh
  exact Decision.unique la rb

/- Parent consumes once, or parent probes and then the selected branch
   (including a registered skip) consumes once. Branch selection itself
   is an independent action. A saved observer has no cursor or write. -/
def take (lim : Budget.Vector) (m w : Nat) (branch : Bool) : Action := fun s =>
  if branch then Sequences.bind (step lim m (.peek 0 w) s) (step lim m (.read w))
  else step lim m (.read w) s

theorem acquired (lim : Budget.Vector) (m w : Nat) (branch : Bool)
    (s t : Entry) (xs : List Coverage.Hit) (ok : take lim m w branch s = .ok t xs) :
    t.pos = s.pos+w ∧ t.cap = s.cap ∧ t.staged.data = s.staged.data ∧
    Wire.takeField (stream s.staged.data) s.pos w s.cap = some (t.staged.value,t.pos) ∧
    t.book.book.current .input = s.book.book.current .input +
      (Coverage.fresh s.book (hit s.pos (.read w))).length ∧
    t.book.book.current .steps = s.book.book.current .steps + w + (if branch then w else 0) := by
  have one : ∀ a b : Entry, ∀ ys, step lim m (.read w) a = .ok b ys →
      Wire.takeField (stream a.staged.data) a.pos w a.cap = some (b.staged.value,b.pos) := by
    intro a b ys h
    obtain ⟨fit,_,rfl,_⟩ := (accepted _ _ _ _ _ _).mp h
    refine (Wire.take_exact _ _ _ _ _ _).mpr
      ⟨fit.2.1,?_,ByteSpan.saved_slice _ _ _ fit.2.2,rfl⟩
    rw [Octets.view_size]
    exact fit.2.2
  cases branch with
  | false =>
    change step lim m (.read w) s = .ok t xs at ok
    have read := one s t xs ok
    obtain ⟨_,_,rfl,_⟩ := (accepted _ _ _ _ _ _).mp ok
    exact ⟨rfl,rfl,rfl,read,rfl,rfl⟩
  | true =>
    change Sequences.bind (step lim m (.peek 0 w) s) (step lim m (.read w)) = .ok t xs at ok
    obtain ⟨u,ys,zs,peek,read,_⟩ := (bind_ok_iff _ _ _ _).mp ok
    have saved := one u t zs read
    obtain ⟨_,pos,_,used,work⟩ := peek_then_read _ _ _ _ _ _ _ _ peek read
    obtain ⟨_,_,rfl,_⟩ := (accepted _ _ _ _ _ _).mp read
    obtain ⟨_,_,rfl,_⟩ := (accepted _ _ _ _ _ _).mp peek
    exact ⟨pos,rfl,rfl,saved,used,work⟩

theorem sole_commit (lim : Budget.Vector) (m : Nat) (parts : GroupMask.Parts)
    (s t : Entry) (xs : List Coverage.Hit) (bits : List Bool)
    (built : Masks.pack (GroupMask.columns parts) = some bits)
    (ok : step lim m (.write bits) s = .ok t xs) :
    t.pos = s.pos + parts.flatten.length ∧
    xs = [hit s.pos (.write parts.flatten)] ∧
    slice t.staged.data s.pos parts.flatten.length = parts.flatten ∧
    (∀ i, i < s.pos ∨ t.pos ≤ i →
      Adjacent.At t.staged.data i = Adjacent.At s.staged.data i) ∧
    ∀ bit, s.pos ≤ bit → bit < t.pos →
      ∃ j c b, Claims (GroupMask.ranges s.pos parts) bit j ∧
        (GroupMask.columns parts)[bit-s.pos]? = some c ∧ assemble c = some b ∧ selected c j = true ∧
        (∀ k, selected c k = true → k = j) ∧
        ∀ k, (b && selected c k) = contribution c k := by
  have eq := Option.some.inj (built.symm.trans
    ((pack_exact _ _).mpr (GroupMask.assigned parts)))
  subst bits
  obtain ⟨pos,frame,away⟩ := write_exact _ _ _ _ _ _ ok
  obtain ⟨fit,_,_,log⟩ := (accepted _ _ _ _ _ _).mp ok
  refine ⟨pos,log,?_,away,?_⟩
  · have size : ((stream s.staged.data).take s.pos).length = s.pos := by
      rw [List.length_take,Octets.view_size]
      have h : s.pos + parts.flatten.length ≤ s.staged.data.length*8 := fit.2.2
      omega
    have drop : ∀ (ys zs : List Bool) (k : Nat), ys.length = k → (ys ++ zs).drop k = zs := by
      rintro ys zs _ rfl
      simp
    unfold slice
    rw [frame,drop _ _ _ size]
    simp
  · intro bit lo hi
    rw [pos] at hi
    obtain ⟨j,c,b,claim,_,col,hb,valid⟩ := GroupMask.owners s.pos parts bit lo hi
    have sel : selected c j = true := by rw [selected,hb]; rfl
    exact ⟨j,c,b,claim,col,valid,sel,fun k hk => disjoint c k j b valid hk sel,
      fun k => recover_mask c k b valid⟩

theorem controls :
    extract 163 3 5 8 = some 5 ∧ extract 163 5 0 8 = some 3 ∧
    extract 163 3 6 8 = none ∧ extract 256 1 0 8 = none ∧
    extract 0 0 1 8 = none ∧ assemble [some false,some false] = none := by decide

end SharedWord
