import Funding
import Transaction

namespace Continuation
open Funding Prefixes Budget

/- §8.4. A carries all private exit data, including the real bit
   position, scope and effects. D contains the frozen inner fault.
   The continuation has no access to limits. A recovery continuation
   can be supplied only at an authorized handler. Refusals are never
   passed to it. -/
variable {A B D : Type}

def plug (k : Except D A → Program B D) : Program A D → Program B D
  | .accept x => k (.ok x)
  | .reject d => k (.error d)
  | .pay e f => .pay e (fun _ => plug k (f ()))

def pass (g : A → Program B D) : Except D A → Program B D
  | .ok x => g x
  | .error d => .reject d

def resume (lim : Vector) (k : Except D A → Program B D) :
    Book × Verdict A D → Book × Verdict B D
  | (s,.result out) => actual lim s (k out)
  | (s,.refused i d) => (s,.refused i d)

theorem limited (p : Program A D) (lim : Vector) (s : Book) (k : Except D A → Program B D) :
    actual lim s (plug k p) = resume lim k (actual lim s p) := by
  induction p generalizing s with
  | accept | reject => rfl
  | pay e f ih =>
    simp only [plug,actual]
    cases scan lim (release s e) e.demand order
    · exact ih () (next s e)
    · rfl

theorem logical (p : Program A D) (k : Except D A → Program B D) :
    reference (plug k p) =
      ((reference p).1 ++ (reference (k (reference p).2)).1,
       (reference (k (reference p).2)).2) := by
  induction p with
  | accept | reject => rfl
  | pay e f ih => simp only [plug,reference,ih,List.cons_append]

theorem forward_failure (p : Program A D) (g : A → Program B D)
    (s t : Book) (lim : Vector) (cause : D)
    (fail : actual lim s p = (t,.result (.error cause))) :
    actual lim s (plug (pass g) p) = (t,.result (.error cause)) := by
  rw [limited,fail]
  rfl

theorem no_catch (p : Program A D) (k : Except D A → Program B D)
    (s t : Book) (lim : Vector) (i : Nat) (d : Dim)
    (denied : actual lim s p = (t,.refused i d)) :
    actual lim s (plug k p) = (t,.refused i d) := by
  rw [limited,denied]
  rfl

theorem pass_to_parent (p : Program A D) (g : A → Program B D)
    (s t : Book) (lim : Vector) (x : A)
    (success : actual lim s p = (t,.result (.ok x))) :
    actual lim s (plug (pass g) p) = actual lim t (g x) := by
  rw [limited,success]
  rfl

theorem threshold (s : Book) (xs ys : List Event) (d : Dim) :
    required s (xs ++ ys) d =
      max (required s xs d) (required (finish s xs) ys d) := by
  induction xs generalizing s with
  | nil => simp [required,finish]
  | cons e xs ih =>
    simp only [List.cons_append,required,finish,ih,Nat.max_assoc]

theorem both (p : Program A D) (k : Except D A → Program B D) (s : Book) (lim : Vector) :
    (∀ d, required s (reference (plug k p)).1 d ≤ lim d) ↔
      (∀ d, required s (reference p).1 d ≤ lim d) ∧
      (∀ d, required (finish s (reference p).1)
        (reference (k (reference p).2)).1 d ≤ lim d) := by
  simp only [logical,threshold,Nat.max_le,forall_and]

/- Substitution includes the charged event sites and every release
   and reservation, rather than just equality of public results. -/
def stack : List (Except D A → Program A D) → Program A D → Program A D
  | [],p => p
  | k :: ks,p => stack ks (plug k p)

theorem substitute (p q : Program A D) (ks : List (Except D A → Program A D))
    (eq : reference p = reference q) (lim : Vector) (s : Book) :
    reference (stack ks p) = reference (stack ks q) ∧
    actual lim s (stack ks p) = actual lim s (stack ks q) := by
  induction ks generalizing p q with
  | nil =>
    exact ⟨eq,by rw [stack,stack,simulation,simulation,eq]⟩
  | cons k ks ih =>
    exact ih _ _ (by rw [logical,logical,eq])

theorem outer_denial (p : Program A D) (ks : List (Except D A → Program A D))
    (lim : Vector) (s t : Book) (i : Nat) (d : Dim)
    (denied : actual lim s p = (t,.refused i d)) :
    actual lim s (stack ks p) = (t,.refused i d) := by
  induction ks generalizing p with
  | nil => exact denied
  | cons k ks ih => exact ih _ (no_catch _ _ _ _ _ _ _ denied)

end Continuation
