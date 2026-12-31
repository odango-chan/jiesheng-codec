import ValueBridge
import ItemWrites

namespace Outgoing
open Projection ItemSources ItemWrites Emission Octets

/- QC-P5, VB-P2 and SP-05. A measured group of actual fresh
   requests. The table determines a count code before the
   surrounding length can be asserted. Content after admission
   has one immutable plan per physical item. -/
def item (d : Format) (x : Request) :=
  Plan.payload (width d x) (BitSlice.pack (part d x))

def plans (d : Format) (xs : List Request) := xs.map (item d)

theorem measured_items (d : Format) (xs : List Request) (good : xs.all (valid d) = true) :
    (plans d xs).length = xs.length ∧ legal (items (plans d xs)) ∧
    (widths (items (plans d xs))).sum = (stage d xs).length := by
  rw [(count_width _).1,(count_width _).2,total d xs good]
  refine ⟨List.length_map,?_,?_⟩
  · intro a h
    obtain ⟨x,hx,rfl⟩ := List.mem_map.mp h
    change BitSlice.Valid (width d x) (BitSlice.pack (part d x))
    rw [← measure d x (List.all_eq_true.mp good x hx)]
    exact BitSlice.pack_valid _
  · simp [plans,item,widths,Function.comp_def]

theorem cut (d : Format) (x : Request) (good : valid d x = true)
    (bs out : Bytes) (p cap q : Nat) :
    Writes cap (item d x) bs p out q ↔
      store bs p cap (part d x) = some (out,q) := by
  rw [item,← measure d x good,store,faithful]

inductive WritesItems (d : Format) (cap : Nat) :
    List Request → Bytes → Nat → Bytes → Nat → Prop where
  | empty (bs : Bytes) (p : Nat) (a : p ≤ cap) (b : p ≤ bs.length*8) :
    WritesItems d cap [] bs p bs p
  | next (x : Request) (xs : List Request) (bs mid out : Bytes) (p i q : Nat)
    (first : Adjacent.Frame bs mid p (width d x) cap i)
    (bits : BitSlice.stream mid = (BitSlice.stream bs).take p ++
      (part d x ++ (BitSlice.stream bs).drop i))
    (last : WritesItems d cap xs mid i out q) : WritesItems d cap (x :: xs) bs p out q

theorem sequence (d : Format) (xs : List Request) (good : xs.all (valid d) = true)
    (bs out : Bytes) (p cap q : Nat) :
    Writes cap (items (plans d xs)) bs p out q ↔ WritesItems d cap xs bs p out q := by
  induction xs generalizing bs p with
  | nil =>
    change Writes cap .empty bs p out q ↔ _
    rw [Writes]
    constructor
    · rintro ⟨hc,hb,rfl,rfl⟩
      exact .empty _ _ hc hb
    · intro h
      cases h with
      | empty _ _ hc hb => exact ⟨hc,hb,rfl,rfl⟩
  | cons x xs ih =>
    rw [List.all_cons,Bool.and_eq_true] at good
    obtain ⟨hx,hs⟩ := good
    change Writes cap (.seq (item d x) (items (plans d xs))) bs p out q ↔ _
    rw [Writes]
    constructor
    · rintro ⟨mid,i,head,tail⟩
      rw [cut d x hx,recorded] at head
      have frame := head.1
      rw [measure d x hx] at frame
      exact .next _ _ _ _ _ _ _ _ frame head.2 ((ih hs _ _).mp tail)
    · intro h
      cases h with
      | next _ _ _ mid _ _ i _ frame bits last =>
        refine ⟨mid,i,?_,(ih hs _ _).mpr last⟩
        rw [cut d x hx,recorded,measure d x hx]
        exact ⟨frame,bits⟩

structure Site where
  outer : Envelope.Site
  count : ItemWrites.Count
  word : ItemWrites.Word
  policy : Sender
  order : Projection.Order
  format : Format

def bindCount (a : Site) (xs : List Request) (code : Nat) : ValueBridge.Site :=
  ⟨a.outer,a.word.order,a.word.width,.fixed xs.length code⟩

def send (a : Site) (raw : List (Nat × Value)) (bs : Bytes) (p cap : Nat)
    (lh : Option Nat) : Except ValueBridge.Fault (Bytes × Nat) :=
  match prepare a.policy raw a.order with
  | none => .error .shape
  | some xs =>
    match Mapped.send a.count.constraints a.count.rows a.count.logical xs a.count.claim with
    | none => .error .count
    | some code =>
      if xs.all (valid a.format) then
        ValueBridge.send (bindCount a xs code) bs p cap (plans a.format xs) a.count.claim lh
      else .error .value

