import MessageSlots

namespace FreshHosts
open Names MessageSlots

/- A2-COMMON-002. The host supplies all occupied or reserved tags
   and names in the target scope, including names introduced by other
   declarations. Interned owner identities have a separate namespace.
   A field number is a PB identity; it never determines wire order. -/
structure Scope where
  tags : List Nat
  names : List Word
  owners : List Nat

def available (s : Scope) (n : Nat) :=
  decide (0 < n ∧ n < 536870912 ∧ (n < 19000 ∨ 20000 ≤ n) ∧ n ∉ s.tags)

def search (s : Scope) (lo : Nat) : Nat → Option Nat
  | 0 => none
  | n+1 => if available s lo then some lo else search s (lo+1) n

theorem missing (s : Scope) (lo n : Nat) :
    search s lo n = none ↔ ∀ k, lo ≤ k → k < lo+n → available s k = false := by
  induction n generalizing lo with
  | zero =>
    constructor
    · intro _ k _ _
      omega
    · intro _
      rfl
  | succ n ih =>
    rw [search]
    split
    · rename_i free
      constructor
      · intro h
        contradiction
      · intro h
        have eq := h lo (by omega) (by omega)
        rw [free] at eq
        contradiction
    · rename_i busy
      rw [ih]
      constructor
      · intro h k lower upper
        by_cases he : k = lo
        · subst k
          exact Bool.eq_false_iff.mpr busy
        · exact h k (by omega) (by omega)
      · intro h k _ _
        exact h k (by omega) (by omega)

theorem chosen {s : Scope} {lo n k : Nat} (h : search s lo n = some k) :
    available s k = true := by
  induction n generalizing lo with
  | zero => simp [search] at h
  | succ n ih =>
    rw [search] at h
    split at h
    · rename_i ok
      cases h
      exact ok
    · exact ih h

def tag (s : Scope) := search s 1 536870911

theorem exists_tag (s : Scope) :
    (∃ n, tag s = some n) ↔ ∃ n, available s n = true := by
  constructor
  · rintro ⟨n,h⟩
    exact ⟨n,chosen h⟩
  · rintro ⟨n,h⟩
    cases he : tag s with
    | some k => exact ⟨_,rfl⟩
    | none =>
      have absent := (missing s 1 536870911).mp he
      have ok : 0 < n ∧ n < 536870912 ∧ (n < 19000 ∨ 20000 ≤ n) ∧ n ∉ s.tags :=
        of_decide_eq_true h
      have bad := absent n ok.1 ok.2.1
      rw [h] at bad
      contradiction

def ceiling : List Nat → Nat
  | [] => 0
  | x :: xs => max x (ceiling xs)

theorem bounded {n : Nat} {xs : List Nat} (h : n ∈ xs) : n ≤ ceiling xs := by
  induction xs with
  | nil => contradiction
  | cons x xs ih =>
    rw [ceiling]
    rcases List.mem_cons.mp h with he | ht
    · subst n; omega
    · have := ih ht
      omega

def freshName (xs : List Word) := 'W' :: List.replicate (ceiling (xs.map List.length)) 'x'

theorem fresh (xs : List Word) : nameOK (freshName xs) = true ∧ freshName xs ∉ xs := by
  constructor
  · have letters : ∀ n : Nat,
        (List.replicate n 'x').all (fun d => allowed d && decide (d ≠ '.')) = true := by
      intro n
      induction n with
      | zero => rfl
      | succ n ih =>
        rw [List.replicate_succ,List.all_cons,ih] <;> rfl
    change (true && (true && (List.replicate (ceiling (xs.map List.length)) 'x').all
      (fun d => allowed d && decide (d ≠ '.')))) = true
    rw [letters] <;> rfl
  · intro h
    have bound := bounded (List.mem_map.mpr ⟨_,h,rfl⟩ :
      (freshName xs).length ∈ xs.map List.length)
    simp only [freshName,List.length_cons,List.length_replicate] at bound
    omega

def identity (xs : List Nat) := ceiling xs + 1

theorem unused (xs : List Nat) : identity xs ∉ xs := by
  intro h
  have := bounded h
  unfold identity at this
  omega

def make (s : Scope) (role : Role) (n : Nat) : Field :=
  ⟨identity s.owners,n,freshName s.names,role⟩

def insert (s : Scope) (role : Role) := (tag s).map (make s role)

def Fits (s : Scope) (f : Field) :=
  available s f.tag = true ∧ nameOK f.name = true ∧ f.name ∉ s.names ∧ f.id ∉ s.owners

theorem allocate (s : Scope) (r : Role) (room : ∃ n, available s n = true) :
    ∃ f, insert s r = some f ∧ f.role = r ∧ Fits s f := by
  obtain ⟨n,hn⟩ := (exists_tag s).mpr room
  refine ⟨make s r n,by rw [insert,hn] <;> rfl,rfl,chosen hn,
    (fresh _).1,(fresh _).2,unused _⟩

def reserve (s : Scope) (f : Field) : Scope :=
  ⟨f.tag :: s.tags,f.name :: s.names,f.id :: s.owners⟩

theorem different {s : Scope} {f g : Field} (h : Fits (reserve s f) g) :
    g.tag ≠ f.tag ∧ g.name ≠ f.name ∧ g.id ≠ f.id := by
  have ok := h.1
  simp only [available,decide_eq_true_eq] at ok
  have ht := ok.2.2.2
  exact ⟨fun eq => ht (List.mem_cons.mpr (.inl eq)),
    fun eq => h.2.2.1 (List.mem_cons.mpr (.inl eq)),
    fun eq => h.2.2.2 (List.mem_cons.mpr (.inl eq))⟩

theorem collision_controls :
    let s : Scope := ⟨[1,3],["W".toList],[]⟩
    tag s = some 2 ∧ available s 0 = false ∧ available s 19000 = false ∧
    available s 19999 = false ∧ available s 20000 = true ∧
    available s 536870912 = false ∧ freshName s.names = "Wx".toList := by decide

end FreshHosts
