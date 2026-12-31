import Supply

namespace OneChoice
open Budget Located ObjectRows Supply

/- R2. This computation consults only request shape and supplied
   evidence. The chosen key and exact entry travel together.
   A legal restriction of the full domain is represented by the
   independently checked static evidence predicate. -/
variable {X A B : Type}

def bind : Program A → (A → Program B) → Program B
  | .done (.ok x),k => k x
  | .done (.error d),_ => .done (.error d)
  | .action i f,k => .action i (fun _ => bind (f ()) k)

theorem sequence (p : Program A) (k : A → Program B) :
    (trace (bind p k)).1 = (trace p).1 ++
      (match (trace p).2 with
       | .ok x => (trace (k x)).1
       | .error _ => []) ∧
    (trace (bind p k)).2 =
      (match (trace p).2 with
       | .ok x => (trace (k x)).2
       | .error d => .error d) := by
  induction p with
  | done r => cases r <;> exact ⟨rfl,rfl⟩
  | action e f ih =>
    obtain ⟨a,b⟩ := ih ()
    exact ⟨congrArg (List.cons e) a,b⟩

theorem denied (p : Program A) (k : A → Program B) (lim : Vector)
    (b c : Book) (i : Site) (d : Dim) (no : run lim b p = (c,.refused i d)) :
    run lim b (bind p k) = (c,.refused i d) := by
  induction p generalizing b with
  | done => simp [run] at no
  | action e f ih =>
    rw [run] at no
    rw [bind,run]
    cases test : scan lim (Prefixes.release b e.cost) e.cost.demand order with
    | some kdim =>
      rw [test] at no
      change (Prefixes.release b e.cost,Exit.refused (V := B) (D := Dispatch.Stop) e.whereAt kdim) = (c,Exit.refused i d)
      obtain ⟨eq,r⟩ := Prod.mk.inj no
      obtain ⟨rfl,rfl⟩ := Exit.refused.inj r
      rw [eq]
    | none => rw [test] at no; exact ih () _ no

structure SiteTable (X : Type) where
  columns : List Column
  rows : List (Rule X)
  complement : Option (Entry X)
  staticOK : Key → Bool
  alias : Aliases.Policy Key
  inverse : Site
  forward : Site
  entry : Nat

def allowed (r : SiteTable X) (k : Key) := r.staticOK k && agrees r.columns k

def candidatesAt (r : SiteTable X) (q : Request) :=
  Inverse.index (table r.rows r.complement) (KeySpace.domain (widths r.columns)) q (allowed r)

def resolved (r : SiteTable X) (q : Request) := Aliases.resolve r.alias (candidatesAt r q)

theorem writable (r : SiteTable X) (q : Request) (k : Key)
    (ok : resolved r q = some k) :
    ObjectRows.within (widths r.columns) k = true ∧ r.staticOK k = true ∧
      agrees r.columns k = true ∧
      ∃ e, EffectiveRow r.rows r.complement k e ∧ Inverse.permits q k e.edge = true := by
  obtain ⟨inDomain,ev,entry⟩ := (candidates _ _ _ _ _ _).mp
    (Aliases.selected r.alias (candidatesAt r q) k ok).1
  simp only [allowed,Bool.and_eq_true] at ev
  exact ⟨(KeySpace.covers _ _).mp inDomain,ev.1,ev.2,entry⟩

structure Pick (X : Type) where
  key : Key
  entry : Entry X

def inverse (r : SiteTable X) : Tick :=
  ⟨{r.inverse with pos := some r.entry},Dispatch.cost r.entry⟩

def check (r : SiteTable X) (k : Key) :=
  rows {r.forward with pos := some r.entry} k r.complement r.rows

def choose (r : SiteTable X) (q : Request) : Program (Pick X) :=
  .action (inverse r) fun _ =>
    match resolved r q with
    | none => .done (.error .inverse)
    | some k => bind (check r k) fun e => .done (.ok ⟨k,e⟩)

def request (r : SiteTable X) (x : Shape) := bind (prepare r.columns x) (choose r)

theorem empty_inverse (r : SiteTable X) (q : Request) (no : resolved r q = none) :
    trace (choose r q) = ([inverse r],.error .inverse) := by
  simp only [choose,trace,no]

