import WireLedger
import Funding
import Marker

namespace ProbeLoop
open Budget Sequences WireLedger

/- R3. The independent envelope includes any parent-owned marker.
   Width, scalar order, fixed value and the immediate successor in
   parent mode are checked at the site. A probe is an actual C1 peek.
   A hit at the physical limit still succeeds. No scan at interior bits. -/
structure Plan where
  marker : Marker.Bits
  positive : 0 < marker.length
  bounded : marker.length ≤ 64
  parent : Bool
  maxPos : Nat
  probeId : Nat
  readId : Nat
  excessCode : Nat

abbrev Action := Dynamic.Action View
abbrev Cursor := State View Book

def peek (lim : Vector) (p : Plan) : Action :=
  action lim p.maxPos p.probeId (.peek 0 p.marker.length)

def takeMarker (lim : Vector) (p : Plan) : Action :=
  action lim p.maxPos p.readId (.read p.marker.length)

def transfer (lim : Vector) (p : Plan) : Action :=
  if p.parent then fun s => .ok s [] else takeMarker lim p

def enterItem (lim : Vector) (item : Nat → Action) (i : Nat) : Action := fun s =>
  Dynamic.invoke lim (.instanceAt i s.pos) s.cap 1 false (item i) s

def receive (lim : Vector) (p : Plan) (item : Nat → Action) :
    Nat → Nat → Action
  | 0, _, s =>
    Sequences.bind (peek lim p s) fun u =>
      if u.staged.1.value = p.marker then transfer lim p u
      else .fail (.child u.pos p.excessCode) u.book []
  | k+1, i, s =>
    Sequences.bind (peek lim p s) fun u =>
      if u.staged.1.value = p.marker then transfer lim p u
      else Sequences.bind (enterItem lim item i u) (receive lim p item k (i+1))

def remaining (s : Cursor) := (BitSlice.stream s.staged.1.data).drop s.pos

theorem peeks (lim : Vector) (p : Plan) (s u : Cursor) (xs : List Dynamic.Event)
    (ok : peek lim p s = .ok u xs) :
    u.pos = s.pos ∧ u.cap = s.cap ∧ u.staged.1.data = s.staged.1.data ∧
    u.staged.1.value = (remaining s).take p.marker.length ∧
    p.marker.length ≤ (remaining s).length ∧
    u.book.current .steps = s.book.current .steps + p.marker.length ∧
    u.book.current .instances = s.book.current .instances := by
  unfold peek at ok
  obtain ⟨fit,_,rfl,_⟩ := (success _ _ _ _ _ _ _).mp ok
  have h := BitSlice.slice_size s.staged.1.data s.pos p.marker.length fit.2.2
  rw [BitSlice.slice,List.length_take] at h
  exact ⟨rfl,rfl,rfl,rfl,Nat.le_trans (Nat.le_of_eq h.symm) (Nat.min_le_right _ _),rfl,rfl⟩

theorem limiting_miss (lim : Vector) (p : Plan) (item : Nat → Action) (i : Nat)
    (s u : Cursor) (xs : List Dynamic.Event) (ok : peek lim p s = .ok u xs)
    (miss : (remaining s).take p.marker.length ≠ p.marker) :
    receive lim p item 0 i s = .fail (.child s.pos p.excessCode) u.book xs := by
  obtain ⟨pos,_,_,bits,_⟩ := peeks _ _ _ _ _ ok
  simp [receive,ok,Sequences.bind,bits,miss,pos,prepend]

theorem probe_failure (lim : Vector) (p : Plan) (item : Nat → Action) (k i : Nat)
    (s : Cursor) (d : Dynamic.Fault) (b : Book) (xs : List Dynamic.Event)
    (bad : peek lim p s = .fail d b xs) :
    receive lim p item k i s = .fail d b xs := by
  cases k <;> simp [receive,bad,Sequences.bind]

theorem access_ok (lim : Vector) (maxPos id : Nat) (j : Access.Job)
    (s t : Cursor) (xs : List Dynamic.Event) (ok : action lim maxPos id j s = .ok t xs) :
    Access.step lim maxPos j (enter s) =
      .ok (enter t) [Access.hit s.pos j] := by
  obtain ⟨fit,bill,rfl,_⟩ := (success _ _ _ _ _ _ _).mp ok
  exact (Access.accepted _ _ _ _ _ _).mpr ⟨fit,bill,rfl,rfl⟩

