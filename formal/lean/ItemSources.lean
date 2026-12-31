import TypedBody
import MappedRun

namespace ItemSources
open TypedBody Receivers Occurrences Sequences Budget

/- §§4.7.1, 4.7.2 and 6.3. Recover the explanation of each ledger
   entry from the execution. The caller supplies neither the chosen
   branch nor a candidate diagnostic. Header readers are parameters
   scoped to a use and see input clipped at that call's ceiling. -/
abbrev Value := List Bits
variable {A : Type}

def Routed (policy : Policy) (p : Nat) (h : Header) (f : Nat) : Prop :=
  policy.known h.key = some f ∨
    (policy.known h.key = none ∧ policy.unknown p h.key = .fallback f)

def Bypass (policy : Policy) (p : Nat) (h : Header) (xs : List (Item Value))
    (field : Option Nat) (rule reason : Nat) : Prop :=
  h.mandatory = none ∧
    ((field = none ∧ policy.known h.key = none ∧ policy.unknown p h.key = .ignore rule reason) ∨
    ∃ f, field = some f ∧ Routed policy p h f ∧ policy.limit f < rank f xs ∧
      policy.excess f = some (rule,reason))

theorem bypass (policy : Policy) (p : Nat) (h : Header) (xs : List (Item Value))
    (field : Option Nat) (rule reason : Nat)
    (chosen : classify policy p h xs = .skip field rule reason) :
    Bypass policy p h xs field rule reason := by
  let test := fun g =>
    if rank g xs ≤ policy.limit g then Route.select g
    else match policy.excess g with
      | some (r,k) => Route.skip (some g) r k
      | none => Route.reject (.child p (policy.excessCode g))
  have full : ∀ g, Routed policy p h g → h.mandatory = none →
      test g = .skip field rule reason → Bypass policy p h xs field rule reason := by
    intro g route clear eq
    unfold test at eq
    split at eq
    · contradiction
    · rename_i excess
      cases bill : policy.excess g with
      | none => simp [bill] at eq
      | some pair =>
        obtain ⟨r,k⟩ := pair
        simp only [bill,Route.skip.injEq] at eq
        obtain ⟨rfl,rfl,rfl⟩ := eq
        exact ⟨clear,Or.inr ⟨g,rfl,route,Nat.lt_of_not_ge excess,bill⟩⟩
  cases blocked : h.mandatory with
  | some => simp [classify,blocked] at chosen
  | none =>
    cases hit : policy.known h.key with
    | some g =>
      exact full g (Or.inl hit) blocked (by simpa only [classify,blocked,hit] using chosen)
    | none =>
      cases k : policy.unknown p h.key with
      | fallback g =>
        exact full g (Or.inr ⟨hit,k⟩) blocked
          (by simpa only [classify,blocked,hit,k,unrecognized] using chosen)
      | ignore r c =>
        simp [classify,blocked,hit,k,unrecognized] at chosen
        obtain ⟨rfl,rfl,rfl⟩ := chosen
        exact ⟨blocked,Or.inl ⟨rfl,hit,k⟩⟩
      | reject => simp [classify,blocked,hit,k,unrecognized] at chosen

/- Both the read contents and the distance are determined by the
   checks. In particular a successful zero-check table consumes no
   bits and cannot make a nonempty body look empty. -/
theorem consumed (c : Context) (facts after : A) (rs : List Row) (p q : Nat)
    (prior value : Value)
    (ok : (Funding.reference (run c facts rs p prior)).2 = .ok (q,value,after)) :
    after = facts ∧ p + value.flatten.length = q + prior.flatten.length ∧
      prior.flatten ++ c.wire.drop p = value.flatten ++ c.wire.drop q := by
  induction rs generalizing p prior with
  | nil =>
    obtain ⟨rfl,rfl,rfl⟩ := (by simpa [TypedBody.run,Funding.reference] using ok :
      p = q ∧ prior = value ∧ facts = after)
    exact ⟨rfl,rfl,rfl⟩
  | cons r rs ih =>
    cases ready : safe c p r with
    | false => simp [TypedBody.run,ready,Funding.reference] at ok
    | true =>
      cases good : passes c p prior r.test with
      | false => simp [TypedBody.run,ready,good,Funding.reference] at ok
      | true =>
        simp only [TypedBody.run,if_pos ready,Funding.reference,if_pos good] at ok
        obtain ⟨same,len,content⟩ := ih _ _ ok
        refine ⟨same,?_⟩
        cases h : r.test with
        | cardinality | endRequired =>
          simp only [h,width,push,Nat.add_zero] at len content
          exact ⟨len,content⟩
        | field w domain =>
          have size : w ≤ (c.wire.drop p).length := by
            simp [safe,h] at ready
            rw [List.length_drop]
            omega
          simp only [h,width,push,List.flatten_append,List.flatten_cons,List.flatten_nil,
            List.append_nil,bits,List.length_append,List.length_take,Nat.min_eq_left size] at len
          simp only [h,width,push,List.flatten_append,List.flatten_cons,List.flatten_nil,
            List.append_nil,bits,List.append_assoc] at content
          rw [← List.drop_drop, List.take_append_drop] at content
          exact ⟨by omega,content⟩

