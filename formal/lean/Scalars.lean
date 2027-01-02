import Types
import ScalarOrder

namespace Scalars
open Types Primitive ScalarOrder Octets

/- A3-COMMON-002. Field-local conversion at an interpreted declaration.
   A signed width is represented by its payload length plus the sign bit.
   Enum rows use the admitted interned enum identity. -/
structure Member (identity : Nat) where
  pb : Int
  deriving DecidableEq

inductive Field : Type → Type 1 where
  | boolean (rule : Option (Option Bool)) : Field Bool
  | unsigned (capacity width : Nat) (rule : Option BoundRule) : Field Nat
  | signed (capacity payload : Nat) (sint : Bool) (rule : BoundRule) : Field Int
  | enumeration (t : EnumTable) (width : Nat) : Field (Member t.identity)

variable {α : Type}

def decl : Field α → Element
  | .boolean rule => .boolean rule
  | .unsigned c w rule => .unsigned c w rule
  | .signed c k s rule => .signed c (k+1) s rule
  | .enumeration t w => .enumeration t w

def width : Field α → Nat
  | .boolean _ => 1
  | .unsigned _ w _ => w
  | .signed _ k _ _ => k+1
  | .enumeration _ w => w

def bound (lo hi : Int) (rule : BoundRule) (x : Int) : Bool :=
  let endpoints := limits lo hi rule
  decide (endpoints.1 ≤ x ∧ x ≤ endpoints.2)

def unsignedOK (w : Nat) (rule : Option BoundRule) (x : Nat) :=
  decide (x < 2^w) && match rule with
    | none => true
    | some r => bound 0 (2^w - 1) r x

def signedOK (k : Nat) (rule : BoundRule) (x : Int) :=
  decide (-(↑(2^k : Nat) : Int) ≤ x ∧ x < (↑(2^k : Nat) : Int)) &&
    bound (-(2^k)) (2^k-1) rule x

def boolOK (rule : Option (Option Bool)) (x : Bool) :=
  match rule with
  | some (some b) => decide (x = b)
  | _ => true

def lookup {K : Type} [DecidableEq K] (key : Int × Nat → K) (k : K) :
    List (Int × Nat) → Option (Int × Nat)
  | [] => none
  | r :: rs => if key r = k then some r else lookup key k rs

theorem lookup_exact {K : Type} [DecidableEq K] (key : Int × Nat → K) (k : K)
    (rows : List (Int × Nat)) (nd : (rows.map key).Nodup) (row : Int × Nat) :
    lookup key k rows = some row ↔ row ∈ rows ∧ key row = k := by
  induction rows with
  | nil => simp [lookup]
  | cons a rest ih =>
    rw [List.map_cons,List.nodup_cons] at nd
    rw [lookup,List.mem_cons]
    by_cases hit : key a = k
    · rw [if_pos hit]
      constructor
      · intro h
        obtain rfl := Option.some.inj h
        exact ⟨Or.inl rfl,hit⟩
      · rintro ⟨rfl | mem,eq⟩
        · rfl
        · exact False.elim (nd.1 (List.mem_map.mpr ⟨row,mem,eq.trans hit.symm⟩))
    · rw [if_neg hit,ih nd.2]
      constructor
      · exact fun h => ⟨Or.inr h.1,h.2⟩
      · rintro ⟨rfl | mem,eq⟩
        · exact False.elim (hit eq)
        · exact ⟨mem,eq⟩

def code : (f : Field α) → α → Option Nat
  | .boolean r, b => if boolOK r b then some (if b then 1 else 0) else none
  | .unsigned _ w r, x => if unsignedOK w r x then some x else none
  | .signed _ k _ r, x => if signedOK k r x then some (asUInt k x) else none
  | .enumeration t _, x => (lookup Prod.fst x.pb t.rows).map Prod.snd

def value : (f : Field α) → Nat → Option α
  | .boolean r, n =>
    if n < 2 ∧ boolOK r (decide (n = 1)) then some (decide (n = 1)) else none
  | .unsigned _ w r, n => if unsignedOK w r n then some n else none
  | .signed _ k _ r, n =>
    if n < 2^(k+1) ∧ signedOK k r (asInt k n) then some (asInt k n) else none
  | .enumeration t _, n => (lookup Prod.snd n t.rows).map fun p => ⟨p.1⟩

