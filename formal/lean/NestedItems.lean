import ItemHeaders

namespace NestedItems
open Receivers Occurrences Budget Sequences

/- NI-P13/18. A finite plan bound controls the nesting height. Each
   active nested list has its own count, fresh local history, policy
   and absolute path. Repeated calls use the same wire and preserve
   every earlier sibling. All frames in this family have a positive
   key and a positive bit-length carrier. -/
inductive Value where
  | fields (v : ItemSources.Value)
  | children (path : List Nat) (items : List (Item Value))

abbrev Entry := Item Value
abbrev Path := List Nat
abbrev ResultList := Nat × List Entry
abbrev Local := Site Value Unit
abbrev Body := Funding.Program (Nat × Value × Unit) BodyFault

structure Rules where
  framing : ItemHeaders.Scheme
  policy : Policy
  table : Nat → List TypedBody.Row
  children : Nat → Option Nat
  fresh : Nat → Nat → Nat
  inspect : Nat → Nat → Header → Prefixes.Event
  evidence : Nat → Entry → Prefixes.Event
  zeroCode : Nat

abbrev Family := Path → Rules

def nextPath (path : Path) (i f : Nat) := path ++ [i,f]
def scopedPolicy (d : Family) (path : Path) := {(d path).policy with path := path}

def minimum (d : Family) (path : Path) :=
  (d path).framing.key.width + (d path).framing.size.width

def charge (i p : Nat) : Prefixes.Event :=
  ⟨p,zero,zero,Dynamic.fee (.instanceAt i p)⟩

def repeatList (site : Local) (cap a : Nat) :
    Nat → Nat → Nat → List Entry → Program ResultList
  | 0, _, p, xs =>
    if p ≤ cap then .accept (p,xs) else .reject (.short p)
  | k+1, i, p, xs =>
    match Counted.ceiling p cap 0 k a with
    | none => .reject (.short p)
    | some q =>
      if a ≤ q-p then
        .pay (charge i p) fun _ =>
          follow (request site i p q ⟨xs,()⟩) fun
          | .error e => .reject e
          | .ok receipt =>
            if p+a ≤ receipt.item.stop then
              repeatList site cap a k (i+1) receipt.item.stop (xs ++ [receipt.item])
            else .reject (.invariant p)
      else .reject (.short p)

/- The trace includes one attempted instance and the exact header,
   dispatch, child and evidence costs from the same receipt. -/
inductive Walk (site : Local) (cap a : Nat) :
    Nat → Nat → Nat → List Entry → ResultList → List Prefixes.Event → Prop where
  | done {i p xs} : p ≤ cap → Walk site cap a 0 i p xs (p,xs) []
  | step {k i p q xs out tail} {r : Receipt Value Unit} :
      Counted.ceiling p cap 0 k a = some q → a ≤ q-p →
      Transition site i p q ⟨xs,()⟩ r → p+a ≤ r.item.stop →
      Walk site cap a k (i+1) r.item.stop (xs ++ [r.item]) out tail →
      Walk site cap a (k+1) i p xs out
        (charge i p :: ((Funding.reference (request site i p q ⟨xs,()⟩)).1 ++ tail))

theorem walk_iff (site : Local) (cap a k i p : Nat) (xs : List Entry)
    (out : ResultList) (es : List Prefixes.Event) :
    Funding.reference (repeatList site cap a k i p xs) = (es,.ok out) ↔
      Walk site cap a k i p xs out es := by
  constructor
  · intro ok
    induction k generalizing i p xs es with
    | zero =>
      by_cases fit : p ≤ cap
      · simp [repeatList,fit,Funding.reference] at ok
        obtain ⟨rfl,rfl⟩ := ok
        exact .done fit
      · simp [repeatList,fit,Funding.reference] at ok
    | succ k ih =>
      cases h : Counted.ceiling p cap 0 k a with
      | none => simp [repeatList,h,Funding.reference] at ok
      | some q =>
        by_cases room : a ≤ q-p
        · cases ret : (Funding.reference (request site i p q ⟨xs,()⟩)).2 with
          | error e => simp [repeatList,h,room,Funding.reference,follow_ref,ret] at ok
          | ok r =>
            by_cases progress : p+a ≤ r.item.stop
            · simp only [repeatList,h,if_pos room,Funding.reference,follow_ref,ret,
                if_pos progress,Prod.mk.injEq] at ok
              obtain ⟨rfl,final⟩ := ok
              apply Walk.step h room ((transition_iff _ _ _ _ _ _).mp ret) progress
              apply ih
              rw [← final] <;> rfl
            · simp [repeatList,h,room,Funding.reference,follow_ref,ret,progress] at ok
        · simp [repeatList,h,room,Funding.reference] at ok
  · intro hist
    induction hist with
    | done fit => simp [repeatList,fit,Funding.reference]
    | step h room tr progress _ ih =>
      have ret := (transition_iff _ _ _ _ _ _).mpr tr
      simp only [repeatList,h,if_pos room,Funding.reference,follow_ref,ret,if_pos progress,ih]

