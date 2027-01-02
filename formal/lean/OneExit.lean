import OrderKeys
import ExitOwners

namespace OneExit
open Verdict Located Budget OrderKeys MatchMerge

/- FM-P4/5. At a completed list exit the proposed output has
   fresh ordinals and starts. Do not reuse a Site from the receive
   value. In this family each occurrence contributes one measured
   word, tested for equality with a fixed value. -/
def incoming (r : Site) (items : List (Occurrences.Item Emission.Plan)) :=
  (Occurrences.indexed 0 items).filterMap fun x =>
    match x.2.action with
    | .skip _ _ => none
    | .keep v =>
      let i := atItem r x.1 x.2.start
      some (i,[(i,v)])

def groups (r : Site) (p : Nat) (xs : List Write) := incoming r (positions p xs)

def matchesWord (n : Nat) : Emission.Plan → Bool
  | .word _ _ x => x == n
  | _ => false

def compare (n : Nat) : Aggregate.Predicate Emission.Plan := fun i a =>
  .ask (Aggregate.tag i 6) fun _ => .stop (.ok (matchesWord n a))

def assertion (r : Site) (bound value p : Nat) (xs : List Write) :=
  ExitOwners.assess r bound (compare value) (groups r p xs)

theorem meaning (r : Site) (bound value p : Nat) (xs : List Write) :
    let g := groups r p xs
    let c := assertion r bound value p xs
    (sites c).length = cost (bound+1) (compare value) (matchesWord value) g + 2 ∧
    result c =
      match (Matches.hits (matchesWord value) (g.flatMap Prod.snd))[bound]? with
      | none => .ok ()
      | some i => .error (.violation r i none) :=
  ExitOwners.excess _ _ _ _ _ (by intro _ _ _ _; rfl)

def send (r : Site) (bound value cap : Nat) (xs : List Write)
    (s : PaidEmission.Output) (lim : Vector) (b : Book) :
    Book × Exit PaidEmission.Output (Sum Fault Dispatch.Stop) :=
  match run lim b (lower (assertion r bound value s.pos xs)) with
  | (u,.refused i d) => (u,.refused i d)
  | (u,.done (.error d)) => (u,.done (.error (.inl d)))
  | (u,.done (.ok ())) =>
    match run lim u (PaidEmission.write r cap (output xs) s) with
    | (c,.refused i d) => (c,.refused i d)
    | (c,.done (.error d)) => (c,.done (.error (.inr d)))
    | (c,.done (.ok t)) => (c,.done (.ok t))

theorem once (r : Site) (bound value cap : Nat) (xs : List Write)
    (s t : PaidEmission.Output) (lim : Vector) (b c : Book) :
    let a := assertion r bound value s.pos xs
    let fees := bill (sites a)
    send r bound value cap xs s lim b = (c,.done (.ok t)) ↔
      (∀ d, Prefixes.required b fees d ≤ lim d) ∧
      result a = .ok () ∧
      ∃ ts, PaidEmission.Written r cap (output xs) s t ts ∧
        (∀ d, Prefixes.required (Prefixes.finish b fees) (ts.map Tick.cost) d ≤ lim d) ∧
        Prefixes.finish (Prefixes.finish b fees) (ts.map Tick.cost) = c := by
  dsimp only
  let a := assertion r bound value s.pos xs
  let m := Prefixes.finish b (bill (sites a))
  constructor
  · intro ok
    cases h : run lim b (lower (assertion r bound value s.pos xs)) with
    | mk u first =>
      cases first with
      | refused i d => simp [send,h] at ok
      | done out =>
        cases out with
        | error d => simp [send,h] at ok
        | ok _ =>
          obtain ⟨fits,uEq,pass⟩ := (Verdict.complete _ _ _ _ _).mp h
          subst uEq
          simp only [send,h] at ok
          cases hw : run lim (Prefixes.finish b
              (bill (sites (assertion r bound value s.pos xs))))
              (PaidEmission.write r cap (output xs) s) with
          | mk v second =>
            cases second with
            | refused i d => simp [hw] at ok
            | done out =>
              cases out with
              | error d => simp [hw] at ok
              | ok t =>
                simp only [hw,Prod.mk.injEq,Exit.done.injEq,Except.ok.injEq] at ok
                obtain ⟨rfl,rfl⟩ := ok
                refine ⟨fits,pass,?_⟩
                exact (PaidEmission.paid _ _ _ _ _ _ _ _).mp hw
  · rintro ⟨fits,pass,ts,w⟩
    have first : run lim b (lower a) = (m,.done (.ok ())) :=
      (Verdict.complete _ _ _ _ _).mpr ⟨fits,rfl,pass⟩
    have sent : run lim m (PaidEmission.write r cap (output xs) s) = (c,.done (.ok t)) :=
      (PaidEmission.paid _ _ _ _ _ _ _ _).mpr ⟨ts,w⟩
    rw [send,first]
    simp only [sent]

