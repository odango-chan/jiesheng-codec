import Receivers
import Exhaustion

namespace EndLoop
open Sequences Budget Receivers

/- §4.7.1. Execute the existing END controller after entry and
   independent verification of the enclosing cap. A short residual
   has its own evidence and coverage charge but no instance debit.
   threshold = 0 is Strict. -/
structure Plan where
  minimum : Nat
  threshold : Nat
  positive : 0 < minimum
  certified : threshold ≤ minimum
  excessCode : Nat
  residual : Nat → Nat → Demand
  noInstance : ∀ p q, (residual p q).debit .instances = 0

def rule (lim : Vector) (r : Plan) : Exhaustion.Policy Book Dynamic.Fault Dynamic.Event where
  minimum := r.minimum
  threshold := r.threshold
  trailing := Dynamic.Fault.trailing
  excess p := .child p r.excessCode
  invariant := Dynamic.Fault.invariant
  charge p q b :=
    match Budget.scan lim b (r.residual p q) order with
    | none => .ok (commit b (r.residual p q))
    | some d => .error (.denied p d)
  attempt p _ := .localEvent p
  record recd := .localEvent recd.stop

variable {V A : Type}

abbrev Data (V A : Type) := Residuals.Staged (Store V A)
abbrev Cursor (V A : Type) := State (Data V A) Book

def unwrap (s : Cursor V A) : State (Store V A) Book := ⟨s.pos,s.cap,s.staged.data,s.book⟩

def inside (lim : Vector) (site : Site V A) (i : Nat) : Dynamic.Action (Data V A) := fun s =>
  match runOne lim site i (unwrap s) with
  | .fail d b xs => .fail d b xs
  | .ok u xs => .ok ⟨u.pos,u.cap,⟨u.staged,s.staged.records⟩,u.book⟩ xs

theorem inside_sound (lim : Vector) (site : Site V A) (i : Nat) :
    Transaction.Sound (inside lim site i) := by
  obtain ⟨bounded,keeps⟩ := item_sound lim site i
  constructor
  · intro s t xs fit ok
    unfold inside at ok
    split at ok
    · contradiction
    · rename_i u ys call
      obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
      exact bounded _ _ _ fit call
  · intro s
    have keep := keeps (unwrap s)
    unfold inside
    cases eq : runOne lim site i (unwrap s) <;> rw [eq] at keep <;> exact keep

def attempt (lim : Vector) (r : Plan) (site : Site V A) (i : Nat) :
    Dynamic.Action (Data V A) := fun s =>
  Dynamic.invoke lim (.instanceAt i s.pos) s.cap r.minimum false (inside lim site i) s

theorem attempt_sound (lim : Vector) (r : Plan) (site : Site V A) (i : Nat) :
    Transaction.Sound (attempt lim r site i) := by
  constructor
  · intro s t xs fit ok
    exact (Dynamic.invoke_sound lim (.instanceAt i s.pos) s.cap r.minimum false _
      (inside_sound lim site i)).1 s t xs fit ok
  · intro s
    exact (Dynamic.invoke_sound lim (.instanceAt i s.pos) s.cap r.minimum false _
      (inside_sound lim site i)).2 s

theorem advanced (lim : Vector) (r : Plan) (site : Site V A) (i : Nat)
    (s t : Cursor V A) (xs : List Dynamic.Event)
    (ok : attempt lim r site i s = .ok t xs) :
    s.pos + r.minimum ≤ t.pos ∧ t.pos ≤ t.cap ∧ t.cap = s.cap ∧
    s.book.current .instances + 1 ≤ t.book.current .instances ∧
    t.staged.records = s.staged.records ∧ xs = [.instanceAt i s.pos] ∧
    ∃ x, Transition site i s.pos s.cap s.staged.data x ∧ t.pos = x.item.stop ∧
      t.staged.data = ⟨s.staged.data.committed ++ [x.item],x.facts⟩ := by
  unfold attempt at ok
  obtain ⟨_,_,u,ys,call,good,_,rfl,rfl⟩ := (Dynamic.granted _ _ _ _ _ _ _ _ _).mp ok
  have keep := ((inside_sound lim site i).2
    (Dynamic.narrow s (.instanceAt i s.pos) s.cap) .instances).1 rfl
  rw [call] at keep
  unfold inside at call
  split at call
  · contradiction
  · rename_i v zs body
    obtain ⟨rfl,rfl⟩ := Result.ok.inj call
    obtain ⟨_,x,trans,rfl,rfl⟩ := (admitted _ _ _ _ _ _).mp body
    exact ⟨good.1,good.2.1,rfl,keep,rfl,rfl,x,trans,rfl,rfl⟩

