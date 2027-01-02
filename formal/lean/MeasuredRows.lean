import ItemWrites
import Partitions
import Feasibility

namespace MeasuredRows
open ItemWrites

/- JS-P3 / EX-P2 / NI-P20. Generate every bit assignment for each
   declared slot shape before applying acceptance or size premises.
   The shared case selects the entire layout, not independent per-item
   selectors. Each list predecessor consumes one physical ordinal.
   These are finite semantic sets, not a runtime enumeration strategy. -/
abbrev Raw := List (Nat × ItemSources.Value)

def words : Nat → List Bits
  | 0 => [[]]
  | n+1 => [false,true].flatMap fun bit => (words n).map (bit :: ·)

theorem word_iff (n : Nat) (x : Bits) : x ∈ words n ↔ x.length = n := by
  induction n generalizing x with
  | zero => simp [words]
  | succ n ih =>
    cases x with
    | nil => simp [words]
    | cons b bs => cases b <;> simp [words,ih]

def values : List Nat → List ItemSources.Value
  | [] => [[]]
  | n :: ns => (words n).flatMap fun x => (values ns).map (x :: ·)

theorem value_iff (sizes : List Nat) (v : ItemSources.Value) :
    v ∈ values sizes ↔ v.map List.length = sizes := by
  induction sizes generalizing v with
  | nil => simp [values]
  | cons n ns ih =>
    cases v with
    | nil => simp [values]
    | cons x xs => simp [values,List.mem_flatMap,word_iff,ih]

structure Case where
  shapes : List (Nat × List Nat)
  fmt : ItemWrites.Format
  policy : Projection.Sender
  layout : Raw → Projection.Order
  count : Count
  unique : (count.rows.map Mapped.outgoingKey).Nodup

def entries (c : Case) : Raw :=
  c.shapes.flatMap fun pair => (values pair.2).map (fun v => (pair.1,v))

theorem entry_iff (c : Case) (x : Nat × ItemSources.Value) :
    x ∈ entries c ↔ (x.1,x.2.map List.length) ∈ c.shapes := by
  constructor
  · intro mem
    obtain ⟨⟨f,ns⟩,member,found⟩ := List.mem_flatMap.mp mem
    obtain ⟨v,allowed,rfl⟩ := List.mem_map.mp found
    have eq := (value_iff _ _).mp allowed
    change (f,v.map List.length) ∈ c.shapes
    rw [eq]
    exact member
  · intro mem
    exact List.mem_flatMap.mpr ⟨_,mem,List.mem_map.mpr
      ⟨x.2,(value_iff _ _).mpr rfl,rfl⟩⟩

def lists (c : Case) : Nat → List Raw
  | 0 => [[]]
  | n+1 => (entries c).flatMap fun x => (lists c n).map (x :: ·)

def Shape (c : Case) (xs : Raw) : Prop :=
  ∀ x ∈ xs, (x.1,x.2.map List.length) ∈ c.shapes

theorem lists_iff (c : Case) (n : Nat) (xs : Raw) :
    xs ∈ lists c n ↔ xs.length = n ∧ Shape c xs := by
  induction n generalizing xs with
  | zero => cases xs <;> simp [lists,Shape]
  | succ n ih =>
    cases xs with
    | nil => simp [lists]
    | cons x xs =>
      change _ ↔ _ ∧ ∀ z ∈ x :: xs, (z.1,z.2.map List.length) ∈ c.shapes
      rw [List.forall_mem_cons]
      simp only [lists,List.mem_flatMap,List.mem_map,List.cons.injEq,List.length_cons,
        Nat.succ.injEq,entry_iff,ih]
      constructor
      · rintro ⟨a,ha,l,⟨len,shape⟩,rfl,rfl⟩
        exact ⟨len,ha,shape⟩
      · rintro ⟨len,h,shape⟩
        exact ⟨x,h,xs,⟨len,shape⟩,rfl,rfl⟩

def requests (c : Case) := c.count.rows.flatMap fun row => lists c row.physical

def estimate (c : Case) (xs : Raw) : Option Nat :=
  (Projection.prepare c.policy xs (c.layout xs)).bind fun reqs =>
    (Mapped.send c.count.constraints c.count.rows c.count.logical reqs c.count.claim).bind
      fun _ => if reqs.all (valid c.fmt) then some (reqs.map (width c.fmt)).sum else none

def blank (n : Nat) : Octets.Bytes := List.replicate (BitSlice.count n) 0#8

def Writes (c : Case) (xs : Raw) (n : Nat) : Prop :=
  ∃ reqs tag bytes,
    write c.fmt c.count c.policy xs (c.layout xs) (blank n) 0 n = some (reqs,tag,bytes,n)

