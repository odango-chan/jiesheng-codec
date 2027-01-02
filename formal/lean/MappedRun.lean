import EndLoop
import Mapped

namespace MappedRun
open Sequences Budget Receivers Occurrences

/- §§4.4.3 and 4.7.2. The operation has separately resolved its row,
   paid for that lookup and validated the physical/logical domains.
   Physical frames are followed by the charged projected SIZE check.
   These plans materialize the kept count during projection. -/
variable {V A : Type}
abbrev Cursor (V A : Type) := State (Store V A) Book

def widths (items : List (Item V)) := items.map (fun x => x.stop - x.start)

theorem spans (site : Site V A) (i p q : Nat) (o t : Store V A)
    (ws : List Nat) (items : List (Item V)) (xs : List Dynamic.Event)
    (hist : History site i p o ws q t items xs) :
    Mapped.contiguous p items = true ∧ widths items = ws ∧ q = p+ws.sum := by
  induction hist with
  | done => exact ⟨rfl,rfl,rfl⟩
  | @step i p cap o w ws q t items events r trans stop _ ih =>
    obtain ⟨start,_,_⟩ := transition_span _ _ _ _ _ _ trans
    obtain ⟨contig,len,finish⟩ := ih
    refine ⟨?_,?_,by rw [List.sum_cons]; omega⟩
    · rw [Mapped.contiguous,contig]
      simp [start,stop]
    · rw [widths,List.map_cons,start,stop,Nat.add_sub_cancel_left,← len] <;> rfl

def check : Demand := ⟨fun d => if d = .steps then 1 else 0,zero⟩

def size (lim : Vector) (bounds : Counted.Interval) (code : Nat) :
    Dynamic.Action (Store V A) := fun s =>
  match Budget.scan lim s.book check order with
  | some d => .fail (.denied s.pos d) s.book []
  | none =>
    let b := commit s.book check
    if Counted.within bounds (kept s.staged.committed).length then
      .ok {s with book := b} []
    else .fail (.child s.pos code) b []

theorem size_ok (lim : Vector) (bounds : Counted.Interval) (code : Nat)
    (s t : Cursor V A) (xs : List Dynamic.Event) :
    size lim bounds code s = .ok t xs ↔
      (∀ d, need s.book check d ≤ lim d) ∧
      Counted.within bounds (kept s.staged.committed).length = true ∧
      t = {s with book := commit s.book check} ∧ xs = [] := by
  rw [← grant]
  cases e : Budget.scan lim s.book check order with
  | some => simp [size,e]
  | none =>
    cases v : Counted.within bounds (kept s.staged.committed).length <;>
      simp [size,e,v,eq_comm]

theorem size_sound (lim : Vector) (bounds : Counted.Interval) (code : Nat) :
    Transaction.Sound (size (V := V) (A := A) lim bounds code) := by
  constructor
  · intro s t xs fit ok
    obtain ⟨_,_,rfl,_⟩ := (size_ok _ _ _ _ _ _).mp ok
    exact ⟨Nat.le_refl _,fit,rfl⟩
  · intro s
    have charged : Transaction.Keeps s.book (commit s.book check) := by
      intro d
      cases h : peak d <;> simp [commit,h,Nat.le_max_left]
    unfold size
    split
    · exact Transaction.stable _
    · dsimp only
      split <;> exact charged

def decode (lim : Vector) (site : Site V A) (d : Mapped.Constraints)
    (r : Mapped.Row) (suffix a code : Nat) : Dynamic.Action (Store V A) := fun s =>
  Sequences.bind (Dynamic.counted lim suffix a (runOne lim site) r.physical 0 s)
    (size lim d.projected code)

