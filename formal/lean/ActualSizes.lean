import WireShapes

namespace ActualSizes
open WireShapes

/- An estimate carries a physical predecessor on one buffer, complete
   carrier and payload partition, and exact slices for all subterms.
   Semantic lengths are bits. Low storage padding is not an item. -/
def Placed (out : Octets.Bytes) (x : Parts) : Prop :=
  ItemWrites.store (MeasuredRows.blank (extent x)) 0 (extent x) x.flatten =
      some (out,extent x) ∧
  out.length = BitSlice.count (extent x) ∧
  (∀ i, i < extent x ↔ ∃ f, f ∈ Partitions.fields 0 x ∧ PlacementProof.owns f i ∧
    ∀ g, g ∈ Partitions.fields 0 x → PlacementProof.owns g i → g = f) ∧
  ∀ pre b post : Bits, x.flatten = pre ++ (b ++ post) →
    BitSlice.slice out pre.length b.length = b

theorem place (x : Parts) : ∃ out, Placed out x := by
  let bs := MeasuredRows.blank (extent x)
  let p := Emission.Plan.payload (extent x) (BitSlice.pack x.flatten)
  have fit : 0 + (Emission.widths p).sum ≤ extent x := by simp [p,Emission.widths]
  have avail : extent x ≤ bs.length*8 := by
    rw [show bs = MeasuredRows.blank (extent x) from rfl,MeasuredRows.blank,List.length_replicate]
    have room := (BitSlice.storage (extent x)).1
    omega
  obtain ⟨out,h⟩ := Emission.exists_write (extent x) p bs 0
    (BitSlice.pack_valid x.flatten) fit (Nat.le_trans fit avail)
  have emit := (Emission.faithful _ _ _ _ _ _).mpr h
  rw [show 0 + (Emission.widths p).sum = extent x by simp [p,Emission.widths]] at emit
  change ItemWrites.store bs 0 (extent x) x.flatten = some (out,extent x) at emit
  obtain ⟨frame,cut⟩ := (ItemWrites.recorded _ _ _ _ _ _).mp emit
  refine ⟨out,emit,?_,Partitions.partition x,?_⟩
  · exact frame.2.2.2.1.trans (List.length_replicate)
  · intro pre b post part
    rw [BitSlice.slice,cut,part]
    simp [List.append_assoc]

theorem key (out : Octets.Bytes) (root : Parts) (placed : Placed out root)
    (keys : List Nat) (w : Nat) (a : Form) (x : Parts)
    (ok : Legal keys (.bindKey w a) x) (pre post : Bits)
    (owned : root.flatten = pre ++ (x.flatten ++ post)) :
    ∃ y, x = BitSlice.slice out pre.length w :: y ∧
      Legal (observe (BitSlice.slice out pre.length w) :: keys) a y := by
  rw [Legal] at ok
  obtain ⟨k,rfl,y,inside,rfl⟩ := ok
  have read := placed.2.2.2 pre k (y.flatten ++ post)
    (by simpa only [List.flatten_cons,List.append_assoc] using owned)
  rw [read]
  exact ⟨y,rfl,inside⟩

theorem scalar (out : Octets.Bytes) (root : Parts) (placed : Placed out root)
    (w v : Nat) (fits : Fits w v) (pre post : Bits)
    (owned : root.flatten = pre ++ (code w v ++ post)) :
    observe (BitSlice.slice out pre.length w) = v := by
  have read := placed.2.2.2 pre (code w v) post owned
  rw [show (code w v).length = w from ScalarOrder.digits_width _ _ _] at read
  rw [read]
  exact ScalarOrder.number_digits _ _ _ fits.2.2