/- Applies to either the owner or the registered immediate successor
   run on the same ledger. No second coverage charge. -/
theorem single_coverage (lim : Vector) (p : Plan) (s u t : Cursor)
    (xs ys : List Dynamic.Event) (probe : peek lim p s = .ok u xs)
    (read : takeMarker lim p u = .ok t ys) :
    u.pos = s.pos ∧ t.pos = s.pos + p.marker.length ∧ t.staged.1.value = u.staged.1.value ∧
      t.book.current .input = u.book.current .input ∧
      t.book.current .steps = s.book.current .steps + p.marker.length + p.marker.length :=
  Access.peek_then_read lim p.maxPos p.marker.length (enter s) (enter u) (enter t) _ _
    (access_ok _ _ _ _ _ _ _ probe) (access_ok _ _ _ _ _ _ _ read)

def advance (p : Plan) := if p.parent then 0 else p.marker.length

theorem transfer_end (lim : Vector) (p : Plan) (u t : Cursor) (ys : List Dynamic.Event)
    (ok : transfer lim p u = .ok t ys) :
    t.pos = u.pos + advance p ∧ t.cap = u.cap ∧ t.staged.1.data = u.staged.1.data ∧
      t.book.current .instances = u.book.current .instances := by
  cases h : p.parent with
  | true =>
    simp [transfer,h] at ok
    obtain ⟨rfl,rfl⟩ := ok
    simp [advance,h]
  | false =>
    simp [transfer,h,takeMarker] at ok
    obtain ⟨_,_,rfl,_⟩ := (success _ _ _ _ _ _ _).mp ok
    simp only [advance,h]
    exact ⟨rfl,rfl,rfl,rfl⟩

def Hit (p : Plan) (k i : Nat) (s t : Cursor) : Prop :=
  ∃ ws : List Nat, ws.length ≤ k ∧ (∀ w ∈ ws, 0 < w) ∧
    Marker.seek p.marker (i+k) ws (remaining s) i s.pos =
      .hit (i+ws.length) (s.pos+ws.sum) ∧
    t.pos = s.pos+ws.sum+advance p ∧ t.cap = s.cap ∧ t.staged.1.data = s.staged.1.data ∧
    s.book.current .instances + ws.length ≤ t.book.current .instances

theorem zero_misses (lim : Vector) (p : Plan) (k i : Nat) (s u t : Cursor)
    (xs ys : List Dynamic.Event) (probe : peek lim p s = .ok u xs)
    (hit : u.staged.1.value = p.marker) (ok : transfer lim p u = .ok t ys) :
    Hit p k i s t := by
  obtain ⟨pos,cap,data,bits,full,_,count⟩ := peeks _ _ _ _ _ probe
  obtain ⟨endPos,bound,kept,instances⟩ := transfer_end _ _ _ _ _ ok
  exact ⟨[],Nat.zero_le _,by simp,
    by simp [Marker.seek,Nat.not_lt.mpr full,bits.symm.trans hit],
    by simp [endPos,pos],bound.trans cap,kept.trans data,
    Nat.le_of_eq (instances.trans count).symm⟩

/- Only a successful item may advance. The input is immutable and
   already present through the admitted enclosing cap. -/
def Immutable (item : Nat → Action) : Prop :=
  ∀ i s t xs, item i s = .ok t xs → t.staged.1.data = s.staged.1.data

