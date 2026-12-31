import Components

namespace Observers
open Components Inventory GroupRun Coverage GroupMask Members

/- An observer's footprint is relative to the saved transmitted word.
   No condition is imposed on the bits outside its intervals. -/
def uses (cs : List Column) (i : Nat) : Prop :=
  ∃ p w, Column.field p w ∈ cs ∧ p ≤ i ∧ i < p+w

theorem off_mask (a b : List Bool) (cs : List Column)
    (len : a.length = b.length)
    (same : ∀ i, uses cs i → a[i]? = b[i]?) :
    ∀ c ∈ cs, get a c = get b c := by
  intro c mem
  cases c with
  | context => rfl
  | field p w =>
    have eq : (a.drop p).take w = (b.drop p).take w := by
      apply List.ext_getElem?
      intro i
      by_cases h : i < w
      · simp only [List.getElem?_take,h,if_true,List.getElem?_drop]
        exact same (p+i) ⟨p,w,mem,by omega,by omega⟩
      · simp [List.getElem?_take,h]
    simp only [Components.get,Atomic.view,len,eq]

theorem any_origin (a b : List Bool) (cols : List Column)
    (len : a.length = b.length) (same : ∀ i, uses cols i → a[i]? = b[i]?) :
    key a cols = key b cols :=
  unchanged _ _ _ (off_mask _ _ _ len same)

variable {V : Type}

theorem typed_out (site : FieldRun.Site) (o : ScalarOrder.Order) (f : Scalars.Field V)
    (x : V) (bits : List Bool) (legal : Types.legal (Scalars.decl f) = true)
    (ok : conforms .output (scalar site o f (some x)) bits) :
    FieldRun.parse o f bits = some x := by
  have fmt : FieldRun.format o f x = some bits := ok.2
  obtain ⟨n,code,rfl⟩ := Option.map_eq_some_iff.mp fmt
  rw [FieldRun.parse,ScalarOrder.number_digits _ _ _ (Scalars.fit _ legal _ _ code)]
  exact (Scalars.bijection _ legal _ _).mp code

theorem typed_in (site : FieldRun.Site) (o : ScalarOrder.Order) (f : Scalars.Field V)
    (x : Option V) (bits : List Bool) (legal : Types.legal (Scalars.decl f) = true)
    (ok : conforms .input (scalar site o f x) bits) :
    ∃ v, FieldRun.parse o f bits = some v ∧ FieldRun.format o f v = some bits := by
  have test : (FieldRun.parse o f bits).isSome = true := ok.2
  obtain ⟨v,hit⟩ := Option.isSome_iff_exists.mp test
  have code := (Scalars.bijection f legal v (ScalarOrder.number o bits)).mpr hit
  have width : bits.length = Scalars.width f := ok.1
  refine ⟨v,hit,?_⟩
  rw [FieldRun.format,code,Option.map_some,← width,ScalarOrder.digits_number]

/- The spare example in language-design uses a real one-bit
   BOOLEAN with VALUE false. It cannot be filled by a hidden pad. -/
def spare (site : FieldRun.Site) (b : Bool) :=
  scalar site ⟨false,false⟩ (.boolean (some (some b))) (some b)

theorem one_bit (site : FieldRun.Site) (b : Bool) (d : Direction) (x : List Bool) :
    conforms d (spare site b) x ↔ x = [b] := by
  constructor
  · intro h
    have one : x.length = 1 := h.1
    obtain ⟨bit,rfl⟩ := List.length_eq_one_iff.mp one
    cases d <;> cases b <;> cases bit <;> first | rfl | cases h.2
  · rintro rfl
    cases d <;> cases b <;> exact ⟨rfl,rfl⟩

theorem constrained (lim : Budget.Vector) (m : Nat) (d : Direction)
    (pre post : Spec) (site : FieldRun.Site) (b : Bool) (s t : St) (xs : Parts)
    (ok : GroupRun.job lim m d (pre ++ spare site b :: post) s = .ok t [xs]) :
    Atomic.view xs.flatten (width pre) 1 = some [b] ∧
      get xs.flatten (.field (width pre) 1) = some (Primitive.be [b]) := by
  have good := (observed _ _ _ _ _ _ _ [] ok).2
  obtain ⟨a,x,c,rfl,size,valid,_⟩ := located _ _ _ _ _ good
  obtain rfl := (one_bit _ _ _ _).mp valid
  have eq : Atomic.view (a ++ [b] :: c).flatten (width pre) 1 = some [b] := by
    rw [List.flatten_append,List.flatten_cons,← List.append_assoc,← size]
    exact SharedWord.subword _ [b] _
  exact ⟨eq,by rw [Components.get,if_pos (by decide),eq]; rfl⟩

theorem mutations (a : FieldRun.Site) :
    part (.read [true]) (spare a false) 0 = none ∧
    part .write (scalar a ⟨false,false⟩ (.boolean (some (some false))) (some true)) 0 = none ∧
    part .write (spare a false) 0 = some [false] ∧
    part (.read [false]) (spare a false) 0 = some [false] := by
  exact ⟨rfl,rfl,rfl,rfl⟩

end Observers