theorem funded (site : Local) (cap a k i p : Nat) (xs : List Entry)
    (out : ResultList) (lim : Vector) (b t : Book) :
    Funding.actual lim b (repeatList site cap a k i p xs) = (t,.result (.ok out)) ↔
      ∃ es, Walk site cap a k i p xs out es ∧
        (∀ dim, Prefixes.required b es dim ≤ lim dim) ∧ Prefixes.finish b es = t := by
  rw [Funding.result_iff]
  constructor
  · rintro ⟨bill,same,ok⟩
    refine ⟨_,(walk_iff _ _ _ _ _ _ _ _ _).mp ?_,bill,same⟩
    rw [← ok]
  · rintro ⟨es,hist,bill,same⟩
    rw [(walk_iff _ _ _ _ _ _ _ _ _).mpr hist]
    exact ⟨bill,same,rfl⟩

/- A nested failure remains terminal. It cannot be rebound as a
   local event merely because the caller has a matching reason code. -/
def adapt {X D : Type} (keep : X → Nat × Value × Unit) (fail : D → BodyFault) :
    Funding.Program X D → Body
  | .accept x => .accept (keep x)
  | .reject e => .reject (fail e)
  | .pay action rest => .pay action fun u => adapt keep fail (rest u)

theorem adapt_ref {X D : Type} (keep : X → Nat × Value × Unit) (fail : D → BodyFault)
    (prog : Funding.Program X D) :
    Funding.reference (adapt keep fail prog) =
      let t := Funding.reference prog
      (t.1,match t.2 with
        | .ok x => Except.ok (keep x)
        | .error e => Except.error (fail e)) := by
  induction prog with
  | accept => rfl
  | reject => rfl
  | pay _ _ ih => simp only [adapt,Funding.reference,ih]

def leaf (d : Family) (wire : TypedBody.Bits) (path : Path) (i f : Nat) (h : Header) :
    TypedBody.Context :=
  ⟨stamp (scopedPolicy d path) i f h,wire.take h.stop,(d path).fresh⟩

def localBody (d : Family) (wire : TypedBody.Bits) (path : Path)
    (sub : Option (Path → Local)) (i f : Nat) (h : Header) : Body :=
  match (d path).children f with
  | none =>
    adapt (fun x : Nat × ItemSources.Value × Unit => (x.1,.fields x.2.1,())) id
      (TypedBody.run (leaf d wire path i f h) () ((d path).table f) h.body [])
  | some count =>
    match sub with
    | none => .reject (.terminal (.invariant h.body))
    | some make =>
      let next := nextPath path i f
      adapt (fun x : ResultList => (x.1,.children next x.2,())) BodyFault.terminal
        (repeatList (make next) h.stop (minimum d next) count 0 h.body [])

def layer (d : Family) (wire : TypedBody.Bits) (path : Path)
    (sub : Option (Path → Local)) : Local where
  policy := scopedPolicy d path
  header _ p q _ := ItemHeaders.frame (d path).framing (d path).fresh (wire.take q) p q
  inspect := (d path).inspect
  body i f h _ := localBody d wire path sub i f h
  evidence := (d path).evidence
  zeroCode := (d path).zeroCode

def build (d : Family) (wire : TypedBody.Bits) : Nat → Path → Local
  | 0, path => layer d wire path none
  | n+1, path => layer d wire path (some (build d wire n))