theorem correspondence (lim : Vector) (site : Site V A) (d : Mapped.Constraints)
    (rows : List Mapped.Row) (r : Mapped.Row) (suffix a code : Nat)
    (s t : Cursor V A) (xs : List Dynamic.Event)
    (fresh : s.staged.committed = []) (unique : (rows.map Mapped.Row.code).Nodup)
    (member : r ∈ rows) (allowed : Mapped.valid d r = true)
    (ok : decode lim site d r suffix a code s = .ok t xs) :
    Mapped.receive d rows r.code r.logical s.cap suffix a s.pos t.staged.committed = some t.pos ∧
      r.physical = (kept t.staged.committed).length + (excluded t.staged.committed).length ∧
      s.book.current .instances + r.physical ≤ t.book.current .instances ∧
      s.pos + r.physical*a + suffix ≤ s.cap ∧ t.pos + suffix ≤ s.cap := by
  obtain ⟨u,ys,zs,body,final,_⟩ := (bind_ok_iff _ _ _ _).mp ok
  obtain ⟨_,valid,rfl,_⟩ := (size_ok _ _ _ _ _ _).mp final
  obtain ⟨count,eq,debit,_,ws,low,fit,hist⟩ := counted _ _ _ _ _ _ _ _ fresh body
  obtain ⟨contig,len,finish⟩ := spans _ _ _ _ _ _ _ _ _ hist
  have pick := (Mapped.resolve_iff _ _ unique r.code r).mpr ⟨member,rfl⟩
  have n : ws.length = r.physical := by rw [← len,widths,List.length_map,count]
  have bound := Counted.minimum_sum _ _ low
  rw [n] at bound
  have walk := (Counted.walk_exact s.cap suffix a s.pos r.physical u.pos ws).mpr
    ⟨n,low,fit,finish⟩
  refine ⟨?_,eq,debit,by omega,show u.pos + suffix ≤ s.cap by omega⟩
  unfold widths at len
  simp [Mapped.receive,pick,allowed,contig,len,walk,valid]

theorem final_fault (lim : Vector) (site : Site V A) (d : Mapped.Constraints)
    (r : Mapped.Row) (suffix a code : Nat) (s u : Cursor V A) (xs : List Dynamic.Event)
    (body : Dynamic.counted lim suffix a (runOne lim site) r.physical 0 s = .ok u xs)
    (paid : Budget.scan lim u.book check order = none)
    (bad : Counted.within d.projected (kept u.staged.committed).length = false) :
    decode lim site d r suffix a code s = .fail (.child u.pos code) (commit u.book check) xs ∧
    unwind s (decode lim site d r suffix a code s) = {s with book := commit u.book check} := by
  simp [decode,body,Sequences.bind,size,paid,bad,prepend,unwind]

/- EX-P3 and NI-P25. The first list protects the second list's
   entire minimum. The second starts at the actual return and must
   fit in the same region. The abstract state includes the sibling
   initialization convention. -/
theorem siblings (lim : Vector) (f g : Nat → Dynamic.Action V)
    (m n a b suffix : Nat) (s t : State V Book) (xs : List Dynamic.Event)
    (ok : Sequences.bind (Dynamic.counted lim (n*b+suffix) a f m 0 s)
      (Dynamic.counted lim suffix b g n 0) = .ok t xs) :
    ∃ (left right : List Nat) (u : State V Book),
      left.length = m ∧ right.length = n ∧ u.cap = s.cap ∧ t.cap = s.cap ∧
      u.pos = s.pos + left.sum ∧ t.pos = u.pos + right.sum ∧
      s.pos + m*a + n*b + suffix ≤ s.cap ∧
      u.pos + n*b + suffix ≤ s.cap ∧ t.pos + suffix ≤ s.cap := by
  obtain ⟨u,ys,zs,first,next,_⟩ := (bind_ok_iff _ _ _ _).mp ok
  obtain ⟨cap,left,h⟩ := Dynamic.reads _ _ _ _ _ _ _ _ _ first
  obtain ⟨bound,right,k⟩ := Dynamic.reads _ _ _ _ _ _ _ _ _ next
  obtain ⟨l,low,fit,pos⟩ := (Counted.walk_exact _ _ _ _ _ _ _).mp h
  obtain ⟨r,_,fit',pos'⟩ := (Counted.walk_exact _ _ _ _ _ _ _).mp k
  have sizeLeft := Counted.minimum_sum _ _ low
  rw [l] at sizeLeft
  exact ⟨left,right,u,l,r,cap,bound.trans cap,pos,pos',by omega,by omega,by omega⟩

