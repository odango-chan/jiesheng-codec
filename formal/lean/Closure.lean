import Inventory
import CoveredHandoff
import ChildLease

namespace Closure
open GroupRun Inventory Sequences Coverage BitSlice GroupMask

/- LC-P2, §4.5.2. Geometry of a selected finite closure. Control and
   width dependencies are fixed before each observed access. An edge
   enters an exact subregion. The delegated semantic relation remains
   external. Only the private wire interface and handoff are used here.
   Observations in the proof log are ghost slices, not runtime reads. -/
structure Foreign where
  site : Handoff.Site
  decode : List Bool → Budget.Vector → Metered.Record (List Bool)
  encode : List Bool → Budget.Vector → Metered.Record (Handoff.Private site.width)

def foreign (lim : Budget.Vector) (f : Foreign) : Direction → CoveredHandoff.Action
  | .input => CoveredHandoff.receive lim f.site fun bits cap =>
      ChildLease.sanitize (f.decode bits cap)
  | .output => CoveredHandoff.send lim f.site fun bits cap =>
      ChildLease.sanitize (f.encode bits cap)

theorem bridge (lim : Budget.Vector) (a : Handoff.Site) (d : Direction) {R : Type}
    (b : Handoff.Binding (List Bool) R a.width) (s t : St) (xs : List Handoff.Log)
    (ok : CoveredHandoff.step lim a d b s = .ok t xs) :
    s.pos+a.width ≤ s.cap ∧ s.pos+a.width ≤ s.staged.data.length*8 ∧
    ∃ u, Handoff.step lim a b (CoveredHandoff.prepare s (CoveredHandoff.region a s d)) =
      .ok u xs ∧ t.pos = u.pos ∧ t.cap = s.cap ∧ t.staged = u.staged := by
  unfold CoveredHandoff.step at ok
  dsimp only at ok
  unfold CoveredHandoff.resolve at ok
  split at ok <;> try contradiction
  rename_i u ys hit
  obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
  refine ⟨?_,?_,u,hit,rfl,?_,rfl⟩ <;>
    unfold Handoff.step at hit <;> split at hit <;> try contradiction
  · rename_i fit
    change s.pos ≤ min s.cap (s.staged.data.length*8) ∧
      a.width ≤ min s.cap (s.staged.data.length*8) - s.pos at fit
    omega
  · rename_i fit
    change s.pos ≤ min s.cap (s.staged.data.length*8) ∧
      a.width ≤ min s.cap (s.staged.data.length*8) - s.pos at fit
    omega
  · split at hit
    · contradiction
    · unfold Handoff.finished at hit
      dsimp only at hit
      split at hit <;> try contradiction
      rw [← (Result.ok.inj hit).1]
      rfl

theorem external_frame (lim : Budget.Vector) (f : Foreign) (d : Direction)
    (s t : St) (xs : List Handoff.Log) (ok : foreign lim f d s = .ok t xs) :
    let bits := slice t.staged.data s.pos f.site.width
    bits.length = f.site.width ∧ Frame d s t bits := by
  suffices t.cap = s.cap ∧
      Adjacent.Frame s.staged.data t.staged.data s.pos f.site.width s.cap t.pos ∧
      (d = .input → t.staged.data = s.staged.data) by
    obtain ⟨cap,frame,same⟩ := this
    have fit : s.pos + f.site.width ≤ t.staged.data.length*8 := by
      rw [frame.2.2.2.1,← frame.1]
      exact frame.2.2.1
    have size := slice_size _ _ _ fit
    exact ⟨size,cap,by rw [size]; exact frame,same,by rw [size]⟩
  cases d with
  | input =>
    let dec := fun bits cap => ChildLease.sanitize (f.decode bits cap)
    obtain ⟨bound,phys,u,hit,pos,cap,st⟩ :=
      bridge lim f.site .input (Handoff.decode _ dec) _ _ _ ok
    unfold Handoff.step at hit
    split at hit
    · split at hit
      · contradiction
      · unfold Handoff.finished at hit
        dsimp only at hit
        split at hit <;> try contradiction
        rw [← (Result.ok.inj hit).1] at pos st
        rw [pos,st]
        exact ⟨cap,⟨rfl,bound,phys,rfl,fun _ _ => rfl⟩,fun _ => rfl⟩
    · contradiction
  | output =>
    let enc := fun bits cap => ChildLease.sanitize (f.encode bits cap)
    obtain ⟨bound,phys,u,hit,pos,cap,st⟩ :=
      bridge lim f.site .output (Handoff.encode _ enc) _ _ _ ok
    obtain ⟨delta,_,bits,len,cut⟩ := Handoff.send_frame _ _ _ _ _ _ hit
    rw [pos,st,delta]
    rw [delta] at cut
    exact ⟨cap,Adjacent.frame_of_cut bits len bound phys cut,by intro h; contradiction⟩

