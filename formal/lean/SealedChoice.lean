import PaidEmission

namespace SealedChoice
open Located Budget OneChoice Supply ObjectRows

/- A-F1. No branch rollback can retry an alternative. In the
   emission interface the table has disappeared. Its only inputs
   are a measured ticket, physical destination and caller limits. -/
variable {X A B : Type}

theorem then_ok (p : Program A) (k : A → Program B) (lim : Vector)
    (b c : Book) (x : B) :
    run lim b (OneChoice.bind p k) = (c,.done (.ok x)) ↔
      ∃ m y, run lim b p = (m,.done (.ok y)) ∧ run lim m (k y) = (c,.done (.ok x)) := by
  induction p generalizing b with
  | done r =>
    cases r <;> simp [OneChoice.bind,run]
    constructor
    · exact fun h => ⟨_,_,⟨rfl,rfl⟩,h⟩
    · rintro ⟨_,_,⟨rfl,rfl⟩,h⟩
      exact h
  | action e f ih =>
    simp only [OneChoice.bind,run]
    cases scan lim (Prefixes.release b e.cost) e.cost.demand order with
    | some => simp
    | none => exact ih () _

theorem failed (p : Program A) (k : A → Program B) (lim : Vector)
    (b c : Book) (d : Dispatch.Stop)
    (h : run lim b p = (c,.done (.error d))) :
    run lim b (OneChoice.bind p k) = (c,.done (.error d)) := by
  induction p generalizing b with
  | done r => cases r <;> simp [run,OneChoice.bind] at h ⊢; exact h
  | action e f ih =>
    rw [run] at h
    rw [OneChoice.bind,run]
    cases t : scan lim (Prefixes.release b e.cost) e.cost.demand order with
    | some => simp [t] at h
    | none => rw [t] at h; exact ih () _ h

theorem next (p : Program A) (k : A → Program B) (lim : Vector)
    (b c : Book) (x : A) (h : run lim b p = (c,.done (.ok x))) :
    run lim b (OneChoice.bind p k) = run lim c (k x) := by
  induction p generalizing b with
  | done r =>
    cases r with
    | error => simp [run] at h
    | ok => simp [run] at h; rw [h.1,h.2]; rfl
  | action e f ih =>
    rw [run] at h
    rw [OneChoice.bind,run]
    cases t : scan lim (Prefixes.release b e.cost) e.cost.demand order with
    | some => simp [t] at h
    | none => rw [t] at h; exact ih () _ h

structure Ticket (X : Type) where
  pick : Pick X
  representation : Emission.Plan

/- Each owned component is written in the declared order once.
   Externally owned components contribute no claim in this frame. -/
def prefixPlan (owner : Nat → Option ScalarOrder.Order) :
    Nat → List Column → Key → Option Emission.Plan
  | _,[],[] => some .empty
  | i,c :: cs,n :: ns =>
    (prefixPlan owner (i+1) cs ns).map fun after =>
      match owner i with
      | none => after
      | some order => .seq (.word order c.width n) after
  | _,_,_ => none

def bits (owner : Nat → Option ScalarOrder.Order) : Nat → List Column → Nat
  | _,[] => 0
  | i,c :: cs => (if (owner i).isSome then c.width else 0) + bits owner (i+1) cs

theorem once (owner : Nat → Option ScalarOrder.Order) (i : Nat) (cs : List Column)
    (k : Key) (w : Emission.Plan) (h : prefixPlan owner i cs k = some w) :
    k.length = cs.length ∧ (Emission.widths w).sum = bits owner i cs := by
  induction cs generalizing i k w with
  | nil =>
    cases k <;> simp [prefixPlan] at h
    subst w
    exact ⟨rfl,rfl⟩
  | cons c cs ih =>
    cases k with
    | nil => contradiction
    | cons n ns =>
      obtain ⟨a,got,rfl⟩ := Option.map_eq_some_iff.mp h
      obtain ⟨len,width⟩ := ih _ _ _ got
      cases own : owner i <;> simp [len,bits,own,Emission.widths,width]