theorem failed (r : Site) (bound value cap : Nat) (xs : List Write)
    (s : PaidEmission.Output) (lim : Vector) (b c : Book) (d : Fault)
    (h : run lim b (lower (assertion r bound value s.pos xs)) = (c,.done (.error d))) :
    send r bound value cap xs s lim b = (c,.done (.error (.inl d))) := by
  rw [send,h]

theorem classified (r : Site) (bound value cap : Nat) (xs : List Write)
    (s : PaidEmission.Output) (lim : Vector) (b : Book) :
    let a := assertion r bound value s.pos xs
    let w := fun _ => PaidEmission.write r cap (output xs) s
    (∃ c i d, run lim b (lower a) = (c,.refused i d) ∧
      send r bound value cap xs s lim b = (c,.refused i d)) ∨
    (∃ c d, run lim b (lower a) = (c,.done (.error d)) ∧
      send r bound value cap xs s lim b = (c,.done (.error (.inl d)))) ∨
    ∃ u, run lim b (lower a) = (u,.done (.ok ())) ∧
      ((∃ c i d, run lim u (w u) = (c,.refused i d) ∧
          send r bound value cap xs s lim b = (c,.refused i d)) ∨
       (∃ c d, run lim u (w u) = (c,.done (.error d)) ∧
          send r bound value cap xs s lim b = (c,.done (.error (.inr d)))) ∨
       ∃ c t, run lim u (w u) = (c,.done (.ok t)) ∧
          send r bound value cap xs s lim b = (c,.done (.ok t))) := by
  dsimp only
  cases h : run lim b (lower (assertion r bound value s.pos xs)) with
  | mk u first =>
    cases first with
    | refused i d =>
      exact Or.inl ⟨u,i,d,rfl,by simp [send,h]⟩
    | done out =>
      cases out with
      | error d =>
        exact Or.inr (Or.inl ⟨u,d,rfl,by simp [send,h]⟩)
      | ok unitValue =>
        cases unitValue
        cases hw : run lim u (PaidEmission.write r cap (output xs) s) with
        | mk v second =>
          cases second with
          | refused i d =>
            exact Or.inr (Or.inr ⟨u,rfl,Or.inl ⟨v,i,d,hw,by simp [send,h,hw]⟩⟩)
          | done out2 =>
            cases out2 with
            | error d =>
              exact Or.inr (Or.inr ⟨u,rfl,Or.inr (Or.inl ⟨v,d,hw,by simp [send,h,hw]⟩)⟩)
            | ok t =>
              exact Or.inr (Or.inr ⟨u,rfl,Or.inr (Or.inr ⟨v,t,hw,by simp [send,h,hw]⟩)⟩)

def word : Emission.Plan := .word ⟨false,false⟩ 8 7
def frame : List (Occurrences.Item Emission.Plan) :=
  [⟨some 4,some 0,0,8,.skip 1 0⟩,⟨some 4,some 1,8,16,.keep word⟩]
def out : List Write := [⟨4,some 1,word⟩]
def s0 : PaidEmission.Output := ⟨[0#8],0,fun _ _ => false⟩

theorem controls :
    let r := PairRules.source 4
    Projection.prepare ⟨fun _ => some (some 1),fun _ => 2⟩
      (Projection.writable frame) (.supplied [4]) = some out ∧
    (incoming r frame).map Prod.fst = [atItem r 1 8] ∧
    (groups r 0 out).map Prod.fst = [atItem r 0 0] ∧
    (send r 0 7 8 out s0 (fun _ => 14) initial).2 =
      .done (.error (.inl (.violation r (atItem r 0 0) none))) ∧
    (send r 1 7 8 out s0 (fun _ => 14) initial).1.current .steps = 14 ∧
    (send r 1 7 8 out s0 (fun _ => 13) initial).2 =
      .refused {r with pos := some 0} .steps :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl⟩

end OneExit
