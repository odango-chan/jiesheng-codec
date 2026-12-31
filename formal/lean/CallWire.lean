import CallStack
import WireLedger
import CheckedWire

namespace CallWire
open Budget Sequences Nesting CallStack Octets

/- A3-004. A concrete specialization for preallocated bit fields.
   Inputs use only the declared width. The chosen outgoing projection
   supplies the data on send. A slot records the actual admitted value
   in the active scope. All descendants share one physical buffer.
   Failure is terminal, and the successful prefix retains the ledger. -/
abbrev Bits := List Bool
abbrev View := WireLedger.View
abbrev StateAt := Cursor Bits View
abbrev Code := Tree Bits View

def job : Coverage.Direction → Bits → Access.Job
  | .input,xs => .read xs.length
  | .output,xs => .write xs

def entry (s : StateAt) : Access.Entry :=
  ⟨s.pos,s.cap,s.staged.effects.1,⟨s.book,s.staged.effects.2⟩⟩

def record (s : StateAt) (i : Nat) (dir : Coverage.Direction) (xs : Bits)
    (u : Access.Entry) : StateAt :=
  let v := match dir with
    | .input => u.staged.value
    | .output => xs
  ⟨u.pos,u.cap,{s.staged with
      value := v
      facts := fun k => if k = i then some v else s.staged.facts k
      effects := (u.staged,u.book.seen)},u.book.book⟩

def transfer (lim : Vector) (i : Nat) (dir : Coverage.Direction) (xs : Bits) :
    Nesting.Task Bits View := fun s =>
  match CheckedWire.checked lim CheckedWire.maximum (job dir xs) (entry s) with
  | .fail d b _ => .fail (WireLedger.fault d) b.book []
  | .ok u _ => .ok (record s i dir xs u) [.primary i s.cap]

theorem accepts (lim : Vector) (i : Nat) (dir : Coverage.Direction) (xs : Bits)
    (s t : StateAt) (ys : List Dynamic.Event) :
    transfer lim i dir xs s = .ok t ys ↔
      ∃ u log, Access.step lim CheckedWire.maximum (job dir xs) (entry s) = .ok u log ∧
        t = record s i dir xs u ∧ ys = [.primary i s.cap] := by
  rw [transfer,CheckedWire.checked_step]
  cases Access.step lim CheckedWire.maximum (job dir xs) (entry s) <;> simp [eq_comm]

theorem owns (lim : Vector) (i : Nat) (dir : Coverage.Direction) (xs : Bits) :
    Owned (transfer lim i dir xs) := by
  have keep : ∀ s : StateAt,
      let b := Transaction.spent (transfer lim i dir xs s)
      Transaction.Keeps s.book b ∧ b.current .depth = s.book.current .depth ∧
        Respects s.book b := by
    intro s
    dsimp only
    rw [transfer,CheckedWire.checked_step]
    cases eq : Access.step lim CheckedWire.maximum (job dir xs) (entry s) with
    | ok t log =>
      obtain ⟨_,_,rfl,_⟩ := (Access.accepted _ _ _ _ _ _).mp eq
      exact ⟨Coverage.keeps (entry s).book (Access.hit s.pos (job dir xs)),rfl,
        fun _ => Nat.le_refl _,Nat.le_add_right _ _⟩
    | fail d b log =>
      have same : b = (entry s).book := by
        rw [Access.precedence] at eq
        split at eq
        · exact (Result.fail.inj eq).2.1.symm
        split at eq
        · exact (Result.fail.inj eq).2.1.symm
        split at eq
        · exact (Result.fail.inj eq).2.1.symm
        · contradiction
      subst b
      exact ⟨Transaction.stable _,rfl,fun _ => Nat.le_refl _,Nat.le_refl _⟩
  refine ⟨⟨⟨?_,fun s => (keep s).1⟩,fun s => (keep s).2.1⟩,fun s => (keep s).2.2⟩
  intro s t ys inside h
  obtain ⟨u,log,ok,rfl,_⟩ := (accepts _ _ _ _ _ _ _).mp h
  obtain ⟨fit,_,rfl,_⟩ := (Access.accepted _ _ _ _ _ _).mp ok
  exact Access.result_bounds _ _ _ fit inside

