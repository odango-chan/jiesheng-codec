import MessageSlots
import CheckPlans
import NativeFields

namespace MessageRules
open Vocabulary OptionTrees

/- A2-COMMON-001/003. One use of a message in its lexical frames.
   The real-group list, SEQUENCE marker and exit declarations are
   taken from a single source. Only real groups require CHOICE.
   Arm encoding and object-set admission are separate checks. -/
structure Schema where
  id : Nat
  fields : List MessageSlots.Field
  groups : List Nat
  send : CheckPlans.Context
  receive : CheckPlans.Context

def annotations (s : Schema) (ys : List Item) :=
  ys.filter fun y => decide (y.key.owner = s.id)

def marker (s : Schema) (ys : List Item) :=
  FrameRules.optional FrameRules.flag (NativeFields.group .sequence (annotations s ys))

def checks (s : Schema) (ys : List Item) :=
  NativeFields.group .check (annotations s ys)

def chosen (s : Schema) (ys : List Item) :=
  (ys.filter fun y => decide (y.key.owner ∈ s.groups ∧ y.key.extensionId = .choice)).map
    fun y => y.key.owner

abbrev Body := Headers.Body MessageSlots.Field MessageSlots.Choice Tree

structure Plan where
  sequence : Option Bool
  body : Body
  send : CheckPlans.Plan
  receive : CheckPlans.Plan

def prepare (s : Schema) (ys : List Item) :=
  (marker s ys).bind fun seq =>
  (MessageSlots.body s.fields s.groups (chosen s ys) seq (checks s ys)).bind fun body =>
  (CheckPlans.build s.send true (checks s ys)).bind fun a =>
  (CheckPlans.build s.receive false (checks s ys)).map (Plan.mk seq body a)

def Admitted (s : Schema) (ys : List Item) (p : Plan) :=
  marker s ys = some p.sequence ∧ MessageSlots.ready s.fields s.groups = true ∧
  MessageSlots.paired (MessageSlots.groupIds (MessageSlots.collect s.fields)) (chosen s ys) = true ∧
  Headers.write p.body = ⟨p.sequence,MessageSlots.collect s.fields,checks s ys⟩ ∧
  CheckPlans.build s.send true (checks s ys) = some p.send ∧
  CheckPlans.build s.receive false (checks s ys) = some p.receive

theorem prepare_exact (s : Schema) (ys : List Item) (p : Plan) :
    prepare s ys = some p ↔ Admitted s ys p := by
  simp only [prepare,Option.bind_eq_some_iff,Codebooks.mapped,MessageSlots.body_exact,Admitted]
  constructor
  · rintro ⟨_,ha,_,⟨hb,hc,hd⟩,_,he,_,hf,rfl⟩
    exact ⟨ha,hb,hc,hd,he,hf⟩
  · rintro ⟨ha,hb,hc,hd,he,hf⟩
    exact ⟨_,ha,p.body,⟨hb,hc,hd⟩,_,he,_,hf,rfl⟩

theorem exits {s : Schema} {ys : List Item} {p : Plan} (h : prepare s ys = some p) :
    ∃ rs, ExitInputs.readAll (checks s ys) = some rs ∧ (rs.map ExitInputs.Rule.id).Nodup ∧
      p.send.map Prod.fst = rs.filter (fun r => ExitInputs.runs r true) ∧
      p.receive.map Prod.fst = rs.filter (fun r => ExitInputs.runs r false) ∧
      ∀ r ∈ rs, r ∈ p.send.map Prod.fst ∨ r ∈ p.receive.map Prod.fst := by
  obtain ⟨_,_,_,_,hs,hr⟩ := (prepare_exact _ _ _).mp h
  obtain ⟨rs,ha,hd,he,_⟩ := (CheckPlans.plan_exact _ _ _ _).mp hs
  obtain ⟨ts,hb,_,hf,_⟩ := (CheckPlans.plan_exact _ _ _ _).mp hr
  have eq := Option.some.inj (hb.symm.trans ha)
  subst ts
  refine ⟨rs,ha,hd,he,hf,?_⟩
  intro r hmem
  rw [he,hf,List.mem_filter,List.mem_filter]
  cases e : r.phase.getD .both <;> simp [ExitInputs.runs,e,hmem]

theorem selection {s : Schema} {ys : List Item} {p : Plan}
    (h : prepare s ys = some p) (g : Nat) :
    g ∈ MessageSlots.groupIds (MessageSlots.collect s.fields) ↔
    g ∈ s.groups ∧ ∃ y ∈ ys, y.key.owner = g ∧ y.key.extensionId = .choice := by
  have pair := ((prepare_exact _ _ _).mp h).2.2.1
  rw [((MessageSlots.paired_exact _ _).mp pair).2 g,chosen,List.mem_map]
  constructor
  · rintro ⟨y,hy,rfl⟩
    obtain ⟨m,e⟩ := List.mem_filter.mp hy
    have ok := of_decide_eq_true e
    exact ⟨ok.1,y,m,rfl,ok.2⟩
  · rintro ⟨m,y,hy,rfl,he⟩
    exact ⟨y,List.mem_filter.mpr ⟨hy,by simp only [decide_eq_true_eq]; exact ⟨m,he⟩⟩,rfl⟩

theorem flattened {s : Schema} {ys : List Item} {p : Plan} (h : prepare s ys = some p) :
    (Headers.write p.body).slots.flatMap MessageSlots.flatten = s.fields ∧
    (Headers.write p.body).checks = checks s ys := by
  have written := ((prepare_exact _ _ _).mp h).2.2.2.1
  rw [written]
  exact ⟨MessageSlots.reconstruct _,rfl⟩

def sample : Schema :=
  let c : CheckPlans.Context := ⟨ExitTests.sample,fun _ => [3]⟩
  ⟨1,[],[],c,c⟩

theorem message_controls :
    let seq : Item := ⟨1,0,⟨1,.sequence,[]⟩,⟨51001,.atom (.boolean true)⟩⟩
    let flag : Item := ⟨1,1,⟨1,.check,[]⟩,
      ⟨51018,.node [(1,.atom (.name "x")),(4,.node [(5,.atom (.boolean true))])]⟩⟩
    (prepare sample [seq]).isSome = true ∧
    (prepare sample [seq,flag]).isSome = true ∧
    (prepare sample [seq,flag,flag]).isSome = false ∧
    (prepare sample [flag]).isSome = false ∧
    (prepare sample [seq,seq]).isSome = false := by decide

end MessageRules