theorem estimate_iff (c : Case) (xs : Raw) (n : Nat) :
    estimate c xs = some n ↔ Writes c xs n := by
  constructor
  · intro ok
    unfold estimate at ok
    obtain ⟨reqs,order,rest⟩ := Option.bind_eq_some_iff.mp ok
    obtain ⟨tag,encoded,eq⟩ := Option.bind_eq_some_iff.mp rest
    split at eq
    · rename_i good
      have len := (total c.fmt reqs good).trans (Option.some.inj eq)
      let bits := stage c.fmt reqs
      have cap : 0 + bits.length ≤ n := by rw [Nat.zero_add]; exact Nat.le_of_eq len
      have fit : 0 + bits.length ≤ (blank n).length * 8 := by
        rw [Nat.zero_add,show bits.length = n from len,blank,List.length_replicate]
        have h := (BitSlice.storage n).1
        omega
      obtain ⟨out,emit⟩ := Emission.exists_write n
        (.payload bits.length (BitSlice.pack bits)) (blank n) 0 (BitSlice.pack_valid bits) cap fit
      have wrote : store (blank n) 0 n bits = some (out,n) := by
        have pos : 0 + bits.length = n := (Nat.zero_add _).trans len
        have hit := (Emission.faithful _ _ _ _ _ _).mpr emit
        change store (blank n) 0 n bits = some (out,0+bits.length) at hit
        rw [pos] at hit
        exact hit
      obtain ⟨frame,cut⟩ := (recorded _ _ _ _ _ _).mp wrote
      exact ⟨reqs,tag,out,(write_iff _ _ _ _ _ _ _ _ _ _ _ _).mpr
        ⟨⟨order,encoded⟩,good,frame,cut⟩⟩
    · contradiction
  · rintro ⟨reqs,tag,out,wrote⟩
    obtain ⟨⟨order,encoded⟩,good,frame,_⟩ := (write_iff _ _ _ _ _ _ _ _ _ _ _ _).mp wrote
    have eq := frame.1
    rw [Nat.zero_add,total c.fmt reqs good] at eq
    simp only [estimate,order,Option.bind_some,encoded,if_pos good,eq]

theorem generated (c : Case) (xs : Raw) (n : Nat) (shape : Shape c xs)
    (ok : Writes c xs n) : xs ∈ requests c := by
  obtain ⟨reqs,tag,out,wrote⟩ := ok
  obtain ⟨_,count,_,_,⟨row,mem,_,target,_⟩,_⟩ :=
    sent _ _ _ _ _ _ _ _ _ _ _ _ c.unique wrote
  exact List.mem_flatMap.mpr ⟨row,mem,(lists_iff _ _ _).mpr
    ⟨count.symm.trans target.symm,shape⟩⟩

def lengths (c : Case) := (requests c).filterMap (estimate c)

theorem exact_lengths (c : Case) (n : Nat) :
    n ∈ lengths c ↔ ∃ xs, Shape c xs ∧ Writes c xs n := by
  constructor
  · intro found
    obtain ⟨xs,mem,est⟩ := List.mem_filterMap.mp found
    obtain ⟨_,_,generatedXs⟩ := List.mem_flatMap.mp mem
    exact ⟨xs,((lists_iff _ _ _).mp generatedXs).2,(estimate_iff _ _ _).mp est⟩
  · rintro ⟨xs,shape,ok⟩
    exact List.mem_filterMap.mpr ⟨xs,generated _ _ _ shape ok,(estimate_iff _ _ _).mpr ok⟩

/- Every inferred length has legal predecessors. Each individual
   payload can be read back at its own physical offset. The count is
   finite, so zero-bit elements are allowed. -/
theorem partition (c : Case) (xs : Raw) (n : Nat) (ok : Writes c xs n) :
    ∃ (reqs : List Request) (tag : Nat) (bytes : Octets.Bytes),
      write c.fmt c.count c.policy xs (c.layout xs) (blank n) 0 n = some (reqs,tag,bytes,n) ∧
      let pieces := reqs.map (part c.fmt)
      Counted.walk n 0 0 0 xs.length (pieces.map List.length) = some n ∧
      (∀ i, i < n ↔ ∃ f, f ∈ Partitions.fields 0 pieces ∧ PlacementProof.owns f i ∧
        ∀ g, g ∈ Partitions.fields 0 pieces → PlacementProof.owns g i → g = f) ∧
      ∀ pre x post, reqs = pre ++ x :: post →
        BitSlice.slice bytes ((stage c.fmt pre).length + (header c.fmt x).length)
          x.value.flatten.length = x.value.flatten := by
  obtain ⟨reqs,tag,bytes,wrote⟩ := ok
  obtain ⟨⟨order,_⟩,_,frame,cut⟩ := (write_iff _ _ _ _ _ _ _ _ _ _ _ _).mp wrote
  have count := (Projection.prepared _ _ _ _ order).2.1
  have size : n = (reqs.map (part c.fmt)).flatten.length :=
    frame.1.trans (Nat.zero_add _)
  refine ⟨reqs,tag,bytes,wrote,?_,?_,?_⟩
  · apply (Counted.walk_exact _ _ _ _ _ _ _).mpr
    rw [List.length_map,List.length_map,count,Partitions.measured]
    exact ⟨rfl,fun _ _ => Nat.zero_le _,by omega,by omega⟩
  · intro i
    rw [size]
    exact Partitions.partition _ _
  · intro pre x post eq
    have wire := (recorded (blank n) bytes 0 n n (stage c.fmt reqs)).mpr ⟨frame,cut⟩
    rw [eq] at wire
    simpa only [Nat.zero_add] using (part_written _ _ _ _ _ _ _ _ _ wire).2.2

def holes : Case where
  shapes := [(0,[1]),(0,[3])]
  fmt := ⟨fun _ => none,fun _ => none,fun _ _ => true⟩
  policy := ⟨fun _ => some none,fun _ => 1⟩
  layout := fun _ => .canonical [0]
  count := ⟨⟨1,⟨1,1⟩,⟨1,1⟩,⟨1,1⟩⟩,[⟨0,1,1⟩],1,none⟩
  unique := by decide

theorem hole_control :
    1 ∈ lengths holes ∧ 3 ∈ lengths holes ∧ 2 ∉ lengths holes ∧
    Extents.maximum (lengths holes) = 3 ∧
    lengths {holes with count := {holes.count with logical := 0}} = [] := by decide

end MeasuredRows