theorem length_word (out : Octets.Bytes) (root : Parts) (placed : Placed out root)
    (keys : List Nat) (w u : Nat) (a : Form) (x : Parts)
    (ok : Legal keys (.frame w u a) x) (pre post : Bits)
    (owned : root.flatten = pre ++ (x.flatten ++ post)) :
    ∃ y, Legal keys a y ∧ x = pack w u y ∧
      extent x = w + extent y ∧
      observe (BitSlice.slice out pre.length w) * u = extent y := by
  rw [Legal] at ok
  obtain ⟨y,⟨inside,_,aligned,fit⟩,rfl⟩ := ok
  have read := scalar _ _ placed _ _ fit pre (y.flatten ++ post)
    (by simpa only [pack,List.flatten_cons,List.append_assoc] using owned)
  refine ⟨y,inside,rfl,?_,?_⟩
  · simp [extent,pack,code,ScalarOrder.digits_width]
  · rw [read,Nat.mul_comm]
    have h := Nat.mod_add_div (extent y) u
    rw [aligned,Nat.zero_add] at h
    exact h

theorem count_word (out : Octets.Bytes) (root : Parts) (placed : Placed out root)
    (keys : List Nat) (w l : Nat) (rows : List Mapped.Row) (a : Form) (x : Parts)
    (ok : Legal keys (.count w l rows a) x) (pre post : Bits)
    (owned : root.flatten = pre ++ (x.flatten ++ post)) :
    ∃ r ∈ rows, r.logical = l ∧ r.code = observe (BitSlice.slice out pre.length w) ∧
      ∃ xs : Group, xs.length = r.physical ∧ (∀ y ∈ xs, Legal keys a y) ∧
        x = code w r.code :: xs.flatten ∧
        Counted.walk (pre.length + extent x + post.length) post.length 0
          (pre.length+w) r.physical (xs.map extent) = some (pre.length+extent x) := by
  rw [Legal] at ok
  obtain ⟨r,mem,logical,fit,xs,len,inside,rfl⟩ := ok
  have read := scalar _ _ placed _ _ fit pre (xs.flatten.flatten ++ post)
    (by simpa only [List.flatten_cons,List.append_assoc] using owned)
  refine ⟨r,mem,logical,read.symm,xs,len,inside,rfl,?_⟩
  have eq : pre.length + extent (code w r.code :: xs.flatten) =
      pre.length+w + extent xs.flatten := by
    simp [extent,code,ScalarOrder.digits_width,Nat.add_assoc]
  rw [eq,← len]
  exact counted _ _ _ _ _ (Nat.le_refl _) (fun _ _ => Nat.zero_le _)

/- Retuning every copy of a named bound, even below binders and
   repetitions, cannot change that premise's independent projection. -/
def retune (target low high : Nat) : Form → Form
  | .absent => .absent
  | .blocked => .blocked
  | .raw ws => .raw ws
  | .pair a b => .pair (retune target low high a) (retune target low high b)
  | .bindKey w a => .bindKey w (retune target low high a)
  | .guardKey j v a b => .guardKey j v (retune target low high a) (retune target low high b)
  | .check i lo hi a =>
    if i = target then .check i low high (retune target low high a)
    else .check i lo hi (retune target low high a)
  | .frame w u a => .frame w u (retune target low high a)
  | .count w l rows a => .count w l rows (retune target low high a)
  | .exhaust cap a => .exhaust cap (retune target low high a)

theorem independent (target low high : Nat) (a : Form) :
    erase target (retune target low high a) = erase target a := by
  induction a with
  | check i lo hi a ih =>
    by_cases eq : i = target <;> simp [retune,erase,eq,ih]
  | _ => simp_all only [retune,erase]