theorem positions (lim : Vector) (p : Plan) (item : Nat → Action)
    (unchanged : Immutable item) (paid : ∀ i, Transaction.Sound (item i))
    (k i : Nat) (s t : Cursor) (xs : List Dynamic.Event)
    (bound : s.cap ≤ s.staged.1.data.length * 8)
    (ok : receive lim p item k i s = .ok t xs) : Hit p k i s t := by
  induction k generalizing i s xs with
  | zero =>
    rw [receive] at ok
    obtain ⟨u,ys,zs,probe,rest,_⟩ := (bind_ok_iff _ _ _ _).mp ok
    split at rest
    · rename_i hit
      exact zero_misses _ _ _ _ _ _ _ _ _ probe hit rest
    · contradiction
  | succ k ih =>
    rw [receive] at ok
    obtain ⟨u,ys,zs,probe,rest,_⟩ := (bind_ok_iff _ _ _ _).mp ok
    split at rest
    · rename_i hit
      exact zero_misses _ _ _ _ _ _ _ _ _ probe hit rest
    · rename_i miss
      obtain ⟨pos,cap,data,bits,full,_,inst⟩ := peeks _ _ _ _ _ probe
      obtain ⟨v,_,tail,first,later,_⟩ := (bind_ok_iff _ _ _ _).mp rest
      unfold enterItem at first
      obtain ⟨_,_,child,_,call,⟨lo,hi,_⟩,_,rfl,_⟩ := (Dynamic.granted _ _ _ _ _ _ _ _ _).mp first
      have content : child.staged.1.data = s.staged.1.data := (unchanged _ _ _ _ call).trans data
      have instOk := ((paid i).2 (Dynamic.narrow u (.instanceAt i u.pos) u.cap) .instances).1 rfl
      rw [call] at instOk
      change u.book.current .instances + 1 ≤ child.book.current .instances at instOk
      obtain ⟨ws,len,low,found,fin,limit,preserved,charges⟩ := ih (i+1) _ tail
        (show u.cap ≤ child.staged.1.data.length * 8 by rw [cap,content]; exact bound) later
      change u.pos + 1 ≤ child.pos at lo
      change t.pos = child.pos + ws.sum + advance p at fin
      change child.book.current .instances + ws.length ≤ t.book.current .instances at charges
      let w := child.pos-s.pos
      have plus : s.pos+w = child.pos := by unfold w; omega
      have width : 0 < w ∧ w ≤ (remaining s).length := by
        unfold w remaining BitSlice.stream
        rw [List.length_drop,Octets.view_size]
        omega
      refine ⟨w :: ws,Nat.succ_le_succ len,List.forall_mem_cons.mpr ⟨width.1,low⟩,
        ?_,by rw [List.sum_cons,← Nat.add_assoc,plus,fin],limit.trans cap,
        preserved.trans content,by rw [List.length_cons]; omega⟩
      have no : (remaining s).take p.marker.length ≠ p.marker := fun e => miss (bits.trans e)
      have drop : (remaining s).drop w = remaining {child with cap := u.cap} := by
        simp only [remaining,content,List.drop_drop,plus]
      rw [Marker.seek,if_neg (Nat.not_lt.mpr full),if_neg no,if_neg (by omega),if_pos width,
        drop,plus,List.length_cons,List.sum_cons,← Nat.add_assoc s.pos w,plus,
        show i+(k+1) = i+1+k by omega,show i+(ws.length+1) = i+1+ws.length by omega]
      exact found

theorem bind_sound (f g : Action) (a : Transaction.Sound f) (b : Transaction.Sound g) :
    Transaction.Sound (fun s => Sequences.bind (f s) g) := by
  constructor
  · intro s t xs bound ok
    obtain ⟨u,ys,zs,first,last,_⟩ := (bind_ok_iff _ _ _ _).mp ok
    obtain ⟨lo,hi,cap⟩ := a.1 _ _ _ bound first
    obtain ⟨lo',hi',cap'⟩ := b.1 _ _ _ hi last
    exact ⟨Nat.le_trans lo lo',hi',cap'.trans cap⟩
  · intro s
    have keep := a.2 s
    dsimp only
    cases eq : f s with
    | fail => rw [eq] at keep; exact keep
    | ok u xs =>
      rw [eq] at keep
      apply Transaction.chain (b := u.book) keep
      change Transaction.Keeps u.book (Transaction.spent (prepend xs (g u)))
      have tail := b.2 u
      cases h : g u <;> rw [h] at tail <;> exact tail

