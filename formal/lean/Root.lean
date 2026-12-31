import Lifting

namespace Root
open Sequences Lifting

/- §8.4, fixed response stream and direction. Pending actions include
   the scheduled checks and terminal publication check. Q is the ledger
   that survives failure. At the root every other effect is staged. -/
structure Config (V Q D E : Type) where
  saved : State V Q
  current : State V Q
  pending : List (Step V Q D E)

variable {V Q D E : Type}

abbrev Exit (V Q D : Type) := State V Q × Option D
abbrev Move (V Q D E : Type) := Action (Config V Q D E) E (Exit V Q D)

def advance (c : Config V Q D E) : Move V Q D E :=
  match c.pending with
  | [] => .stop [] (c.current,none)
  | f :: fs =>
    match f c.current with
    | .fail d b xs => .stop xs ({c.saved with book := b},some d)
    | .ok u xs => .next xs ⟨c.saved,u,fs⟩

inductive Rule : Config V Q D E → Move V Q D E → Prop
  | done {a s} : Rule ⟨a,s,[]⟩ (.stop [] (s,none))
  | fail {a s} {f : Step V Q D E} {fs d b xs} : f s = Result.fail d b xs →
      Rule ⟨a,s,f::fs⟩ (.stop xs ({a with book := b},some d))
  | step {a s} {f : Step V Q D E} {fs u xs} : f s = Result.ok u xs →
      Rule ⟨a,s,f::fs⟩ (.next xs ⟨a,u,fs⟩)

theorem enabled (c : Config V Q D E) (a : Move V Q D E) :
    Rule c a ↔ advance c = a := by
  constructor
  · intro h
    cases h with
    | done => rfl
    | fail bad => simp [advance,bad]
    | step ok => simp [advance,ok]
  · rintro rfl
    obtain ⟨save,s,fs⟩ := c
    cases fs with
    | nil => exact .done
    | cons f fs =>
      cases h : f s with
      | fail => simp only [advance,h]; exact .fail h
      | ok => simp only [advance,h]; exact .step h

def entry (c : Config V Q D E) : Prop :=
  c.current.pos ≤ c.current.cap ∧ ∀ f ∈ c.pending, Bounded f

def link (c : Config V Q D E) (xs : List E) (b : Config V Q D E) : Prop :=
  c.saved = b.saved ∧ c.current.pos ≤ b.current.pos ∧
    b.current.cap = c.current.cap ∧
    ∃ f, c.pending = f :: b.pending ∧ f c.current = .ok b.current xs

def post (c : Config V Q D E) (zs : List E) (r : Exit V Q D) : Prop :=
  match r.2 with
  | none => Path c.pending c.current r.1 zs
  | some d => r.1 = {c.saved with book := r.1.book} ∧
    ∃ before f after u xs ys, c.pending = before ++ f :: after ∧
      Path before c.current u xs ∧ f u = .fail d r.1.book ys ∧ zs = xs ++ ys

def machine : Machine (Config V Q D E) E (Exit V Q D) :=
  ⟨fun c a => advance c = a,Rule,entry,link,post⟩

theorem local_rule (c : Config V Q D E) (h : entry c) :
    Local machine c := by
  refine ⟨enabled c,⟨advance c,(enabled c _).mpr rfl⟩,?_,?_⟩
  · intro t r a
    change Rule c (.stop t r) at a
    cases a with
    | done => exact ⟨rfl,rfl⟩
    | fail bad => exact ⟨rfl,[],_,_,_,[],_,rfl,⟨rfl,rfl⟩,bad,rfl⟩
  · intro p b a
    change Rule c (.next p b) at a
    cases a with
    | @step saved s f fs u xs ok =>
      obtain ⟨hs,all⟩ := h
      obtain ⟨hf,rest⟩ := List.forall_mem_cons.mp all
      obtain ⟨lo,hi,hcap⟩ := hf s u xs hs ok
      refine ⟨⟨hi,rest⟩,⟨rfl,lo,hcap,f,rfl,ok⟩,?_⟩
      rintro t ⟨last,reason⟩ suffix
      cases reason with
      | none => exact ⟨u,xs,t,ok,suffix,rfl⟩
      | some d =>
        change post ⟨saved,u,fs⟩ t (last,some d) at suffix
        simp only [post] at suffix
        obtain ⟨undo,before,g,after,v,ys,zs,rfl,path,bad,join⟩ := suffix
        exact ⟨undo,f::before,g,after,v,xs++ys,zs,rfl,
          ⟨u,xs,ys,ok,path,rfl⟩,bad,by rw [join,List.append_assoc]⟩

theorem root_safe (s : State V Q) (fs : List (Step V Q D E)) (inside : s.pos ≤ s.cap)
    (bounded : ∀ f ∈ fs, Bounded f) :
    Safe machine (⟨s,s,fs⟩ : Config V Q D E) := by
  apply lift_all machine _ (measure (fun c : Config V Q D E => c.pending.length)).wf
    local_rule _ _ ⟨inside,bounded⟩
  intro c _ p b a
  change Rule c (.next p b) at a
  cases a
  exact Nat.lt_succ_self _

end Root
