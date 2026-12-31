import NativeFields
import Delegate

namespace DelegateRules
open OptionGroups OptionTrees

/- A2-COMMON-001/003 and §4.11. An abstract interface contract
   includes the full finite resource vector and a required error map.
   Only a resolved singular endpoint with its own FRAME reaches this
   path. Interface guarantees remain trust assumptions. Load never
   invokes the implementation. -/
inductive Operation where
  | decode | measure | encode
  deriving DecidableEq

inductive Effect where
  | isolated | staged | irreversible
  deriving DecidableEq

structure Identity where
  profile : Nat
  version : Nat
  name : String
  deriving DecidableEq

structure Contract where
  id : Identity
  carrier : Types.Carrier
  operations : List Operation
  retention : Nat
  errorMap : List (Nat × Nat)
  limits : List (Budget.Dim × Nat)
  effect : Effect
  enforceable : Bool
  deriving DecidableEq

structure Use where
  id : Identity
  carrier : Types.Carrier
  required : List Operation
  retention : Nat
  errors : List Nat

def safe (u : Use) (c : Contract) :=
  decide (u.id.name ≠ "" ∧ c.id = u.id ∧ c.carrier = u.carrier ∧
    c.retention = u.retention ∧ c.effect ≠ .irreversible ∧ c.enforceable = true ∧
    (c.errorMap.map Prod.fst).Nodup ∧ (c.limits.map Prod.fst).Nodup) &&
  u.required.all (fun op => decide (op ∈ c.operations)) &&
  u.errors.all (fun code => decide (code ∈ c.errorMap.map Prod.fst)) &&
  Budget.order.all (fun d => decide (d ∈ c.limits.map Prod.fst))

def resolve (cs : List Contract) (u : Use) :=
  match cs.filter fun c => decide (c.id = u.id) with
  | [c] => if safe u c then some c else none
  | _ => none

theorem selected (cs : List Contract) (u : Use) (c : Contract) :
    resolve cs u = some c ↔
    cs.filter (fun x => decide (x.id = u.id)) = [c] ∧ safe u c = true := by
  unfold resolve
  cases cs.filter (fun x => decide (x.id = u.id)) with
  | nil => simp
  | cons a rest =>
    cases rest with
    | cons => simp
    | nil =>
      change (if safe u a then some a else none) = some c ↔ _
      by_cases eq : a = c
      · subst c; by_cases valid : safe u a = true <;> simp [valid]
      · split <;> simp [eq]

def required (cs : List Contract) : List Use → Option (List Contract)
  | [] => some []
  | u :: rest => (resolve cs u).bind fun c => (required cs rest).map (List.cons c)

theorem closure (cs : List Contract) (us : List Use) :
    (∃ bound, required cs us = some bound) ↔ ∀ u ∈ us, ∃ c, resolve cs u = some c := by
  induction us with
  | nil => exact ⟨by simp,fun _ => ⟨[],rfl⟩⟩
  | cons u us ih =>
    rw [List.forall_mem_cons]
    constructor
    · rintro ⟨xs,h⟩
      rw [required] at h
      obtain ⟨c,hc,h⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨rest,ht,_⟩ := (Codebooks.mapped _ _ _).mp h
      exact ⟨⟨c,hc⟩,ih.mp ⟨rest,ht⟩⟩
    · rintro ⟨⟨c,hc⟩,tail⟩
      obtain ⟨rest,hr⟩ := ih.mpr tail
      exact ⟨c :: rest,by simp [required,hc,hr]⟩

def cap (c : Contract) : Budget.Vector := fun d =>
  ((Codebooks.findBy Prod.fst c.limits d).map Prod.snd).getD 0

theorem bound {cs : List Contract} {u : Use} {c : Contract}
    (h : resolve cs u = some c) (d : Budget.Dim) (k : Nat) :
    cap c d = k ↔ (d,k) ∈ c.limits := by
  have ok := ((selected _ _ _).mp h).2
  simp only [safe,Bool.and_eq_true,List.all_eq_true,decide_eq_true_eq] at ok
  have nodup := ok.1.1.1.2.2.2.2.2.2.2
  obtain ⟨⟨dim,v⟩,hm,eq⟩ := List.mem_map.mp (ok.2 d (Budget.complete d))
  change dim = d at eq
  subst dim
  have hit := (Codebooks.search Prod.fst c.limits d (d,v) nodup).mpr ⟨hm,rfl⟩
  constructor
  · intro hv
    rw [cap,hit] at hv
    change v = k at hv
    subst k
    exact hm
  · intro hk
    rw [cap,(Codebooks.search Prod.fst c.limits d (d,k) nodup).mpr ⟨hk,rfl⟩]
    rfl

def named : List Vocabulary.Tree → Option String
  | [.atom (.name s)] => some s
  | _ => none

def allowed (x : Item) :=
  decide (x.key.extensionId = .delegate ∨ x.key.extensionId = .frame)

