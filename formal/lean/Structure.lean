import Basis
import Dynamic

namespace Structure
open Sequences Transaction Budget Dynamic Separation Basis

/- Projection of paid executions in the restricted interface of IR-P6.
   Local tests may inspect acquired facts only. Each local leaf logs its
   one primary operation. A delegate has no local primary or iteration
   event. Bindings fix all ordinary action costs. No comparison is made
   across different continuations, bindings or chosen actions. -/
def sites : List Event → Hits
  | [] => []
  | .primary i b :: xs => (i,b) :: sites xs
  | _ :: xs => sites xs

def count : List Event → Nat
  | [] => 0
  | .instanceAt _ _ :: xs => count xs + 1
  | _ :: xs => count xs

theorem append (xs ys : List Event) :
    sites (xs ++ ys) = sites xs ++ sites ys ∧ count (xs ++ ys) = count xs + count ys := by
  induction xs with
  | nil => simp [sites,count]
  | cons x xs ih =>
    cases x <;> simp [sites,count,ih.1,ih.2] <;> omega

variable {V : Type}

def Projects (f : Form) (op : Action V) : Prop :=
  ∀ s t xs, s.pos ≤ s.cap → op s = .ok t xs → Trace f s.cap (sites xs) (count xs)

structure Leaf (V : Type) where
  eval : Action V
  sound : Sound eval

inductive Node (V : Type) where
  | primary (i : Nat) (leaf : Leaf V)
      (log : ∀ s t xs, leaf.eval s = .ok t xs →
        sites xs = [(i,s.cap)] ∧ count xs = 0)
  | external (i : Nat) (leaf : Leaf V)
      (log : ∀ s t xs, leaf.eval s = .ok t xs → sites xs = [] ∧ count xs = 0)
  | pair (i : Nat) (a b : Node V)
  | region (i : Nat) (spec : Dynamic.Frame) (a : Node V)
  | choose (i : Nat) (test : V → Option Bool) (a b : Node V)
  | many (i suffix minimum : Nat) (amount : V → Nat) (a : Node V)

def shape : Node V → Form
  | .primary i _ _ => .primitive i
  | .external i _ _ => .delegate i
  | .pair i a b => .pair i (shape a) (shape b)
  | .region i _ a => .region i (shape a)
  | .choose i _ a b => .choice i (shape a) (shape b)
  | .many i _ _ _ a => .repeatBody i (shape a)

def eval (lim : Vector) : Node V → Action V
  | .primary _ l _ | .external _ l _ => l.eval
  | .pair _ a b => run [eval lim a,eval lim b]
  | .region _ spec a => frame lim spec (eval lim a)
  | .choose i test a b => fun s =>
    match test s.staged with
    | none => .fail (.invalidCondition i s.pos) s.book []
    | some true => eval lim a s
    | some false => eval lim b s
  | .many _ suffix minimum amount a => fun s =>
      counted lim suffix minimum (fun _ => eval lim a) (amount s.staged) 0 s

theorem sound (lim : Vector) (p : Node V) : Sound (eval lim p) := by
  induction p with
  | primary _ l _ | external _ l _ => exact l.sound
  | pair _ _ _ ih jh =>
    rw [eval]
    apply compose
    exact List.forall_mem_cons.mpr ⟨ih,List.forall_mem_cons.mpr ⟨jh,by simp⟩⟩
  | region _ _ _ ih => exact frame_sound _ _ _ ih
  | choose _ _ _ _ ih jh =>
    constructor
    · intro s t xs hp ok
      simp only [eval] at ok
      split at ok
      · contradiction
      · exact ih.1 s t xs hp ok
      · exact jh.1 s t xs hp ok
    · intro s
      simp only [eval]
      split
      · exact Transaction.stable _
      · exact ih.2 s
      · exact jh.2 s
  | many _ suffix a amount _ ih =>
    have ok := fun n => counted_sound lim suffix a _ (fun _ => ih) n 0
    exact ⟨fun s => (ok (amount s.staged)).1 s,fun s => (ok (amount s.staged)).2 s⟩

theorem iteration (lim : Vector) (site suffix minimum : Nat)
    (f : Form) (item : Action V) (child : Projects f item) (n i : Nat) :
    Projects (.repeatBody site f) (counted lim suffix minimum (fun _ => item) n i) := by
  intro s t xs hp ok
  induction n generalizing i s xs with
  | zero =>
    rw [counted] at ok
    split at ok
    · obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
      exact .zero
    · contradiction
  | succ n ih =>
    rw [counted] at ok
    cases h : Counted.ceiling s.pos s.cap suffix n minimum with
    | none => simp [h] at ok
    | some q =>
      simp only [h,bind_ok_iff] at ok
      obtain ⟨u,ys,zs,head,rest,rfl⟩ := ok
      obtain ⟨fit,_,v,as',hit,good,_,rfl,rfl⟩ := (granted _ _ _ _ _ _ _ _ _).mp head
      have x := child _ _ _ fit.1 hit
      have y := ih (i+1) {v with cap := s.cap} zs (Nat.le_trans good.2.1 fit.2.1) rest
      rw [(append _ _).1,(append _ _).2,
        show sites (.instanceAt i s.pos :: as') = sites as' by rfl,
        show count (.instanceAt i s.pos :: as') = count as' + 1 by rfl,
        show count as' + 1 + count zs = count as' + count zs + 1 by omega]
      exact .more fit.2.1 x y

theorem projection (lim : Vector) (p : Node V) : Projects (shape p) (eval lim p) := by
  induction p with
  | primary i leaf log =>
    intro s t xs hp ok
    rw [(log s t xs ok).1,(log s t xs ok).2]
    exact .access
  | external i leaf log =>
    intro s t xs hp ok
    rw [(log s t xs ok).1,(log s t xs ok).2]
    exact .external
  | pair i a b ih jh =>
    intro s t xs hp ok
    rw [eval,run_ok_iff] at ok
    obtain ⟨u,ys,zs,head,⟨v,ws,tail,second,⟨_,rfl⟩,rfl⟩,rfl⟩ := ok
    have he := (sound lim a).1
    have left := ih _ _ _ hp head
    have right := jh _ _ _ (he _ _ _ hp head).2.1 second
    rw [List.append_nil,(append _ _).1,(append _ _).2]
    have cap : u.cap = s.cap := by
      exact (he _ _ _ hp head).2.2
    rw [cap] at right
    exact .seq left right
  | region i spec a ih =>
    intro s t xs hp ok
    rw [eval,frame_split] at ok
    cases h : endpoint spec s with
    | none => simp [h,never_ok] at ok
    | some q =>
      simp only [h] at ok
      obtain ⟨fit,_,u,ys,hit,_,_,_,rfl⟩ := (granted _ _ _ _ _ _ _ _ _).mp ok
      exact .limit fit.2.1 (ih _ _ _ fit.1 hit)
  | choose i test a b ih jh =>
    intro s t xs hp ok
    simp only [eval] at ok
    split at ok
    · contradiction
    · exact .yes (ih _ _ _ hp ok)
    · exact .no (jh _ _ _ hp ok)
  | many i suffix a amount p ih =>
    intro s
    exact iteration lim i suffix a _ _ ih (amount s.staged) 0 s

end Structure
