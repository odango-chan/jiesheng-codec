import Imports

namespace Headers
open Imports

/- A2-COMMON-001/002. At the file and message boundaries the ordered
   object sets, choice payloads, checks and grouped slots are passed
   through without reassignment. Their contents need separate checks.
   Qualified identifiers below are already tokenized into valid names. -/
inductive Entry (δ : Type) where
  | root (absoluteName : List Nat)
  | dispatch (choice : δ)
  deriving DecidableEq

structure Header (δ σ : Type) where
  file : Nat
  packageName : List Nat
  entry : Entry δ
  tables : List σ
  restricted : Option Bool
  deriving DecidableEq

structure Profile (δ σ : Type) where
  file : Nat
  packageName : List Nat
  version : Option String
  root : Option (List Nat)
  dispatch : Option δ
  tables : List σ
  restricted : Option Bool
  deriving DecidableEq

variable {δ σ : Type}

def author : Header δ σ → Profile δ σ
  | ⟨f,p,.root n,t,b⟩ => ⟨f,p,some "RC1",some n,none,t,b⟩
  | ⟨f,p,.dispatch c,t,b⟩ => ⟨f,p,some "RC1",none,some c,t,b⟩

def entryOK : Entry δ → Prop
  | .root n => n ≠ []
  | .dispatch _ => True

def OK (h : Header δ σ) := h.packageName ≠ [] ∧ entryOK h.entry

def decodeProfile (p : Profile δ σ) : Option (Header δ σ) :=
  if p.version = some "RC1" ∧ p.packageName ≠ [] then
    match p.root,p.dispatch with
    | some n,none => if n ≠ [] then some ⟨p.file,p.packageName,.root n,p.tables,p.restricted⟩ else none
    | none,some d => some ⟨p.file,p.packageName,.dispatch d,p.tables,p.restricted⟩
    | _,_ => none
  else none

theorem header_exact (p : Profile δ σ) (h : Header δ σ) :
    decodeProfile p = some h ↔ OK h ∧ author h = p := by
  constructor
  · rcases p with ⟨f,p,v,r,d,t,b⟩
    intro he
    by_cases hv : v = some "RC1" ∧ p ≠ []
    · obtain ⟨rfl,hp⟩ := hv
      cases r with
      | none =>
        cases d with
        | none => simp [decodeProfile,hp] at he
        | some c =>
          have eq : (⟨f,p,.dispatch c,t,b⟩ : Header δ σ) = h := by simpa [decodeProfile,hp] using he
          subst h
          exact ⟨⟨hp,True.intro⟩,rfl⟩
      | some n =>
        cases d with
        | some => simp [decodeProfile,hp] at he
        | none =>
          by_cases hn : n ≠ []
          · have eq : (⟨f,p,.root n,t,b⟩ : Header δ σ) = h := by simpa [decodeProfile,hp,hn] using he
            subst h
            exact ⟨⟨hp,hn⟩,rfl⟩
          · simp [decodeProfile,hp,hn] at he
    · unfold decodeProfile at he
      rw [if_neg hv] at he
      contradiction
  · rintro ⟨⟨hp,hc⟩,rfl⟩
    rcases h with ⟨f,p,e,t,b⟩
    cases e with
    | root n =>
      change n ≠ [] at hc
      change p ≠ [] at hp
      simp [author,decodeProfile,hp,hc]
    | dispatch =>
      change p ≠ [] at hp
      simp [author,decodeProfile,hp]

def closure (g : Graph) (rank : Nat → Nat) (root : Nat) (ps : List (Profile δ σ)) :=
  ps.filter fun p => reaches g (rank root) .closure root p.file

def select (g : Graph) (rank : Nat → Nat) (root : Nat) (ps : List (Profile δ σ)) :=
  match closure g rank root ps with
  | [p] => decodeProfile p
  | _ => none

theorem closure_exact {g : Graph} {rank : Nat → Nat} {root : Nat}
    (hv : verified g rank = true) (hr : root ∈ g.files)
    (p : Profile δ σ) (ps : List (Profile δ σ)) :
    p ∈ closure g rank root ps ↔ p ∈ ps ∧ Route g .closure root p.file := by
  rw [closure,List.mem_filter,route_exact hv .closure hr]

theorem select_exact (g : Graph) (rank : Nat → Nat) (root : Nat)
    (ps : List (Profile δ σ)) (h : Header δ σ) :
    select g rank root ps = some h ↔ OK h ∧ closure g rank root ps = [author h] := by
  unfold select
  cases closure g rank root ps with
  | nil => simp
  | cons p rest =>
    cases rest with
    | nil =>
      change decodeProfile p = some h ↔ OK h ∧ [p] = [author h]
      simp only [header_exact,List.cons.injEq,and_true]
      exact and_congr Iff.rfl eq_comm
    | cons => simp

theorem legal_spelling {g : Graph} {rank : Nat → Nat} {root : Nat}
    (hv : verified g rank = true) (hr : root ∈ g.files)
    (h : Header δ σ) (hp : OK h) (hx : Route g .closure root h.file) :
    select g rank root [author h] = some h := by
  apply (select_exact _ _ _ _ _).mpr
  have e : (author h).file = h.file := by
    rcases h with ⟨_,_,e,_,_⟩
    cases e <;> rfl
  have found := (route_exact hv .closure hr _).mpr hx
  exact ⟨hp, by simp [closure,e,found]⟩

theorem duplicate_profile (g : Graph) (rank : Nat → Nat) (root : Nat)
    (ps : List (Profile δ σ)) (p q : Profile δ σ) (rest : List (Profile δ σ))
    (h : closure g rank root ps = p :: q :: rest) : select g rank root ps = none := by
  simp [select,h]

inductive Component (α β : Type) where
  | field (x : α)
  | choice (x : β)
  deriving DecidableEq

inductive Body (α β γ : Type) where
  | product (slots : List (Component α β)) (checks : List γ)
  | bareChoice (group : β)
  deriving DecidableEq

structure Message (α β γ : Type) where
  sequence : Option Bool
  slots : List (Component α β)
  checks : List γ
  deriving DecidableEq

variable {α β γ : Type}

def write : Body α β γ → Message α β γ
  | .product xs checks => ⟨some true,xs,checks⟩
  | .bareChoice c => ⟨none,[.choice c],[]⟩

def read : Message α β γ → Option (Body α β γ)
  | ⟨some true,xs,checks⟩ => some (.product xs checks)
  | ⟨none,[.choice c],[]⟩ => some (.bareChoice c)
  | _ => none

theorem message_exact (m : Message α β γ) (b : Body α β γ) :
    read m = some b ↔ write b = m := by
  constructor
  · intro h
    unfold read at h
    split at h
    · have e := Option.some.inj h
      subst b
      rfl
    · have e := Option.some.inj h
      subst b
      rfl
    · contradiction
  · rintro rfl
    cases b <;> rfl

theorem message_controls :
    let choice : Component Nat Nat := .choice 3
    read (γ := Nat) ⟨none,[choice],[]⟩ = some (.bareChoice 3) ∧
    read (γ := Nat) ⟨some true,[choice],[]⟩ = some (.product [choice] []) ∧
    read (γ := Nat) ⟨none,[choice],[1]⟩ = none ∧
    read (γ := Nat) ⟨some false,[choice],[]⟩ = none ∧
    read (α := Nat) (β := Nat) (γ := Nat) ⟨some true,[],[3,1]⟩ = some (.product [] [3,1]) := by decide

end Headers
