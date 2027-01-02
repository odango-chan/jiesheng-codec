import ItemWrites

namespace ItemHeaders
open TypedBody Receivers Occurrences Budget Sequences ItemSources

/- §§4.7.1–2. A key and a bit length are two separate unsigned C1
   acquisitions in this framing family. The parent passes the ceiling
   after reserving all remaining item minima and the suffix. No table,
   body, classification or local handler supplies the end. Word orders
   and width domains are certified per site. Fresh coverage for each
   read is relative to the earlier accesses of the same operation. -/
structure Scheme where
  key : ItemWrites.Word
  size : ItemWrites.Word
  keyValid : ScalarOrder.allowed key.order key.width = true ∧ 1 ≤ key.width ∧ key.width ≤ 64
  sizeValid : ScalarOrder.allowed size.order size.width = true ∧ 1 ≤ size.width ∧ size.width ≤ 64
  priority : Nat → Nat → Option Error

def sizeAt (d : Scheme) (p : Nat) := p + d.key.width
def bodyAt (d : Scheme) (p : Nat) := sizeAt d p + d.size.width

def read (w : ItemWrites.Word) (wire : Bits) (p : Nat) :=
  ScalarOrder.number w.order ((wire.drop p).take w.width)

def observed (d : Scheme) (wire : Bits) (p : Nat) : Header :=
  let k := read d.key wire p
  let n := read d.size wire (sizeAt d p)
  ⟨some k,bodyAt d p,bodyAt d p+n,d.priority p k⟩

def enter (p : Nat) : Prefixes.Event := ⟨p,zero,zero,Dynamic.fee (.boundary p)⟩

def acquire (fresh : Nat → Nat → Nat) (p w : Nat) : Prefixes.Event :=
  ⟨p,zero,zero,⟨fun dim => match dim with
    | .steps => w
    | .input => fresh p w
    | _ => 0,zero⟩⟩

def fees (d : Scheme) (fresh : Nat → Nat → Nat) (p : Nat) : List Prefixes.Event :=
  [enter p,acquire fresh p d.key.width,enter (sizeAt d p),
    acquire fresh (sizeAt d p) d.size.width,enter (bodyAt d p)]

def frame (d : Scheme) (fresh : Nat → Nat → Nat) (wire : Bits) (p q : Nat) : Program Header :=
  if q ≤ wire.length then
    .pay (enter p) fun _ =>
    if sizeAt d p ≤ q then
      .pay (acquire fresh p d.key.width) fun _ =>
      let k := read d.key wire p
      .pay (enter (sizeAt d p)) fun _ =>
      if bodyAt d p ≤ q then
        .pay (acquire fresh (sizeAt d p) d.size.width) fun _ =>
        let n := read d.size wire (sizeAt d p)
        .pay (enter (bodyAt d p)) fun _ =>
          if n ≤ q - bodyAt d p then
            .accept ⟨some k,bodyAt d p,bodyAt d p+n,d.priority p k⟩
          else .reject (.invalidBoundary (bodyAt d p))
      else .reject (.invalidBoundary (sizeAt d p))
    else .reject (.invalidBoundary p)
  else .reject (.short p)

theorem framed_iff (d : Scheme) (fresh : Nat → Nat → Nat) (wire : Bits) (p q : Nat)
    (h : Header) :
    (Funding.reference (frame d fresh wire p q)).2 = .ok h ↔
    q ≤ wire.length ∧ (observed d wire p).stop ≤ q ∧ h = observed d wire p := by
  have bound : (observed d wire p).stop =
      bodyAt d p + read d.size wire (sizeAt d p) := rfl
  have advance : sizeAt d p ≤ bodyAt d p := Nat.le_add_right _ _
  by_cases avail : q ≤ wire.length
  · by_cases key : sizeAt d p ≤ q
    · by_cases len : bodyAt d p ≤ q
      · by_cases fit : read d.size wire (sizeAt d p) ≤ q - bodyAt d p
        · have last : (observed d wire p).stop ≤ q := by omega
          have success : (Funding.reference (frame d fresh wire p q)).2 =
              .ok (observed d wire p) := by
            simp only [frame,if_pos avail,Funding.reference,if_pos key,if_pos len,if_pos fit] <;> rfl
          rw [success]
          simp [avail,last,eq_comm]
        · have last : ¬ (observed d wire p).stop ≤ q := by omega
          simp [frame,avail,key,len,fit,Funding.reference,last]
      · have last : ¬ (observed d wire p).stop ≤ q := by omega
        simp [frame,avail,key,len,Funding.reference,last]
    · have last : ¬ (observed d wire p).stop ≤ q := by omega
      simp [frame,avail,key,Funding.reference,last]
  · simp [frame,avail,Funding.reference]

