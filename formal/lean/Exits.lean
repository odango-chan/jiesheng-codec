import Visits

namespace Exits
open Sequences Visits

/- C2 aggregate checks over one already materialized owner projection.
   Entry demand includes the check and its threshold comparison. Each
   visit has a separately scheduled full demand. The temporary bounded
   witness list is private. All checks see the same staged projection.
   A schedule with different owners uses a different check sequence. -/
structure Rule (P V : Type) where
  id : Nat
  path : P
  bound : Nat
  test : V → Option Bool
  entry : Budget.Demand
  fee : P → Budget.Demand

variable {P V : Type}

abbrev Check (P V : Type) := Step (List (P × V)) Budget.Book (Fault P) P

def evaluate (lim : Budget.Vector) (r : Rule P V) : Check P V := fun s =>
  match Budget.scan lim s.book r.entry Budget.order with
  | some d => .fail (.refused r.path d) s.book [r.path]
  | none =>
    let beginAt : State (List P) Budget.Book :=
      ⟨s.pos,s.cap,[],Budget.commit s.book r.entry⟩
    let visits := s.staged.map (visit lim r.fee (r.bound+1) r.test)
    match run (visits ++ [upper r.id r.bound]) beginAt with
    | .fail d b xs => .fail d b (r.path :: xs)
    | .ok t xs => .ok {s with book := t.book} (r.path :: xs)

theorem entry_denial (lim : Budget.Vector) (r : Rule P V)
    (s : State (List (P × V)) Budget.Book) (d : Budget.Dim)
    (bad : Budget.scan lim s.book r.entry Budget.order = some d) :
    evaluate lim r s = .fail (.refused r.path d) s.book [r.path] := by
  simp [evaluate,bad]

theorem pass (lim : Budget.Vector) (r : Rule P V)
    (s t : State (List (P × V)) Budget.Book) (zs : List P)
    (ok : evaluate lim r s = .ok t zs) :
    t.pos = s.pos ∧ t.cap = s.cap ∧ t.staged = s.staged ∧
    zs = r.path :: s.staged.map Prod.fst ∧
    (∀ x ∈ s.staged, r.test x.2 ≠ none) ∧
    (Matches.hits (fun v => r.test v == some true) s.staged).length ≤ r.bound := by
  let start : State (List P) Budget.Book := ⟨s.pos,s.cap,[],Budget.commit s.book r.entry⟩
  let steps := s.staged.map (visit lim r.fee (r.bound+1) r.test)
  cases h : Budget.scan lim s.book r.entry Budget.order with
  | some => simp [evaluate,h] at ok
  | none =>
    simp only [evaluate,h] at ok
    cases k : run (steps ++ [upper r.id r.bound]) start with
    | fail =>
      unfold steps start at k
      simp [k] at ok
    | ok last events =>
      unfold steps start at k
      simp only [k,Result.ok.injEq] at ok
      rw [run_append,bind_ok_iff] at k
      obtain ⟨u,xs,ys,path,exit,join⟩ := k
      obtain ⟨visited,_,_,known,summary⟩ := successful _ _ _ _ _ _ _ _ path
      cases bound : u.staged[r.bound]? with
      | some => simp [run,upper,bound,Sequences.bind] at exit
      | none =>
        simp only [run,upper,bound,Sequences.bind,prepend,Result.ok.injEq] at exit
        have le : u.staged.length ≤ r.bound := List.getElem?_eq_none_iff.mp bound
        rw [← ok.1,← ok.2,join,exit.2.symm,visited]
        refine ⟨rfl,rfl,rfl,by simp,known,?_⟩
        rw [summary] at le
        exact (Matches.upper_safe (r.bound+1) r.bound (fun v => r.test v == some true)
          s.staged (Nat.lt_succ_self _)).mp le

theorem ordered (lim : Budget.Vector) (rs : List (Rule P V))
    (s t : State (List (P × V)) Budget.Book) (zs : List P)
    (ok : run (rs.map (evaluate lim)) s = .ok t zs) :
    t.pos = s.pos ∧ t.cap = s.cap ∧ t.staged = s.staged ∧
    ∀ r ∈ rs, (Matches.hits (fun v => r.test v == some true) s.staged).length ≤ r.bound := by
  induction rs generalizing s zs with
  | nil =>
    simp only [List.map_nil,run,Result.ok.injEq] at ok
    rw [← ok.1]
    simp
  | cons r rs ih =>
    obtain ⟨u,xs,ys,head,tail,_⟩ :=
      (bind_ok_iff (evaluate lim r s) (run (rs.map (evaluate lim))) t zs).mp ok
    obtain ⟨p,c,v,_,_,le⟩ := pass _ _ _ _ _ head
    obtain ⟨p',c',v',all⟩ := ih u ys tail
    rw [v] at all
    exact ⟨p'.trans p,c'.trans c,v'.trans v,List.forall_mem_cons.mpr ⟨le,all⟩⟩

theorem failed_exit (lim : Budget.Vector) (r : Rule P V)
    (body : List (Check P V)) (policy : Tail (List (P × V)) Budget.Book (Fault P) P)
    (trailing : State (List (P × V)) Budget.Book → Fault P)
    (before after : List (Rule P V)) (s u : State (List (P × V)) Budget.Book)
    (d : Fault P) (b : Budget.Book) (xs ys : List P)
    (ready : Path (body ++ finish trailing policy :: before.map (evaluate lim)) s u xs)
    (bad : evaluate lim r u = .fail d b ys) :
    let result := scope body policy trailing ((before ++ r :: after).map (evaluate lim)) s
    result = .fail d b (xs ++ ys) ∧ unwind s result = {s with book := b} := by
  have h := rollback _ (after.map (evaluate lim)) _ _ _ _ _ _ _ ready bad
  simpa only [scope,List.map_append,List.map_cons,List.append_assoc,List.cons_append] using h

end Exits