theorem stop_keeps (lim : Vector) (r : Plan) (s : Cursor V A) :
    Transaction.Keeps s.book (Transaction.spent (Exhaustion.stop (rule lim r) s)) ∧
    (Transaction.spent (Exhaustion.stop (rule lim r) s)).current .instances =
      s.book.current .instances := by
  by_cases done : s.pos = s.cap
  · rw [Exhaustion.stop,if_pos done]
    exact ⟨Transaction.stable _,rfl⟩
  rw [Exhaustion.stop,if_neg done]
  split
  · rw [Exhaustion.finish,Residuals.close,if_neg done]
    cases bill : Budget.scan lim s.book (r.residual s.pos s.cap) order with
    | some d =>
      simp only [rule,bill]
      exact ⟨Transaction.stable _,rfl⟩
    | none =>
      simp only [rule,bill]
      constructor
      · intro d
        cases e : peak d <;> simp [Transaction.spent,commit,e,Nat.le_max_left]
      · simp [Transaction.spent,commit,r.noInstance]
  · exact ⟨Transaction.stable _,rfl⟩

def runEnd (lim : Vector) (r : Plan) (site : Site V A) (k i : Nat) :=
  Exhaustion.loop (rule lim r) (attempt lim r site) k i

theorem sound (lim : Vector) (r : Plan) (site : Site V A) (k i : Nat) :
    Transaction.Sound (runEnd lim r site k i) := by
  constructor
  · intro s t xs fit ok
    obtain ⟨pos,cap⟩ := Exhaustion.exact_end _ _ _ _ _ _ _ fit ok
    exact ⟨by omega,by omega,cap⟩
  · intro s
    unfold runEnd
    induction k generalizing i s with
    | zero =>
      rw [Exhaustion.loop]
      split
      · exact (stop_keeps _ _ _).1
      · exact Transaction.stable _
    | succ k ih =>
      rw [Exhaustion.loop]
      split
      · exact (stop_keeps _ _ _).1
      · have keep := (attempt_sound lim r site i).2 s
        cases h : attempt lim r site i s with
        | fail => rw [h] at keep; exact keep
        | ok u xs =>
          rw [h] at keep
          obtain ⟨lo,hi,eq,_⟩ := advanced _ _ _ _ _ _ _ h
          have fit : s.pos + (rule lim r).minimum ≤ u.pos ∧
              u.pos ≤ u.cap ∧ u.cap = s.cap := ⟨lo,hi,eq⟩
          apply Transaction.chain (b := u.book) keep
          simp only [Sequences.bind,if_pos fit]
          have rest := ih (i+1) u
          cases t : Exhaustion.loop (rule lim r) (attempt lim r site) k (i+1) u <;>
            rw [t] at rest <;> exact rest

/- The only events outside the consecutive physical history belong to
   the final stop. In particular, no residual can fill a missing item. -/
def Finished (lim : Vector) (r : Plan) (site : Site V A) (k i : Nat)
    (s t : Cursor V A) (xs : List Dynamic.Event) : Prop :=
  ∃ (u : Cursor V A) (ws : List Nat) (items : List (Occurrences.Item V)) (front tail : List Dynamic.Event),
    ws.length ≤ k ∧ (∀ w ∈ ws, r.minimum ≤ w) ∧
    u.pos = s.pos + ws.sum ∧ u.cap = s.cap ∧ u.staged.records = s.staged.records ∧
    u.cap - u.pos < r.minimum ∧ u.pos ≤ u.cap ∧
    s.book.current .instances + ws.length ≤ t.book.current .instances ∧
    History site i s.pos s.staged.data ws u.pos u.staged.data items front ∧
    Exhaustion.stop (rule lim r) u = .ok t tail ∧ xs = front ++ tail

theorem finish_now (lim : Vector) (r : Plan) (site : Site V A) (k i : Nat)
    (s t : Cursor V A) (xs : List Dynamic.Event)
    (fit : s.pos ≤ s.cap) (last : s.cap - s.pos < r.minimum)
    (ok : Exhaustion.stop (rule lim r) s = .ok t xs) :
    Finished lim r site k i s t xs := by
  have same := (stop_keeps lim r s).2
  rw [ok] at same
  exact ⟨s,[],[],[],xs,Nat.zero_le _,by simp,rfl,rfl,rfl,last,fit,
    Nat.le_of_eq same.symm,.done,ok,rfl⟩