theorem billed (d : Scheme) (fresh : Nat → Nat → Nat) (wire : Bits) (p q : Nat) (h : Header)
    (ok : (Funding.reference (frame d fresh wire p q)).2 = .ok h) :
    Funding.reference (frame d fresh wire p q) = (fees d fresh p,.ok h) := by
  obtain ⟨avail,stop,rfl⟩ := (framed_iff _ _ _ _ _ _).mp ok
  change bodyAt d p + read d.size wire (sizeAt d p) ≤ q at stop
  have len : bodyAt d p ≤ q := by omega
  have key := Nat.le_trans (Nat.le_add_right (sizeAt d p) d.size.width) len
  have fit : read d.size wire (sizeAt d p) ≤ q - bodyAt d p := by omega
  simp only [frame,if_pos avail,Funding.reference,if_pos key,if_pos len,if_pos fit] <;> rfl

theorem clipped (w : ItemWrites.Word) (wire : Bits) (p q : Nat)
    (fit : p+w.width ≤ q) : read w (wire.take q) p = read w wire p := by
  unfold read
  rw [List.drop_take,List.take_take,Nat.min_eq_left (show w.width ≤ q-p by omega)]

theorem measured (d : Scheme) (fresh : Nat → Nat → Nat) (wire : Bits) (p q : Nat)
    (h : Header)
    (ok : (Funding.reference (frame d fresh (wire.take q) p q)).2 = .ok h) :
    h = observed d wire p ∧ p < h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ q ∧ q ≤ wire.length := by
  obtain ⟨avail,stop,rfl⟩ := (framed_iff _ _ _ _ _ _).mp ok
  have size : sizeAt d p + d.size.width ≤ q := Nat.le_trans (Nat.le_add_right _ _) stop
  have key : p + d.key.width ≤ q := Nat.le_trans (Nat.le_add_right _ d.size.width) size
  have pos := d.keyValid.2.1
  rw [List.length_take] at avail
  refine ⟨?_,?_,Nat.le_add_right _ _,stop,by omega⟩
  · unfold observed
    rw [clipped _ _ _ _ key,clipped _ _ _ _ size]
  · change p < p + d.key.width + d.size.width
    omega

variable {A : Type}
def install (d : Scheme) (r : Descriptor A) : Descriptor A :=
  {r with frame := fun wire _ p q _ => frame d r.fresh wire p q}

theorem blocked (d : Scheme) (r : Descriptor A) (wire : Bits) (lim : Vector) (i : Nat)
    (s : MappedRun.Cursor Value A)
    (cut : wire.length < s.cap ∨ s.cap < (observed d wire s.pos).stop) :
    ∀ t xs, runOne lim (receiver (install d r) wire) i s ≠ .ok t xs := by
  intro t xs ok
  obtain ⟨_,_,⟨_,h,head,_⟩,_⟩ := (admitted _ _ _ _ _ _).mp ok
  obtain ⟨rfl,_,_,fit,avail⟩ := measured d r.fresh wire s.pos s.cap h head
  omega

def Bounded (d : Scheme) (r : Descriptor A) (wire : Bits) (cap suffix a rest : Nat)
    (x : Item Value) : Prop :=
  let h := observed d wire x.start
  ∃ q, Counted.ceiling x.start cap suffix rest a = some q ∧
    x.key = h.key ∧ x.stop = h.stop ∧ x.start < h.body ∧ h.body ≤ x.stop ∧
    x.stop ≤ q ∧ q ≤ wire.length ∧
    Funding.reference (frame d r.fresh (wire.take q) x.start q) = (fees d r.fresh x.start,.ok h)

