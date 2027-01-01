import Denotation
import WireLedger
import RoundTrip

namespace Messages
open Budget Sequences Dynamic WireLedger Structure Denotation Octets BitSlice

/- A closed transfer fragment, after the address-independent entry
   checks. A read specifies the slice as the recursive bit observation.
   A write specifies a cut of the octet stream, never an inverse read.
   Each direction fixes its own transfer table and actual input. -/
inductive Transfer where
  | read (width : Nat)
  | write (bits : List Bool)

def job : Transfer → Access.Job
  | .read n => .read n
  | .write xs => .write xs

def content (p : Nat) (before after : Access.Buffer) : Transfer → Prop
  | .read n => after.data = before.data ∧
      after.value = PlacementProof.readBitsLoop (stream before.data) p n
  | .write xs => after.value = before.value ∧
      stream after.data = (stream before.data).take p ++
        (xs ++ (stream before.data).drop (p+xs.length))

theorem content_exact (s : Access.Entry) (a : Transfer) (out : Access.Buffer)
    (maxPos : Nat) (fit : Access.Fits maxPos s (job a)) :
    content s.pos s.staged out a ↔ out = Access.effect s (job a) := by
  cases a with
  | read n =>
    have eq := ByteSpan.saved_slice s.staged.data s.pos n fit.2.2
    obtain ⟨data,value⟩ := out
    simp [content,Access.effect,job,eq]
  | write xs =>
    have eq := copy_frame s.staged.data s.pos xs fit.2.2
    constructor
    · rintro ⟨value,frame⟩
      have same := view_injective (frame.trans eq.symm)
      obtain ⟨data,v⟩ := out
      change v = _ at value
      change data = _ at same
      subst data
      subst v
      rfl
    · rintro rfl
      exact ⟨rfl,eq⟩

def transfer (lim : Vector) (maxPos i : Nat) (a : Transfer) : Rel View := fun s t xs =>
  let j := job a
  let h := Access.hit s.pos j
  Access.Fits maxPos (enter s) j ∧
    (∀ d, need s.book (Coverage.demand (enter s).book h) d ≤ lim d) ∧
    content s.pos s.staged.1 t.staged.1 a ∧
    t = leave ⟨Access.advance s.pos j,s.cap,t.staged.1,Coverage.pay (enter s).book h⟩ ∧
    xs = [.primary i s.cap]

theorem primitive (lim : Vector) (maxPos i : Nat) (a : Transfer) :
    Implements (action lim maxPos i (job a)) (transfer lim maxPos i a) := by
  intro s t xs
  rw [success]
  constructor
  · rintro ⟨fit,paid,rfl,h⟩
    exact ⟨fit,paid,(content_exact (enter s) a _ maxPos fit).mpr rfl,rfl,h⟩
  · rintro ⟨fit,paid,view,eq,h⟩
    have same : t.staged.1 = Access.effect (enter s) (job a) :=
      (content_exact (enter s) a _ maxPos fit).mp view
    rw [same] at eq
    exact ⟨fit,paid,eq,h⟩

inductive Tree where
  | field (id : Nat)
  | pair (id : Nat) (a b : Tree)
  | window (id : Nat) (f : Dynamic.Frame) (unitOK : 0 < f.unit) (body : Tree)
  | choose (id : Nat) (a b : Tree)
  | many (id count suffix minimum : Nat) (item : Tree)

def build (lim : Vector) (maxPos : Nat) (fields : Nat → Transfer) : Tree → Node View
  | .field i => WireLedger.primary lim maxPos i (job (fields i))
  | .pair i a b => .pair i (build lim maxPos fields a) (build lim maxPos fields b)
  | .window i f _ a => .region i f (build lim maxPos fields a)
  | .choose i a b => .choose i (fun s => s.1.value.head?)
      (build lim maxPos fields a) (build lim maxPos fields b)
  | .many i n r w a => .many i r w (fun _ => n) (build lim maxPos fields a)