def Cause (r : Descriptor A) (wire : Bits) (i : Nat) (a : A) (xs : List (Item Value))
    (x : Item Value) (h : Header) (rule reason : Nat) : Prop :=
  Bypass r.policy x.start h xs x.field rule reason ∨
    ∃ (f : Nat) (e : LocalEvent) (d : Error), x.field = some f ∧ classify r.policy x.start h xs = .select f ∧
      e.reason = reason ∧ Authorized r.policy i f h e d rule ∧
      First (context r wire i f h) (r.table f) h.body [] e d
        (Funding.reference ((receiver r wire).body i f h a)).1

def Source (r : Descriptor A) (wire : Bits) (i : Nat) (a : A) (xs : List (Item Value))
    (x : Item Value) : Prop :=
  ∃ (q : Nat) (h : Header),
    (Funding.reference (r.frame (wire.take q) i x.start q a)).2 = .ok h ∧
    x.key = h.key ∧ x.stop = h.stop ∧ x.start ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ q ∧
    match x.action with
    | .skip rule reason => x.start < h.stop ∧ Cause r wire i a xs x h rule reason
    | .keep v => ∃ f, x.field = some f ∧ classify r.policy x.start h xs = .select f ∧
        v.flatten = (wire.take h.stop).drop h.body ∧
        x.start + (h.body - x.start) + v.flatten.length = x.stop

theorem explain (r : Descriptor A) (wire : Bits) (i p q : Nat) (o : Store Value A)
    (entry : Receipt Value A) (tr : Transition (receiver r wire) i p q o entry) :
    entry.facts = o.facts ∧ Source r wire i o.facts o.committed entry.item := by
  obtain ⟨_,h,frame,⟨lo,mid,hi⟩,eff⟩ := tr
  generalize chosen : classify (receiver r wire).policy p h o.committed = route at eff
  cases eff with
  | bypass pos =>
    exact ⟨rfl,q,h,frame,rfl,rfl,lo,mid,hi,pos,Or.inl (bypass _ _ _ _ _ _ _ chosen)⟩
  | @recover f e d rule bad allow pos =>
    refine ⟨rfl,q,h,frame,rfl,rfl,lo,mid,hi,pos,Or.inr
      ⟨f,e,d,rfl,chosen,rfl,syntax_only _ _ _ _ _ _ _ allow,?_⟩⟩
    apply (first_iff _ o.facts _ _ _ _ _ _).mp
    change Funding.reference ((receiver r wire).body i f h o.facts) = _
    rw [← bad]
  | @accept f v b ok =>
    obtain ⟨same,len,content⟩ := consumed (context r wire i f h) o.facts b
      (r.table f) h.body h.stop [] v ok
    have last : ((context r wire i f h).wire.drop h.stop) = [] := by
      apply List.drop_eq_nil_of_le
      change (wire.take h.stop).length ≤ h.stop
      rw [List.length_take]
      exact Nat.min_le_left _ _
    rw [last,List.append_nil] at content
    change h.body + v.flatten.length = h.stop + 0 at len
    refine ⟨same,q,h,frame,rfl,rfl,lo,mid,hi,f,rfl,chosen,content.symm,?_⟩
    change p + (h.body-p) + v.flatten.length = h.stop
    omega

theorem entry_at (r : Descriptor A) (wire : Bits) (i p z : Nat) (o t : Store Value A)
    (ws : List Nat) (items : List (Item Value)) (xs : List Dynamic.Event)
    (hist : History (receiver r wire) i p o ws z t items xs)
    (n : Nat) (x : Item Value) (atIndex : items[n]? = some x) :
    Source r wire (i+n) o.facts (o.committed ++ items.take n) x := by
  induction hist generalizing n with
  | done => simp at atIndex
  | @step i p cap o w ws z t items events receipt tr _ _ ih =>
    obtain ⟨same,src⟩ := explain _ _ _ _ _ _ _ tr
    cases n with
    | zero =>
      have eq : receipt.item = x := Option.some.inj atIndex
      simpa only [eq,List.take_zero,List.append_nil,Nat.add_zero] using src
    | succ n =>
      have rest := ih n atIndex
      rw [show i+(n+1) = i+1+n by omega]
      simp only [same,List.append_assoc,List.singleton_append] at rest
      exact rest

def Justified (r : Descriptor A) (wire : Bits) (a : A) (items : List (Item Value)) : Prop :=
  (∀ n x, items[n]? = some x → Source r wire n a (items.take n) x) ∧
  ∀ f, (Projection.project f 0 items).map Prod.snd = first (r.policy.limit f) f items ∧
    (Projection.project f 0 items).length ≤ r.policy.limit f