theorem forward (r : SiteTable X) (k : Key) (e : Entry X) :
    (trace (check r k)).2 = .ok e ↔ EffectiveRow r.rows r.complement k e := by
  have h := congrArg Prod.snd (Located.projection (check r k))
  simp only [check,row_projection,Dispatch.actual_rows] at h
  unfold check EffectiveRow
  rw [← h,← indexed,← missing]
  cases first k r.rows <;> cases r.complement <;> simp

theorem visits (r : SiteTable X) (k : Key) :
    (trace (check r k)).1.map Tick.cost =
      (Decision.visits k (r.rows.map compile)).map Dispatch.cost := by
  have h := congrArg Prod.fst (Located.projection (check r k))
  simp only [check,row_projection,Dispatch.actual_rows] at h
  exact h.symm

theorem picked (r : SiteTable X) (q : Request) (k : Key) (e : Entry X) :
    (trace (choose r q)).2 = .ok ⟨k,e⟩ ↔
      resolved r q = some k ∧ EffectiveRow r.rows r.complement k e := by
  cases h : resolved r q with
  | none => simp [choose,trace,h]
  | some j =>
    rw [← forward]
    by_cases eq : j = k
    · subst j
      cases t : (trace (check r k)).2 <;> simp [choose,h,trace,(sequence _ _).2,t]
    · cases t : (trace (check r j)).2 <;> simp [choose,h,trace,(sequence _ _).2,t,eq]

theorem costs (r : SiteTable X) (q : Request) (k : Key) (h : resolved r q = some k) :
    (trace (choose r q)).1.map Tick.cost =
      (inverse r).cost :: (Decision.visits k (r.rows.map compile)).map Dispatch.cost := by
  rw [← visits]
  cases t : (trace (check r k)).2 <;> simp [choose,h,trace,(sequence _ _).1,t]

theorem certified (r : SiteTable X) (x : Shape) (k : Key) (e : Entry X) :
    (trace (request r x)).2 = .ok ⟨k,e⟩ ↔
    (∀ c ∈ r.columns, Ready c) ∧ ∃ q, Requested r.columns x q ∧
      resolved r q = some k ∧ EffectiveRow r.rows r.complement k e := by
  rw [request,(sequence _ _).2]
  constructor
  · intro h
    cases out : (trace (prepare r.columns x)).2 with
    | error => rw [out] at h; contradiction
    | ok q =>
      rw [out] at h
      obtain ⟨ready,shapeOK,_⟩ := (exact_request _ _ _ _).mp (Prod.ext rfl out)
      exact ⟨ready,q,shapeOK,(picked _ _ _ _).mp h⟩
  · rintro ⟨ready,q,shapeOK,found⟩
    rw [(exact_request _ _ _ _).mpr ⟨ready,shapeOK,rfl⟩]
    exact (picked _ _ _ _).mpr found

theorem paid (r : SiteTable X) (x : Shape) (lim : Vector) (b c : Book) (k : Key) (e : Entry X) :
    let fees := (r.columns.flatMap Supply.costs).map Tick.cost ++
      (inverse r).cost :: (Decision.visits k (r.rows.map compile)).map Dispatch.cost
    run lim b (request r x) = (c,.done (.ok ⟨k,e⟩)) ↔
      (∀ col ∈ r.columns, Ready col) ∧
      (∃ q, Requested r.columns x q ∧ resolved r q = some k ∧
        EffectiveRow r.rows r.complement k e) ∧
      (∀ d, Prefixes.required b fees d ≤ lim d) ∧ Prefixes.finish b fees = c := by
  dsimp only
  rw [full,certified]
  have visitsOK (ready : ∀ col ∈ r.columns, Ready col) (q : Request)
      (shapeOK : Requested r.columns x q) (found : resolved r q = some k) :
      (trace (request r x)).1.map Tick.cost =
      (r.columns.flatMap Supply.costs).map Tick.cost ++
        (inverse r).cost :: (Decision.visits k (r.rows.map compile)).map Dispatch.cost := by
    rw [request,(sequence _ _).1,(exact_request _ _ _ _).mpr ⟨ready,shapeOK,rfl⟩]
    simp only [List.map_append,costs r q k found]
  constructor
  · rintro ⟨fit,last,ready,q,ok,pick,hit⟩
    rw [visitsOK ready q ok pick] at fit last
    exact ⟨ready,⟨q,ok,pick,hit⟩,fit,last⟩
  · rintro ⟨ready,⟨q,ok,pick,hit⟩,fit,last⟩
    rw [visitsOK ready q ok pick]
    exact ⟨fit,last,ready,q,ok,pick,hit⟩

end OneChoice