theorem one (d : Scheme) (r : Descriptor A) (wire : Bits) (i p q cap suffix a rest : Nat)
    (o : Store Value A) (entry : Receipt Value A)
    (reserve : q + rest*a + suffix = cap)
    (tr : Transition (receiver (install d r) wire) i p q o entry) :
    Bounded d r wire cap suffix a rest entry.item := by
  obtain ⟨_,h,head,_,eff⟩ := tr
  obtain ⟨same,pos,lo,hi,avail⟩ := measured d r.fresh wire p q h head
  have charged := billed d r.fresh (wire.take q) p q h head
  have budget := (Counted.ceiling_exact p cap suffix rest a q).mpr ⟨by omega,reserve⟩
  subst h
  generalize choice : classify (receiver (install d r) wire).policy p
    (observed d wire p) o.committed = route at eff
  cases eff <;> exact ⟨q,budget,rfl,rfl,pos,lo,hi,avail,charged⟩

theorem calls (d : Scheme) (r : Descriptor A) (wire : Bits) (lim : Vector) (suffix a : Nat)
    (ws : List Nat) (i : Nat) (s t : MappedRun.Cursor Value A) (xs : List Dynamic.Event)
    (hist : Dynamic.Calls lim suffix a (runOne lim (receiver (install d r) wire)) ws i s t xs) :
    ∃ items, t.staged.committed = s.staged.committed ++ items ∧
      ∀ n x, items[n]? = some x → Bounded d r wire s.cap suffix a (ws.length-(n+1)) x := by
  induction ws generalizing i s xs with
  | nil =>
    rw [Dynamic.Calls] at hist
    obtain ⟨rfl,rfl⟩ := hist
    exact ⟨[],by simp,by simp⟩
  | cons w ws ih =>
    rw [Dynamic.Calls] at hist
    obtain ⟨q,u,ys,zs,reserve,_,run,_,_,tail,_⟩ := hist
    obtain ⟨_,receipt,tr,rfl,_⟩ := (admitted _ _ _ _ _ _).mp run
    obtain ⟨items,eq,valid⟩ := ih (i+1) _ zs tail
    refine ⟨receipt.item :: items,?_,?_⟩
    · simpa only [update,Dynamic.narrow,List.append_assoc,List.singleton_append] using eq
    · intro n x hit
      cases n with
      | zero =>
        have atHead : receipt.item = x := Option.some.inj hit
        rw [← atHead,List.length_cons,Nat.add_sub_cancel]
        exact one d r wire i s.pos q s.cap suffix a ws.length _ _ reserve tr
      | succ n =>
        rw [List.length_cons,show ws.length+1-(n+1+1) = ws.length-(n+1) by omega]
        exact valid n x hit

theorem counted_headers (d : Scheme) (r : Descriptor A) (wire : Bits) (lim : Vector)
    (suffix a count : Nat) (s t : MappedRun.Cursor Value A) (xs : List Dynamic.Event)
    (fresh : s.staged.committed = [])
    (ok : Dynamic.counted lim suffix a (runOne lim (receiver (install d r) wire))
      count 0 s = .ok t xs) :
    Justified (install d r) wire s.staged.facts t.staged.committed ∧
    ∀ n x, t.staged.committed[n]? = some x →
      Bounded d r wire s.cap suffix a (count-(n+1)) x := by
  obtain ⟨ws,len,_,_,hist⟩ := (Dynamic.paid_path _ _ _ _ _ _ _ _ _).mp ok
  obtain ⟨items,eq,valid⟩ := calls _ _ _ _ _ _ _ _ _ _ _ hist
  refine ⟨counted_run _ _ _ _ _ _ _ _ _ fresh ok,?_⟩
  rw [eq,fresh,List.nil_append,← len]
  exact valid

theorem read_back (w : ItemWrites.Word) (n : Nat) (pre post : Bits) (fit : n < 2^w.width) :
    read w (pre ++ (ItemWrites.digits w n ++ post)) pre.length = n := by
  have size : (ItemWrites.digits w n).length = w.width := ScalarOrder.digits_width _ _ _
  unfold read
  rw [List.drop_left,← size,List.take_left]
  exact ScalarOrder.number_digits _ _ _ fit

