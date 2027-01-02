import Adjacent

namespace GroupMask
open PlacementProof Octets BitSlice Masks

/- A3-COMMON-003. An active group after each primary member (including
   explicit spares) has supplied its checked bits in transmission order.
   Positions identify occurrences. Observers do not enter the writer list.
   The geometric laws allow empty pieces, independently of group admission. -/
abbrev Parts := List (List Bool)

def ranges (p : Nat) : Parts → List FieldRange
  | [] => []
  | x :: xs => ⟨p,x.length⟩ :: ranges (p+x.length) xs

def columns : Parts → List Column
  | [] => []
  | x :: xs =>
    (x.map fun b => some b :: List.replicate xs.length none) ++
      (columns xs).map (List.cons none)

theorem layout (p : Nat) (xs : Parts) :
    checkContiguous p (ranges p xs) = some (p + xs.flatten.length) := by
  induction xs generalizing p with
  | nil => rfl
  | cons x xs ih => simp [ranges,checkContiguous,ih,Nat.add_assoc]

theorem neutral (cs : List Column) (bs : List Bool) (h : Partition cs bs) :
    Partition (cs.map (List.cons none)) bs := by
  induction cs generalizing bs with
  | nil => exact h
  | cons c cs ih =>
    cases bs with
    | nil => contradiction
    | cons b bs => exact ⟨h.1,ih _ h.2⟩

theorem leading (bs : List Bool) (k : Nat) (cs : List Column) (tail : List Bool)
    (h : Partition cs tail) :
    Partition ((bs.map fun b => some b :: List.replicate k none) ++ cs) (bs ++ tail) := by
  have blank : (List.replicate k (none : Option Bool)).filterMap id = [] := by
    induction k with
    | zero => rfl
    | succ k ihk => exact ihk
  induction bs with
  | nil => exact h
  | cons b bs ih => exact ⟨congrArg (List.cons b) blank,ih⟩

theorem assigned (xs : Parts) : Partition (columns xs) xs.flatten := by
  induction xs with
  | nil => trivial
  | cons x xs ih => exact leading x xs.length _ _ (neutral _ _ ih)

