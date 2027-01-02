import Phases

namespace PhaseOrder
open Sequences ProbeLoop Budget

/- SP-03. One admitted list chain, after selection. A phase id names
   the physical list occurrence, not the key of a row. A phase contains
   only resolved local accesses. The continuation is always generated
   from the suffix of the same schedule. -/
structure Phase where
  id : Nat
  jobs : List Access.Job

def ids (ps : List Phase) := ps.map Phase.id

def localOps (lim : Vector) (m : Nat) (p : Phase) :=
  p.jobs.map (WireLedger.action lim m p.id)

def plan (lim : Vector) (m : Plan) : List Phase → List Action
  | [] => []
  | p :: ps => localOps lim m.maxPos p ++ transfer lim m :: plan lim m ps

def start (lim : Vector) (m : Plan) (ps : List Phase) (s : Cursor) :=
  if m.parent ∧ (ids ps).Nodup then run (plan lim m ps) s
  else .fail (.invariant s.pos) s.book []

theorem partition (lim : Vector) (m : Plan) (ps qs : List Phase) :
    plan lim m (ps ++ qs) = plan lim m ps ++ plan lim m qs := by
  induction ps with
  | nil => rfl
  | cons p ps ih => simp [plan,ih,List.append_assoc]

theorem excludes (pre : List Phase) (p : Phase) (post : List Phase)
    (legal : (ids (pre ++ p :: post)).Nodup) :
    (∀ i ∈ ids (pre ++ [p]), i ∉ ids post) ∧ (ids post).Nodup := by
  have h : (ids (pre ++ [p]) ++ ids post).Nodup := by
    simpa [ids,List.append_assoc] using legal
  obtain ⟨_,nodup,disjoint⟩ := List.nodup_append.mp h
  exact ⟨fun i left right => disjoint i left i right rfl,nodup⟩

theorem handoff (lim : Vector) (m : Plan) (pre : List Phase) (p : Phase) (post : List Phase)
    (s u : Cursor) (xs : List Dynamic.Event) (parent : m.parent = true)
    (legal : (ids (pre ++ p :: post)).Nodup)
    (arrive : Path (plan lim m pre ++ localOps lim m.maxPos p) s u xs) :
    start lim m (pre ++ p :: post) s = prepend xs (run (plan lim m post) u) ∧
    transfer lim m u = .ok u [] ∧ post.length < (p :: post).length ∧
    (∀ i ∈ ids (pre ++ [p]), i ∉ ids post) ∧ (ids post).Nodup := by
  have order : plan lim m (pre ++ p :: post) =
      (plan lim m pre ++ localOps lim m.maxPos p) ++ transfer lim m :: plan lim m post := by
    rw [partition,plan,List.append_assoc]
  refine ⟨?_,by simp [transfer,parent],Nat.lt_succ_self _,excludes _ _ _ legal⟩
  rw [start,if_pos ⟨parent,legal⟩,order,run_append,(run_ok_iff _ _ _ _).mpr arrive]
  change prepend xs (run (transfer lim m :: plan lim m post) u) = _
  rw [(Phases.stationary lim m parent u (plan lim m post)).1]

theorem no_return (lim : Vector) (m : Plan) (pre middle post : List Phase)
    (p q : Phase) (same : p.id = q.id) (s : Cursor) :
    start lim m (pre ++ p :: (middle ++ q :: post)) s =
      .fail (.invariant s.pos) s.book [] := by
  rw [start,if_neg]
  intro h
  exact (excludes _ _ _ h.2).1 p.id (by simp [ids]) (by simp [ids,same])

end PhaseOrder