theorem sent_head (d : Scheme) (fmt : ItemWrites.Format) (x : ItemWrites.Request)
    (k : Nat) (pre post : Bits)
    (key : fmt.key x.field = some d.key) (size : fmt.size x.field = some d.size)
    (actual : x.key = some k) (good : ItemWrites.valid fmt x = true) :
    let h := observed d (pre ++ (ItemWrites.part fmt x ++ post)) pre.length
    h.key = some k ∧ h.body = pre.length + (ItemWrites.header fmt x).length ∧
      h.stop = pre.length + (ItemWrites.part fmt x).length := by
  have bounds : k < 2^d.key.width ∧ x.value.flatten.length < 2^d.size.width := by
    simp only [ItemWrites.valid,key,actual,size,ItemWrites.fits,Bool.and_eq_true,
      decide_eq_true_eq] at good
    exact ⟨good.1.1.2.2.2,good.1.2.2.2.2⟩
  have rep : ItemWrites.header fmt x =
      ItemWrites.digits d.key k ++ ItemWrites.digits d.size x.value.flatten.length := by
    simp [ItemWrites.header,key,size,actual]
  have span : (ItemWrites.header fmt x).length = d.key.width + d.size.width := by
    rw [rep,List.length_append,ItemWrites.digits,ItemWrites.digits,
      ScalarOrder.digits_width,ScalarOrder.digits_width]
  have alias : read d.key (pre ++ (ItemWrites.part fmt x ++ post)) pre.length = k := by
    simp only [ItemWrites.part,rep,List.append_assoc]
    exact read_back _ _ _ _ bounds.1
  have len : read d.size (pre ++ (ItemWrites.part fmt x ++ post)) (sizeAt d pre.length) =
      x.value.flatten.length := by
    have earlier : sizeAt d pre.length = (pre ++ ItemWrites.digits d.key k).length := by
      rw [List.length_append,ItemWrites.digits,ScalarOrder.digits_width]
      rfl
    rw [earlier]
    have h := read_back d.size _ (pre ++ ItemWrites.digits d.key k)
      (x.value.flatten ++ post) bounds.2
    simpa only [ItemWrites.part,rep,List.append_assoc] using h
  dsimp only [observed]
  rw [alias,len,ItemWrites.part,List.length_append,span]
  simp [bodyAt,sizeAt,Nat.add_assoc]

/- Three adjacent four-bit items. The first known item fails its own
   test. The second has a legal value, but the first rank is gone.
   The third uses an unrecognized key. The single protected bit is
   outside all three calls. -/
def sample : Scheme :=
  ⟨⟨⟨false,false⟩,1⟩,⟨⟨false,false⟩,2⟩,by decide,by decide,fun _ _ => none⟩

def exampleSite : Descriptor Nat where
  policy := {samplePolicy with
    known := fun key => if key = some 1 then some 2 else none
    unknown := fun _ _ => .ignore 17 91
    excess := fun _ => some (99,75)}
  frame := fun wire _ p q _ => frame sample (fun p w => (p+w+7)/8 - (p+7)/8) wire p q
  inspect := fun _ p _ => enter p
  table := fun _ => [⟨41,7,123,.field 1 [[true]]⟩]
  fresh := fun p w => (p+w+7)/8 - (p+7)/8
  evidence := fun _ x => enter x.start
  zeroCode := 15

def exampleWire : Bits :=
  [true,false,true,false, true,false,true,true, false,false,true,true, true]

def exampleLedger : List (Item Value) :=
  [⟨some 2,some 1,0,4,.skip 13 7⟩,
   ⟨some 2,some 1,4,8,.skip 99 75⟩,
   ⟨none,some 0,8,12,.skip 17 91⟩]

theorem sample_receipts :
    let site := receiver exampleSite exampleWire
    let o : Store Value Nat := ⟨[],6⟩
    let a := exampleLedger.take 1
    let b := exampleLedger.take 2
    (Funding.reference (request site 0 0 4 o)).2 =
      .ok ⟨⟨some 2,some 1,0,4,.skip 13 7⟩,6⟩ ∧
    (Funding.reference (request site 1 4 8 ⟨a,6⟩)).2 =
      .ok ⟨⟨some 2,some 1,4,8,.skip 99 75⟩,6⟩ ∧
    (Funding.reference (request site 2 8 12 ⟨b,6⟩)).2 =
      .ok ⟨⟨none,some 0,8,12,.skip 17 91⟩,6⟩ ∧
    (Funding.reference (request site 0 0 3 o)).2 = .error (.invalidBoundary 3) ∧
    (Funding.reference (request site 0 0 14 o)).2 = .error (.short 0) ∧
    Projection.project 2 0 exampleLedger = [] ∧ rank 2 exampleLedger = 3 :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

end ItemHeaders