def field (lim : Vector) (i : Nat) (dir : Coverage.Direction) (xs : Bits) : Code :=
  .atom ⟨transfer lim i dir xs,owns lim i dir xs,by
    intro s t ys ok
    obtain ⟨_,_,_,rfl,_⟩ := (accepts _ _ _ _ _ _ _).mp ok
    exact ⟨rfl,rfl⟩⟩

theorem admitted (lim : Vector) (i : Nat) (dir : Coverage.Direction) (xs : Bits)
    (s t : StateAt) (ys : List Dynamic.Event) :
    Returns lim (field lim i dir xs) s t ys ↔
      let j := job dir xs
      Access.Fits CheckedWire.maximum (entry s) j ∧
      (∀ d, need s.book (Coverage.demand (entry s).book (Access.hit s.pos j)) d ≤ lim d) ∧
      t = record s i dir xs (Access.next (entry s) j) ∧ ys = [.primary i s.cap] := by
  change transfer lim i dir xs s = .ok t ys ↔ _
  rw [accepts]
  constructor
  · rintro ⟨u,log,ok,rfl,rfl⟩
    obtain ⟨fit,grantEq,rfl,_⟩ := (Access.accepted _ _ _ _ _ _).mp ok
    exact ⟨fit,grantEq,rfl,rfl⟩
  · rintro ⟨fit,grantEq,rfl,rfl⟩
    exact ⟨_,_,(Access.accepted _ _ _ _ _ _).mpr ⟨fit,grantEq,rfl,rfl⟩,rfl,rfl⟩

theorem receive (lim : Vector) (i : Nat) (xs : Bits) (s t : StateAt)
    (ys : List Dynamic.Event) (ok : Returns lim (field lim i .input xs) s t ys) :
    t.pos = s.pos + xs.length ∧
    t.staged.effects.1.data = s.staged.effects.1.data ∧
    t.staged.value = PlacementProof.readBitsLoop (BitSlice.stream s.staged.effects.1.data) s.pos xs.length ∧
    t.staged.facts i = some t.staged.value ∧
    t.book.current .steps = s.book.current .steps + xs.length := by
  obtain ⟨u,log,h,rfl,_⟩ := (accepts lim i .input xs s t ys).mp ok
  obtain ⟨pos,data,value,cost⟩ := Access.read_exact _ _ xs.length _ _ _ h
  exact ⟨pos,data,value,by simp [record],cost⟩

theorem send (lim : Vector) (i : Nat) (xs : Bits) (s t : StateAt)
    (ys : List Dynamic.Event) (ok : Returns lim (field lim i .output xs) s t ys) :
    t.pos = s.pos + xs.length ∧ t.staged.value = xs ∧ t.staged.facts i = some xs ∧
    BitSlice.stream t.staged.effects.1.data = (BitSlice.stream s.staged.effects.1.data).take s.pos ++
      (xs ++ (BitSlice.stream s.staged.effects.1.data).drop t.pos) ∧
    ∀ k, k < s.pos ∨ t.pos ≤ k →
      Adjacent.At t.staged.effects.1.data k = Adjacent.At s.staged.effects.1.data k := by
  obtain ⟨u,log,h,rfl,_⟩ := (accepts lim i .output xs s t ys).mp ok
  obtain ⟨pos,cut,outside⟩ := Access.write_exact _ _ xs _ _ _ h
  exact ⟨pos,rfl,by simp [record],cut,outside⟩


inductive Plan where
  | bits (i : Nat) (xs : Bits)
  | pair (a b : Plan)
  | edge (site : Edges.Site) (cap : Nat) (seed : Bits) (child : Plan)

def compile (lim : Vector) (dir : Coverage.Direction) : Plan → Code
  | .bits i xs => field lim i dir xs
  | .pair a b => .pair (compile lim dir a) (compile lim dir b)
  | .edge site cap seed p => .edge site cap seed (compile lim dir p)

