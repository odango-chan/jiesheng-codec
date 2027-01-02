import Returns

namespace Scheduled
open Sequences Assertions Returns

variable {V D E : Type}

theorem one_return (rs : List Binding) (i : Nat) (slot : Slot V D E)
    (s t : State (Scope V) Nat) (zs : List (Sum E Event))
    (ok : returning rs i slot s = .ok t zs) :
    ∃ u xs, slot.child (view s) = .ok u xs ∧
      t = {record i slot s u with
        book := u.book - (ready (record i slot s u).staged.history i rs).length} ∧
      (ready t.staged.history i rs).length ≤ u.book ∧
      ∀ x ∈ ready t.staged.history i rs, verify x = true := by
  cases h : slot.child (view s) with
  | fail => simp [returning,h] at ok
  | ok u xs =>
    cases k : run ((ready (record i slot s u).staged.history i rs).map check)
        (record i slot s u) with
    | fail => simp [returning,h,compareReady,k,prepend] at ok
    | ok v ys =>
      simp only [returning,h,compareReady,k,prepend,Result.ok.injEq] at ok
      have he := compare_state _ _ _ _ k
      have ha := (all_ready (ready (record i slot s u).staged.history i rs)
        (record i slot s u)).mp ⟨v,ys,k⟩
      rw [← ok.1,he]
      exact ⟨u,xs,rfl,rfl,ha⟩

theorem history (rs : List Binding) (i : Nat) (slots : List (Slot V D E))
    (s t : State (Scope V) Nat) (zs : List (Sum E Event))
    (ok : run (schedule rs i slots) s = .ok t zs) :
    (∀ j, j < i → t.staged.history j = s.staged.history j) ∧
    ∀ r ∈ rs, i ≤ max r.carrier r.target → max r.carrier r.target < i + slots.length →
      verify (snapshot t.staged.history r) = true := by
  induction slots generalizing i s zs with
  | nil =>
    simp only [schedule,run,Result.ok.injEq] at ok
    rw [← ok.1]
    constructor
    · intro _ _
      rfl
    · intro r _ lo hi
      rw [List.length_nil,Nat.add_zero] at hi
      omega
  | cons slot slots ih =>
    obtain ⟨u,xs,ys,head,tail,_⟩ :=
      (bind_ok_iff (returning rs i slot s) (run (schedule rs (i+1) slots)) t zs).mp ok
    obtain ⟨a,_,_,he,_,valid⟩ := one_return rs i slot s u xs head
    obtain ⟨keep,later⟩ := ih (i+1) u ys tail
    constructor
    · intro j hj
      rw [keep j (by omega),he]
      exact (actual_return i slot s a).2 j hj
    · intro r hm lo hi
      rw [List.length_cons] at hi
      by_cases now : max r.carrier r.target = i
      · have mem : snapshot u.staged.history r ∈ ready u.staged.history i rs := by
          apply List.mem_map.mpr
          exact ⟨r,List.mem_filter.mpr ⟨hm,beq_iff_eq.mpr now⟩,rfl⟩
        have same : snapshot t.staged.history r = snapshot u.staged.history r := by
          unfold snapshot
          rw [keep r.carrier (by omega),keep r.target (by omega)]
        rw [same]
        exact valid _ mem
      · exact later r hm (by omega) (by omega)

theorem commit_requires_assertions (rs : List Binding) (slots : List (Slot V D E))
    (commit : Action V D E) (s t : State (Scope V) Nat) (zs : List (Sum E Event))
    (bound : ∀ r ∈ rs, r.carrier < slots.length ∧ r.target < slots.length ∧ 0 < r.unit)
    (ok : run (schedule rs 0 slots ++ [commit]) s = .ok t zs) :
    ∃ u xs ys, run (schedule rs 0 slots) s = .ok u xs ∧
      run [commit] u = .ok t ys ∧ zs = xs ++ ys ∧
      ∀ r ∈ rs, (u.staged.history r.target).stop =
        (u.staged.history r.target).start + (u.staged.history r.carrier).value * r.unit := by
  rw [run_append,bind_ok_iff] at ok
  obtain ⟨u,xs,ys,path,publish,join⟩ := ok
  refine ⟨u,xs,ys,path,publish,join,?_⟩
  intro r hr
  obtain ⟨hc,ht,hu⟩ := bound r hr
  exact (span_exact (snapshot u.staged.history r) hu).mp
    ((history rs 0 slots s u xs path).2 r hr (Nat.zero_le _) (by omega))

theorem failed_return (rs : List Binding) (slots : List (Slot V D E))
    (commit : Action V D E) (s : State (Scope V) Nat) (zs : List (Sum E Event))
    (d : Sum D Fault) (b : Nat) (bad : run (schedule rs 0 slots) s = .fail d b zs) :
    run (schedule rs 0 slots ++ [commit]) s = .fail d b zs ∧
    unwind s (run (schedule rs 0 slots ++ [commit]) s) = {s with book := b} := by
  simp [run_append,bad,Sequences.bind,unwind]

end Scheduled