theorem deletion (target : Nat) (a : Form) (keys : List Nat) (x : Parts)
    (ok : Legal keys a x) : Legal keys (erase target a) x := by
  induction a generalizing x keys with
  | absent | blocked | raw => exact ok
  | pair a b ha hb =>
    rw [Legal] at ok
    obtain ⟨l,left,r,right,rfl⟩ := ok
    rw [erase,Legal]
    exact ⟨l,ha _ _ left,r,hb _ _ right,rfl⟩
  | bindKey w a ih =>
    rw [Legal] at ok
    obtain ⟨k,len,y,inside,rfl⟩ := ok
    rw [erase,Legal]
    exact ⟨k,len,y,ih _ _ inside,rfl⟩
  | guardKey j v a b ha hb =>
    cases h : keys[j]? with
    | none => simp [Legal,h] at ok
    | some k =>
      by_cases eq : k = v
      · simp only [erase,Legal,h,if_pos eq] at ok ⊢
        exact ha _ _ ok
      · simp only [erase,Legal,h,if_neg eq] at ok ⊢
        exact hb _ _ ok
  | check i lo hi a ih =>
    rw [Legal] at ok
    rw [erase]
    split
    · exact ih _ _ ok.1
    · rw [Legal]
      exact ⟨ih _ _ ok.1,ok.2⟩
  | frame w u a ih =>
    rw [Legal] at ok
    obtain ⟨y,⟨inside,frame⟩,rfl⟩ := ok
    rw [erase,Legal]
    exact ⟨y,⟨ih _ _ inside,frame⟩,rfl⟩
  | count w l rows a ih =>
    rw [Legal] at ok
    obtain ⟨r,mem,log,fit,xs,len,inside,rfl⟩ := ok
    rw [erase,Legal]
    exact ⟨r,mem,log,fit,xs,len,fun y hy => ih _ _ (inside y hy),rfl⟩
  | exhaust cap a ih =>
    rw [Legal] at ok
    obtain ⟨xs,⟨inside,rest⟩,rfl⟩ := ok
    rw [erase,Legal]
    exact ⟨xs,⟨fun y hy => ih _ _ (inside y hy),rest⟩,rfl⟩

theorem maximum (target : Nat) (a : Form) (ne : sizes target a ≠ []) :
    ∃ x out, Legal [] (erase target a) x ∧ Placed out x ∧
      extent x = Extents.maximum (sizes target a) ∧
      (∀ y, Legal [] (erase target a) y → extent y ≤ extent x) ∧
      ∀ y, Legal [] a y → extent y ≤ extent x := by
  obtain ⟨x,ok,len⟩ := (projection _ _ _).mp (Extents.attained _ ne)
  obtain ⟨out,write⟩ := place x
  have upper : ∀ y, Legal [] (erase target a) y → extent y ≤ extent x := by
    intro y valid
    rw [len]
    exact Extents.upper _ _ ((projection _ _ _).mpr ⟨y,valid,rfl⟩)
  exact ⟨x,out,ok,write,len,upper,fun y h => upper y (deletion target _ _ _ h)⟩

/- A live child demanding zero cannot be combined with a parent
   whose actual bit is one. No occurrence can export a binding into
   its sibling, even when a zero-item count carrier is present. -/
def item : Form :=
  .bindKey 1 (.guardKey 0 1 (.guardKey 0 0 .absent .blocked) .blocked)

theorem key_control :
    let empty := Form.count 1 0 [⟨0,0,0⟩] item
    runs [] item = [] ∧ runs [] empty = [[[false]]] ∧
    runs [] (.pair empty (.guardKey 0 0 .absent .blocked)) = [] ∧
    runs [] (.count 1 1 [⟨1,1,1⟩] item) = [] ∧
    runs [] (.pair (.bindKey 1 .absent) (.guardKey 0 1 .absent .blocked)) = [] :=
  ⟨rfl,rfl,rfl,rfl,rfl⟩

theorem size_control :
    let checked := Form.check 19 0 1 (.raw [1,3])
    let list := Form.count 1 1 [⟨1,1,1⟩] checked
    let framed := Form.frame 3 1 list
    3 ∉ (runs [] checked).map extent ∧
    3 ∈ sizes 19 checked ∧ 2 ∉ sizes 19 checked ∧
    5 ∈ sizes 19 framed ∧ 7 ∈ sizes 19 framed ∧ 6 ∉ sizes 19 framed ∧
    Extents.maximum (sizes 19 framed) = 7 ∧
    Extents.maximum (sizes 20 framed) = 5 ∧
    sizes 19 (.exhaust 1 (.raw [0])) = [0] := by decide

end ActualSizes
