import Occurrences

namespace Projection
open Occurrences

/- §4.7.1. Number the complete physical ledger before filtering.
   Distinct gaps in the original order remain distinguishable. -/
variable {V : Type}

def keepAt (f : Nat) (entry : Nat × Item V) : Option (Nat × V) :=
  if entry.2.field = some f then
    match entry.2.action with
    | .keep v => some (entry.1,v)
    | .skip _ _ => none
  else none

def project (f i : Nat) (xs : List (Item V)) :=
  (indexed i xs).filterMap (keepAt f)

theorem values (f i : Nat) (xs : List (Item V)) :
    (project f i xs).map Prod.snd = kept (framed f xs) := by
  induction xs generalizing i with
  | nil => rfl
  | cons x xs ih =>
    unfold project framed at ih ⊢
    by_cases matchSlot : x.field = some f
    · cases h : x.action <;> simp [indexed,keepAt,matchSlot,h,kept,ih]
    · simp [indexed,keepAt,matchSlot,ih]

theorem indexed_iff (i j : Nat) (xs : List (Item V)) (x : Item V) :
    (j,x) ∈ indexed i xs ↔ ∃ n, xs[n]? = some x ∧ j = i+n := by
  constructor
  · induction xs generalizing i with
    | nil => simp [indexed]
    | cons y ys ih =>
      rw [indexed,List.mem_cons]
      rintro (h | h)
      · obtain ⟨rfl,rfl⟩ := Prod.mk.inj h
        exact ⟨0,rfl,rfl⟩
      · obtain ⟨n,k,e⟩ := ih (i+1) h
        exact ⟨n+1,by simpa using k,by omega⟩
  · rintro ⟨n,h,rfl⟩
    exact List.mem_of_getElem? (identity_at i n x xs h)

theorem original_index (f i j : Nat) (v : V) (xs : List (Item V)) :
    (j,v) ∈ project f i xs ↔
      ∃ n x, xs[n]? = some x ∧ j = i+n ∧ x.field = some f ∧ x.action = .keep v := by
  constructor
  · intro h
    obtain ⟨⟨k,x⟩,hm,hit⟩ := List.mem_filterMap.mp h
    obtain ⟨n,hn,hk⟩ := (indexed_iff i k xs x).mp hm
    by_cases link : x.field = some f
    · cases act : x.action with
      | skip => simp [keepAt,link,act] at hit
      | keep y =>
        simp [keepAt,link,act] at hit
        exact ⟨n,x,hn,hit.1.symm.trans hk,link,by rw [act,hit.2]⟩
    · simp [keepAt,link] at hit
  · rintro ⟨n,x,hn,hj,link,act⟩
    exact List.mem_filterMap.mpr ⟨(j,x),(indexed_iff _ _ _ _).mpr ⟨n,hn,hj⟩,
      by simp [keepAt,link,act]⟩

theorem gaps (f : Nat) (v : V) :
    let skipAt := fun p => (⟨some f,none,p,p+8,.skip 1 2⟩ : Item V)
    let takeAt := fun p => (⟨some f,none,p,p+8,.keep v⟩ : Item V)
    let a := [skipAt 0,takeAt 8]
    let b := [takeAt 0,skipAt 8]
    kept (framed f a) = [v] ∧ kept (framed f b) = [v] ∧
    project f 0 a = [(1,v)] ∧ project f 0 b = [(0,v)] := by
  simp [kept,framed,project,indexed,keepAt]

/- §4.7.1 send. The only value source is a fresh outgoing collection.
   For a given field, consume its values in order even if the supplied
   permutation interleaves other fields. A None primary is decode-only.
   Some none denotes a writable unkeyed slot. -/
structure Write (V : Type) where
  field : Nat
  key : Option Nat
  value : V
  deriving DecidableEq

structure Sender where
  primary : Nat → Option (Option Nat)
  limit : Nat → Nat

def source (raw : List (Nat × V)) (f : Nat) : List V :=
  (raw.filter fun x => x.1 == f).map Prod.snd