def site (d : NativeFields.SiteInfo) (n : Nat) (xs : List Item) (u : Use) :=
  decide (d.site = .singular ∧ d.carrier = u.carrier ∧
    named (NativeFields.group .delegate xs) = some u.id.name ∧ .decode ∈ u.required) &&
  xs.all allowed && ((NativeFields.frame d n xs).bind id).isSome

def link (d : NativeFields.SiteInfo) (n : Nat) (xs : List Item) (cs : List Contract) (u : Use) :=
  if site d n xs u then resolve cs u else none

theorem ready {d : NativeFields.SiteInfo} {n : Nat} {xs : List Item}
    {cs : List Contract} {u : Use} {c : Contract} (h : link d n xs cs u = some c) :
    c.id = u.id ∧ d.carrier = c.carrier ∧ c.effect ≠ .irreversible ∧
    c.enforceable = true ∧ (∀ op ∈ u.required, op ∈ c.operations) ∧
    (∃ p, NativeFields.frame d n xs = some (some p)) := by
  unfold link at h
  split at h
  · rename_i a
    have ok := ((selected _ _ _).mp h).2
    simp only [safe,Bool.and_eq_true,List.all_eq_true,decide_eq_true_eq] at ok
    simp only [site,Bool.and_eq_true,decide_eq_true_eq] at a
    obtain ⟨_,eq,carrier,_,effect,enforced,_⟩ := ok.1.1.1
    refine ⟨eq,a.1.1.2.1.trans carrier.symm,effect,enforced,ok.1.1.2,?_⟩
    have frame := a.2
    cases hv : NativeFields.frame d n xs with
    | none => simp [hv] at frame
    | some x =>
      cases x with
      | none => simp [hv] at frame
      | some y => exact ⟨y,rfl⟩
  · contradiction

theorem no_native {d : NativeFields.SiteInfo} {n : Nat} {xs : List Item}
    {cs : List Contract} {u : Use} {c : Contract} (h : link d n xs cs u = some c)
    (f : NativeFields.Field) : NativeFields.accept d n xs ≠ some f := by
  intro hf
  unfold link at h
  split at h
  · rename_i a
    simp only [site,Bool.and_eq_true,decide_eq_true_eq] at a
    have hit := a.1.1.2.2.1
    cases hv : NativeFields.group .delegate xs with
    | nil => simp [hv,named] at hit
    | cons x rest =>
      have mem : x ∈ NativeFields.group .delegate xs := by rw [hv]; exact .head _
      unfold NativeFields.group at mem
      obtain ⟨item,hitem,_⟩ := List.mem_map.mp mem
      obtain ⟨hm,he⟩ := List.mem_filter.mp hitem
      exact NativeFields.no_competitor hf item hm (of_decide_eq_true he)
  · contradiction

/- A single selected Decode. The external response remains explicit. -/
def invoke {I V : Type} (d : NativeFields.SiteInfo) (n : Nat) (xs : List Item)
    (cs : List Contract) (u : Use) (lim : Budget.Vector) (s : Budget.Book) (p w : Nat)
    (external : Contract → I → Nat → Budget.Vector → Delegate.Response V) (input : I) :=
  (link d n xs cs u).map fun c => Delegate.call lim (cap c) s p w (external c) input

theorem call_exact {I V : Type} (d : NativeFields.SiteInfo) (n : Nat) (xs : List Item)
    (cs : List Contract) (u : Use) (lim : Budget.Vector) (s : Budget.Book) (p w : Nat)
    (external : Contract → I → Nat → Budget.Vector → Delegate.Response V) (input : I) (v : V) :
    (invoke d n xs cs u lim s p w external input).map Delegate.Result.verdict =
      some (.staged v) ↔
    ∃ c, link d n xs cs u = some c ∧
      (∀ dim, Budget.need s (Reserve.request (cap c)) dim ≤ lim dim) ∧
      (∃ usage, (external c input w (cap c)).usage = some usage ∧ Reserve.Certified (cap c) usage) ∧
      (external c input w (cap c)).reply = .success w v := by
  rw [invoke,Option.map_map,Codebooks.mapped]
  simp only [Function.comp_apply,Delegate.success_iff]

def exampleUse : Use := ⟨⟨1,7,"child"⟩,.unsigned 32,[.decode],1,[2]⟩
def exampleContract : Contract :=
  ⟨exampleUse.id,exampleUse.carrier,[.decode],1,[(2,7)],
    Budget.order.map (fun d => (d,1)),.isolated,true⟩

theorem binding_controls :
    let c := exampleContract
    resolve [c] exampleUse = some c ∧ resolve [c,c] exampleUse = none ∧
    resolve [{c with errorMap := []}] exampleUse = none ∧
    resolve [{c with effect := .irreversible}] exampleUse = none ∧
    resolve [{c with limits := c.limits.tail}] exampleUse = none ∧
    resolve [{c with id := {c.id with version := 8}}] exampleUse = none := by
  decide

end DelegateRules
