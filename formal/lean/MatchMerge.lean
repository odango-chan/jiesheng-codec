import Aggregate

namespace MatchMerge
open Located Verdict Aggregate

/- FM-P3 through FM-P5. Each kept occurrence has a private cap and
   fixed witness slots. Its summary joins the parent exactly once.
   A skipped child is absent from the contribution list. The charges
   of its attempted body remain on the enclosing ledger. -/
variable {V : Type}

abbrev Group (V : Type) := Site × List (Site × V)

def merge (k : Nat) (test : Predicate V) :
    List Site → List (Group V) → Check (List Site)
  | acc,[] => .stop (.ok acc)
  | acc,(i,ys) :: rest =>
    seq (collect k test [] ys) fun paths =>
      .ask (tag i 9) fun _ => merge k test ((acc ++ paths).take k) rest

def cost (k : Nat) (test : Predicate V) (f : V → Bool) : List (Group V) → Nat
  | [] => 0
  | (_,ys) :: rest =>
    work test ys + min k (Matches.hits f ys).length + 1 + cost k test f rest

theorem committed (k : Nat) (test : Predicate V) (f : V → Bool)
    (acc : List Site) (xs : List (Group V))
    (known : ∀ x ∈ xs, Total test f x.2) :
    let run := merge k test (acc.take k) xs
    result run = .ok ((acc ++ Matches.hits f (xs.flatMap Prod.snd)).take k) ∧
    (sites run).length = cost k test f xs := by
  induction xs generalizing acc with
  | nil => simp [merge,result,sites,Matches.hits,cost]
  | cons x xs ih =>
    obtain ⟨i,ys⟩ := x
    obtain ⟨head,tail⟩ := List.forall_mem_cons.mp known
    obtain ⟨eq,n,_⟩ := exact_count k test f ys head
    have h := ih (acc ++ Matches.hits f ys) tail
    have join : Matches.hits f (((i,ys) :: xs).flatMap Prod.snd) =
        Matches.hits f ys ++ Matches.hits f (xs.flatMap Prod.snd) := by
      simp [Matches.hits]
    try dsimp only at h ⊢
    rw [join]
    constructor
    · simp only [merge,result,(sequence _ _).1,eq,Except.bind,← Matches.merge_paths]
      simpa only [List.append_assoc] using h.1
    · simp only [merge,sites,(sequence _ _).2,eq,← Matches.merge_paths,
        List.length_cons,List.length_append]
      rw [n,h.2,cost]
      omega

def receive (f : Nat) (items : List (Occurrences.Item (Group V))) :=
  (Projection.project f 0 items).map Prod.snd

def send (f : Nat) (items : List (Projection.Write (Group V))) :=
  Projection.output f items

theorem shared (k : Nat) (test : Predicate V) (policy : Projection.Sender)
    (items : List (Occurrences.Item (Group V))) (order : Projection.Order)
    (out : List (Projection.Write (Group V)))
    (ok : Projection.prepare policy (Projection.writable items) order = some out)
    (f : Nat) :
    merge k test [] (send f out) = merge k test [] (receive f items) ∧
    ∀ x ∈ out, policy.primary x.field = some x.key := by
  obtain ⟨eq,primary⟩ := Projection.send_projection _ _ _ _ ok f
  exact ⟨congrArg (merge k test []) eq,primary⟩

theorem skip (f k : Nat) (test : Predicate V) (g : Group V) :
    let items : List (Occurrences.Item (Group V)) :=
      [⟨some f,none,0,8,.skip 1 2⟩,⟨some f,none,8,16,.keep g⟩]
    Projection.project f 0 items = [(1,g)] ∧
    merge k test [] (receive f items) = merge k test [] [g] := by
  have gap := (Projection.gaps f g).2.2.1
  dsimp only
  exact ⟨gap,by unfold receive; rw [gap] <;> rfl⟩

/- Branch-local forbidden conjunction. The two roles consume distinct
   test sites. Each role visits every element even after its first hit.
   Traversal ordinals are independent of numerical path order. -/
def first (op : Nat) (f : V → Bool) :
    Nat → List (Site × V) → Check (Option (Nat × Site))
  | _,[] => .stop (.ok none)
  | n,(i,v) :: xs => .ask (tag i 1) fun _ =>
    .ask (tag i op) fun _ =>
      if f v then .ask (tag i 2) fun _ =>
        seq (collect 1 (fun j y => .ask (tag j op) fun _ => .stop (.ok (f y))) [i] xs)
          fun _ => .stop (.ok (some (n,i)))
      else first op f (n+1) xs

theorem first_exact (op : Nat) (f : V → Bool) (n : Nat) (xs : List (Site × V)) :
    result (first op f n xs) = .ok (Witnesses.first f n xs) := by
  induction xs generalizing n with
  | nil => rfl
  | cons x xs ih =>
    obtain ⟨i,v⟩ := x
    have full := (fold 1 (fun j y => .ask (tag j op) fun _ => .stop (.ok (f y)))
      f [i] xs (fun _ _ => rfl)).1
    cases h : f v <;>
      simp [first,h,result,Witnesses.first,ih,(sequence _ _).1,full,Except.bind]

def forbid (r : Site) (u d : V → Bool) (xs : List (Site × V)) : Check Unit :=
  .ask r fun _ =>
    seq (first 10 u 0 xs) fun a => seq (first 11 d 0 xs) fun b =>
      .ask (tag r 3) fun _ =>
        match a,b with
        | some (i,p),some (j,q) =>
          .stop (.error (.violation r (if i ≤ j then q else p) (some (p,q))))
        | _,_ => .stop (.ok ())

theorem conflict (r : Site) (u d : V → Bool) (xs : List (Site × V)) :
    result (forbid r u d xs) =
      match Witnesses.conflict u d xs with
      | none => .ok ()
      | some (p,q,w) => .error (.violation r w (some (p,q))) := by
  simp only [forbid,result,(sequence _ _).1,first_exact,Except.bind,Witnesses.conflict]
  cases Witnesses.first u 0 xs <;> cases Witnesses.first d 0 xs <;> rfl

theorem per_owner (r : Site) (u d : V → Bool) (xs : List (Site × V)) :
    result (forbid r u d xs) = .ok () ↔
      (∀ x ∈ xs, u x.2 = false) ∨ (∀ x ∈ xs, d x.2 = false) := by
  rw [conflict,← Witnesses.forbidden]
  cases Witnesses.conflict u d xs <;> simp

end MatchMerge
