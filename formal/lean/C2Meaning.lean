import C2Evidence

namespace C2Meaning
open Budget CallWire CallFunds C2Evidence

/- Independent semantics for the complete value. On input use the
   original physical buffer at the corresponding absolute positions.
   On output take the proposed field values. Concatenation keeps
   duplicates and empty elements. Only a message creates a new level. -/
abbrev Cursor := Nat × Octets.Bytes
abbrev Image := Cursor → Cursor × List Value

def view (dir : Coverage.Direction) (s : StateAt) : Cursor :=
  (s.pos,if dir = .input then s.staged.effects.1.data else [])

def unit : Image := fun x => (x,[])

def field (dir : Coverage.Direction) (i : Nat) (data : Bits) : Image := fun x =>
  let bits := match dir with
    | .input => PlacementProof.readBitsLoop (BitSlice.stream x.2) x.1 data.length
    | .output => data
  ((x.1+data.length,x.2),[.field i bits])

def pair (a b : Image) : Image := fun x =>
  let y := a x
  let z := b y.1
  (z.1,y.2 ++ z.2)

def message (site : Edges.Site) (f : Image) : Image := fun x =>
  let y := f x
  (y.1,[.message site.field site.occurrence site.message y.2])

def fields (dir : Coverage.Direction) : Script → Image
  | .bits i data => field dir i data
  | .work _ _ => unit
  | .pair a b => pair (fields dir a) (fields dir b)
  | .edge site _ _ p => message site (fields dir p)

def value (dir : Coverage.Direction) : C2Node.Term → Image
  | .segment p => fields dir p
  | .gate _ => unit
  | .pair a b => pair (value dir a) (value dir b)
  | .edge site _ _ p => message site (value dir p)

def Good (dir : Coverage.Direction) (s : StateAt) (f : Image) : Output → Prop
  | .ok t _ _ vs => f (view dir s) = (view dir t,vs)
  | .fail .. => True

theorem consecutive (dir : Coverage.Direction) (s : StateAt) (a b : Image) (r : Output)
    (next : StateAt → Output) (left : Good dir s a r)
    (right : ∀ u, Good dir u b (next u)) :
    Good dir s (pair a b) (follow r next) := by
  cases r with
  | fail => exact True.intro
  | ok u xs hs vs =>
    have h := right u
    rw [follow]
    cases eq : next u with
    | fail => exact True.intro
    | ok t ys ks ws =>
      rw [eq] at h
      change a (view dir s) = (view dir u,vs) at left
      change b (view dir u) = (view dir t,ws) at h
      simp only [append,Good,pair,left,h]

theorem nested (lim : Vector) (dir : Coverage.Direction) (s : StateAt)
    (site : Edges.Site) (q : Nat) (seed : Bits) (f : Image) (child : StateAt → Output)
    (ok : ∀ u, Good dir u f (child u)) :
    Good dir s (message site f) (invoke lim site q seed child s) := by
  rw [invoke]
  split
  · cases scan lim s.book Nesting.demand order with
    | some => exact True.intro
    | none =>
      let u := Edges.enter site q seed (Nesting.paid s)
      have h := ok u
      change Good dir s (message site f) (leave s site (child u))
      cases eq : child u with
      | fail => exact True.intro
      | ok t ys ks ws =>
        rw [eq] at h
        change f (view dir s) = (view dir t,ws) at h
        change message site f (view dir s) =
          (view dir t,[.message site.field site.occurrence site.message ws])
        simp only [message,h]
  · exact True.intro

theorem atom (lim : Vector) (dir : Coverage.Direction) (s : StateAt)
    (i : Nat) (data : Bits) :
    Good dir s (field dir i data) (body lim dir (.bits i data) s) := by
  have original := CallSeen.projection lim dir (.bits i data) s
  rw [body]
  cases h : CallSeen.walk lim dir (.bits i data) s with
  | mk z hs =>
    rw [h] at original
    cases z with
    | fail => exact True.intro
    | ok t xs =>
      have ok := (CallStack.returns _ _ _ _ _).mp original.symm
      change field dir i data (view dir s) = (view dir t,[.field i t.staged.value])
      cases dir with
      | input =>
        obtain ⟨pos,same,bits,_⟩ := receive lim i data s t xs ok
        simp [field,view,pos,same,bits]
      | output =>
        obtain ⟨pos,bits,_⟩ := send lim i data s t xs ok
        simp [field,view,pos,bits]

theorem work (lim : Vector) (dir : Coverage.Direction) (s : StateAt)
    (i : Nat) (l : Local) :
    Good dir s unit (body lim dir (.work i l) s) := by
  simp only [body,CallSeen.walk,localCode,CallStack.exec,outcome]
  split
  · exact True.intro
  split
  · exact True.intro
  split
  · split
    · rfl
    · exact True.intro
  · exact True.intro

theorem children (lim : Vector) (dir : Coverage.Direction) (p : Script) (s : StateAt) :
    Good dir s (fields dir p) (body lim dir p s) := by
  induction p generalizing s with
  | bits i data => exact atom lim dir s i data
  | work i l => exact work lim dir s i l
  | pair a b ha hb => exact consecutive dir s _ _ _ _ (ha s) hb
  | edge site q seed p ih => exact nested lim dir s site q seed _ _ ih

theorem components (lim : Vector) (dir : Coverage.Direction) (p : C2Node.Term) (s : StateAt) :
    Good dir s (value dir p) (run lim dir p s) := by
  induction p generalizing s with
  | segment p => exact children lim dir p s
  | gate g =>
    simp only [run,gate]
    cases Located.run lim s.book (Verdict.lower (C2Gate.plan s g)) with
    | mk b exit =>
      cases exit with
      | refused => exact True.intro
      | done r => cases r with
        | ok => rfl
        | error => exact True.intro
  | pair a b ha hb => exact consecutive dir s _ _ _ _ (ha s) hb
  | edge site q seed p ih => exact nested lim dir s site q seed _ _ ih

theorem complete (lim : Vector) (dir : Coverage.Direction) (k : Nat) (p : C2Node.Term)
    (s : StateAt) (xs : Log) (hs : Hits) (t : StateAt) (vs : List Value) :
    observed lim dir k p s = .ok t xs hs vs ↔
      C2Node.observed lim dir k p s = (.ok t xs,hs) ∧
      value dir p (view dir s) = (view dir t,vs) := by
  have valid : Good dir s (value dir p) (observed lim dir k p s) := by
    rw [observed]
    cases scan lim s.book (tariff k) order with
    | some => exact True.intro
    | none =>
      have h := components lim dir p (prepare s k)
      cases eq : run lim dir p (prepare s k) <;> rw [eq] at h <;> exact h
  rw [← projection]
  cases eq : observed lim dir k p s with
  | fail => simp [erase]
  | ok u ys ks ws =>
    rw [eq] at valid
    change value dir p (view dir s) = (view dir u,ws) at valid
    constructor
    · intro ok
      obtain ⟨rfl,rfl,rfl,rfl⟩ := Output.ok.inj ok
      exact ⟨rfl,valid⟩
    · rintro ⟨e,h⟩
      obtain ⟨ok,rfl⟩ := Prod.mk.inj e
      obtain ⟨rfl,rfl⟩ := Sequences.Result.ok.inj ok
      rw [valid] at h
      obtain ⟨_,rfl⟩ := Prod.mk.inj h
      rfl

end C2Meaning
