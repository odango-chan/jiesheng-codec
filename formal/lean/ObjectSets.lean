import RowOptions

namespace ObjectSets
open Vocabulary Expressions RowOptions

/- A2-COMMON-001/003. A complete ObjectSet for one resolved site.
   The finite input keys must exhaust the independently justified
   reachable domain in Unique mode. Priority uses numeric order and
   retains original row identities. Fallback is never an ordinary row. -/
def ordinary (rs : List Row) := rs.filter fun r => !(r.otherwiseFlag.getD false)
def fallbackRows (rs : List Row) := rs.filter fun r => r.otherwiseFlag.getD false

def rank (r : Row) := r.priority.getD 0

def place (r : Row) : List Row → List Row
  | [] => [r]
  | s :: rest =>
    if rank r ≤ rank s then r :: s :: rest else s :: place r rest

def order : List Row → List Row
  | [] => []
  | r :: rs => place r (order rs)

theorem placement (r : Row) (xs : List Row) : (place r xs).Perm (r :: xs) := by
  induction xs with
  | nil => exact .refl _
  | cons x xs ih =>
    rw [place]
    split
    · exact .refl _
    · exact (List.Perm.cons x ih).trans (.swap _ _ _)

theorem no_loss (xs : List Row) : (order xs).Perm xs := by
  induction xs with
  | nil => exact .refl _
  | cons x xs ih => exact (placement x (order xs)).trans (.cons x ih)

def Sorted (xs : List Row) := xs.Pairwise fun a b => rank a ≤ rank b

theorem placed (r : Row) (xs : List Row) (h : Sorted xs) : Sorted (place r xs) := by
  induction xs with
  | nil => simp [Sorted,place]
  | cons x xs ih =>
    obtain ⟨beginning,rest⟩ := List.pairwise_cons.mp h
    rw [place]
    split
    · rename_i early
      refine List.pairwise_cons.mpr ⟨?_,h⟩
      intro y hy
      rcases List.mem_cons.mp hy with he | hm
      · subst y; exact early
      · exact Nat.le_trans early (beginning y hm)
    · rename_i late
      refine List.pairwise_cons.mpr ⟨?_,ih rest⟩
      intro y hy
      have hm := (placement r xs).mem_iff.mp hy
      rcases List.mem_cons.mp hm with he | he
      · subst y; omega
      · exact beginning y he

theorem priority_order (xs : List Row) : Sorted (order xs) := by
  induction xs with
  | nil => simp [Sorted,order]
  | cons x xs ih => exact placed x _ ih

def tests (ws : List Nat) : List Row → Option (List (List ObjectRows.Test))
  | [] => some []
  | r :: rs =>
    (TableKeys.ordinary ws r.key r.mask).bind fun ts =>
      (tests ws rs).map (List.cons ts)

def plan (ws : List Nat) (keys : List ObjectRows.Key) (rs : List Row) :=
  if rs.all (fun r => r.priority.isSome) && decide (rs.map rank).Nodup then
    some (order rs)
  else if rs.all (fun r => r.priority.isNone) then
    (tests ws rs).bind fun rows =>
      if TableKeys.separate keys rows then some rs else none
  else none

theorem plan_exact (ws : List Nat) (keys : List ObjectRows.Key) (rs ss : List Row)
    (h : plan ws keys rs = some ss) :
    ss.Perm rs ∧
    ((Sorted ss ∧ (rs.map rank).Nodup ∧ ∀ r ∈ rs, r.priority.isSome = true) ∨
     (ss = rs ∧ (∀ r ∈ rs, r.priority = none) ∧
       ∃ rows, tests ws rs = some rows ∧
         rows.Pairwise (fun a b => ∀ k ∈ keys,
           ObjectRows.matchesKey a k → ¬ ObjectRows.matchesKey b k))) := by
  unfold plan at h
  split at h
  · rename_i ok
    have eq := Option.some.inj h
    subst ss
    simp only [Bool.and_eq_true,decide_eq_true_eq,List.all_eq_true] at ok
    exact ⟨no_loss _,.inl ⟨priority_order _,ok.2,ok.1⟩⟩
  · split at h
    · rename_i ok
      obtain ⟨rows,ht,hg⟩ := Option.bind_eq_some_iff.mp h
      split at hg
      · rename_i good
        have eq := Option.some.inj hg
        subst ss
        refine ⟨.refl _,.inr ⟨rfl,?_,rows,ht,(TableKeys.unique_exact _ _).mp good⟩⟩
        intro r hr
        simpa using List.all_eq_true.mp ok r hr
      · contradiction
    · contradiction