theorem ledger (r : Descriptor A) (wire : Bits) (p z : Nat) (o t : Store Value A)
    (ws : List Nat) (items : List (Item Value)) (xs : List Dynamic.Event)
    (hist : History (receiver r wire) 0 p o ws z t items xs)
    (fresh : o.committed = []) :
    Justified r wire o.facts t.committed := by
  refine ⟨?_,first_projection _ _ _ _ _ _ _ _ _ hist fresh⟩
  obtain ⟨_,same,_⟩ := physical _ _ _ _ _ _ _ _ _ hist
  rw [same,fresh,List.nil_append]
  intro n x hit
  simpa only [Nat.zero_add,fresh,List.nil_append] using entry_at _ _ _ _ _ _ _ _ _ _ hist n x hit

theorem counted_run (lim : Vector) (r : Descriptor A) (wire : Bits) (suffix a n : Nat)
    (s t : MappedRun.Cursor Value A) (xs : List Dynamic.Event) (fresh : s.staged.committed = [])
    (ok : Dynamic.counted lim suffix a (runOne lim (receiver r wire)) n 0 s = .ok t xs) :
    Justified r wire s.staged.facts t.staged.committed := by
  obtain ⟨_,_,_,_,_,_,_,hist⟩ := counted _ _ _ _ _ _ _ _ fresh ok
  exact ledger _ _ _ _ _ _ _ _ _ hist fresh

theorem mapped_run (lim : Vector) (r : Descriptor A) (wire : Bits)
    (d : Mapped.Constraints) (row : Mapped.Row) (suffix a code : Nat)
    (s t : MappedRun.Cursor Value A) (xs : List Dynamic.Event) (fresh : s.staged.committed = [])
    (ok : MappedRun.decode lim (receiver r wire) d row suffix a code s = .ok t xs) :
    Justified r wire s.staged.facts t.staged.committed ∧
      Counted.within d.projected (kept t.staged.committed).length = true := by
  obtain ⟨u,ys,zs,body,final,_⟩ := (bind_ok_iff _ _ _ _).mp ok
  obtain ⟨_,valid,rfl,_⟩ := (MappedRun.size_ok _ _ _ _ _ _).mp final
  exact ⟨counted_run lim r wire suffix a row.physical s u ys fresh body,valid⟩

theorem end_run (lim : Vector) (r : Descriptor A) (wire : Bits) (plan : EndLoop.Plan) (k : Nat)
    (s t : EndLoop.Cursor Value A) (xs : List Dynamic.Event) (fit : s.pos ≤ s.cap)
    (fresh : s.staged.data.committed = [])
    (ok : EndLoop.runEnd lim plan (receiver r wire) k 0 s = .ok t xs) :
    Justified r wire s.staged.data.facts t.staged.data.committed := by
  obtain ⟨u,ws,items,front,tail,_,_,_,_,_,_,fitU,_,hist,stop,_⟩ :=
    EndLoop.history _ _ _ _ _ _ _ _ fit ok
  have data := (Exhaustion.stop_bound _ _ _ _ fitU stop).2.2
  rw [data]
  exact ledger _ _ _ _ _ _ _ _ _ hist fresh

theorem skip_source (r : Descriptor A) (wire : Bits) (a : A) (items : List (Item Value))
    (valid : Justified r wire a items) (n rule reason : Nat) (x : Item Value)
    (atIndex : items[n]? = some x) (omitted : x.action = .skip rule reason) :
    ∃ (q : Nat) (h : Header),
      (Funding.reference (r.frame (wire.take q) n x.start q a)).2 = .ok h ∧
      x.key = h.key ∧ x.stop = h.stop ∧ x.start ≤ h.body ∧ h.body ≤ h.stop ∧ h.stop ≤ q ∧
      x.start < h.stop ∧ Cause r wire n a (items.take n) x h rule reason := by
  have src := valid.1 n x atIndex
  unfold Source at src
  rw [omitted] at src
  exact src

theorem effective (r : Descriptor A) (wire : Bits) (a : A) (items : List (Item Value))
    (valid : Justified r wire a items) (n f : Nat) (v : Value)
    (member : (n,v) ∈ Projection.project f 0 items) :
    ∃ (x : Item Value) (q : Nat) (h : Header), items[n]? = some x ∧
      (Funding.reference (r.frame (wire.take q) n x.start q a)).2 = .ok h ∧
      x.key = h.key ∧ x.field = some f ∧ x.action = .keep v ∧
      classify r.policy x.start h (items.take n) = .select f ∧
      rank f (items.take n) ≤ r.policy.limit f ∧
      v.flatten = (wire.take h.stop).drop h.body ∧
      x.start + (h.body - x.start) + v.flatten.length = x.stop := by
  obtain ⟨j,x,hit,eq,slot,action⟩ := (Projection.original_index _ _ _ _ _).mp member
  rw [Nat.zero_add] at eq
  subst j
  obtain ⟨q,h,frame,key,_,_,_,_,result⟩ := valid.1 n x hit
  rw [action] at result
  obtain ⟨g,field,chosen,content,size⟩ := result
  obtain rfl := Option.some.inj (field.symm.trans slot)
  exact ⟨x,q,h,hit,frame,key,slot,action,chosen,selected_rank _ _ _ _ _ chosen,content,size⟩

end ItemSources