theorem admitted (a : Site) (raw : List (Nat × Value)) (bs out : Bytes) (p cap q : Nat)
    (lh : Option Nat) :
    send a raw bs p cap lh = .ok (out,q) ↔
      ∃ xs code, prepare a.policy raw a.order = some xs ∧
        Mapped.send a.count.constraints a.count.rows a.count.logical xs a.count.claim = some code ∧
        xs.all (valid a.format) = true ∧
        ValueBridge.send (bindCount a xs code) bs p cap (plans a.format xs) a.count.claim lh =
          .ok (out,q) := by
  constructor
  · intro ok
    unfold send at ok
    split at ok
    · contradiction
    · rename_i xs chosen
      split at ok
      · contradiction
      · rename_i code mapped
        split at ok
        · rename_i good
          exact ⟨xs,code,chosen,mapped,good,ok⟩
        · contradiction
  · rintro ⟨xs,code,h,k,good,ok⟩
    simp only [send,h,k,if_pos good,ok]

theorem actual (a : Site) (raw : List (Nat × Value)) (bs out : Bytes) (p cap q : Nat)
    (lh : Option Nat) (unique : (a.count.rows.map Mapped.outgoingKey).Nodup)
    (unitPos : 0 < a.outer.scale) (ok : send a raw bs p cap lh = .ok (out,q)) :
    ∃ (xs : List Request) (row : Mapped.Row) (len : Nat) (first second : Bytes),
      xs.map Write.field = arrange raw a.order ∧ xs.length = raw.length ∧
      (∀ x ∈ xs, a.policy.primary x.field = some x.key ∧ valid a.format x = true) ∧
      (∀ f, output f xs = source raw f ∧ (output f xs).length ≤ a.policy.limit f) ∧
      row ∈ a.count.rows ∧ row.logical = a.count.logical ∧ row.physical = xs.length ∧
      Mapped.valid a.count.constraints row = true ∧
      Counted.within a.count.constraints.projected xs.length = true ∧
      (a.count.claim = none ∨ a.count.claim = some row.code) ∧
      (lh = none ∨ lh = some len) ∧ len ≤ a.outer.maximum ∧
      q+a.outer.reserve ≤ cap ∧
      a.outer.included+a.word.width+(stage a.format xs).length = len*a.outer.scale ∧
      q = p+a.outer.width+a.word.width+(xs.map (width a.format)).sum ∧
      Writes q (.word a.outer.order a.outer.width len) bs p first (p+a.outer.width) ∧
      Writes q (.word a.word.order a.word.width row.code) first (p+a.outer.width)
        second (p+a.outer.width+a.word.width) ∧
      WritesItems a.format q xs second (p+a.outer.width+a.word.width) out q := by
  obtain ⟨xs,code,prepared,mapped,good,sent⟩ := (admitted _ _ _ _ _ _ _ _).mp ok
  obtain ⟨⟨layout,count,primary,values⟩,row,entry,logical,physical,validity,size,ch,rfl⟩ :=
    (MappedRun.send _ _ _ _ _ _ _ _ _ unique).mp ⟨prepared,mapped⟩
  obtain ⟨n,ct,_,_,len,first,_,_,limit,reserve,eq,claim,front,back⟩ :=
    (ValueBridge.accepted (bindCount a xs row.code) _ _ _ _ _ _ _ _ unitPos).mp sent
  have nEq : n = row.code := ct.2
  subst n
  rw [ValueBridge.body,Writes] at back
  obtain ⟨second,i,head,tail⟩ := back
  have pos : i = p+a.outer.width+a.word.width := (measured head).2.1
  subst i
  have stop := (measured tail).2.1
  rw [(measured_items _ _ good).2.2] at stop
  change a.outer.included+(q-(p+a.outer.width)) = len*a.outer.scale at eq
  refine ⟨xs,row,len,first,second,layout,count,fun x h =>
    ⟨primary x h,List.all_eq_true.mp good x h⟩,values,entry,logical,physical,validity,
    size,ch,claim,limit,reserve,by omega,?_,front,head,(sequence _ _ good _ _ _ _ _).mp tail⟩
  rw [← total a.format xs good]
  exact stop

end Outgoing
