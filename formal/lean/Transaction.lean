import Root
import Prefixes

namespace Transaction
open Sequences Budget

/- A3-COMMON-001/011/012. Reversible fields live in V. The ledger and
   trace are private evidence, never part of a failed public result.
   Each action is an admitted transition, including charges for checks
   and pre-reserved cleanup. The exact return gate itself has no effect. -/
variable {V D E : Type}

abbrev Op (V D E : Type) := Step V Book D E

def spent : Result V Book D E → Book
  | .fail _ b _ => b
  | .ok t _ => t.book

def Keeps (a b : Book) : Prop :=
  ∀ d, (peak d = false → a.current d ≤ b.current d) ∧ a.high d ≤ b.high d

theorem stable (s : Book) : Keeps s s :=
  fun _ => ⟨fun _ => Nat.le_refl _,Nat.le_refl _⟩

theorem chain {a b c : Book} (ab : Keeps a b) (bc : Keeps b c) : Keeps a c :=
  fun d => ⟨fun h => Nat.le_trans ((ab d).1 h) ((bc d).1 h),
    Nat.le_trans (ab d).2 (bc d).2⟩

theorem preserve (s : Book) (e : Prefixes.Event) :
    Keeps s (Prefixes.release s e) ∧ Keeps s (Prefixes.next s e) := by
  constructor <;> intro d <;> cases h : peak d <;>
    simp [Prefixes.release,Prefixes.next,commit,h]
  exact Nat.le_max_left _ _

def Sound (f : Op V D E) : Prop :=
  Bounded f ∧ ∀ s, Keeps s.book (spent (f s))

theorem compose (fs : List (Op V D E)) (ok : ∀ f ∈ fs, Sound f) :
    Sound (run fs) := by
  refine ⟨sequence_bounded fs (fun f h => (ok f h).1),?_⟩
  intro s
  induction fs generalizing s with
  | nil => exact stable _
  | cons f fs ih =>
    obtain ⟨hf,rest⟩ := List.forall_mem_cons.mp ok
    have h := hf.2 s
    rw [run]
    cases k : f s with
    | fail => rw [k] at h; exact h
    | ok u xs =>
      rw [k] at h
      apply chain (b := u.book) h
      have t := ih rest u
      change Keeps u.book (spent (prepend xs (run fs u)))
      cases a : run fs u <;> rw [a] at t <;> exact t

/- Exact span is fixed by the supplied bytes on receive and by the
   independently measured output on send. A partial octet cannot commit. -/
def gate (fault : Nat → D) : Op V D E := fun s =>
  if s.pos = s.cap ∧ s.pos % 8 = 0 then .ok s [] else .fail (fault s.pos) s.book []

theorem gate_sound (fault : Nat → D) : Sound (gate (V := V) (E := E) fault) := by
  constructor
  · intro s t xs hp h
    unfold gate at h
    split at h
    · obtain ⟨rfl,_⟩ := Result.ok.inj h
      exact ⟨Nat.le_refl _,hp,rfl⟩
    · contradiction
  · intro s
    unfold gate
    split <;> exact stable _

def plan (body : List (Op V D E)) (fault : Nat → D) := body ++ [gate fault]

theorem admitted (body : List (Op V D E)) (fault : Nat → D)
    (localOK : ∀ f ∈ body, Sound f) : ∀ f ∈ plan body fault, Sound f := by
  intro f hf
  rcases List.mem_append.mp hf with h|h
  · exact localOK f h
  · obtain rfl := List.mem_singleton.mp h
    exact gate_sound _

theorem exact_root (body : List (Op V D E)) (fault : Nat → D)
    (s t : State V Book) (xs : List E) :
    run (plan body fault) s = .ok t xs ↔
      Path body s t xs ∧ t.pos = t.cap ∧ t.pos % 8 = 0 := by
  rw [plan,run_append,bind_ok_iff]
  constructor
  · rintro ⟨u,as',bs,h,k,rfl⟩
    by_cases a : u.pos = u.cap ∧ u.pos % 8 = 0
    · rw [run,gate,if_pos a] at k
      change @Result.ok V Book D E u [] = Result.ok t bs at k
      obtain ⟨rfl,rfl⟩ := Result.ok.inj k
      rw [List.append_nil]
      exact ⟨(run_ok_iff _ _ _ _).mp h,a⟩
    · rw [run,gate,if_neg a] at k
      contradiction
  · rintro ⟨h,a⟩
    exact ⟨t,xs,[],(run_ok_iff _ _ _ _).mpr h,by rw [run,gate,if_pos a]; rfl,
      (List.append_nil xs).symm⟩

theorem safe (body : List (Op V D E)) (fault : Nat → D)
    (s : State V Book) (hp : s.pos ≤ s.cap) (ok : ∀ f ∈ body, Sound f) :
    Lifting.Safe Root.machine (⟨s,s,plan body fault⟩ : Root.Config V Book D E) ∧
    Keeps s.book (spent (run (plan body fault) s)) :=
  ⟨Root.root_safe _ _ hp (fun f h => (admitted body fault ok f h).1),
    (compose _ (admitted body fault ok)).2 s⟩

def publish : Result V Book D E → Except D (Nat × V)
  | .ok t _ => .ok (t.pos,t.staged)
  | .fail d _ _ => .error d

theorem abort (fs : List (Op V D E)) (ok : ∀ f ∈ fs, Sound f)
    (s : State V Book) (d : D) (b : Book) (zs : List E)
    (bad : run fs s = .fail d b zs) :
    publish (run fs s) = .error d ∧ unwind s (run fs s) = {s with book := b} ∧
    Keeps s.book b ∧ ∃ left f right u xs ys,
      fs = left ++ f :: right ∧ Path left s u xs ∧
      f u = .fail d b ys ∧ Keeps u.book b ∧ zs = xs ++ ys := by
  have h := (compose fs ok).2 s
  rw [bad] at h
  obtain ⟨left,f,right,u,xs,ys,eq,path,err,join⟩ := (first_failure _ _ _ _ _).mp bad
  have debit := (ok f (by simp [eq])).2 u
  rw [err] at debit
  rw [bad]
  exact ⟨rfl,rfl,h,left,f,right,u,xs,ys,eq,path,err,debit,join⟩

theorem empty_controls :
    let reject : Nat → Nat := id
    let test := run (plan ([] : List (Op Nat Nat Nat)) reject)
    publish (test ⟨0,8,0,initial⟩) = .error 0 ∧
    publish (test ⟨3,3,0,initial⟩) = .error 3 ∧
    publish (test ⟨0,0,0,initial⟩) = .ok (0,0) := ⟨rfl,rfl,rfl⟩

end Transaction