theorem enum_spec (t : EnumTable) (w : Nat) (ok : legal (.enumeration t w) = true)
    (x : Member t.identity) (n : Nat) :
    (code (.enumeration t w) x = some n ↔ (x.pb,n) ∈ t.rows) ∧
    (value (.enumeration t w) n = some x ↔ (x.pb,n) ∈ t.rows) := by
  simp only [legal,codesFit,Bool.and_eq_true,decide_eq_true_eq] at ok
  have nd := ok.2.1.2.2
  rcases x with ⟨i⟩
  constructor
  · rw [code,Option.map_eq_some_iff]
    constructor
    · rintro ⟨⟨a,b⟩,found,rfl⟩
      obtain ⟨mem,eq⟩ := (lookup_exact _ _ _ nd.1 _).mp found
      change a = i at eq
      subst a
      exact mem
    · intro mem
      exact ⟨(i,n),(lookup_exact _ _ _ nd.1 _).mpr ⟨mem,rfl⟩,rfl⟩
  · rw [value,Option.map_eq_some_iff]
    constructor
    · rintro ⟨⟨a,b⟩,found,h⟩
      obtain ⟨mem,eq⟩ := (lookup_exact _ _ _ nd.2 _).mp found
      change b = n at eq
      have ai : a = i := congrArg Member.pb h
      subst b
      subst a
      exact mem
    · intro mem
      exact ⟨(i,n),(lookup_exact _ _ _ nd.2 _).mpr ⟨mem,rfl⟩,rfl⟩

theorem signed_spec (c k : Nat) (s : Bool) (r : BoundRule) (x : Int) (n : Nat) :
    code (.signed c k s r) x = some n ↔ value (.signed c k s r) n = some x := by
  rw [code,value]
  constructor
  · intro h
    split at h
    · rename_i ok
      obtain rfl := Option.some.inj h
      have fit : SignedRange k x := by
        unfold SignedRange
        exact of_decide_eq_true (Bool.and_eq_true_iff.mp ok).1
      obtain ⟨hn,hx⟩ := signed_encode _ _ fit
      rw [hx]
      exact if_pos ⟨hn,ok⟩
    · contradiction
  · intro h
    split at h
    · rename_i ok
      obtain rfl := Option.some.inj h
      rw [if_pos ok.2,(signed_decode _ _ ok.1).2]
    · contradiction

theorem bijection (f : Field α) (ok : legal (decl f) = true) (x : α) (n : Nat) :
    code f x = some n ↔ value f n = some x := by
  cases f with
  | boolean r =>
    by_cases h : n < 2
    · rcases (show n = 0 ∨ n = 1 by omega) with rfl | rfl <;> cases x <;> simp [code,value]
    · cases x <;> simp [code,value,h] <;> omega
  | unsigned c w r =>
    rw [code,value]
    constructor <;> intro h <;> split at h
    · rename_i yes
      obtain rfl := Option.some.inj h
      rw [if_pos yes]
    · contradiction
    · rename_i yes
      obtain rfl := Option.some.inj h
      rw [if_pos yes]
    · contradiction
  | signed c k s r => exact signed_spec c k s r x n
  | enumeration t w =>
    obtain ⟨l,r⟩ := enum_spec t w ok x n
    exact l.trans r.symm

theorem fit (f : Field α) (ok : legal (decl f) = true) (x : α) (n : Nat)
    (h : code f x = some n) : n < 2^width f := by
  cases f with
  | boolean r =>
    rw [code] at h
    split at h
    · obtain rfl := Option.some.inj h
      cases x <;> simp [width]
    · contradiction
  | unsigned c w r =>
    rw [code] at h
    split at h
    · rename_i yes
      obtain rfl := Option.some.inj h
      exact of_decide_eq_true (Bool.and_eq_true_iff.mp yes).1
    · contradiction
  | signed c k s r =>
    have hv := (signed_spec _ _ _ _ _ _).mp h
    rw [value] at hv
    split at hv
    · rename_i yes
      exact yes.1
    · contradiction
  | enumeration t w =>
    have mem := (enum_spec t w ok x n).1.mp h
    simp only [decl,legal,codesFit,Bool.and_eq_true] at ok
    have entry := List.all_eq_true.mp ok.2.2 _ mem
    exact (of_decide_eq_true entry).2.2

def send (o : Order) (f : Field α) (bs : Bytes) (p cap : Nat) (x : α) :=
  (code f x).bind (putWord o bs p (width f) cap)

def read (o : Order) (f : Field α) (bs : Bytes) (p cap : Nat) : Option (α × Nat) := do
  let (n,q) ← getWord o bs p (width f) cap
  let x ← value f n
  return (x,q)

theorem send_spec (o : Order) (f : Field α) (bs out : Bytes) (p cap : Nat)
    (x : α) (q : Nat) :
    send o f bs p cap x = some (out,q) ↔
      ∃ n, code f x = some n ∧ allowed o (width f) = true ∧ n < 2^width f ∧
        p+width f ≤ cap ∧ p+width f ≤ bs.length*8 ∧ q = p+width f ∧
        BitSlice.stream out = (BitSlice.stream bs).take p ++
          (digits o (width f) n ++ (BitSlice.stream bs).drop q) := by
  simp only [send,Option.bind_eq_some_iff,put_spec]