structure Table where
  name : String
  widths : List Nat
  source : List Row
  ordered : List Row
  otherwiseRows : List Row

def allRows (a : Authority) (site : Operands.Site) (n : Nat) (ws : List Nat) :
    List Tree → Option (List Row)
  | [] => some []
  | .node xs :: ts =>
    (loadRow a site n ws xs).bind fun r =>
      (allRows a site n ws ts).map (List.cons r)
  | _ => none

theorem individually (a : Authority) (site : Operands.Site) (n : Nat)
    (ws : List Nat) (ts : List Tree) (rs : List Row)
    (h : allRows a site n ws ts = some rs) :
    ∀ r ∈ rs, valid a r = true ∧ keyOK ws r = true := by
  induction ts generalizing rs with
  | nil =>
    have he : [] = rs := Option.some.inj h
    simp [← he]
  | cons t ts ih =>
    cases t with
    | atom => simp [allRows] at h
    | node xs =>
      rw [allRows] at h
      obtain ⟨r,hr,ht⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨rest,hrest,rfl⟩ := (Codebooks.mapped _ _ _).mp ht
      exact List.forall_mem_cons.mpr
        ⟨((row_exact _ _ _ _ _ _).mp hr).2.2,ih rest hrest⟩

def table (a : Authority) (site : Operands.Site) (n : Nat) (keys : List ObjectRows.Key)
    (xs : List Child) : Option Table :=
  if check (n+2) (.obj .objectSet) (.node xs) then
    (ListOptions.once ChoiceSources.text (values xs 1)).bind fun name =>
    ((values xs 2).mapM FrameRules.uint).bind fun ws =>
    if ws ≠ [] ∧ ∀ w ∈ ws, 1 ≤ w ∧ w ≤ 64 then
      (allRows a site n ws (values xs 3)).bind fun rs =>
      if decide (rs.map Row.id).Nodup && decide ((fallbackRows rs).length ≤ 1) &&
         rs.any (fun r => decide (action r = .value)) then
        (plan ws keys (ordinary rs)).map fun ss => ⟨name,ws,rs,ss,fallbackRows rs⟩
      else none
    else none
  else none

theorem table_admission (a : Authority) (site : Operands.Site) (n : Nat)
    (keys : List ObjectRows.Key) (xs : List Child) (t : Table)
    (h : table a site n keys xs = some t) :
    (t.source.map Row.id).Nodup ∧ t.otherwiseRows.length ≤ 1 ∧
    (∃ r ∈ t.source, action r = .value) ∧
    t.ordered.Perm (ordinary t.source) ∧
    ∀ r ∈ t.source, valid a r = true ∧ keyOK t.widths r = true := by
  unfold table at h
  split at h
  · obtain ⟨name,_,h⟩ := Option.bind_eq_some_iff.mp h
    obtain ⟨ws,_,h⟩ := Option.bind_eq_some_iff.mp h
    split at h
    · obtain ⟨rs,hr,h⟩ := Option.bind_eq_some_iff.mp h
      split at h
      · rename_i ok
        obtain ⟨ss,hs,rfl⟩ := (Codebooks.mapped _ _ _).mp h
        simp only [Bool.and_eq_true,decide_eq_true_eq,List.any_eq_true] at ok
        exact ⟨ok.1.1,ok.1.2,ok.2,(plan_exact _ _ _ _ hs).1,
          individually _ _ _ _ _ _ hr⟩
      · contradiction
    · contradiction
  · contradiction

theorem set_controls :
    let a : Authority := ⟨.group [1,2] false,false,false⟩
    let t : Child := (1,.atom (.name "Table"))
    let w : Child := (2,.atom (.unsigned 3))
    let key : Child := (2,.atom (.unsigned 0))
    let x : Child := (3,.node [(1,.atom (.name "x")),key,(4,.atom (.unsigned 1)),
      (13,.atom (.unsigned 8))])
    let y : Child := (3,.node [(1,.atom (.name "y")),(2,.atom (.unsigned 1)),(4,.atom (.unsigned 2)),
      (13,.atom (.unsigned 3))])
    let decode := table a Operands.demo 3 [[0]]
    (decode [t,w,x,y]).map (fun r => r.ordered.map Row.id) = some ["y","x"] ∧
    (decode [t,w,x,x]).isSome = false ∧ (decode [t,w]).isSome = false ∧
    (decode [t,x]).isSome = false := by decide

end ObjectSets