inductive Tree where
  | absent
  | group (spec : Spec)
  | delegate (f : Foreign)
  | seq (x y : Tree)
  | enter (stop : Nat) (body : Tree)

def widths : Tree → List Nat
  | .absent => []
  | .group cs => cs.map Members.Cell.width
  | .delegate f => [f.site.width]
  | .seq x y => widths x ++ widths y
  | .enter _ x => widths x

inductive Error where
  | group (why : GroupRun.Fault)
  | foreignCall (why : Handoff.Fault)
  | overflow (p : Nat)
  | region (p : Nat)
  | tail (p : Nat)

abbrev Stepper := Step Access.Buffer Ledger Error (List Bool)

def inner (s : St) (q : Nat) := {s with cap := q}

def scopedStep (m q : Nat) (body : Stepper) : Stepper := fun s =>
  if s.pos ≤ q ∧ q ≤ s.cap ∧ q ≤ m then
    match body (inner s q) with
    | .fail e b xs => .fail e b xs
    | .ok u xs =>
      if u.pos = q then .ok {u with cap := s.cap} xs else .fail (.tail u.pos) u.book xs
  else .fail (.region s.pos) s.book []

def exec (lim : Budget.Vector) (m : Nat) (d : Direction) : Tree → Stepper
  | .absent => fun s => .ok s []
  | .group cs => fun s =>
    match GroupRun.job lim m d cs s with
    | .fail e b xs => .fail (.group e) b xs.flatten
    | .ok t xs => .ok t xs.flatten
  | .delegate f => fun s =>
    if s.pos ≤ m ∧ f.site.width ≤ m-s.pos then
      match foreign lim f d s with
      | .fail e b _ => .fail (.foreignCall e) b []
      | .ok t _ => .ok t [slice t.staged.data s.pos f.site.width]
    else .fail (.overflow s.pos) s.book []
  | .seq x y => fun s => Sequences.bind (exec lim m d x s) (exec lim m d y)
  | .enter q x => scopedStep m q (exec lim m d x)

theorem cell_sizes (d : Direction) (cs : Spec) (xs : Parts) (ok : Aligned d cs xs) :
    xs.map List.length = cs.map Members.Cell.width := by
  induction cs generalizing xs with
  | nil => cases xs <;> simp [Aligned] at *
  | cons c cs ih =>
    cases xs with
    | nil => simp [Aligned] at ok
    | cons x xs => simp only [List.map_cons,ok.1.1,ih xs ok.2]