theorem impossible (lim : Vector) (f g : Nat → Dynamic.Action V)
    (s t : State V Book) (xs : List Dynamic.Event) (cap : s.cap = s.pos+15) :
    s.pos+1*8 ≤ s.cap ∧ s.pos+2*4 ≤ s.cap ∧
    Sequences.bind (Dynamic.counted lim (2*4+0) 8 f 1 0 s)
      (Dynamic.counted lim 0 4 g 2 0) ≠ .ok t xs := by
  refine ⟨by omega,by omega,?_⟩
  intro h
  obtain ⟨_,_,_,_,_,_,_,_,_,fit,_⟩ := siblings _ _ _ _ _ _ _ _ _ _ _ h
  omega

/- Count ownership in the physical history before projecting Keep.
   An explicitly consumed terminal tail contributes a separate owner. -/
def owners (bit : Nat) : List (Item V) → Nat
  | [] => 0
  | x :: xs =>
    (if x.start ≤ bit ∧ bit < x.stop then 1 else 0) + owners bit xs

theorem partition (site : Site V A) (i p q : Nat) (o t : Store V A)
    (ws : List Nat) (items : List (Item V)) (xs : List Dynamic.Event)
    (hist : History site i p o ws q t items xs) (bit : Nat) :
    p ≤ q ∧ owners bit items = if p ≤ bit ∧ bit < q then 1 else 0 := by
  induction hist with
  | done => rw [owners]; split <;> omega
  | step trans _ _ ih =>
    obtain ⟨start,lo,_⟩ := transition_span _ _ _ _ _ _ trans
    obtain ⟨bound,cover⟩ := ih
    rw [owners,start,cover]
    split <;> split <;> split <;> omega

theorem end_partition (lim : Vector) (r : EndLoop.Plan) (site : Site V A)
    (k : Nat) (s t : EndLoop.Cursor V A) (xs : List Dynamic.Event)
    (fit : s.pos ≤ s.cap) (fresh : s.staged.data.committed = [])
    (ok : EndLoop.runEnd lim r site k 0 s = .ok t xs) :
    ∃ q, s.pos ≤ q ∧ q ≤ s.cap ∧
      (q = s.cap ∨ (q < s.cap ∧ s.cap-q < r.threshold ∧
        t.staged.records = ⟨q,s.cap,none⟩ :: s.staged.records)) ∧
      ∀ bit, owners bit t.staged.data.committed +
        (if q ≤ bit ∧ bit < s.cap then 1 else 0) =
          if s.pos ≤ bit ∧ bit < s.cap then 1 else 0 := by
  obtain ⟨u,ws,items,front,tail,_,_,_,cap,recs,_,hi,_,hist,stop,_⟩ :=
    EndLoop.history lim r site k 0 s t xs fit ok
  have data := (Exhaustion.stop_bound _ _ _ _ hi stop).2.2
  have path := (physical _ _ _ _ _ _ _ _ _ hist).2.1
  rw [fresh,List.nil_append] at path
  have lo := (partition _ _ _ _ _ _ _ _ _ hist 0).1
  refine ⟨u.pos,lo,by omega,?_,?_⟩
  · by_cases done : u.pos = u.cap
    · exact Or.inl (done.trans cap)
    · rw [Exhaustion.stop,if_neg done] at stop
      split at stop
      · rename_i small
        have lt : u.pos < u.cap := by omega
        rw [Exhaustion.finish] at stop
        obtain ⟨_,_,state,_⟩ := (Residuals.close_exact _ _ _ _ _ lt).mp stop
        rw [← cap]
        exact Or.inr ⟨lt,small,by rw [state]; exact congrArg (List.cons _) recs⟩
      · contradiction
  · intro bit
    rw [data,path,(partition _ _ _ _ _ _ _ _ _ hist bit).2]
    split <;> split <;> split <;> omega