theorem read_spec (o : Order) (f : Field α) (bs : Bytes) (p cap : Nat)
    (x : α) (q : Nat) :
    read o f bs p cap = some (x,q) ↔
      ∃ n, getWord o bs p (width f) cap = some (n,q) ∧ value f n = some x := by
  cases h : getWord o bs p (width f) cap with
  | none => simp [read,h]
  | some a =>
    obtain ⟨n,r⟩ := a
    constructor
    · intro ok
      cases e : value f n with
      | none => simp [read,h,e] at ok
      | some y =>
        have eq : y = x ∧ r = q := by simpa [read,h,e] using ok
        obtain ⟨rfl,rfl⟩ := eq
        exact ⟨n,rfl,e⟩
    · rintro ⟨m,eq,v⟩
      obtain ⟨rfl,rfl⟩ := Prod.mk.inj (Option.some.inj eq)
      simp [read,h,v]

theorem roundtrip {o : Order} {f : Field α} {bs out : Bytes} {p cap q : Nat} {x : α}
    (ok : legal (decl f) = true) (h : send o f bs p cap x = some (out,q)) :
    read o f out p cap = some (x,q) := by
  obtain ⟨n,hc,hp⟩ := Option.bind_eq_some_iff.mp h
  exact (read_spec _ _ _ _ _ _ _).mpr ⟨n,ScalarOrder.get_put hp,(bijection _ ok _ _).mp hc⟩

theorem replay {o : Order} {f : Field α} {bs : Bytes} {p cap q : Nat} {x : α}
    (ok : legal (decl f) = true) (h : read o f bs p cap = some (x,q)) :
    send o f bs p cap x = some (bs,q) := by
  obtain ⟨n,hg,hv⟩ := (read_spec _ _ _ _ _ _ _).mp h
  exact Option.bind_eq_some_iff.mpr ⟨n,(bijection _ ok _ _).mpr hv,ScalarOrder.put_get hg⟩

def isScalar : Element → Bool
  | .boolean _ | .unsigned _ _ _ | .signed _ _ _ _ | .enumeration _ _ => true
  | _ => false

theorem coverage {opts : FieldOptions} {e : Element}
    (h : interpret opts = some e) (kind : isScalar e = true) :
    ∃ (β : Type) (f : Field β), decl f = e ∧
      ∀ x n, (code f x = some n ↔ value f n = some x) ∧
        (code f x = some n → n < 2^width f) := by
  have ok := ((interpretation_exact _ _).mp h).1
  have cover : ∃ (β : Type) (f : Field β), decl f = e := by
    cases e with
    | boolean b => exact ⟨Bool,.boolean b,rfl⟩
    | unsigned c w b => exact ⟨Nat,.unsigned c w b,rfl⟩
    | signed c w s b =>
      cases w with
      | zero => simp [legal,widthOK] at ok
      | succ k => exact ⟨Int,.signed c k s b,rfl⟩
    | enumeration t w => exact ⟨Member t.identity,.enumeration t w,rfl⟩
    | _ => contradiction
  obtain ⟨β,f,rfl⟩ := cover
  exact ⟨β,f,rfl,fun x n => ⟨bijection f ok x n,fit f ok x n⟩⟩

theorem admitted (o : Order) (f : Field α) (ok : legal (decl f) = true)
    (bs : Bytes) (p cap : Nat) (x : α) :
    (∃ out q, send o f bs p cap x = some (out,q)) ↔
      allowed o (width f) = true ∧ p+width f ≤ cap ∧ p+width f ≤ bs.length*8 ∧
        ∃ n, value f n = some x := by
  constructor
  · rintro ⟨out,q,h⟩
    obtain ⟨n,hc,a,_,hp,hb,_⟩ := (send_spec _ _ _ _ _ _ _ _).mp h
    exact ⟨a,hp,hb,n,(bijection _ ok _ _).mp hc⟩
  · rintro ⟨a,hp,hb,n,hv⟩
    have hc := (bijection _ ok _ _).mpr hv
    have hn := fit _ ok _ _ hc
    refine ⟨BitSlice.copy bs p (digits o (width f) n),p+width f,?_⟩
    unfold send
    rw [hc,Option.bind_some,putWord,if_pos (show allowed o (width f) = true ∧
      n < 2^width f ∧ p ≤ cap ∧ width f ≤ cap-p ∧ p ≤ bs.length*8 ∧ width f ≤ bs.length*8-p
      from ⟨a,hn,by omega,by omega,by omega,by omega⟩)]

theorem controls :
    let o : Order := ⟨false,false⟩
    let t : EnumTable := ⟨13,true,[(0,0),(1,5)]⟩
    read o (.boolean (some (some false))) [128#8] 0 8 = none ∧
    read o (.enumeration t 3) [160#8] 0 8 = some (⟨1⟩,3) ∧
    read o (.enumeration t 3) [32#8] 0 8 = none ∧
    send o (.enumeration t 3) [0#8] 0 8 ⟨2⟩ = none ∧
    send o (.signed 32 3 false (.range (some (-8)) (some 7))) [0#8] 0 8 (-3) =
      some ([208#8],4) ∧
    send o (.unsigned 32 3 (some (.range none (some 6)))) [0#8] 0 8 7 = none := by decide

end Scalars
