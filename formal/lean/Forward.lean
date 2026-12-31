import Inverse

namespace Forward
open Decision Inverse

/- A3-COMMON-005/016. One direction, fixed path and position. A row
   consumes one evaluation step. The list records paid ordinary rows.
   Refusal names the unpaid event. The inverse is a separate event. -/
inductive Result (K : Type) where
  | missing
  | invalid
  | inverseDenied
  | denied (site : Nat)
  | miss
  | handoff (key : K) (edge : Edge) (left : Nat)
  deriving DecidableEq

structure Trace (K : Type) where
  inversePaid : Bool
  rows : List Nat
  result : Result K
  deriving DecidableEq

variable {K : Type}

def forward (t : Table K) (k : K) (paidInverse : Bool) (n : Nat) : Trace K :=
  let p := probe k t.rows n
  ⟨paidInverse,p.1,match p.2 with
    | .denied i => .denied i
    | .done out left =>
      match project t out with
      | none => .miss
      | some e => .handoff k e left⟩

theorem forward_paid (t : Table K) (k : K) (b : Bool) (n : Nat) :
    (forward t k b n).rows = (visits k t.rows).take n := paid _ _ _

theorem refused (t : Table K) (k : K) (b : Bool) (n site : Nat) :
    (forward t k b n).result = .denied site ↔
      (visits k t.rows)[n]? = some site := by
  rw [← denied]
  cases h : (probe k t.rows n).2 with
  | denied => simp [forward,h]
  | done r left => cases e : project t r <;> simp [forward,h,e]

theorem delivered (t : Table K) (k : K) (b : Bool) (n left : Nat) (e : Edge) :
    (forward t k b n).result = .handoff k e left ↔
      Chosen t k e ∧ (visits k t.rows).length + left = n := by
  rw [← chosen_exact]
  constructor
  · cases h : (probe k t.rows n).2 with
    | denied => simp [forward,h]
    | done r m =>
      obtain ⟨selected,cost⟩ := (decided _ _ _ _ _).mp h
      rw [selected]
      cases he : project t r with
      | none => simp [forward,h,he]
      | some x =>
        intro ok
        simp only [forward,h,he,Result.handoff.injEq] at ok
        rw [ok.2.1,← ok.2.2]
        exact ⟨rfl,cost⟩
  · rintro ⟨selected,cost⟩
    have h := (decided k t.rows n left (select k t.rows)).mpr ⟨rfl,cost⟩
    simp [forward,h,selected]

/- Supply checked key evidence before a send. An invalid request does
   not even query the bound index. This subset accepts singleton
   representatives. Alias canonicalization is a separate admission step. -/
inductive Evidence (K : Type) where
  | missing
  | invalid
  | known (keys : List K)

def send (t : Table K) : Evidence K → Nat → Trace K
  | .missing, _ => ⟨false,[],.missing⟩
  | .invalid, _ => ⟨false,[],.invalid⟩
  | .known _, 0 => ⟨false,[],.inverseDenied⟩
  | .known [k], n+1 => forward t k true n
  | .known _, _+1 => ⟨true,[],.invalid⟩

theorem one_forward (t : Table K) (k : K) (n : Nat) :
    send t (.known [k]) (n+1) = forward t k true n := rfl

theorem singleton [DecidableEq K] (t : Table K) (dom : List K) (x : Request K)
    (evidence : K → Bool) (k : K) (n left : Nat)
    (one : index t dom x evidence = [k])
    (enough : (visits k t.rows).length + left = n) :
    ∃ e, (send t (.known (index t dom x evidence)) (n+1)).result = .handoff k e left ∧
      permits x k e = true ∧ Chosen t k e := by
  obtain ⟨_,_,e,he,ok⟩ := (index_exact t dom x evidence k).mp (by simp [one])
  rw [one,one_forward]
  exact ⟨e,(delivered _ _ _ _ _ _).mpr ⟨he,enough⟩,ok,he⟩

theorem controls :
    send sample .missing 0 = ⟨false,[],.missing⟩ ∧
    send sample (.known []) 0 = ⟨false,[],.inverseDenied⟩ ∧
    send sample (.known []) 1 = ⟨true,[],.invalid⟩ ∧
    send sample (.known [4]) 1 = ⟨true,[],.denied 1⟩ ∧
    send sample (.known [4]) 2 = ⟨true,[1],.denied 2⟩ ∧
    send sample (.known [4]) 3 =
      ⟨true,[1,2],.handoff 4 ⟨.value (.member 9 7),true,8⟩ 0⟩ := by decide

end Forward