theorem decode_iff (lim : Vector) (site : Site V A) (d : Mapped.Constraints)
    (r : Mapped.Row) (suffix a code : Nat) (s t : Cursor V A) (xs : List Dynamic.Event) :
    decode lim site d r suffix a code s = .ok t xs ↔
      ∃ (ws : List Nat) (u : Cursor V A),
        ws.length = r.physical ∧ (∀ w ∈ ws, a ≤ w) ∧ s.pos + ws.sum + suffix ≤ s.cap ∧
        Dynamic.Calls lim suffix a (runOne lim site) ws 0 s u xs ∧
        (∀ k, need u.book check k ≤ lim k) ∧
        Counted.within d.projected (kept u.staged.committed).length = true ∧
        t = {u with book := commit u.book check} := by
  rw [decode,bind_ok_iff]
  constructor
  · rintro ⟨u,ys,zs,body,sizePaid,rfl⟩
    obtain ⟨ws,count,low,fit,calls⟩ := (Dynamic.paid_path _ _ _ _ _ _ _ _ _).mp body
    obtain ⟨charge,projected,eq,rfl⟩ := (size_ok _ _ _ _ _ _).mp sizePaid
    rw [List.append_nil]
    exact ⟨ws,u,count,low,fit,calls,charge,projected,eq⟩
  · rintro ⟨ws,u,count,low,fit,calls,charge,projected,eq⟩
    exact ⟨u,xs,[],(Dynamic.paid_path _ _ _ _ _ _ _ _ _).mpr ⟨ws,count,low,fit,calls⟩,
      (size_ok _ _ _ _ _ _).mpr ⟨charge,projected,eq,rfl⟩,(List.append_nil xs).symm⟩

theorem decode_sound (lim : Vector) (site : Site V A) (d : Mapped.Constraints)
    (r : Mapped.Row) (suffix a code : Nat) :
    Transaction.Sound (decode lim site d r suffix a code) := by
  have head := Dynamic.counted_sound lim suffix a _ (item_sound lim site) r.physical 0
  have last := size_sound (V := V) (A := A) lim d.projected code
  constructor
  · intro s t xs fit ok
    obtain ⟨u,ys,zs,first,after,_⟩ := (bind_ok_iff _ _ _ _).mp ok
    obtain ⟨lo,hi,cap⟩ := head.1 _ _ _ fit first
    obtain ⟨lo',hi',cap'⟩ := last.1 _ _ _ hi after
    exact ⟨Nat.le_trans lo lo',hi',cap'.trans cap⟩
  · intro s
    have keep := head.2 s
    rw [decode]
    cases h : Dynamic.counted lim suffix a (runOne lim site) r.physical 0 s with
    | fail => rw [h] at keep; exact keep
    | ok u xs =>
      rw [h] at keep
      apply Transaction.chain (b := u.book) keep
      simp only [Sequences.bind]
      have tail := last.2 u
      cases k : size lim d.projected code u <;> rw [k] at tail <;> exact tail

theorem send (policy : Projection.Sender) (raw : List (Nat × V))
    (order : Projection.Order) (xs : List (Projection.Write V))
    (d : Mapped.Constraints) (rows : List Mapped.Row) (logical code : Nat)
    (claim : Option Nat) (unique : (rows.map Mapped.outgoingKey).Nodup) :
    Projection.prepare policy raw order = some xs ∧
      Mapped.send d rows logical xs claim = some code ↔
    (xs.map Projection.Write.field = Projection.arrange raw order ∧ xs.length = raw.length ∧
      (∀ x ∈ xs, policy.primary x.field = some x.key) ∧
      ∀ f, Projection.output f xs = Projection.source raw f ∧
        (Projection.output f xs).length ≤ policy.limit f) ∧
    ∃ r ∈ rows, r.logical = logical ∧ r.physical = xs.length ∧
      Mapped.valid d r = true ∧ Counted.within d.projected xs.length = true ∧
      (claim = none ∨ claim = some code) ∧ r.code = code := by
  rw [Projection.prepare_iff,Mapped.sender _ _ _ _ _ _ unique]

end MappedRun