def output (f : Nat) : List (Write V) → List V
  | [] => []
  | x :: xs => if x.field = f then x.value :: output f xs else output f xs

def collect (policy : Sender) (slots : Nat → List V) :
    List Nat → Option (List (Write V) × (Nat → List V))
  | [] => some ([],slots)
  | f :: ids =>
    match policy.primary f, slots f with
    | some key, v :: vs =>
      (collect policy (fun g => if g = f then vs else slots g) ids).map fun result =>
        (⟨f,key,v⟩ :: result.1,result.2)
    | _, _ => none

theorem collected (policy : Sender) (slots : Nat → List V) (ids : List Nat)
    (xs : List (Write V)) (rest : Nat → List V)
    (ok : collect policy slots ids = some (xs,rest)) :
    xs.map Write.field = ids ∧ (∀ x ∈ xs, policy.primary x.field = some x.key) ∧
    ∀ f, output f xs ++ rest f = slots f := by
  induction ids generalizing xs slots with
  | nil =>
    obtain ⟨rfl,rfl⟩ := Prod.mk.inj (Option.some.inj ok)
    exact ⟨rfl,by simp,fun _ => rfl⟩
  | cons f ids ih =>
    rw [collect] at ok
    split at ok
    · rename_i key v vs selected available
      obtain ⟨⟨ys,tail⟩,call,eq⟩ := Option.map_eq_some_iff.mp ok
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj eq
      obtain ⟨order,writable,balance⟩ := ih _ _ call
      refine ⟨by simp [order],List.forall_mem_cons.mpr ⟨selected,writable⟩,?_⟩
      intro g
      have step := balance g
      by_cases same : g = f
      · subst g
        simp [output,available,step]
      · simpa [output,same,Ne.symm same] using step
    · contradiction

inductive Order where
  | supplied (ids : List Nat)
  | canonical (fields : List Nat)

def arrange (raw : List (Nat × V)) : Order → List Nat
  | .supplied ids => ids
  | .canonical fields => fields.flatMap fun f => List.replicate (source raw f).length f

def prepare (policy : Sender) (raw : List (Nat × V)) (order : Order) :
    Option (List (Write V)) :=
  match collect policy (source raw) (arrange raw order) with
  | none => none
  | some (xs,rest) =>
    if xs.length = raw.length ∧
        (raw.all fun x => (rest x.1).isEmpty &&
          decide ((source raw x.1).length ≤ policy.limit x.1)) = true
    then some xs else none

theorem prepared (policy : Sender) (raw : List (Nat × V)) (order : Order)
    (xs : List (Write V)) (ok : prepare policy raw order = some xs) :
    xs.map Write.field = arrange raw order ∧ xs.length = raw.length ∧
      (∀ x ∈ xs, policy.primary x.field = some x.key) ∧
      ∀ f, output f xs = source raw f ∧ (output f xs).length ≤ policy.limit f := by
  unfold prepare at ok
  split at ok
  · contradiction
  · rename_i ys rest call
    split at ok
    · rename_i checked
      obtain rfl := Option.some.inj ok
      obtain ⟨layout,writable,balance⟩ := collected _ _ _ _ _ call
      refine ⟨layout,checked.1,writable,?_⟩
      intro f
      have eq := balance f
      by_cases has : ∃ x ∈ raw, x.1 = f
      · obtain ⟨x,mem,rfl⟩ := has
        have valid := List.all_eq_true.mp checked.2 x mem
        have good : rest x.1 = [] ∧ (source raw x.1).length ≤ policy.limit x.1 := by
          simpa using valid
        rw [good.1,List.append_nil] at eq
        exact ⟨eq,by rw [eq]; exact good.2⟩
      · have no : source raw f = [] := by
          apply List.eq_nil_iff_forall_not_mem.mpr
          intro value mem
          obtain ⟨x,hx,_⟩ := List.mem_map.mp mem
          obtain ⟨hr,field⟩ := List.mem_filter.mp hx
          exact has ⟨x,hr,by simpa using field⟩
        rw [no] at eq
        simp at eq
        simp [no,eq.1]
    · contradiction