structure Use (X : Type) where
  table : SiteTable X
  owner : Nat → Option ScalarOrder.Order
  body : Entry X → X → Program Emission.Plan

inductive Input (X : Type) where
  | data (arm : Inverse.Arm) (payload : X)
  | unit (id : Nat)
  | invalid

def shape : Input X → Supply.Shape
  | .data a _ => .value a
  | .unit i => .empty i
  | .invalid => .malformed

def measure (u : Use X) (x : Input X) (pick : Pick X) : Program (Ticket X) :=
  match prefixPlan u.owner 0 u.table.columns pick.key with
  | none => .done (.error .inverse)
  | some key =>
    match x with
    | .invalid => .done (.error .outOfDomain)
    | .unit _ => .done (.ok ⟨pick,key⟩)
    | .data _ payload =>
      OneChoice.bind (u.body pick.entry payload) fun body =>
        .done (.ok ⟨pick,.seq key body⟩)

def prepare (u : Use X) (x : Input X) : Program (Ticket X) :=
  OneChoice.bind (request u.table (shape x)) (measure u x)

def write (site : Site) (cap : Nat) (s : PaidEmission.Output) (t : Ticket X) :=
  PaidEmission.write site cap t.representation s

theorem no_trial (u : Use X) (x : Input X) (lim : Vector) (b m : Book) (y : Pick X)
    (picked : run lim b (request u.table (shape x)) = (m,.done (.ok y))) :
    run lim b (prepare u x) = run lim m (measure u x y) :=
  next _ _ _ _ _ _ picked

theorem singleton (u : Use X) (lim : Vector) (b m : Book) (i : Nat)
    (k : Key) (e : Entry X) (key : Emission.Plan)
    (ok : run lim b (request u.table (.empty i)) = (m,.done (.ok ⟨k,e⟩)))
    (present : prefixPlan u.owner 0 u.table.columns k = some key) :
    retained u.table.columns = some k ∧ e.edge.action = .empty i ∧
      run lim b (prepare u (.unit i)) = (m,.done (.ok ⟨⟨k,e⟩,key⟩)) := by
  obtain ⟨_,⟨q,h,pick,hit⟩,_⟩ := (OneChoice.paid _ _ _ _ _ _ _).mp ok
  simp only [Supply.Requested] at h
  obtain ⟨saved,hs,rfl⟩ := h
  have selected := (Aliases.selected u.table.alias (candidatesAt u.table (.unit i saved)) k pick).1
  have eq := (Inverse.unit_requires_key _ _ _ _ _ _ selected).1
  obtain ⟨_,_,_,other,found,writable⟩ := OneChoice.writable _ _ _ pick
  have matchRow : other = e := by
    have a := (forward u.table k other).mpr found
    have b' := (forward u.table k e).mpr hit
    exact Except.ok.inj (a.symm.trans b')
  subst other
  refine ⟨eq.symm ▸ hs,?_,?_⟩
  · cases act : e.edge.action <;> simp [Inverse.permits,act] at writable ⊢
    exact writable.2.1.symm
  · rw [no_trial u (.unit i) lim b m _ ok]
    simp [measure,present,run]

theorem emit (u : Use X) (x : Input X) (site : Site) (cap : Nat) (lim : Vector)
    (s t : PaidEmission.Output) (b c : Book) :
    run lim b (OneChoice.bind (prepare u x) (write site cap s)) = (c,.done (.ok t)) ↔
      ∃ m ticket xs, run lim b (prepare u x) = (m,.done (.ok ticket)) ∧
        PaidEmission.Written site cap ticket.representation s t xs ∧
        (∀ d, Prefixes.required m (xs.map Tick.cost) d ≤ lim d) ∧
        Prefixes.finish m (xs.map Tick.cost) = c := by
  simp only [then_ok,write,PaidEmission.paid]
  constructor
  · rintro ⟨m,ticket,ok,xs,w⟩
    exact ⟨m,ticket,xs,ok,w⟩
  · rintro ⟨m,ticket,xs,ok,w⟩
    exact ⟨m,ticket,ok,xs,w⟩

end SealedChoice
