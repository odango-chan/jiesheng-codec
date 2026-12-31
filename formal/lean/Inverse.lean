import Decision

namespace Inverse
open Decision

/- §§4.5.1, 4.12.1. The admitted table order is fixed for one site.
   K retains the complete typed tuple including namespace. An arm
   identity includes its owner. Table rows carry no payload validator. -/
inductive Arm where
  | member (owner branch : Nat)
  | entry (schema message : Nat)
  deriving DecidableEq

inductive Action where
  | value (arm : Arm)
  | empty (caseId : Nat)
  | nonvalue (disposition : Nat)
  deriving DecidableEq

structure Edge where
  action : Action
  writable : Bool
  continuation : Nat
  deriving DecidableEq

structure Table (K : Type) where
  rows : List (Row K Edge)
  complement : Option Edge

variable {K : Type}

inductive Request (K : Type) where
  | data (arm : Arm)
  | unit (caseId : Nat) (retained : K)

def permits [DecidableEq K] (x : Request K) (k : K) (e : Edge) : Bool :=
  e.writable && match x,e.action with
  | .data a,.value b => a == b
  | .unit i retained,.empty j => i == j && decide (retained = k)
  | _,_ => false

def project (t : Table K) : Option (Row K Edge) → Option Edge
  | some r => some r.value
  | none => t.complement

def Chosen (t : Table K) (k : K) (e : Edge) : Prop :=
  (∃ r, Effective k t.rows r ∧ r.value = e) ∨
  ((∀ r ∈ t.rows, r.test k = false) ∧ t.complement = some e)

theorem chosen_exact (t : Table K) (k : K) (e : Edge) :
    project t (select k t.rows) = some e ↔ Chosen t k e := by
  unfold Chosen
  simp only [← hit,← miss]
  cases select k t.rows <;> simp [project]

theorem frozen {t : Table K} {k : K} {a b : Edge}
    (ha : Chosen t k a) (hb : Chosen t k b) : a = b :=
  Option.some.inj (((chosen_exact _ _ _).mpr ha).symm.trans
    ((chosen_exact _ _ _).mpr hb))

/- The list contains each reachable representative of the site's finite
   key domain once. Supply independently available key evidence only.
   Construct this index at binding time, independently of runtime fees. -/
variable [DecidableEq K]

def candidate (t : Table K) (x : Request K) (evidence : K → Bool) (k : K) : Bool :=
  evidence k && (project t (select k t.rows)).any (permits x k)

def index (t : Table K) (domain : List K) (x : Request K) (evidence : K → Bool) :=
  domain.filter (candidate t x evidence)

theorem index_exact (t : Table K) (domain : List K) (x : Request K)
    (evidence : K → Bool) (k : K) :
    k ∈ index t domain x evidence ↔ k ∈ domain ∧ evidence k = true ∧
      ∃ e, Chosen t k e ∧ permits x k e = true := by
  simp only [index,List.mem_filter,candidate,Bool.and_eq_true,← chosen_exact]
  cases project t (select k t.rows) <;> simp

theorem unit_requires_key (t : Table K) (domain : List K) (i : Nat) (saved k : K)
    (evidence : K → Bool) (h : k ∈ index t domain (.unit i saved) evidence) :
    k = saved ∧ ∃ e, Chosen t k e ∧ e.writable = true ∧ e.action = .empty i := by
  obtain ⟨_,_,e,hc,hp⟩ := (index_exact _ _ _ _ _).mp h
  cases he : e.action <;> simp [permits,he] at hp
  exact ⟨hp.2.2.symm,e,hc,hp.1,by rw [he,← hp.2.1]⟩

def SendKey (t : Table K) (domain : List K) (x : Request K)
    (evidence : K → Bool) (accepts : Arm → Prop) (k : K) : Prop :=
  k ∈ domain ∧ evidence k = true ∧ ∃ e, Chosen t k e ∧ permits x k e = true ∧
    match x with
    | .unit _ _ => True
    | .data a => accepts a

theorem send_key (t : Table K) (domain : List K) (x : Request K)
    (evidence : K → Bool) (accepts : Arm → Prop) (k : K) :
    SendKey t domain x evidence accepts k ↔
      k ∈ index t domain x evidence ∧
      (match x with
       | .unit _ _ => True
       | .data a => accepts a) := by
  rw [index_exact]
  unfold SendKey
  constructor
  · rintro ⟨hd,hk,e,hc,hp,ok⟩
    exact ⟨⟨hd,hk,e,hc,hp⟩,ok⟩
  · rintro ⟨⟨hd,hk,e,hc,hp⟩,ok⟩
    exact ⟨hd,hk,e,hc,hp,ok⟩

/- Key zero can name an EMPTY unit. A nonempty structural inverse
   survives even if the only payload fails its later child check. -/
def sample : Table Nat :=
  ⟨[⟨1,fun k => k == 0,⟨.empty 10,true,8⟩⟩,
    ⟨2,fun k => k == 4,⟨.value (.member 9 7),true,8⟩⟩],none⟩

theorem inverse_controls :
    index sample [0,4] (.unit 10 0) (fun _ => true) = [0] ∧
    index sample [0,4] (.unit 10 4) (fun _ => true) = [] ∧
    index sample [0,4] (.data (.member 9 7)) (fun _ => true) = [4] ∧
    ¬ SendKey sample [0,4] (.data (.member 9 7)) (fun _ => true) (fun _ => False) 4 := by
  refine ⟨by decide,by decide,by decide,?_⟩
  rw [send_key]
  simp

end Inverse