def ports (lim : Vector) (maxPos : Nat) (fields : Nat → Transfer) : Interfaces View :=
  ⟨fun i => transfer lim maxPos i (fields i),fun _ _ _ _ => False⟩

theorem closed (lim : Vector) (maxPos : Nat) (fields : Nat → Transfer) (tree : Tree) :
    Linked (ports lim maxPos fields) (build lim maxPos fields tree) := by
  induction tree with
  | field i => exact primitive lim maxPos i (fields i)
  | pair _ _ _ ha hb | choose _ _ _ ha hb => exact ⟨ha,hb⟩
  | window _ _ pos _ ih => exact ⟨pos,ih⟩
  | many _ _ _ _ _ ih => exact ih

theorem root (lim : Vector) (maxPos : Nat) (fields : Nat → Transfer) (tree : Tree)
    (s t : State View Book) (xs : List Event) :
    let p := build lim maxPos fields tree
    run (Transaction.plan [eval lim p] Fault.trailing) s = .ok t xs ↔
      spec (ports lim maxPos fields) lim p s t xs ∧ t.pos = t.cap ∧ t.pos % 8 = 0 :=
  whole _ _ _ (closed lim maxPos fields tree) s t xs

def start (bs : Bytes) (p n : Nat) : State View Book :=
  ⟨p,p+n,(⟨bs,[]⟩,fun _ _ => false),Budget.initial⟩

def WriteRoot (lim : Vector) (maxPos i p n : Nat) (base : Bytes)
    (x : List Bool) (w : Bytes) : Prop :=
  x.length = n ∧ ∃ t xs,
    run (Transaction.plan
      [eval lim (build lim maxPos (fun _ => .write x) (.field i))]
      Fault.trailing) (start base p n) = .ok t xs ∧
    t.staged.1.data = w

def ReadRoot (lim : Vector) (maxPos j p n : Nat) (w : Bytes)
    (x : List Bool) : Prop :=
  x.length = n ∧ ∃ t xs,
    run (Transaction.plan
      [eval lim (build lim maxPos (fun _ => .read n) (.field j))]
      Fault.trailing) (start w p n) = .ok t xs ∧
    t.staged.1.value = x

theorem write_root_of_transfer (lim : Vector) (maxPos i p n : Nat)
    (base : Bytes) (x : List Bool) (t : State View Book)
    (hlen : x.length = n) (halign : (p+n) % 8 = 0)
    (ht : transfer lim maxPos i (.write x) (start base p n) t
      [.primary i (p+n)]) :
    WriteRoot lim maxPos i p n base x t.staged.1.data := by
  have original := ht
  unfold transfer at ht
  obtain ⟨fit,paid,content,eq,ev⟩ := ht
  let u : State View Book := leave ⟨Access.advance (start base p n).pos (job (.write x)),
    (start base p n).cap, t.staged.fst,
    Coverage.pay (enter (start base p n)).book
      (Access.hit (start base p n).pos (job (.write x)))⟩
  have htEq : t = u := eq
  have original' : transfer lim maxPos i (.write x) (start base p n) u
      [.primary i (p+n)] := by simpa [htEq] using original
  have posCap : u.pos = u.cap := by
    simp [u,leave,Access.advance,Access.hit,job,start,hlen]
  refine ⟨hlen,u,[.primary i (p+n)],?_,rfl⟩
  apply (root lim maxPos (fun _ => .write x) (.field i) (start base p n) u _).mpr
  refine ⟨?_,posCap,?_⟩
  · simpa [build,ports,Denotation.spec] using original'
  · rw [posCap]
    exact halign

