import CallFunds

namespace Prepaid
open Budget Nesting Escrow Transaction

/- §§5.5, 6.3, 7. A fixed debit for rollback, committed before the
   first body effect. No reservation is converted after a refusal.
   This entry uses only the zero-deferred-cost branch of Escrow. -/
variable {V W : Type}

def enter (s : Cursor V W) (k : Nat) :=
  {s with book := commit s.book (CallFunds.tariff k)}

def invoke (lim : Vector) (k : Nat) (body : Body V W) : Nesting.Task V W := fun s =>
  match scan lim s.book (CallFunds.tariff k) order with
  | some d => .fail (.denied s.pos d) s.book []
  | none => Escrow.run lim 0 body (enter s k)

theorem covered (lim : Vector) (s : Cursor V W) (k : Nat)
    (paidEq : scan lim s.book (CallFunds.tariff k) order = none) :
    scan lim (enter s k).book (request 0) order = none ∧
    Metered.under lim (start (enter s k).book 0) ∧
    (start (enter s k).book 0).current .steps = s.book.current .steps + k := by
  have eq : scan lim (enter s k).book (request 0) order = none := by
    apply (grant _ _ _).mpr
    intro d
    obtain ⟨now,old⟩ := Budget.within paidEq d
    change (enter s k).book.current d + (enter s k).book.held d ≤ lim d at now
    change peak d = true → (enter s k).book.high d ≤ lim d at old
    cases h : peak d with
    | false => simpa [need,h,request,zero,steps] using now
    | true =>
      have hi := old h
      simp [need,h,request,zero,steps]
      omega
  exact ⟨eq,Budget.within eq,rfl⟩

theorem owned (lim : Vector) (k : Nat) (body : Body V W)
    (paths : ∀ s, Spend.Path initial (Funding.reference (body s)).1) :
    Owned (invoke lim k body) := by
  obtain ⟨⟨⟨bounds,kept⟩,depth⟩,holds⟩ := Escrow.owned lim 0 body paths
  refine ⟨⟨⟨?_,?_⟩,?_⟩,?_⟩
  · intro s t xs inside eq
    rw [invoke] at eq
    split at eq
    · contradiction
    · exact bounds (enter s k) t xs inside eq
  · intro s
    rw [invoke]
    split
    · exact stable _
    · apply chain (b := (enter s k).book) _ (kept (enter s k))
      intro d
      cases mode : peak d <;> simp [enter,commit,mode,Nat.le_max_left]
  · intro s
    rw [invoke]
    split
    · rfl
    · exact depth (enter s k)
  · intro s
    rw [invoke]
    split
    · exact ⟨fun _ => Nat.le_refl _,Nat.le_refl _⟩
    · exact holds (enter s k)

theorem limits (lim : Vector) (k : Nat) (body : Body V W) (s : Cursor V W)
    (path : Spend.Path initial (Funding.reference (body (enter s k))).1)
    (inside : Metered.under lim s.book) :
    Metered.under lim (spent (invoke lim k body s)) := by
  rw [invoke]
  split
  · exact inside
  · rename_i h
    exact Escrow.all_bounds lim 0 body (enter s k) path (Budget.within h)

theorem no_post_debit (s : Cursor V W) (k : Nat) (b : Book)
    (safe : Protected (enter s k).book b 0) :
    let t := settle (enter s k).book b 0 0
    t.held = s.book.held ∧ t.current .depth = s.book.current .depth ∧
    t.current .live = s.book.current .live ∧ t.high = b.high ∧ Metered.usage t = Metered.usage b := by
  obtain ⟨hold,depth,live,cur,hi⟩ := exact_exit _ _ _ 0 safe (safe .live).2.1
  have same : (settle (enter s k).book b 0 0).high = b.high := by
    funext d
    rw [hi]
    have prior := (safe d).2.2
    cases mode : peak d with
    | false => rfl
    | true =>
      have attained : (enter s k).book.current d ≤ (enter s k).book.high d := by
        simp [enter,commit,mode,Nat.le_max_right]
      simp only [if_true]
      apply Nat.max_eq_left
      apply Nat.le_trans _ (Nat.le_trans attained prior)
      cases d <;> try contradiction
      · exact Nat.le_of_eq depth
      · exact Nat.le_of_eq live
  refine ⟨hold,depth,live,same,?_⟩
  funext d
  cases h : peak d with
  | true => simp [Metered.usage,h,same]
  | false => simpa [Metered.usage,h,steps] using cur d h

theorem refusal (lim : Vector) (k : Nat) (body : Body V W) (s : Cursor V W)
    (site : Nat) (dim : Dim) (b : Book)
    (path : Spend.Path initial (Funding.reference (body (enter s k))).1)
    (paidEq : scan lim s.book (CallFunds.tariff k) order = none)
    (bad : Funding.actual lim (start (enter s k).book 0) (body (enter s k)) =
      (b,.refused site dim)) :
    let out := invoke lim k body s
    out = .fail (.denied site dim) (settle (enter s k).book b 0 0) [] ∧
    (spent out).held = s.book.held ∧ (spent out).current .depth = s.book.current .depth ∧
    (spent out).current .live = s.book.current .live ∧ (spent out).high = b.high ∧
    ∃ xs e ys, (Funding.reference (body (enter s k))).1 = xs ++ e :: ys ∧
      Prefixes.execute lim (start (enter s k).book 0) xs = .success b ∧
      Metered.usage (spent out) = Metered.usage (Prefixes.finish (start (enter s k).book 0) xs) ∧
      e.site = site ∧ scan lim b e.demand order = some dim := by
  obtain ⟨zeroOk,inside,_⟩ := covered lim s k paidEq
  obtain ⟨xs,e,ys,eq,ok,last,atSite,_,_,cut,_⟩ := Spend.refusal _ _ _ _ _ _ path inside bad
  have safe := cannot_spend (body (enter s k)) (enter s k).book lim 0 path
  rw [bad] at safe
  obtain ⟨hold,depth,live,high,usage⟩ := no_post_debit s k b safe
  have failure := (Escrow.failed lim 0 body (enter s k) site dim b zeroOk bad).1
  have rejected : invoke lim k body s = .fail (.denied site dim) (settle (enter s k).book b 0 0) [] := by
    rw [invoke,paidEq]
    exact failure
  dsimp only
  rw [rejected]
  exact ⟨rfl,hold,depth,live,high,xs,e,ys,eq,ok,usage.trans (congrArg Metered.usage last),atSite,cut⟩

end Prepaid
