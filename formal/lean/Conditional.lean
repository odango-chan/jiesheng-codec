import Project
import Primitive
import Root

namespace Conditional
open Project Sequences

/- A3-COMMON-007/001. A C4 optional result with a checked unsigned
   MSB-first C1 at the actual cursor. Width is already admitted. Errors
   of the primitive are collapsed here to an access-site failure and
   the ledger is the fact-read projection. An access records its start
   and requested width. The parent carries the whole backing stream. -/
abbrev Bits := List Bool
abbrev Access := Nat × Nat
abbrev Error := Sum Guards.Fault Access
abbrev Event := Sum Guards.Report Access
abbrev Frame := Parent Nat Bits
abbrev Action := Step Frame Nat Error Event

def writer (w : Nat) : Child Nat Nat Bits Access Access := fun v s =>
  match Wire.emit s.staged s.pos w s.cap v with
  | none => .fail (s.pos,w) s.book [(s.pos,w)]
  | some (out,q) => .ok ⟨q,s.cap,(v,out),s.book⟩ [(s.pos,w)]

def reader (w : Nat) : Child Unit Nat Bits Access Access := fun _ s =>
  match Primitive.readUInt s.staged s.pos w s.cap with
  | none => .fail (s.pos,w) s.book [(s.pos,w)]
  | some (v,q) => .ok ⟨q,s.cap,(v,s.staged),s.book⟩ [(s.pos,w)]

def ChildBounds {A : Type} (child : Child A Nat Bits Access Access) : Prop :=
  ∀ a s t log, child a s = .ok t log → s.pos ≤ t.pos ∧ t.pos ≤ s.cap

theorem writer_bounds (w : Nat) : ChildBounds (writer w) := by
  intro v s t log h
  cases e : Wire.emit s.staged s.pos w s.cap v with
  | none => simp [writer,e] at h
  | some pair =>
    obtain ⟨out,q⟩ := pair
    obtain ⟨hc,_,_,hq,_⟩ := Primitive.write_spec e
    simp only [writer,e,Result.ok.injEq] at h
    rw [← h.1]
    change s.pos ≤ q ∧ q ≤ s.cap
    omega

theorem reader_bounds (w : Nat) : ChildBounds (reader w) := by
  intro a s t log h
  cases e : Primitive.readUInt s.staged s.pos w s.cap with
  | none => simp [reader,e] at h
  | some pair =>
    obtain ⟨v,q⟩ := pair
    obtain ⟨hc,_,_,hq⟩ := (Primitive.read_spec _ _ _ _ _ _).mp e
    simp only [reader,e,Result.ok.injEq] at h
    rw [← h.1]
    change s.pos ≤ q ∧ q ≤ s.cap
    omega

theorem guarded_bounds {A : Type} (site : Site) (child : Child A Nat Bits Access Access)
    (h : ChildBounds child) (s t : State Frame Nat) (r : Guards.Report)
    (act : Guards.Action A) (log : List Event) (inside : s.pos ≤ s.cap)
    (ok : applyAction site child s r act = .ok t log) :
    s.pos ≤ t.pos ∧ t.pos ≤ t.cap ∧ t.cap = s.cap := by
  cases act with
  | stop => simp [applyAction] at ok
  | skip =>
    simp only [applyAction,Result.ok.injEq] at ok
    rw [← ok.1]
    exact ⟨Nat.le_refl _,inside,rfl⟩
  | child a =>
    cases e : child a (Project.entry s r) with
    | fail => simp [applyAction,e] at ok
    | ok u events =>
      simp only [applyAction,e,Result.ok.injEq] at ok
      rw [← ok.1]
      have hb := h _ _ _ _ e
      exact ⟨hb.1,hb.2,rfl⟩

inductive Operation where
  | encode (value : Option Nat)
  | decode

def step (site : Site) (g : Guards.Guard) (w : Nat) : Operation → Action
  | .encode v => Project.encode site g v (writer w)
  | .decode => Project.decode site g (reader w)

theorem step_bound (site : Site) (g : Guards.Guard) (w : Nat) (op : Operation) :
    Bounded (step site g w op) := by
  intro s t log inside h
  cases op with
  | encode v =>
    exact guarded_bounds site _ (writer_bounds w) s t (test s g)
      (Guards.send (test s g).result v) log inside h
  | decode =>
    exact guarded_bounds site _ (reader_bounds w) s t (test s g)
      (Guards.receive (test s g).result) log inside h

theorem lifted (site : Site) (g : Guards.Guard) (w : Nat) (op : Operation)
    (s : State Frame Nat) (after : List Action) (inside : s.pos ≤ s.cap)
    (rest : ∀ f ∈ after, Bounded f) :
    Lifting.Safe Root.machine
      (⟨s,s,step site g w op :: after⟩ : Root.Config Frame Nat Error Event) := by
  apply Root.root_safe _ _ inside
  exact List.forall_mem_cons.mpr ⟨step_bound _ _ _ _,rest⟩

theorem actual_send (site : Site) (g : Guards.Guard) (w v q : Nat) (out : Bits)
    (s : State Frame Nat) (h : (test s g).result = .ok true)
    (hw : Wire.emit s.staged.data s.pos w s.cap v = some (out,q)) :
    step site g w (.encode (some v)) s =
      .ok (stage s site q (test s g).remaining out (some v))
        [.inl (test s g),.inr (s.pos,w)] ∧
    q = s.pos + w ∧ (test s g).reads.length + (test s g).remaining = s.book ∧
    ∀ i, i < s.pos ∨ q ≤ i →
      PlacementProof.getStreamBit out i = PlacementProof.getStreamBit s.staged.data i := by
  obtain ⟨_,_,_,hq,_,_,outside⟩ := Primitive.write_spec hw
  refine ⟨?_,hq,Guards.paid _ _ _,outside⟩
  rw [step,encode_present _ _ _ _ _ h]
  simp [applyAction,Project.entry,writer,hw]

theorem actual_receive (site : Site) (g : Guards.Guard) (w v q : Nat)
    (s : State Frame Nat) (h : (test s g).result = .ok true)
    (hr : Primitive.readUInt s.staged.data s.pos w s.cap = some (v,q)) :
    step site g w .decode s =
      .ok (stage s site q (test s g).remaining s.staged.data (some v))
        [.inl (test s g),.inr (s.pos,w)] ∧
    q = s.pos + w ∧ v = Primitive.be (PlacementProof.readBitsLoop s.staged.data s.pos w) := by
  obtain ⟨_,_,hv,hq⟩ := (Primitive.read_spec _ _ _ _ _ _).mp hr
  refine ⟨?_,hq,hv⟩
  rw [step,decode_present _ _ _ _ h]
  simp [applyAction,Project.entry,reader,hr]

end Conditional
