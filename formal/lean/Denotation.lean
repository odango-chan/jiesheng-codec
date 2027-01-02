import Structure

namespace Denotation
open Budget Sequences Dynamic Structure

/- §8.4 local success in one direction. Supply each direction's
   independently specified primitive and delegated success relations.
   The proof lifts only local leaf equivalences and positive C3 units.
   It derives the composite relation including exact state transfer. -/
abbrev Rel (V : Type) := State V Book → State V Book → List Event → Prop

structure Interfaces (V : Type) where
  primitive : Nat → Rel V
  delegated : Nat → Rel V

variable {V : Type}

def Implements (op : Action V) (r : Rel V) :=
  ∀ s t xs, op s = .ok t xs ↔ r s t xs

def Linked (env : Interfaces V) : Node V → Prop
  | .primary i l _ => Implements l.eval (env.primitive i)
  | .external i l _ => Implements l.eval (env.delegated i)
  | .pair _ a b | .choose _ _ a b => Linked env a ∧ Linked env b
  | .region _ spec a => 0 < spec.unit ∧ Linked env a
  | .many _ _ _ _ a => Linked env a

def series (lim : Vector) (suffix a : Nat) (child : Rel V) :
    List Nat → Nat → Rel V
  | [],_,s,t,xs => s = t ∧ xs = []
  | w :: ws,i,s,t,xs =>
    ∃ (q : Nat) (u : State V Book) (ys zs : List Event),
      q + ws.length*a + suffix = s.cap ∧
      (∀ d, need s.book (fee (.instanceAt i s.pos)) d ≤ lim d) ∧
      child (narrow s (.instanceAt i s.pos) q) u ys ∧
      u.pos = s.pos+w ∧ u.cap = q ∧
      series lim suffix a child ws (i+1) {u with cap := s.cap} t zs ∧
      xs = (.instanceAt i s.pos :: ys) ++ zs

def inside (lim : Vector) (f : Dynamic.Frame) (child : Rel V) : Rel V := fun s t xs =>
  ∃ q u ys, f.inc ≤ f.prior ∧ f.prior ≤ s.pos ∧ f.len ≤ f.limit ∧ s.pos ≤ q ∧
    q + f.reserve ≤ s.cap ∧ q = s.pos - f.inc + f.len*f.unit ∧
    (∀ d, need s.book (fee (.boundary s.pos)) d ≤ lim d) ∧
    child (narrow s (.boundary s.pos) q) u ys ∧ u.pos = q ∧ u.cap = q ∧
    t = {u with cap := s.cap} ∧ xs = .boundary s.pos :: ys

def spec (env : Interfaces V) (lim : Vector) : Node V → Rel V
  | .primary i _ _ => env.primitive i
  | .external i _ _ => env.delegated i
  | .pair _ a b => fun s t xs =>
    ∃ u ys zs, spec env lim a s u ys ∧ spec env lim b u t zs ∧ xs = ys ++ zs
  | .region _ f a => inside lim f (spec env lim a)
  | .choose _ test a b => fun s =>
    match test s.staged with
    | none => fun _ _ => False
    | some true => spec env lim a s
    | some false => spec env lim b s
  | .many _ suffix a amount body => fun s t xs =>
    ∃ ws : List Nat, ws.length = amount s.staged ∧ (∀ w ∈ ws, a ≤ w) ∧
      s.pos + ws.sum + suffix ≤ s.cap ∧ series lim suffix a (spec env lim body) ws 0 s t xs

theorem chain (lim : Vector) (suffix a : Nat) (op : Action V) (r : Rel V)
    (h : Implements op r) (ws : List Nat) (i : Nat) (s t : State V Book) (xs : List Event) :
    Calls lim suffix a (fun _ => op) ws i s t xs ↔ series lim suffix a r ws i s t xs := by
  unfold Implements at h
  induction ws generalizing i s xs with
  | nil => rfl
  | cons w ws ih => simp only [Calls,series,ih,h]

theorem boundary (lim : Vector) (f : Dynamic.Frame) (op : Action V) (r : Rel V)
    (hu : 0 < f.unit) (h : Implements op r) :
    Implements (frame lim f op) (inside lim f r) := by
  intro s t xs
  have bound : ∀ q, endpoint f s = some q ↔
      f.inc ≤ f.prior ∧ f.prior ≤ s.pos ∧ f.len ≤ f.limit ∧ s.pos ≤ q ∧
      q + f.reserve ≤ s.cap ∧ q = s.pos-f.inc+f.len*f.unit :=
    fun _ => Regions.receive_exact _ _ _ _ _ _ _ _ _ hu
  constructor
  · intro ok
    rw [frame_split] at ok
    cases e : endpoint f s with
    | none => simp [e,never_ok] at ok
    | some q =>
      simp only [e] at ok
      obtain ⟨_,paid,u,ys,runChild,good,exactEnd,returnEq,logEq⟩ :=
        (granted _ _ _ _ _ _ _ _ _).mp ok
      obtain ⟨a,b,c,d,g,k⟩ := (bound _).mp e
      exact ⟨q,u,ys,a,b,c,d,g,k,paid,(h _ _ _).mp runChild,exactEnd rfl,
        good.2.2,returnEq,logEq⟩
  · rintro ⟨q,u,ys,a,b,c,d,g,k,paid,runChild,pos,cap,returnEq,logEq⟩
    rw [frame_split,(bound q).mpr ⟨a,b,c,d,g,k⟩]
    exact (granted _ _ _ _ _ _ _ _ _).mpr
      ⟨⟨d,by omega,Nat.zero_le _⟩,paid,u,ys,(h _ _ _).mpr runChild,
       ⟨by omega,by omega,cap⟩,fun _ => pos,returnEq,logEq⟩

theorem singleton (op : Action V) (s t : State V Book) (xs : List Event) :
    run [op] s = .ok t xs ↔ op s = .ok t xs := by
  cases h : op s <;> simp [run,h,Sequences.bind,prepend]

theorem lift (env : Interfaces V) (lim : Vector) (p : Node V) (ok : Linked env p) :
    Implements (eval lim p) (spec env lim p) := by
  induction p with
  | primary | external => exact ok
  | pair _ a b ih jh =>
    intro s t xs
    rw [eval,run,bind_ok_iff,spec]
    have left := ih ok.1
    have right := jh ok.2
    unfold Implements at left right
    simp only [singleton,left,right]
  | region _ _ _ ih => exact boundary _ _ _ _ ok.1 (ih ok.2)
  | choose _ test a b ih jh =>
    intro s t xs
    cases ht : test s.staged with
    | none => simp [eval,spec,ht]
    | some bit =>
      cases bit with
      | true => simpa only [eval,spec,ht] using ih ok.1 s t xs
      | false => simpa only [eval,spec,ht] using jh ok.2 s t xs
  | many _ suffix a amount body ih =>
    intro s t xs
    simp only [eval,spec,paid_path,chain lim suffix a _ _ (ih ok)]

theorem whole (env : Interfaces V) (lim : Vector) (p : Node V) (ok : Linked env p)
    (s t : State V Book) (xs : List Event) :
    run (Transaction.plan [eval lim p] Fault.trailing) s = .ok t xs ↔
      spec env lim p s t xs ∧ t.pos = t.cap ∧ t.pos % 8 = 0 := by
  rw [Transaction.exact_root,← run_ok_iff,singleton,lift env lim p ok s t xs]

end Denotation