def payload : Plan → Bits
  | .bits _ xs => xs
  | .pair a b => payload a ++ payload b
  | .edge _ _ _ p => payload p

def image (bs : Bytes) (pos : Nat) (xs : Bits) : Coverage.Direction → Bytes
  | .input => bs
  | .output => BitSlice.copy bs pos xs

theorem join (bs : Bytes) (pos : Nat) (xs ys : Bits) (dir : Coverage.Direction) :
    image (image bs pos xs dir) (pos+xs.length) ys dir = image bs pos (xs ++ ys) dir := by
  cases dir with
  | input => rfl
  | output =>
    simp only [image]
    induction xs generalizing bs pos with
    | nil => rfl
    | cons x xs ih =>
      rw [List.length_cons,List.cons_append,BitSlice.copy,BitSlice.copy]
      rw [show pos + (xs.length + 1) = pos + 1 + xs.length by omega]
      exact ih _ _

theorem effects (lim : Vector) (dir : Coverage.Direction) (p : Plan) (s t : StateAt)
    (ys : List Dynamic.Event) (ok : Returns lim (compile lim dir p) s t ys) :
    t.pos = s.pos + (payload p).length ∧
    t.pos ≤ s.staged.effects.1.data.length * 8 ∧
    t.staged.effects.1.data = image s.staged.effects.1.data s.pos (payload p) dir ∧
    t.book.current .steps = s.book.current .steps + (payload p).length ∧
    t.book.held = s.book.held ∧ t.book.current .live = s.book.current .live := by
  induction p generalizing s t ys with
  | bits i xs =>
    obtain ⟨fit,_,rfl,_⟩ := (admitted lim i dir xs s t ys).mp ok
    cases dir <;> exact ⟨rfl,fit.2.2,rfl,rfl,rfl,rfl⟩
  | pair a b ha hb =>
    rw [compile,Returns] at ok
    obtain ⟨u,as',bs,h,k,_⟩ := ok
    obtain ⟨p₁,_,data₁,cost₁,held₁,live₁⟩ := ha _ _ _ h
    obtain ⟨p₂,fit,data₂,cost₂,held₂,live₂⟩ := hb _ _ _ k
    rw [payload,List.length_append]
    refine ⟨by rw [p₂,p₁,Nat.add_assoc],?_,?_,by rw [cost₂,cost₁,Nat.add_assoc],
      held₂.trans held₁,live₂.trans live₁⟩
    · rw [data₁] at fit
      cases dir with
      | input => exact fit
      | output => simpa only [image,BitSlice.copy_size] using fit
    · rw [data₂,p₁,data₁,join]
  | edge site cap seed p ih =>
    rw [compile,Returns] at ok
    obtain ⟨_,_,u,h,rfl⟩ := ok
    obtain ⟨pos,fit,data,cost,held,live⟩ := ih _ _ _ h
    refine ⟨pos,fit,data,cost,?_,live⟩
    funext d
    change u.book.held d - 0 = s.book.held d
    rw [held]
    rfl

theorem frame (lim : Vector) (p : Plan) (s t : StateAt)
    (ys : List Dynamic.Event) (ok : exec lim (compile lim .output p) s = .ok t ys) :
    BitSlice.stream t.staged.effects.1.data = (BitSlice.stream s.staged.effects.1.data).take s.pos ++
      (payload p ++ (BitSlice.stream s.staged.effects.1.data).drop t.pos) ∧
    ∀ k, k < s.pos ∨ t.pos ≤ k →
      Adjacent.At t.staged.effects.1.data k = Adjacent.At s.staged.effects.1.data k := by
  obtain ⟨pos,fit,data,_⟩ := effects _ .output _ _ _ _ ((returns _ _ _ _ _).mp ok)
  rw [pos] at fit
  rw [data,pos]
  exact ⟨BitSlice.copy_frame _ _ _ fit,Adjacent.unchanged _ _ _ fit⟩

end CallWire