theorem branch_sound (p : Plan) (f g : Action)
    (a : Transaction.Sound f) (b : Transaction.Sound g) :
    Transaction.Sound (fun u => if u.staged.1.value = p.marker then f u else g u) := by
  constructor
  · intro s t xs bound ok
    dsimp only at ok
    split at ok
    · exact a.1 _ _ _ bound ok
    · exact b.1 _ _ _ bound ok
  · intro s
    dsimp only
    split
    · exact a.2 s
    · exact b.2 s

theorem sound_receive (lim : Vector) (p : Plan) (item : Nat → Action)
    (paid : ∀ i, Transaction.Sound (item i)) (k i : Nat) :
    Transaction.Sound (receive lim p item k i) := by
  have stop : Transaction.Sound (transfer lim p) := by
    unfold transfer
    split
    · constructor
      · intro s t xs fit ok
        obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
        exact ⟨Nat.le_refl _,fit,rfl⟩
      · exact fun _ => Transaction.stable _
    · exact WireLedger.sound _ _ _ _
  have probe : Transaction.Sound (peek lim p) := WireLedger.sound _ _ _ _
  induction k generalizing i with
  | zero =>
    let fail : Action := fun u => .fail (.child u.pos p.excessCode) u.book []
    have bad : Transaction.Sound fail :=
      ⟨by intro s t xs fit ok; contradiction,fun _ => Transaction.stable _⟩
    exact bind_sound _ _ probe (branch_sound p _ _ stop bad)
  | succ k ih =>
    have attempt : Transaction.Sound (enterItem lim item i) := by
      constructor
      · intro s t xs fit ok
        exact (Dynamic.invoke_sound lim (.instanceAt i s.pos) s.cap 1 false _
          (paid i)).1 s t xs fit ok
      · intro s
        exact (Dynamic.invoke_sound lim (.instanceAt i s.pos) s.cap 1 false _ (paid i)).2 s
    exact bind_sound _ _ probe (branch_sound p _ _ stop (bind_sound _ _ attempt (ih (i+1))))

/- Send, after checking physical cardinality and staging all positive
   item spans. Validate the complete windows, never the value bodies.
   Even the final constant window incurs w steps. No output charge
   occurs in this validation pass. -/
def window (p : Plan) (pos : Nat) : Prefixes.Event :=
  ⟨pos,zero,zero,⟨fun d => if d = .steps then p.marker.length else 0,zero⟩⟩

def validate (p : Plan) : List Marker.Bits → Nat → Funding.Program Unit Nat
  | [], pos => .pay (window p pos) (fun _ => .accept ())
  | x :: xs, pos => .pay (window p pos) fun _ =>
    if (x ++ (xs.flatten ++ p.marker)).take p.marker.length = p.marker
    then .reject pos else validate p xs (pos+x.length)

theorem valid_iff (p : Plan) (items : List Marker.Bits) (pos : Nat) :
    (Funding.reference (validate p items pos)).2 = .ok () ↔ Marker.Clear p.marker items := by
  induction items generalizing pos with
  | nil => exact iff_of_true rfl (Marker.clear_nil _)
  | cons x xs ih =>
    rw [Marker.clear_cons]
    by_cases early : (x ++ (xs.flatten ++ p.marker)).take p.marker.length = p.marker
    · simp [validate,Funding.reference,early]
    · simp [validate,Funding.reference,early,ih]

inductive Earliest (p : Plan) : List Marker.Bits → Nat → Nat → Prop where
  | here {x : Marker.Bits} {xs : List Marker.Bits} {pos : Nat} : (x ++ (xs.flatten ++ p.marker)).take p.marker.length = p.marker →
      Earliest p (x :: xs) pos pos
  | later {x : Marker.Bits} {xs : List Marker.Bits} {pos q : Nat} : (x ++ (xs.flatten ++ p.marker)).take p.marker.length ≠ p.marker →
      Earliest p xs (pos+x.length) q → Earliest p (x :: xs) pos q