theorem writer {p bit j : Nat} {xs : Parts} (h : Claims (ranges p xs) bit j) :
    ∃ c b, (columns xs)[bit-p]? = some c ∧ c[j]? = some (some b) := by
  induction xs generalizing p j with
  | nil => simp [Claims,ranges] at h
  | cons x xs ih =>
    cases j with
    | zero =>
      simp [Claims,ranges,owns] at h
      have fit : bit-p < x.length := by omega
      have found : x[bit-p]? = some (x[bit-p]'fit) :=
        List.getElem?_eq_some_iff.mpr ⟨fit,rfl⟩
      rw [columns,List.getElem?_append_left (by rw [List.length_map]; exact fit),
        List.getElem?_map,found]
      exact ⟨_,_,rfl,rfl⟩
    | succ j =>
      change Claims (ranges (p+x.length) xs) bit j at h
      obtain ⟨f,hf,ho⟩ := claimed_mem h
      have lower := fields_ordered_member_start_ge _ _
        (check_contiguous_ordered _ _ _ (layout (p+x.length) xs)) f hf
      unfold owns at ho
      obtain ⟨c,b,found,chosen⟩ := ih h
      rw [columns,List.getElem?_append_right (by rw [List.length_map]; omega),
        List.length_map, List.getElem?_map,show bit-p-x.length = bit-(p+x.length) by omega,found]
      exact ⟨none :: c,b,rfl,chosen⟩

theorem owners (p : Nat) (xs : Parts) (bit : Nat) (lo : p ≤ bit)
    (hi : bit < p + xs.flatten.length) :
    ∃ j c b, Claims (ranges p xs) bit j ∧
      (∀ k, Claims (ranges p xs) bit k → k = j) ∧
      (columns xs)[bit-p]? = some c ∧ c[j]? = some (some b) ∧ assemble c = some b := by
  obtain ⟨j,claim,unique⟩ := ownership (layout p xs) lo hi
  obtain ⟨c,b,col,hit⟩ := writer claim
  have atColumn : ∀ (cs : List Column) (bits : List Bool), Partition cs bits →
      ∀ (i : Nat) (c : Column), cs[i]? = some c →
      ∃ a, c.filterMap id = [a] := by
    intro cs
    induction cs with
    | nil => intro bits _ i c; simp
    | cons x cs ih =>
      intro bits parts i c index
      cases bits with
      | nil => contradiction
      | cons a rest =>
        cases i with
        | zero =>
          have eq : x = c := Option.some.inj index
          subst c
          exact ⟨a,parts.1⟩
        | succ k => exact ih rest parts.2 k c index
  obtain ⟨a,only⟩ := atColumn _ _ (assigned xs) _ _ col
  have mem : b ∈ c.filterMap id := List.mem_filterMap.mpr
    ⟨some b,List.mem_of_getElem? hit,rfl⟩
  rw [only,List.mem_singleton] at mem
  subst a
  exact ⟨j,c,b,claim,unique,col,hit,(assemble_exact _ _).mpr only⟩

/- Use a single checked write to a real byte array. The scalar bridge
   models assembly of the group word only, never a BitSlice value. -/
def emit (bs : Bytes) (p cap : Nat) (xs : Parts) : Option (Bytes × Nat) :=
  (Masks.pack (columns xs)).bind fun word =>
    Octets.put bs p word.length cap (Primitive.be word)

theorem assembled (bs out : Bytes) (p cap : Nat) (xs : Parts) (q : Nat) :
    emit bs p cap xs = some (out,q) ↔
      Atomic.send (stream bs) p cap (columns xs) = some (stream out,q) := by
  have h := (pack_exact _ _).mpr (assigned xs)
  unfold emit Atomic.send stream
  rw [h,Option.bind_some,Option.bind_some,put_agrees]

theorem acquired {bs out : Bytes} {p cap q : Nat} {xs : Parts}
    (h : emit bs p cap xs = some (out,q)) :
    Adjacent.Frame bs out p xs.flatten.length cap q ∧
      Wire.takeField (stream out) p xs.flatten.length cap = some (xs.flatten,q) ∧
      ∀ i n, Atomic.view xs.flatten i n =
        if i+n ≤ xs.flatten.length then some (readBitsLoop (stream out) (p+i) n) else none := by
  have hwire := (assembled _ _ _ _ _ _).mp h
  unfold Atomic.send at hwire
  rw [(pack_exact _ _).mpr (assigned xs),Option.bind_some] at hwire
  have read := Wire.read_written hwire
  rw [Primitive.digits_be] at read
  obtain ⟨hc,hb,_,hq,size,_,away⟩ := Primitive.write_spec hwire
  unfold stream at hb size
  rw [view_size] at hb
  rw [view_size,view_size] at size
  exact ⟨⟨hq,by omega,by omega,by omega,away⟩,read,Atomic.saved_exact read⟩

/- One view of an admitted GROUP_BITS member. The access is to the
   saved word. Comparing the resulting value with the separate scalar
   specification does not add a second scheduled read or charge. -/
variable {X : Type}

def member (o : ScalarOrder.Order) (f : Scalars.Field X) (saved : List Bool) (i : Nat) :=
  (Atomic.view saved i (Scalars.width f)).bind fun bits =>
    Scalars.value f (ScalarOrder.number o bits)

theorem member_spec {bs : Bytes} {p w cap q : Nat} {saved : List Bool}
    (access : Wire.takeField (stream bs) p w cap = some (saved,q))
    (o : ScalarOrder.Order) (f : Scalars.Field X) (i : Nat) (x : X)
    (order : ScalarOrder.allowed o (Scalars.width f) = true)
    (fit : i + Scalars.width f ≤ w) :
    member o f saved i = some x ↔
      Scalars.read o f bs (p+i) cap = some (x,p+i+Scalars.width f) := by
  obtain ⟨hc,hb,_,_⟩ := (Wire.take_exact _ _ _ _ _ _).mp access
  rw [view_size] at hb
  have sub : p+i+Scalars.width f ≤ bs.length*8 := by omega
  unfold member
  rw [Atomic.saved_exact access,if_pos fit,Option.bind_some,
    ← ByteSpan.saved_slice bs (p+i) _ sub,Scalars.read_spec]
  constructor
  · intro h
    exact ⟨_,(ScalarOrder.get_spec _ _ _ _ _ _ _).mpr ⟨order,by omega,sub,rfl,rfl⟩,h⟩
  · rintro ⟨n,hw,hv⟩
    have same := ((ScalarOrder.get_spec _ _ _ _ _ _ _).mp hw).2.2.2.2
    subst n
    exact hv

theorem member_inverse (left right : Parts) (o : ScalarOrder.Order) (f : Scalars.Field X)
    (ok : Types.legal (Scalars.decl f) = true) (x : X) (n : Nat)
    (hc : Scalars.code f x = some n) :
    member o f (left ++ ScalarOrder.digits o (Scalars.width f) n :: right).flatten
      left.flatten.length = some x := by
  let ds := ScalarOrder.digits o (Scalars.width f) n
  have size : ds.length = Scalars.width f := ScalarOrder.digits_width _ _ _
  have view : Atomic.view (left.flatten ++ (ds ++ right.flatten))
      left.flatten.length (Scalars.width f) = some ds := by
    unfold Atomic.view
    rw [if_pos (by rw [List.length_append,List.length_append]; omega),← size]
    simp
  change member o f (left ++ (ds :: right)).flatten left.flatten.length = some x
  unfold member
  rw [List.flatten_append,List.flatten_cons,view,Option.bind_some]
  unfold ds
  rw [ScalarOrder.number_digits _ _ _ (Scalars.fit _ ok _ _ hc)]
  exact (Scalars.bijection _ ok _ _).mp hc

theorem controls :
    let xs := [[true,false,true],[false,false,false,true,true]]
    emit [0#8] 0 8 xs = some ([163#8],8) ∧
    emit [0#8] 0 4 xs = none ∧
    Atomic.view xs.flatten 2 3 = some [true,false,false] ∧
    (columns xs)[3]? = some [none,some false] := by decide

end GroupMask
