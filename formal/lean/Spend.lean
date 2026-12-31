import Funding
import Metered

namespace Spend
open Budget Prefixes

/- §§6.3 and 7. Each call owns an initially empty ledger. A parent
   balance is never a source of local release authority. A logical
   event either makes a fresh request or exchanges already covered
   units. A separate release and a later request use two events. -/
def Fresh (e : Event) := ∀ d, e.free d = 0 ∧ e.unhold d = 0

def Covered (e : Event) :=
  ∀ d, e.demand.debit d + e.demand.reserve d ≤ e.free d + e.unhold d

def Path : Book → List Event → Prop
  | _,[] => True
  | s,e :: es => Legal s e ∧ (Fresh e ∨ Covered e) ∧ Path (next s e) es

def allowed (s : Book) (e : Event) : Bool :=
  (order.all fun d => decide (e.unhold d ≤ s.held d ∧
    e.free d ≤ (if peak d then s.current d else 0))) &&
  ((order.all fun d => decide (e.free d = 0 ∧ e.unhold d = 0)) ||
    (order.all fun d => decide
      (e.demand.debit d + e.demand.reserve d ≤ e.free d + e.unhold d)))

def verify : Book → List Event → Bool
  | _,[] => true
  | s,e :: es => allowed s e && verify (next s e) es

theorem order_all (f : Dim → Bool) :
    order.all f = true ↔ ∀ d, f d = true := by
  rw [List.all_eq_true]
  exact ⟨fun h d => h d (Budget.complete d),fun h d _ => h d⟩

theorem verify_exact (s : Book) (xs : List Event) :
    verify s xs = true ↔ Path s xs := by
  induction xs generalizing s with
  | nil => simp [verify,Path]
  | cons e es ih =>
    simp only [verify,allowed,Bool.and_eq_true_iff,Bool.or_eq_true,order_all,
      decide_eq_true_eq,Path,Legal,Fresh,Covered,ih,and_assoc]

theorem append (s : Book) (xs ys : List Event) :
    Path s (xs ++ ys) ↔ Path s xs ∧ Path (finish s xs) ys := by
  induction xs generalizing s with
  | nil => simp [Path,finish]
  | cons e es ih => simp only [List.cons_append,Path,finish,ih,and_assoc]

/- A local run translates current occupancy, cumulative use and
   holds additively. A peak translates against live occupancy, with
   the old high water retained. The last clause is for entry books
   whose attained peak already covers the current occupancy. -/
def Extends (base localBook outer : Book) : Prop :=
  ∀ d, outer.current d = base.current d + localBook.current d ∧
    outer.held d = base.held d + localBook.held d ∧
    base.high d ≤ outer.high d ∧
    (peak d = true → base.current d ≤ base.high d →
      outer.high d = max (base.high d) (base.current d + localBook.high d))

theorem empty (base : Book) : Extends base initial base := by
  intro d
  exact ⟨rfl,rfl,Nat.le_refl _,fun _ h => (Nat.max_eq_left h).symm⟩

theorem permission {p l g : Book} {e : Event}
    (r : Extends p l g) (ok : Legal l e) :
    Legal g e ∧ Extends p (release l e) (release g e) := by
  have legal : Legal g e := by
    intro d
    have h := r d
    have h' := ok d
    cases mode : peak d <;> simp [mode] at h' ⊢ <;> omega
  refine ⟨legal,?_⟩
  intro d
  have h := r d
  have x := release_exact ok d
  have y := release_exact legal d
  exact ⟨by omega,by omega,h.2.2.1,h.2.2.2⟩

theorem add {p l g : Book} (r : Extends p l g) (a : Demand) :
    Extends p (commit l a) (commit g a) := by
  intro d
  obtain ⟨cur,held,hi,tr⟩ := r d
  cases mode : peak d with
  | false => simp [commit,mode,cur,held,hi,Nat.add_assoc]
  | true =>
    refine ⟨?_,?_,?_,?_⟩
    · simp only [commit,cur,Nat.add_assoc]
    · simp only [commit,held,Nat.add_assoc]
    · simp [commit,mode]; omega
    · intro _ h
      have eq := tr mode h
      simp [commit,mode]
      omega

theorem transfer {p l g : Book} (r : Extends p l g) {xs : List Event}
    (path : Path l xs) :
    Path g xs ∧ Extends p (finish l xs) (finish g xs) := by
  induction xs generalizing l g with
  | nil => exact ⟨trivial,r⟩
  | cons e es ih =>
    obtain ⟨legal,base⟩ := permission r path.1
    have tail := ih (add base e.demand) path.2.2
    exact ⟨⟨legal,path.2.1,tail.1⟩,tail.2⟩

theorem at_cut (p : Book) (xs ys : List Event) (e : Event)
    (path : Path initial (xs ++ e :: ys)) :
    let t := finish p xs
    Extends p (finish initial xs) t ∧ Legal t e ∧
      (∀ d, (release t e).held d + e.unhold d = t.held d ∧
        (release t e).current d + e.free d = t.current d ∧
        (release t e).high d = t.high d) := by
  obtain ⟨head,tail⟩ := (append _ _ _).mp path
  have state := (transfer (empty p) head).2
  have ok := (permission state tail.1).1
  exact ⟨state,ok,release_exact ok⟩