theorem rebuild (policy : Sender) (xs : List (Write V))
    (legal : ∀ x ∈ xs, policy.primary x.field = some x.key) :
    collect policy (fun f => output f xs) (xs.map Write.field) = some (xs,fun _ => []) := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    obtain ⟨head,tail⟩ := List.forall_mem_cons.mp legal
    have update : (fun g => if g = x.field then output x.field xs else output g (x :: xs)) =
        (fun g => output g xs) := by
      funext g
      by_cases h : g = x.field
      · simp [h]
      · simp [h,output,Ne.symm h]
    rw [List.map_cons,collect,head]
    have h : output x.field (x :: xs) = x.value :: output x.field xs := by simp [output]
    rw [h]
    change (collect policy
      (fun g => if g = x.field then output x.field xs else output g (x :: xs))
      (xs.map Write.field)).map (fun result => (x :: result.1,result.2)) = _
    rw [update,ih tail] <;> rfl

theorem prepare_iff (policy : Sender) (raw : List (Nat × V)) (order : Order)
    (xs : List (Write V)) :
    prepare policy raw order = some xs ↔
    xs.map Write.field = arrange raw order ∧ xs.length = raw.length ∧
      (∀ x ∈ xs, policy.primary x.field = some x.key) ∧
      ∀ f, output f xs = source raw f ∧ (output f xs).length ≤ policy.limit f := by
  constructor
  · exact prepared _ _ _ _
  · rintro ⟨layout,count,legal,values⟩
    have same : source raw = (fun f => output f xs) := funext fun f => (values f).1.symm
    have bounds : (raw.all fun x => decide ((output x.1 xs).length ≤ policy.limit x.1)) =
        true := List.all_eq_true.mpr fun x _ => decide_eq_true (values x.1).2
    rw [prepare,← layout,same,rebuild _ _ legal]
    exact if_pos ⟨count,bounds⟩

/- This explicit projection is available to a caller rebuilding an
   outgoing request. A Skip does not supply a value, and received keys
   cannot override the primary send key. -/
def writable : List (Item V) → List (Nat × V)
  | [] => []
  | x :: xs =>
    match x.field, x.action with
    | some f,.keep v => (f,v) :: writable xs
    | _,_ => writable xs

theorem no_replay (f : Nat) (xs : List (Item V)) :
    source (writable xs) f = kept (framed f xs) := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    unfold source framed at ih ⊢
    cases key : x.field with
    | none => simp [writable,key,ih]
    | some g =>
      by_cases same : g = f
      · subst g
        cases act : x.action <;> simp [writable,key,act,kept,ih]
      · cases act : x.action <;> simp [writable,key,act,same,ih]

theorem send_projection (policy : Sender) (items : List (Item V)) (order : Order)
    (xs : List (Write V)) (ok : prepare policy (writable items) order = some xs) (f : Nat) :
    output f xs = (project f 0 items).map Prod.snd ∧
      ∀ x ∈ xs, policy.primary x.field = some x.key := by
  obtain ⟨_,_,primary,each⟩ := prepared _ _ _ _ ok
  rw [values,(each f).1,no_replay]
  exact ⟨rfl,primary⟩

theorem send_controls :
    let p : Sender := ⟨fun f => if f = 3 then none else some (some (10+f)),fun _ => 2⟩
    let xs := [(1,7),(2,9),(1,8)]
    prepare p xs (.supplied [1,1,2]) =
      some [⟨1,some 11,7⟩,⟨1,some 11,8⟩,⟨2,some 12,9⟩] ∧
    prepare p xs (.canonical [2,1]) =
      some [⟨2,some 12,9⟩,⟨1,some 11,7⟩,⟨1,some 11,8⟩] ∧
    prepare p xs (.supplied [1,2]) = none ∧
    prepare p xs (.supplied [1,2,2]) = none ∧
    prepare p [(3,7)] (.supplied [3]) = none ∧
    prepare p [(1,7),(1,7),(1,7)] (.canonical [1]) = none := by decide

end Projection