theorem read_root_of_transfer (lim : Vector) (maxPos j p n : Nat)
    (w : Bytes) (t : State View Book)
    (halign : (p+n) % 8 = 0)
    (ht : transfer lim maxPos j (.read n) (start w p n) t
      [.primary j (p+n)]) :
    ReadRoot lim maxPos j p n w t.staged.1.value := by
  have original := ht
  unfold transfer at ht
  obtain ⟨fit,paid,content,eq,ev⟩ := ht
  have valueLen : t.staged.1.value.length = n := by
    rw [content.2]
    exact Primitive.read_size _ _ _
  let u : State View Book := leave ⟨Access.advance (start w p n).pos (job (.read n)),
    (start w p n).cap, t.staged.fst,
    Coverage.pay (enter (start w p n)).book
      (Access.hit (start w p n).pos (job (.read n)))⟩
  have htEq : t = u := eq
  have original' : transfer lim maxPos j (.read n) (start w p n) u
      [.primary j (p+n)] := by simpa [htEq] using original
  have posCap : u.pos = u.cap := by
    simp [u,leave,Access.advance,Access.hit,job,start]
  refine ⟨valueLen,u,[.primary j (p+n)],?_,rfl⟩
  apply (root lim maxPos (fun _ => .read n) (.field j) (start w p n) u _).mpr
  refine ⟨?_,posCap,?_⟩
  · simpa [build,ports,Denotation.spec] using original'
  · rw [posCap]
    exact halign

theorem slice_write (base w : Bytes) (p n : Nat) (x : List Bool)
    (hlen : x.length = n) (hfit : p+n ≤ base.length*8)
    (hstream : stream w = (stream base).take p ++
      (x ++ (stream base).drop (p+x.length))) :
    slice w p n = x := by
  unfold slice
  rw [hstream]
  have hbase : p ≤ (stream base).length := by
    unfold stream
    rw [view_size]
    omega
  have htakeLen : ((stream base).take p).length = p := by
    rw [List.length_take,Nat.min_eq_left hbase]
  rw [List.drop_append_of_le_length (by omega),
    List.drop_eq_nil_of_le (by omega)]
  simp only [List.nil_append]
  rw [List.take_append_of_le_length (by omega),
    List.take_of_length_le (by omega)]

theorem write_root_slice (lim : Vector) (maxPos i p n : Nat)
    (base : Bytes) (x : List Bool) (w : Bytes)
    (hfit : p+n ≤ base.length*8)
    (hw : WriteRoot lim maxPos i p n base x w) :
    slice w p n = x := by
  obtain ⟨hlen,t,xs,runEq,wEq⟩ := hw
  obtain ⟨spec,_,_⟩ := (root lim maxPos (fun _ => .write x) (.field i)
    (start base p n) t xs).mp runEq
  have tx : transfer lim maxPos i (.write x) (start base p n) t xs := by
    simpa [build,ports,Denotation.spec] using spec
  unfold transfer at tx
  obtain ⟨fit,paid,content,eq,ev⟩ := tx
  have hstream : stream w = (stream base).take p ++
      (x ++ (stream base).drop (p+x.length)) := by
    rw [← wEq]
    exact content.2
  exact slice_write base w p n x hlen hfit hstream

theorem read_root_value (lim : Vector) (maxPos j p n : Nat)
    (w : Bytes) (x : List Bool)
    (hw : ReadRoot lim maxPos j p n w x) :
    x = PlacementProof.readBitsLoop (stream w) p n := by
  obtain ⟨hlen,t,xs,runEq,xEq⟩ := hw
  obtain ⟨spec,_,_⟩ := (root lim maxPos (fun _ => .read n) (.field j)
    (start w p n) t xs).mp runEq
  have tx : transfer lim maxPos j (.read n) (start w p n) t xs := by
    simpa [build,ports,Denotation.spec] using spec
  unfold transfer at tx
  obtain ⟨fit,paid,content,eq,ev⟩ := tx
  rw [← xEq]
  exact content.2

def WriteReadPair (lim : Vector) (maxPos i j p n : Nat) (base : Bytes) :
    RoundTrip.Pair (List Bool) Bytes (List Bool) where
  enc x w := WriteRoot lim maxPos i p n base x w
  dec w x := ReadRoot lim maxPos j p n w x
  value x := x
  wire w := slice w p n
  sendable x := ∃ w, WriteRoot lim maxPos i p n base x w
  readable w := ∃ x, ReadRoot lim maxPos j p n w x

