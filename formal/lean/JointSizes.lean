import MeasuredRows

namespace JointSizes
open MeasuredRows ItemWrites

/- JS-P3/4, JR-P2, EX-P2, NI-P20/24/29. One live parent per
   selector valuation in the current instance. Child activation and
   schema depend on the same selector and actual parent fields.
   Factor predicates represent only independently admitted facts.
   Put the premise under test in the separate named table. -/
abbrev Row := Raw × Nat
abbrev Member := Nat × Row × Option Row

structure Use where
  bits : Nat
  live : Nat → Bool
  parent : Nat → Case
  active : Nat → Raw → Bool
  child : Nat → Raw → Case
  agree : Nat → Raw → Raw → Bool

def rows (c : Case) : List Row :=
  (requests c).filterMap fun xs => (estimate c xs).map (fun n => (xs,n))

def Legal (c : Case) (r : Row) := Shape c r.1 ∧ Writes c r.1 r.2

theorem rows_exact (c : Case) (r : Row) : r ∈ rows c ↔ Legal c r := by
  constructor
  · intro h
    obtain ⟨xs,mem,got⟩ := List.mem_filterMap.mp h
    obtain ⟨n,est,rfl⟩ := Option.map_eq_some_iff.mp got
    obtain ⟨_,_,src⟩ := List.mem_flatMap.mp mem
    exact ⟨((lists_iff _ _ _).mp src).2,(estimate_iff _ _ _).mp est⟩
  · rintro ⟨shape,wrote⟩
    exact List.mem_filterMap.mpr ⟨r.1,generated _ _ _ shape wrote,
      Option.map_eq_some_iff.mpr ⟨r.2,(estimate_iff _ _ _).mpr wrote,rfl⟩⟩

def extensions (u : Use) (k : Nat) (xs : Raw) : List (Option Row) :=
  if u.active k xs then
    ((rows (u.child k xs)).filter fun r => u.agree k xs r.1).map some
  else [none]

def Allowed (u : Use) (k : Nat) (xs : Raw) : Option Row → Prop
  | none => u.active k xs = false
  | some r => u.active k xs = true ∧ Legal (u.child k xs) r ∧ u.agree k xs r.1 = true

theorem child_exact (u : Use) (k : Nat) (xs : Raw) (y : Option Row) :
    y ∈ extensions u k xs ↔ Allowed u k xs y := by
  cases act : u.active k xs <;> cases y <;> simp [extensions,act,Allowed,rows_exact]

def join (u : Use) : List Member :=
  ((List.range (2^u.bits)).filter u.live).flatMap fun k =>
    (rows (u.parent k)).flatMap fun x =>
      (extensions u k x.1).map (fun y => (k,x,y))

def Real (u : Use) (a : Member) : Prop :=
  a.1 < 2^u.bits ∧ u.live a.1 = true ∧ Legal (u.parent a.1) a.2.1 ∧
    Allowed u a.1 a.2.1.1 a.2.2

theorem join_iff (u : Use) (a : Member) : a ∈ join u ↔ Real u a := by
  constructor
  · intro h
    obtain ⟨k,mem,xs⟩ := List.mem_flatMap.mp h
    obtain ⟨m,live⟩ := List.mem_filter.mp mem
    obtain ⟨x,recorded,children⟩ := List.mem_flatMap.mp xs
    obtain ⟨y,child,rfl⟩ := List.mem_map.mp children
    exact ⟨List.mem_range.mp m,live,(rows_exact _ _).mp recorded,(child_exact _ _ _ _).mp child⟩
  · rintro ⟨m,live,recorded,child⟩
    exact List.mem_flatMap.mpr ⟨a.1,List.mem_filter.mpr ⟨List.mem_range.mpr m,live⟩,
      List.mem_flatMap.mpr ⟨a.2.1,(rows_exact _ _).mpr recorded,
        List.mem_map.mpr ⟨a.2.2,(child_exact _ _ _ _).mpr child,rfl⟩⟩⟩

def measure (a : Member) := a.2.1.2 + ((a.2.2.map Prod.snd).getD 0)
abbrev Checks := Nat → Member → Bool

def projection (u : Use) (test : Checks) (ids : List Nat) (target : Nat) :=
  (Feasibility.candidates (join u) test (Feasibility.without target ids)).map measure

def Permitted (u : Use) (test : Checks) (ids : List Nat) (target : Nat) (a : Member) :=
  Real u a ∧ ∀ j ∈ ids, j ≠ target → test j a = true

theorem project_iff (u : Use) (test : Checks) (ids : List Nat) (target n : Nat) :
    n ∈ projection u test ids target ↔
      ∃ a, Permitted u test ids target a ∧ measure a = n := by
  simp only [projection,List.mem_map,Feasibility.remove_iff,join_iff,Permitted]

