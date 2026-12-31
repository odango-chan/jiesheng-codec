import Denotation
import WireLedger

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
