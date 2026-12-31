import Pending
import Invocation

namespace InspectionOrder
open Budget Located Diagnosis Pending

/- A prescribed inspection tree. Only the active branch contributes.
   The finite sibling list starts at exactly the verified outer end
   after a recovery. A nested list cannot cross its owner or run if
   the parent's check failed. A skip of an unexamined suffix has no
   authority to contribute diagnostics. -/
inductive Visits (wire : TypedBody.Bits) :
    List Nat → Nat → Nat → Nat → List Probe → Prop where
  | stop {path i p cap} (inside : p ≤ cap) : Visits wire path i p cap []
  | visit {x : Probe} {nested rest : List Probe}
      (ok : safe wire x = true)
      (selected : passes wire x = false → nested = [])
      (child : Visits wire (origin x) 0 (x.pos + TypedBody.width x.row.test)
        x.header.stop nested)
      (tail : Visits wire x.owner.path (x.index+1) x.header.stop x.limit rest) :
      Visits wire x.owner.path x.index x.start x.limit (x :: (nested ++ rest))

variable {wire : TypedBody.Bits} {p cap i : Nat} {path : List Nat} {xs : List Probe}

theorem permitted (v : Visits wire path i p cap xs) :
    ∀ x ∈ xs, safe wire x = true ∧ p ≤ x.start ∧ x.header.stop ≤ cap ∧
      ∃ below, origin x = path ++ below ∧ below ≠ [] := by
  induction v with
  | stop => simp
  | @visit x nested rest ok _ _ _ inner later =>
    have hb := bounded wire x ok
    have bounds := ok
    simp only [safe,Bool.and_eq_true,decide_eq_true_eq] at bounds
    have start := bounds.1.1.1
    have progress := bounds.1.1.2.1
    have bound := bounds.1.1.2.2.1
    intro y hy
    rcases List.mem_cons.mp hy with eq|mem
    · subst y
      exact ⟨ok,Nat.le_refl _,bound,_,rfl,by simp⟩
    rcases List.mem_append.mp mem with a|b
    · obtain ⟨legal,l,r,below,eq,_⟩ := inner y a
      refine ⟨legal,by omega,by omega,[x.index,x.field] ++ below,?_,by simp⟩
      rw [eq]
      simp [origin]
    · obtain ⟨legal,l,r,below,eq,ne⟩ := later y b
      exact ⟨legal,by omega,r,below,eq,ne⟩

theorem next_site (x : Probe) (v : Visits wire path i p cap (x :: xs)) :
    x.owner.path = path ∧ x.index = i ∧ x.start = p ∧ x.limit = cap ∧
    (passes wire x = false →
      Visits wire path (i+1) x.header.stop cap xs) := by
  cases v with
  | visit _ selected _ tail =>
    exact ⟨rfl,rfl,rfl,rfl,fun bad => by rw [selected bad,List.nil_append]; exact tail⟩

theorem recovery (x : Probe) (v : Visits wire path i p cap (x :: xs))
    (bad : passes wire x = false) (r : Nat) (rule : permit wire x = some r)
    (lim : Vector) (s : Book) (f : Fault)
    (probe : scan lim s (atProbe x).cost.demand order = none)
    (paid : scan lim (commit s (atProbe x).cost.demand) x.recordFee order = none) :
    p < x.header.stop ∧ x.header.stop ≤ min cap wire.length ∧
    Visits wire path (i+1) x.header.stop cap xs ∧
    run lim s (Pending.inspect wire (x :: xs) f) =
      run lim (commit (commit s (atProbe x).cost.demand) x.recordFee)
        (Pending.inspect wire xs f) := by
  have ok := (permitted v x (List.mem_cons_self ..)).1
  obtain ⟨_,_,_,prog,inside⟩ := eligible wire x r ok bad rule
  obtain ⟨_,_,start,limit,go⟩ := next_site x v
  exact ⟨start ▸ prog,limit ▸ inside,go bad,resume wire x r ok bad rule lim s xs f probe paid⟩

theorem authority (f : Fault) (v : Visits wire path i p cap xs) :
    Spend.Path initial ((trace (Pending.inspect wire xs f)).1.map Tick.cost) := by
  have ok := fun y hy => (permitted v y hy).1
  rw [pending wire f xs ok]
  dsimp only
  suffices fresh : ∀ e ∈ (xs.flatMap (fees wire)).map Tick.cost, Spend.Fresh e by
    generalize (xs.flatMap (fees wire)).map Tick.cost = es at fresh ⊢
    suffices h : ∀ b, Spend.Path b es from h _
    induction es with
    | nil => exact fun _ => trivial
    | cons e es ih =>
      obtain ⟨hd,tl⟩ := List.forall_mem_cons.mp fresh
      intro b
      refine ⟨?_,.inl hd,ih tl _⟩
      intro d
      rw [(hd d).1,(hd d).2]
      exact ⟨Nat.zero_le _,Nat.zero_le _⟩
  intro e he
  obtain ⟨t,ht,rfl⟩ := List.mem_map.mp he
  obtain ⟨x,_,mem⟩ := List.mem_flatMap.mp ht
  rcases List.mem_cons.mp mem with rfl|tail
  · exact fun _ => ⟨rfl,rfl⟩
  · cases test : passes wire x <;> cases rule : permit wire x <;>
      simp [test,rule] at tail
    subst t
    exact fun _ => ⟨rfl,rfl⟩

def scheduled (v : Visits wire path i p cap xs) (f : Fault) : Invocation.Job Unit Pending.Error :=
  ⟨Pending.inspect wire xs f,authority f v⟩

end InspectionOrder