theorem removed (u : Use) (lhs rhs : Checks) (ids : List Nat) (target n : Nat)
    (same : ∀ j ∈ ids, j ≠ target → ∀ a, lhs j a = rhs j a) :
    n ∈ projection u lhs ids target ↔ n ∈ projection u rhs ids target := by
  rw [project_iff,project_iff]
  constructor
  · rintro ⟨a,⟨real,ok⟩,len⟩
    exact ⟨a,⟨real,fun j mem diff => (same j mem diff a).symm.trans (ok j mem diff)⟩,len⟩
  · rintro ⟨a,⟨real,ok⟩,len⟩
    exact ⟨a,⟨real,fun j mem diff => (same j mem diff a).trans (ok j mem diff)⟩,len⟩

def At (c : Case) (r : Row) (bs out : Octets.Bytes) (start cap : Nat) :=
  ∃ reqs tag, write c.fmt c.count c.policy r.1 (c.layout r.1) bs start cap =
    some (reqs,tag,out,start+r.2)

theorem place (c : Case) (r : Row) (ok : Legal c r) (bs : Octets.Bytes)
    (start cap : Nat) (room : start + r.2 ≤ cap) (available : cap ≤ bs.length*8) :
    ∃ out, At c r bs out start cap ∧ out.length = bs.length := by
  obtain ⟨reqs,tag,_,wrote⟩ := ok.2
  obtain ⟨chosen,validity,frame,_⟩ := (write_iff _ _ _ _ _ _ _ _ _ _ _ _).mp wrote
  let bits := stage c.fmt reqs
  have eq : r.2 = bits.length := frame.1.trans (Nat.zero_add _)
  have fit : start + bits.length ≤ cap := by rw [← eq]; exact room
  obtain ⟨out,writeOk⟩ := Emission.exists_write cap
    (.payload bits.length (BitSlice.pack bits)) bs start (BitSlice.pack_valid bits)
    fit (Nat.le_trans fit available)
  have emit := (Emission.faithful _ _ _ _ _ _).mpr writeOk
  change store bs start cap bits = some (out,start+bits.length) at emit
  rw [← eq] at emit
  obtain ⟨span,cut⟩ := (recorded _ _ _ _ _ _).mp emit
  exact ⟨out,⟨reqs,tag,(write_iff _ _ _ _ _ _ _ _ _ _ _ _).mpr
    ⟨chosen,validity,span,cut⟩⟩,span.2.2.2.1⟩

def Physical (u : Use) (a : Member) : Prop :=
  ∃ mid out, At (u.parent a.1) a.2.1 (blank (measure a)) mid 0 (measure a) ∧
    match a.2.2 with
    | none => out = mid ∧ measure a = a.2.1.2
    | some child => At (u.child a.1 a.2.1.1) child mid out a.2.1.2 (measure a)

theorem combined (u : Use) (a : Member) (h : Real u a) : Physical u a := by
  have avail : measure a ≤ (blank (measure a)).length * 8 := by
    rw [blank,List.length_replicate]
    have eq := (BitSlice.storage (measure a)).1
    omega
  obtain ⟨mid,first,len⟩ := place _ _ h.2.2.1 _ 0 _ (by simp [measure]) avail
  rw [← len] at avail
  have child := h.2.2.2
  cases key : a.2.2 with
  | none =>
    exact ⟨mid,mid,first,by simp [key,measure]⟩
  | some r =>
    rw [key,Allowed] at child
    obtain ⟨out,second,_⟩ := place _ _ child.2.1 mid a.2.1.2 (measure a)
      (by simp [measure,key]) avail
    exact ⟨mid,out,first,by simp only [key]; exact second⟩

theorem maximum (u : Use) (test : Checks) (ids : List Nat) (target : Nat)
    (ne : projection u test ids target ≠ []) :
    ∃ a, Permitted u test ids target a ∧ Physical u a ∧
      measure a = Extents.maximum (projection u test ids target) ∧
      ∀ b, Permitted u test ids target b → measure b ≤ measure a := by
  obtain ⟨a,legal,len⟩ := (project_iff _ _ _ _ _).mp (Extents.attained _ ne)
  refine ⟨a,legal,combined _ _ legal.1,len,?_⟩
  intro b feasible
  rw [len]
  exact Extents.upper _ _ ((project_iff _ _ _ _ _).mpr ⟨b,feasible,rfl⟩)

theorem exclusion (u : Use) (test : Checks) (ids : List Nat) (target : Nat)
    (over : List Member) (wanted : Bool)
    (cover : ∀ a, Permitted u test ids target a → a ∈ over)
    (absent : ∀ a ∈ over, a.2.2.isSome ≠ wanted) :
    ∀ a, Permitted u test ids target a → u.active a.1 a.2.1.1 ≠ wanted := by
  intro a legal
  have h := legal.1.2.2.2
  have blocked := absent _ (cover a legal)
  cases mode : a.2.2 <;> rw [mode] at h blocked
  · rw [show u.active a.1 a.2.1.1 = false from h]
    exact blocked
  · rw [Allowed] at h
    rw [h.1]
    exact blocked

end JointSizes
