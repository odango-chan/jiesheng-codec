import Located

namespace Verdict
open Budget Located

/- A3-017 §§4.3, 6–7. Fixed owner, indexed source locations and
   preallocated bounded witness slots. Each charged operation is
   a separate §7 tick. No successor exists after denial or error. -/
inductive Fault where
  | missing (whereAt : Site)
  | violation (rule witness : Site) (both : Option (Site × Site))
  | child (whereAt : Site) (code : Nat)

inductive Check (A : Type) where
  | stop (value : Except Fault A)
  | ask (whereAt : Site) (work : Unit → Check A)

variable {A B : Type}

def result : Check A → Except Fault A
  | .stop r => r
  | .ask _ k => result (k ())

def sites : Check A → List Site
  | .stop _ => []
  | .ask i k => i :: sites (k ())

def seq : Check A → (A → Check B) → Check B
  | .stop (.error e),_ => .stop (.error e)
  | .stop (.ok v),f => f v
  | .ask i k,f => .ask i (fun _ => seq (k ()) f)

theorem sequence (p : Check A) (f : A → Check B) :
    result (seq p f) = (result p).bind (fun v => result (f v)) ∧
    sites (seq p f) = sites p ++
      match result p with
      | .error _ => []
      | .ok v => sites (f v) := by
  induction p with
  | stop r => cases r <;> exact ⟨rfl,rfl⟩
  | ask i k ih =>
    simp only [seq,result,sites,(ih ()).1,(ih ()).2,List.cons_append,and_self]

def tick (i : Site) : Tick :=
  ⟨i,⟨i.pos.getD 0,zero,zero,⟨fun d => if d = .steps then 1 else 0,zero⟩⟩⟩

def lower : Check A → Plan A Fault
  | .stop r => .done r
  | .ask i k => .action (tick i) fun _ => lower (k ())

theorem trace (p : Check A) :
    Located.trace (lower p) = ((sites p).map tick,result p) := by
  induction p with
  | stop => rfl
  | ask i k ih => simp [lower,Located.trace,sites,result,ih]

def bill (xs : List Site) := (xs.map tick).map Tick.cost

theorem paid (s : Book) (xs : List Site) :
    let b := Prefixes.finish s (bill xs)
    b.current .steps = s.current .steps + xs.length ∧ b.held = s.held ∧
    (∀ d, d ≠ .steps → b.current d = s.current d) := by
  induction xs generalizing s with
  | nil => exact ⟨rfl,rfl,fun _ _ => rfl⟩
  | cons i xs ih =>
    obtain ⟨steps,held,rest⟩ := ih (Prefixes.next s (tick i).cost)
    refine ⟨?_,held,?_⟩
    · rw [List.length_cons]
      exact steps.trans (show s.current .steps + 1 + xs.length =
        s.current .steps + (xs.length + 1) by omega)
    · intro d ne
      refine (rest d ne).trans ?_
      simp [Prefixes.next,commit,Prefixes.release,tick,ne,zero]

theorem complete (lim : Vector) (s t : Book) (p : Check A) (r : Except Fault A) :
    Located.run lim s (lower p) = (t,.done r) ↔
      (∀ d, Prefixes.required s (bill (sites p)) d ≤ lim d) ∧
      Prefixes.finish s (bill (sites p)) = t ∧ result p = r := by
  rw [Located.full,trace] <;> rfl

theorem decline (lim : Vector) (s t : Book) (p : Check A) (i : Site) (d : Dim) :
    Located.run lim s (lower p) = (t,.refused i d) ↔
      ∃ pre post, sites p = pre ++ i :: post ∧
        (∀ j, Prefixes.required s (bill pre) j ≤ lim j) ∧
        t = Prefixes.finish s (bill pre) ∧
        scan lim t (tick i).cost.demand order = some d := by
  have free (b : Book) (x : Site) : Prefixes.release b (tick x).cost = b :=
    Spend.unchanged b _ (fun _ => ⟨rfl,rfl⟩)
  induction p generalizing s with
  | stop r => simp [lower,Located.run,sites]
  | ask j k ih =>
    rw [lower,Located.run,sites,free]
    constructor
    · cases h : scan lim s (tick j).cost.demand order with
      | some dim =>
        intro fail
        obtain ⟨rfl,he⟩ := Prod.mk.inj fail
        obtain ⟨rfl,rfl⟩ := Exit.refused.inj he
        exact ⟨[],_,rfl,fun _ => Nat.zero_le _,rfl,h⟩
      | none =>
        intro fail
        obtain ⟨xs,ys,eq,fit,last,no⟩ := (ih () _).mp fail
        refine ⟨j :: xs,ys,by simp [eq],?_,last,no⟩
        intro u
        have z : need (Prefixes.release s (tick j).cost) (tick j).cost.demand u ≤ lim u := by
          rw [free]
          exact (grant _ _ _).mp h u
        exact Nat.max_le.mpr ⟨z,fit u⟩
    · rintro ⟨xs,ys,eq,fit,last,no⟩
      cases xs with
      | nil =>
        obtain ⟨rfl,_⟩ := List.cons.inj eq
        change t = s at last
        subst t
        rw [no] <;> rfl
      | cons g gs =>
        obtain ⟨same,rest⟩ := List.cons.inj eq
        subst g
        have go : scan lim s (tick j).cost.demand order = none := by
          apply (grant _ _ _).mpr
          intro u
          have z : need (Prefixes.release s (tick j).cost) (tick j).cost.demand u ≤ lim u :=
            (Nat.max_le.mp (fit u)).1
          rw [free] at z
          exact z
        rw [go]
        exact (ih () _).mpr ⟨gs,ys,rest,fun u => (Nat.max_le.mp (fit u)).2,last,no⟩

def ordered : List (Check Unit) → Check Unit
  | [] => .stop (.ok ())
  | p :: ps => seq p fun _ => ordered ps

theorem all_pass (ps : List (Check Unit)) :
    result (ordered ps) = .ok () ↔ ∀ p ∈ ps, result p = .ok () := by
  induction ps with
  | nil => simp [ordered,result]
  | cons p ps ih =>
    rw [ordered,(sequence _ _).1,List.forall_mem_cons]
    cases result p <;> simp [Except.bind,ih]

theorem first (ps : List (Check Unit)) (bad : Check Unit) (rest : List (Check Unit))
    (d : Fault) (pass : ∀ p ∈ ps, result p = .ok ()) (fail : result bad = .error d) :
    result (ordered (ps ++ bad :: rest)) = .error d ∧
    sites (ordered (ps ++ bad :: rest)) = ps.flatMap sites ++ sites bad := by
  induction ps with
  | nil =>
    simp [ordered,(sequence _ _).1,(sequence _ _).2,fail,Except.bind]
  | cons p ps ih =>
    obtain ⟨head,tail⟩ := List.forall_mem_cons.mp pass
    obtain ⟨r,t⟩ := ih tail
    simp only [List.cons_append,ordered,(sequence _ _).1,(sequence _ _).2,head,
      Except.bind,r,t,List.flatMap_cons,List.append_assoc,and_self]

end Verdict
