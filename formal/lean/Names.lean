import Lexical
import Codebooks

namespace Names

/- A2-COMMON-003. Exact proto field spellings, after unescaping
   the option string. No search by JSON name, index or current value.
   The alphabet covers ASCII proto identifiers including underscore. -/
abbrev Word := List Char
abbrev Parts := Word × List Word

def initial (c : Char) :=
  decide (('A' ≤ c ∧ c ≤ 'Z') ∨ ('a' ≤ c ∧ c ≤ 'z') ∨ c = '_')

def allowed (c : Char) := initial c || decide ('0' ≤ c ∧ c ≤ '9')

def nameOK (s : Word) :=
  match s with
  | [] => false
  | c :: _ => initial c && s.all (fun d => allowed d && decide (d ≠ '.'))

def safe (p : Parts) := nameOK p.1 && p.2.all nameOK

def dots : Word → Parts
  | [] => ([],[])
  | c :: cs =>
    let p := dots cs
    if c = '.' then ([],p.1 :: p.2) else (c :: p.1,p.2)

def join (x : Word) : List Word → Word
  | [] => x
  | y :: ys => x ++ '.' :: join y ys

theorem restore (s : Word) : join (dots s).1 (dots s).2 = s := by
  induction s with
  | nil => rfl
  | cons c cs ih =>
    cases he : dots cs with
    | mk x xs =>
      rw [he] at ih
      change join x xs = cs at ih
      by_cases h : c = '.'
      · subst c; simp [dots,he,join,ih]
      · rw [dots]
        simp only [he,if_neg h]
        cases xs with
        | nil => exact congrArg (List.cons c) ih
        | cons => exact congrArg (List.cons c) ih

theorem no_dot {s : Word} (h : nameOK s = true) : ∀ c ∈ s, c ≠ '.' := by
  cases s with
  | nil => simp [nameOK] at h
  | cons =>
    simp only [nameOK,Bool.and_eq_true,List.all_eq_true,decide_eq_true_eq] at h
    exact fun c hc => (h.2 c hc).2

theorem before_dots (x s : Word) (h : ∀ c ∈ x, c ≠ '.') :
    dots (x ++ s) = (x ++ (dots s).1,(dots s).2) := by
  induction x with
  | nil => rfl
  | cons c cs ih =>
    have tail := ih (fun d hd => h d (List.mem_cons_of_mem _ hd))
    simp [dots,h c List.mem_cons_self,tail]

theorem split_names (x : Word) (xs : List Word)
    (h : nameOK x = true) (ht : xs.all nameOK = true) :
    dots (join x xs) = (x,xs) := by
  induction xs generalizing x with
  | nil =>
    have he := before_dots x [] (no_dot h)
    simpa [dots,join] using he
  | cons y ys ih =>
    change (nameOK y && ys.all nameOK) = true at ht
    rw [Bool.and_eq_true] at ht
    obtain ⟨hy,hys⟩ := ht
    rw [join,before_dots _ _ (no_dot h)]
    simp [dots,ih y hy hys]

def climb : Nat → Word → Word
  | 0, s => s
  | n+1, s => '.' :: '.' :: '/' :: climb n s

def peel : Word → Nat × Word
  | a :: b :: c :: cs =>
    if a = '.' ∧ b = '.' ∧ c = '/' then
      let p := peel cs
      (p.1+1,p.2)
    else (0,a :: b :: c :: cs)
  | [] => (0,[])
  | [a] => (0,[a])
  | [a,b] => (0,[a,b])

theorem restore_climb : ∀ s : Word, climb (peel s).1 (peel s).2 = s
  | [] => rfl
  | [_] => rfl
  | [_,_] => rfl
  | a :: b :: c :: cs => by
    by_cases h : a = '.' ∧ b = '.' ∧ c = '/'
    · obtain ⟨rfl,rfl,rfl⟩ := h
      simp [peel,climb,restore_climb cs]
    · simp [peel,climb,h]

theorem first_letter (c : Char) (cs : Word) (hn : c ≠ '.') :
    peel (c :: cs) = (0,c :: cs) := by
  cases cs with
  | nil => rfl
  | cons a tail =>
    cases tail with
    | nil => rfl
    | cons => simp [peel,hn]

theorem climb_exact (n : Nat) (s : Word) (h : peel s = (0,s)) :
    peel (climb n s) = (n,s) := by
  induction n with
  | zero => exact h
  | succ n ih => simp [climb,peel,ih]

structure Path where
  up : Nat
  names : Parts
  deriving DecidableEq

def render (p : Path) := climb p.up (join p.names.1 p.names.2)

def parse (s : Word) :=
  let p := peel s
  let ns := dots p.2
  if safe ns then some (Path.mk p.1 ns) else none

theorem exact_spelling (s : Word) (p : Path) :
    parse s = some p ↔ safe p.names = true ∧ render p = s := by
  constructor
  · dsimp only [parse]
    split
    · rename_i ok
      intro h
      have he := Option.some.inj h
      subst p
      exact ⟨ok,by simp [render,restore,restore_climb]⟩
    · intro h; contradiction
  · rintro ⟨ok,rfl⟩
    obtain ⟨n,x,xs⟩ := p
    change safe (x,xs) = true at ok
    have good : nameOK x = true ∧ xs.all nameOK = true := by
      simpa only [safe,Bool.and_eq_true] using ok
    have hx : nameOK x = true := good.1
    have he : peel (join x xs) = (0,join x xs) := by
      cases x with
      | nil => simp [nameOK] at hx
      | cons c cs =>
        have hn : c ≠ '.' := no_dot hx c List.mem_cons_self
        cases xs <;> exact first_letter c _ hn
    simp [render,parse,climb_exact n _ he,split_names _ _ hx good.2,ok]

theorem unambiguous (p q : Path) (hp : safe p.names = true)
    (hq : safe q.names = true) (h : render p = render q) : p = q :=
  Option.some.inj (((exact_spelling (render q) p).mpr ⟨hp,h⟩).symm.trans
    ((exact_spelling _ q).mpr ⟨hq,rfl⟩))

theorem spelling_controls :
    parse "../../a.B_4".toList = some ⟨2,"a".toList,["B_4".toList]⟩ ∧
    parse ".x".toList = none ∧ parse "x.".toList = none ∧
    parse "a..b".toList = none ∧ parse "x[2]".toList = none ∧
    parse "../".toList = none ∧ parse "4a".toList = none ∧
    parse "A".toList ≠ parse "a".toList := by decide

end Names