theorem earliest_iff (p : Plan) (items : List Marker.Bits) (pos q : Nat) :
    (Funding.reference (validate p items pos)).2 = .error q ↔ Earliest p items pos q := by
  constructor
  · intro bad
    induction items generalizing pos with
    | nil => contradiction
    | cons x xs ih =>
      by_cases early : (x ++ (xs.flatten ++ p.marker)).take p.marker.length = p.marker
      · simp [validate,Funding.reference,early] at bad
        subst q
        exact .here early
      · apply Earliest.later early
        exact ih _ (by simpa [validate,Funding.reference,early] using bad)
  · intro found
    induction found with
    | here early => simp [validate,Funding.reference,early]
    | later clear _ ih => simp [validate,Funding.reference,clear,ih]

theorem work (p : Plan) (items : List Marker.Bits) (pos : Nat) (s : Book)
    (ok : Marker.Clear p.marker items) :
    let trace := (Funding.reference (validate p items pos)).1
    trace.length = items.length+1 ∧
    (Prefixes.finish s trace).current .steps =
      s.current .steps + (items.length+1)*p.marker.length ∧
    (Prefixes.finish s trace).current .output = s.current .output ∧
    (Prefixes.finish s trace).current .instances = s.current .instances := by
  induction items generalizing pos s with
  | nil =>
    exact ⟨rfl,by rw [List.length_nil,Nat.zero_add,Nat.one_mul] <;> rfl,rfl,rfl⟩
  | cons x xs ih =>
    obtain ⟨clear,rest⟩ := (Marker.clear_cons _ _ _).mp ok
    obtain ⟨len,steps,output,inst⟩ := ih (pos+x.length) (Prefixes.next s (window p pos)) rest
    simp only [validate,Funding.reference,if_neg clear,List.length_cons,Prefixes.finish]
    refine ⟨by rw [len],?_,output,inst⟩
    rw [steps,Nat.add_mul (xs.length+1) 1,Nat.one_mul]
    change s.current .steps + p.marker.length + (xs.length+1)*p.marker.length = _
    omega

theorem send_ready (p : Plan) (items : List Marker.Bits) (pos : Nat)
    (lim : Vector) (s b : Book) :
    Funding.actual lim s (validate p items pos) = (b,.result (.ok ())) ↔
      let trace := (Funding.reference (validate p items pos)).1
      (∀ d, Prefixes.required s trace d ≤ lim d) ∧ Prefixes.finish s trace = b ∧
      Marker.Clear p.marker items := by
  rw [Funding.result_iff,valid_iff]

theorem send_marker_fit (p : Plan) (items : List Marker.Bits) (pos limit : Nat)
    (lim : Vector) (s b : Book) (positive : ∀ x ∈ items, 0 < x.length)
    (within : items.length ≤ limit)
    (ok : Funding.actual lim s (validate p items pos) = (b,.result (.ok ()))) :
    Marker.seek p.marker limit (items.map List.length) (items.flatten ++ p.marker) 0 pos =
      .hit items.length (pos+items.flatten.length) ∧
    b.current .steps = s.current .steps + (items.length+1)*p.marker.length ∧
    b.current .output = s.current .output ∧ b.current .instances = s.current .instances := by
  obtain ⟨_,rfl,clear⟩ := (send_ready _ _ _ _ _ _).mp ok
  refine ⟨?_,(work _ _ _ _ clear).2⟩
  simpa only [Nat.zero_add] using
    (Marker.seek_iff p.marker limit items 0 pos positive (by simpa using within)).mpr clear

theorem first_collision (p : Plan) (items : List Marker.Bits) (pos q : Nat)
    (lim : Vector) (s b : Book) :
    Funding.actual lim s (validate p items pos) = (b,.result (.error q)) ↔
      let trace := (Funding.reference (validate p items pos)).1
      (∀ d, Prefixes.required s trace d ≤ lim d) ∧ Prefixes.finish s trace = b ∧
      Earliest p items pos q := by
  rw [Funding.result_iff,earliest_iff]

theorem cross_item :
    let m : Plan := ⟨[true,true,true],by decide,by decide,false,64,1,2,3⟩
    (Funding.reference (validate m [[false],[true],[true]] 7)).2 = .error 8 ∧
    (Funding.reference (validate m [[false],[false]] 7)).2 = .ok () ∧
    (Funding.reference (validate m [] 7)).1.length = 1 :=
  ⟨rfl,rfl,rfl⟩

end ProbeLoop