theorem write_read_compatible (lim : Vector) (maxPos i j p n : Nat)
    (base : Bytes) (halign : (p+n) % 8 = 0)
    (hfit : p+n ≤ base.length*8)
    (hwrite : ∀ x, x.length = n → ∃ t,
      transfer lim maxPos i (.write x) (start base p n) t [.primary i (p+n)])
    (hread : ∀ x w, WriteRoot lim maxPos i p n base x w → ∃ t,
      transfer lim maxPos j (.read n) (start w p n) t [.primary j (p+n)]) :
    RoundTrip.Compatible (WriteReadPair lim maxPos i j p n base) := by
  constructor
  · intro x hx
    exact hx
  · intro w hw
    exact hw
  · rintro x w hx henc
    have henc' := henc
    have hslice := write_root_slice lim maxPos i p n base x w hfit henc
    refine ⟨?_,hslice⟩
    obtain ⟨hlen,t,xs,runEq,wEq⟩ := henc
    obtain ⟨u,htr⟩ := hread x w henc'
    exact ⟨u.staged.1.value,read_root_of_transfer lim maxPos j p n w u halign htr⟩
  · rintro w x hw hdec
    have hdec' := hdec
    obtain ⟨hlen,t,xs,runEq,xEq⟩ := hdec
    obtain ⟨u,htr⟩ := hwrite x hlen
    have hsend := write_root_of_transfer lim maxPos i p n base x u hlen halign htr
    obtain ⟨spec,_,_⟩ := (root lim maxPos (fun _ => .read n) (.field j)
      (start w p n) t xs).mp runEq
    have tx : transfer lim maxPos j (.read n) (start w p n) t xs := by
      simpa [build,ports,Denotation.spec] using spec
    unfold transfer at tx
    obtain ⟨fit,paid,content,eq,ev⟩ := tx
    have hfitw : p+n ≤ w.length*8 := by
      simpa [Access.Fits,Access.hit,job,enter,start] using fit.2.2
    have hrv := read_root_value lim maxPos j p n w x hdec'
    have hslice := ByteSpan.saved_slice w p n hfitw
    have hwire : x = slice w p n := by rw [hslice,← hrv]
    refine ⟨⟨u.staged.1.data,hsend⟩,?_⟩
    change x = slice w p n
    exact hwire

theorem failure (lim : Vector) (p : Node View) (s : State View Book)
    (d : Fault) (b : Book) (xs : List Event)
    (bad : run (Transaction.plan [eval lim p] Fault.trailing) s = .fail d b xs) :
    let r := run (Transaction.plan [eval lim p] Fault.trailing) s
    Transaction.publish r = .error d ∧ unwind s r = {s with book := b} ∧
      Transaction.Keeps s.book b := by
  have ok : ∀ f ∈ [eval lim p], Transaction.Sound f := by
    simpa using sound lim p
  obtain ⟨denied,undo,keeps,_⟩ := Transaction.abort _
    (Transaction.admitted _ _ ok) _ _ _ _ bad
  exact ⟨denied,undo,keeps⟩

theorem missing_guard (lim : Vector) (maxPos i : Nat) (fields : Nat → Transfer)
    (a b : Tree) (s : State View Book) (unknown : s.staged.1.value = []) :
    eval lim (build lim maxPos fields (.choose i a b)) s =
      .fail (.invalidCondition i s.pos) s.book [] := by
  simp [build,eval,unknown]

theorem missing_control :
    let s : State View Book := ⟨0,8,(⟨[0#8],[]⟩,fun _ _ => false),Budget.initial⟩
    let fields : Nat → Transfer := fun i => .read (if i = 1 then 3 else 8)
    let lim : Vector := fun _ => 64
    let p := build lim 8 fields (.choose 0 (.field 1) (.field 2))
    Transaction.publish (run (Transaction.plan [eval lim p] Fault.trailing) s) =
      .error (.invalidCondition 0 0) := rfl

end Messages