theorem guaranteed (lim : Vector) (s : Book) (e : Event)
    (inside : Metered.under lim s) (legal : Legal s e) (covered : Covered e) :
    scan lim (release s e) e.demand order = none := by
  apply (grant _ _ _).mpr
  intro d
  obtain ⟨bound,hi⟩ := inside d
  have eq := release_exact legal d
  have cost := covered d
  cases h : peak d with
  | false => simp [need,h]; omega
  | true =>
    have prior := hi h
    simp [need,h]
    omega

theorem unchanged (s : Book) (e : Event) (free : Fresh e) : release s e = s := by
  have cur : (release s e).current = s.current := by
    funext d
    simp [release,(free d).1]
  have held : (release s e).held = s.held := by
    funext d
    simp [release,(free d).2]
  change Book.mk (release s e).current s.high (release s e).held = s
  rw [cur,held]

variable {A D : Type}

theorem refusal (p : Funding.Program A D) (s t : Book) (lim : Vector) (site : Nat) (d : Dim)
    (path : Path initial (Funding.reference p).1) (inside : Metered.under lim s)
    (bad : Funding.actual lim s p = (t,.refused site d)) :
    ∃ xs e ys, (Funding.reference p).1 = xs ++ e :: ys ∧
      execute lim s xs = .success t ∧ t = finish s xs ∧ e.site = site ∧
      Fresh e ∧ Legal t e ∧ scan lim t e.demand order = some d ∧
      ∃ front back, order = front ++ d :: back ∧
        (∀ k ∈ front, need t e.demand k ≤ lim k) ∧ lim d < need t e.demand d := by
  obtain ⟨xs,e,ys,eq,fits,rfl,rfl,no⟩ := (Funding.first_refusal _ _ _ _ _ _).mp bad
  rw [eq] at path
  have run := (success_iff lim s (finish s xs) xs).mpr ⟨fits,rfl⟩
  have valid := (append _ _ _).mp (transfer (empty s) path).1
  have legal := valid.2.1
  have free : Fresh e := by
    rcases valid.2.2.1 with fresh|covered
    · exact fresh
    · rw [guaranteed lim _ _ (Metered.bounded _ _ _ _ inside run) legal covered] at no
      contradiction
  rw [unchanged _ _ free] at no ⊢
  exact ⟨xs,e,ys,eq,run,rfl,rfl,free,legal,no,first_denied _ _ _ _ _ no⟩

theorem retained (p : Funding.Program A D) (s : Book) (lim : Vector)
    (path : Path initial (Funding.reference p).1) :
    ∃ l, Extends s l (Funding.actual lim s p).1 := by
  cases h : Funding.actual lim s p with
  | mk t r =>
    cases r with
    | result x =>
      obtain ⟨_,rfl,_⟩ := (Funding.result_iff _ _ _ _ _).mp h
      exact ⟨_,(transfer (empty s) path).2⟩
    | refused i d =>
      obtain ⟨xs,e,ys,eq,_,rfl,_,_⟩ := (Funding.first_refusal _ _ _ _ _ _).mp h
      rw [eq] at path
      obtain ⟨head,tail⟩ := (append _ _ _).mp path
      exact ⟨_,(permission (transfer (empty s) head).2 tail.1).2⟩

theorem bounded (p : Funding.Program A D) (s : Book) (lim : Vector)
    (path : Path initial (Funding.reference p).1) (inside : Metered.under lim s) :
    Metered.under lim (Funding.actual lim s p).1 := by
  cases h : Funding.actual lim s p with
  | mk t r =>
    cases r with
    | result x =>
      obtain ⟨bound,eq,_⟩ := (Funding.result_iff _ _ _ _ _).mp h
      exact Metered.bounded lim (Funding.reference p).1 s t inside
        ((success_iff _ _ _ _).mpr ⟨bound,eq⟩)
    | refused i d =>
      obtain ⟨xs,_,_,_,run,_⟩ := refusal _ _ _ _ _ _ path inside h
      exact Metered.bounded _ _ _ _ inside run

theorem inherited {src : Funding.Source A D} {p : Funding.Program A D}
    (h : Funding.Select src p) (ok : verify initial (Funding.contract src).1 = true) :
    Path initial (Funding.reference p).1 := by
  rw [(Funding.faithful h).1]
  exact (verify_exact _ _).mp ok

theorem controls :
    let one : Vector := fun d => if d = .live then 1 else 0
    let takeParent : Event := ⟨1,one,zero,⟨one,zero⟩⟩
    let cancel : Event := ⟨2,zero,one,⟨zero,one⟩⟩
    let start : Event := ⟨0,zero,zero,⟨one,one⟩⟩
    verify initial [takeParent] = false ∧ verify initial [cancel] = false ∧
    verify initial [start,takeParent,cancel] = true ∧
    verify initial [start,takeParent,takeParent] = true := by decide

end Spend