theorem simulation (lim : Budget.Vector) (m : Nat) (d : Direction) (plan : Tree)
    (s t : St) (xs : Parts) (cap : s.pos ≤ s.cap) (phys : s.pos ≤ s.staged.data.length*8)
    (ok : exec lim m d plan s = .ok t xs) :
    xs.map List.length = widths plan ∧ Frame d s t xs.flatten := by
  induction plan generalizing s t xs with
  | absent =>
    obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
    exact ⟨rfl,rfl,⟨rfl,cap,phys,rfl,fun _ _ => rfl⟩,fun _ => rfl,by simp [slice]⟩
  | group cs =>
    simp only [exec] at ok
    split at ok
    · contradiction
    · rename_i u log h
      obtain ⟨ys,rfl,good,frame⟩ := contributions _ _ _ _ _ _ _ h
      obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
      simpa [widths] using And.intro (cell_sizes _ _ _ good) frame
  | delegate f =>
    simp only [exec] at ok
    split at ok
    · split at ok
      · contradiction
      · rename_i u log h
        obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
        obtain ⟨size,frame⟩ := external_frame _ _ _ _ _ _ h
        exact ⟨by simp [widths,size],by simpa using frame⟩
    · contradiction
  | seq x y left right =>
    rw [exec] at ok
    obtain ⟨u,as',bs,h,k,rfl⟩ := (bind_ok_iff _ _ _ _).mp ok
    obtain ⟨a,first⟩ := left s u _ cap phys h
    obtain ⟨ec,⟨_,hc,hp,sz,_⟩,_⟩ := (show Frame d s u as'.flatten from first)
    obtain ⟨b,last⟩ := right u t _ (by omega) (by omega) k
    rw [widths,List.map_append,a,b,List.flatten_append]
    exact ⟨rfl,GroupRun.join d s u t _ _ first last⟩
  | enter q x ih =>
    rw [exec] at ok
    unfold scopedStep at ok
    split at ok
    · rename_i fit
      split at ok
      · contradiction
      · rename_i u ys h
        split at ok
        · obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
          obtain ⟨len,_,⟨pos,high,bound,sz,away⟩,same,saved⟩ := ih (inner s q) u ys fit.1 phys h
          exact ⟨len,rfl,⟨pos,Nat.le_trans high fit.2.1,bound,sz,away⟩,same,saved⟩
        · contradiction
    · contradiction

/- Carry each source constraint through the very same nested trace.
   P is the independently imported interpretation of each external
   binding, conditional on success of its actual private handoff. -/
abbrev Model := Foreign → St → St → Prop

def Meaning (d : Direction) (P : Model) : Tree → St → St → Parts → Prop
  | .absent,s,t,xs => t = s ∧ xs = []
  | .group cs,s,t,xs => Aligned d cs xs ∧ Frame d s t xs.flatten
  | .delegate f,s,t,xs => P f s t ∧ xs = [slice t.staged.data s.pos f.site.width] ∧
      Frame d s t xs.flatten
  | .seq x y,s,t,xs => ∃ u a b, xs = a ++ b ∧ Meaning d P x s u a ∧ Meaning d P y u t b
  | .enter q x,s,t,xs => s.pos ≤ q ∧ q ≤ s.cap ∧ t.pos = q ∧ t.cap = s.cap ∧
      ∃ u, t = {u with cap := s.cap} ∧ Meaning d P x (inner s q) u xs

theorem interpretation (lim : Budget.Vector) (m : Nat) (d : Direction) (P : Model)
    (external : ∀ f s t log, foreign lim f d s = .ok t log → P f s t)
    (plan : Tree) (s t : St) (xs : Parts) (ok : exec lim m d plan s = .ok t xs) :
    Meaning d P plan s t xs := by
  induction plan generalizing s t xs with
  | absent =>
    obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
    exact ⟨rfl,rfl⟩
  | group cs =>
    simp only [exec] at ok
    split at ok
    · contradiction
    · rename_i u log h
      obtain ⟨ys,rfl,good,frame⟩ := contributions _ _ _ _ _ _ _ h
      obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
      simpa [Meaning] using And.intro good frame
  | delegate f =>
    simp only [exec] at ok
    split at ok
    · split at ok
      · contradiction
      · rename_i u log h
        obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
        exact ⟨external _ _ _ _ h,rfl,by simpa using (external_frame _ _ _ _ _ _ h).2⟩
    · contradiction
  | seq x y left right =>
    rw [exec] at ok
    obtain ⟨u,a,b,h,k,rfl⟩ := (bind_ok_iff _ _ _ _).mp ok
    exact ⟨u,a,b,rfl,left _ _ _ h,right _ _ _ k⟩
  | enter q x ih =>
    rw [exec] at ok
    unfold scopedStep at ok
    split at ok
    · rename_i fit
      split at ok
      · contradiction
      · rename_i u ys h
        split at ok
        · rename_i stop
          obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
          exact ⟨fit.1,fit.2.1,stop,rfl,u,rfl,ih _ _ _ h⟩
        · contradiction
    · contradiction

theorem nested_control (lim : Budget.Vector) (m : Nat) (s t : St)
    (site : FieldRun.Site) (q : Nat) :
    exec lim m .output (.enter q (.group [Members.fixed site [true]])) s ≠ .ok t [[false]] := by
  intro ok
  have proof := interpretation lim m .output (fun _ _ _ => True)
    (fun _ _ _ _ _ => trivial) _ _ _ _ ok
  obtain ⟨_,_,_,_,_,_,aligned,_⟩ := proof
  have bad : some [true] = some [false] := aligned.1.2
  simp at bad

theorem rollback (lim : Budget.Vector) (m : Nat) (d : Direction) (x y : Tree)
    (s u : St) (xs ys : Parts) (e : Error) (b : Ledger)
    (head : exec lim m d x s = .ok u xs) (bad : exec lim m d y u = .fail e b ys) :
    let r := exec lim m d (.seq x y) s
    r = .fail e b (xs ++ ys) ∧ unwind s r = {s with book := b} := by
  simp [exec,head,bad,Sequences.bind,prepend,unwind]

end Closure