theorem history (lim : Vector) (r : Plan) (site : Site V A) (k i : Nat)
    (s t : Cursor V A) (xs : List Dynamic.Event) (fit : s.pos ≤ s.cap)
    (ok : runEnd lim r site k i s = .ok t xs) : Finished lim r site k i s t xs := by
  unfold runEnd at ok
  induction k generalizing i s xs with
  | zero =>
    rw [Exhaustion.loop] at ok
    split at ok
    · rename_i last
      exact finish_now _ _ _ _ _ _ _ _ fit last ok
    · contradiction
  | succ k ih =>
    rw [Exhaustion.loop] at ok
    split at ok
    · rename_i last
      exact finish_now _ _ _ _ _ _ _ _ fit last ok
    · obtain ⟨v,ys,zs,call,next,rfl⟩ := (bind_ok_iff _ _ _ _).mp ok
      obtain ⟨lo,hi,eq,cost,records,rfl,x,trans,pos,stage⟩ := advanced _ _ _ _ _ _ _ call
      split at next
      · obtain ⟨u,ws,items,front,tail,len,low,place,cap,recs,last,fitU,paid,hist,stop,rfl⟩ :=
          ih (i+1) v zs hi next
        refine ⟨u,(v.pos-s.pos) :: ws,x.item :: items,.instanceAt i s.pos :: front,tail,
          Nat.succ_le_succ len,List.forall_mem_cons.mpr ⟨by omega,low⟩,
          by rw [List.sum_cons]; omega,cap.trans eq,recs.trans records,last,fitU,
          by rw [List.length_cons]; omega,?_,stop,rfl⟩
        rw [stage,pos] at hist
        have width : x.item.stop = s.pos + (v.pos - s.pos) := by omega
        exact .step trans width hist
      · contradiction

theorem complete (lim : Vector) (r : Plan) (site : Site V A) (k : Nat)
    (s t : Cursor V A) (xs : List Dynamic.Event) (fit : s.pos ≤ s.cap)
    (fresh : s.staged.data.committed = [])
    (ok : runEnd lim r site k 0 s = .ok t xs) :
    let entries := t.staged.data.committed
    t.pos = s.cap ∧ t.cap = s.cap ∧ entries.length ≤ k ∧
    s.book.current .instances + entries.length ≤ t.book.current .instances ∧
    entries.length = (Occurrences.kept entries).length + (Occurrences.excluded entries).length ∧
    ∃ tail, xs = (Occurrences.indexed 0 entries).map (fun x => .instanceAt x.1 x.2.start) ++ tail ∧
      ((tail = [] ∧ t.staged.records = s.staged.records) ∨
        ∃ p, p < s.cap ∧ s.cap - p < r.threshold ∧
          t.staged.records = ⟨p,s.cap,none⟩ :: s.staged.records ∧
          tail = [.localEvent p,.localEvent s.cap]) := by
  obtain ⟨pos,cap⟩ := Exhaustion.exact_end _ _ _ _ _ _ _ fit ok
  obtain ⟨u,ws,items,front,tail,len,_,_,same,recs,_,fitU,paid,hist,stop,rfl⟩ :=
    history lim r site k 0 s t xs fit ok
  obtain ⟨size,itemsEq,trace⟩ := physical _ _ _ _ _ _ _ _ _ hist
  have data := (Exhaustion.stop_bound _ _ _ _ fitU stop).2.2
  rw [fresh,List.nil_append] at itemsEq
  have he : t.staged.data.committed = items := by rw [data,itemsEq]
  dsimp only
  rw [he,size]
  refine ⟨pos,cap,len,paid,?_,tail,by rw [trace],?_⟩
  · rw [← size]
    exact Occurrences.physical_count _
  · by_cases done : u.pos = u.cap
    · rw [Exhaustion.stop,if_pos done] at stop
      obtain ⟨state,events⟩ := Result.ok.inj stop
      exact Or.inl ⟨events.symm,by rw [← state,recs]⟩
    · rw [Exhaustion.stop,if_neg done] at stop
      split at stop
      · rename_i small
        have lt : u.pos < u.cap := by omega
        rw [Exhaustion.finish] at stop
        obtain ⟨_,_,state,events⟩ := (Residuals.close_exact _ _ _ _ _ lt).mp stop
        apply Or.inr
        rw [← same]
        exact ⟨u.pos,lt,small,by rw [state]; exact congrArg (List.cons _) recs,events⟩
      · contradiction

theorem abort (lim : Vector) (r : Plan) (site : Site V A) (k : Nat)
    (s : Cursor V A) (d : Dynamic.Fault) (b : Book) (xs : List Dynamic.Event)
    (bad : runEnd lim r site k 0 s = .fail d b xs) :
    Transaction.publish (runEnd lim r site k 0 s) = .error d ∧
    unwind s (runEnd lim r site k 0 s) = {s with book := b} ∧
    Transaction.Keeps s.book b := by
  have keep := (sound lim r site k 0).2 s
  rw [bad] at keep
  rw [bad]
  exact ⟨rfl,rfl,keep⟩

end EndLoop