def plan (d : Family) (wire : TypedBody.Bits) (depth : Nat) (path : Path) (p q count : Nat) :=
  repeatList (build d wire depth path) q (minimum d path) count 0 p []

theorem nested_terminal (d : Family) (wire : TypedBody.Bits) (path : Path)
    (n i f count : Nat) (h : Header) (err : Error) (es : List Prefixes.Event)
    (selected : (d path).children f = some count)
    (bad : Funding.reference (plan d wire n (nextPath path i f) h.body h.stop count) =
      (es,.error err)) :
    Funding.reference ((build d wire (n+1) path).body i f h ()) =
      (es,.error (.terminal err)) := by
  unfold plan at bad
  simp only [build,layer,localBody,selected,adapt_ref,bad]

theorem nesting (parent : Path) (i f j g : Nat) :
    nextPath parent i f = nextPath parent j g ↔ i = j ∧ f = g := by
  simp [nextPath]

theorem history (site : Local) (cap a k i p : Nat) (xs : List Entry)
    (out : ResultList) (es : List Prefixes.Event) (walk : Walk site cap a k i p xs out es) :
    ∃ items ws events, items.length = k ∧ out.2 = xs ++ items ∧
      History site i p ⟨xs,()⟩ ws out.1 ⟨out.2,()⟩ items events := by
  induction walk with
  | done => exact ⟨[],[],[],rfl,by simp,.done⟩
  | @step k i p q xs out tail receipt _ _ tr progress _ ih =>
    obtain ⟨items,ws,events,len,eq,hist⟩ := ih
    refine ⟨receipt.item :: items,(receipt.item.stop-p) :: ws,
      .instanceAt i p :: events,by rw [List.length_cons,len],?_,?_⟩
    · simpa only [List.append_assoc,List.singleton_append] using eq
    · exact .step tr (by omega) hist

theorem handoff (site : Local) (cap a k i p q : Nat) (xs : List Entry)
    (r : Receipt Value Unit) (lim : Vector) (b t : Book)
    (ceiling : Counted.ceiling p cap 0 k a = some q) (room : a ≤ q-p)
    (tr : Transition site i p q ⟨xs,()⟩ r) (progress : p + a ≤ r.item.stop)
    (paid : Prefixes.execute lim b (charge i p ::
      (Funding.reference (request site i p q ⟨xs,()⟩)).1) = .success t) :
    Funding.actual lim b (repeatList site cap a (k+1) i p xs) =
      Funding.actual lim t (repeatList site cap a k (i+1) r.item.stop (xs ++ [r.item])) := by
  have ret := (transition_iff _ _ _ _ _ _).mpr tr
  rw [Funding.simulation,Funding.simulation]
  simp only [repeatList,ceiling,if_pos room,Funding.reference,follow_ref,ret,if_pos progress]
  rw [← List.cons_append,Prefixes.append_run,paid] <;> rfl

theorem instances (site : Local) (cap a k i p : Nat) (xs : List Entry)
    (out : ResultList) (es : List Prefixes.Event) (walk : Walk site cap a k i p xs out es)
    (b : Book) :
    b.current .instances + k ≤ (Prefixes.finish b es).current .instances := by
  have prefixPaid : ∀ (s : Book) (us vs : List Prefixes.Event),
      ∃ u : Book, s.current .instances ≤ u.current .instances ∧
        Prefixes.finish s (us ++ vs) = Prefixes.finish u vs := by
    intro s us vs
    induction us generalizing s with
    | nil => exact ⟨s,Nat.le_refl _,rfl⟩
    | cons event tail ih =>
      obtain ⟨u,lo,same⟩ := ih (Prefixes.next s event)
      exact ⟨u,Nat.le_trans (((Transaction.preserve s event).2 .instances).1 rfl) lo,same⟩
  induction walk generalizing b with
  | done => exact Nat.le_refl _
  | @step k i p q xs out tail r _ _ _ _ _ ih =>
    let req := request site i p q ⟨xs,()⟩
    obtain ⟨u,lo,same⟩ :=
      prefixPaid (Prefixes.next b (charge i p)) (Funding.reference req).1 tail
    change b.current .instances + 1 ≤ u.current .instances at lo
    rw [Prefixes.finish,same]
    exact Nat.le_trans (by omega) (ih u)

end NestedItems
