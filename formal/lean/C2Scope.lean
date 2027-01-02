import C2Node

namespace C2Scope
open Budget CallWire CallStack C2Node C2Gate

/- A3-004. The entry and each selected child transition have their
   own cost sites. An explicit remainder owns a final child transition.
   Only check programs are allowed beyond the tail. -/
abbrev Child := Located.Site × Term

def children : List Child → Term
  | [] => .gate .free
  | (i,p) :: rest => .pair (.gate (.move i)) (.pair p (children rest))

inductive Policy where
  | giveBack
  | exactEnd
  | explicitChild (last : Child)

def finish (owner : Located.Site) : Policy → Term
  | .giveBack => .gate .free
  | .exactEnd => .gate (.exactEnd owner)
  | .explicitChild child => .pair (children [child]) (.gate (.exactEnd owner))

def scope (i : Located.Site) (xs : List Child) (tail : Policy) (rs : List Rule) :=
  Term.pair (.gate (.enter i))
    (.pair (children xs) (.pair (finish i tail) (.gate (.checks rs))))

abbrev Log := List Dynamic.Event

def Accepts (lim : Vector) (dir : Coverage.Direction) (p : Term)
    (s t : StateAt) (events : Log) := Returns lim (build lim dir p) s t events

theorem split_pair (lim : Vector) (dir : Coverage.Direction) (a b : Term)
    (s t : StateAt) (zs : Log) :
    Accepts lim dir (.pair a b) s t zs ↔
      ∃ u xs ys, Accepts lim dir a s u xs ∧ Accepts lim dir b u t ys ∧ zs = xs ++ ys := by
  simp only [Accepts,build,Returns]

theorem handoff (lim : Vector) (dir : Coverage.Direction) (i : Located.Site)
    (p : Term) (rest : List Child) (s t : StateAt) (zs : Log) :
    Accepts lim dir (children ((i,p) :: rest)) s t zs ↔
      scan lim s.book (CallFunds.tariff 1) order = none ∧
      ∃ u xs ys, Accepts lim dir p (CallFunds.prepare s 1) u xs ∧
        Accepts lim dir (children rest) u t ys ∧ zs = xs ++ ys := by
  rw [children,split_pair]
  constructor
  · rintro ⟨v,as',bs,h,k,rfl⟩
    change step lim (.move i) s = .ok v as' at h
    rw [transition] at h
    cases eq : scan lim s.book (CallFunds.tariff 1) order with
    | some => rw [eq] at h; contradiction
    | none =>
      rw [eq] at h
      obtain ⟨rfl,rfl⟩ := Sequences.Result.ok.inj h
      exact ⟨rfl,(split_pair _ _ _ _ _ _ _).mp k⟩
  · rintro ⟨paid,path⟩
    refine ⟨CallFunds.prepare s 1,[],zs,?_,(split_pair _ _ _ _ _ _ _).mpr path,rfl⟩
    change step lim (.move i) s = .ok _ []
    rw [transition,paid]
    rfl

theorem tail_result (lim : Vector) (dir : Coverage.Direction) (owner : Located.Site)
    (tail : Policy) (s t : StateAt) (xs : Log) :
    Accepts lim dir (finish owner tail) s t xs ↔
      match tail with
      | .giveBack => t = s ∧ xs = []
      | .exactEnd => s.pos = s.cap ∧ t = s ∧ xs = []
      | .explicitChild c => Accepts lim dir (children [c]) s t xs ∧ t.pos = t.cap := by
  have exactEq (u v : StateAt) (ys : Log) :
      Accepts lim dir (.gate (.exactEnd owner)) u v ys ↔
        u.pos = u.cap ∧ v = u ∧ ys = [] := by
    change step lim (.exactEnd owner) u = .ok v ys ↔ _
    by_cases e : u.pos = u.cap
    · have h : step lim (.exactEnd owner) u = .ok u [] := by
        rw [step,plan,if_pos e] <;> rfl
      rw [h]
      simp [e,eq_comm]
    · simp [step,plan,e,Verdict.lower,Located.run,report]
  cases tail with
  | giveBack =>
    change step lim .free s = .ok t xs ↔ _
    have h : step lim .free s = .ok s [] := rfl
    rw [h]
    simp [eq_comm]
  | exactEnd => exact exactEq s t xs
  | explicitChild c =>
    rw [finish,split_pair]
    constructor
    · rintro ⟨u,as',bs,h,k,rfl⟩
      obtain ⟨eq,rfl,rfl⟩ := (exactEq _ _ _).mp k
      rw [List.append_nil]
      exact ⟨h,eq⟩
    · rintro ⟨h,eq⟩
      exact ⟨t,xs,[],h,(exactEq _ _ _).mpr ⟨eq,rfl,rfl⟩,(List.append_nil _).symm⟩

theorem exits (lim : Vector) (dir : Coverage.Direction) (rs : List Rule)
    (s t : StateAt) (xs : Log) (ok : Accepts lim dir (.gate (.checks rs)) s t xs) :
    t.pos = s.pos ∧ t.cap = s.cap ∧ t.staged = s.staged ∧ xs = [] ∧
    (∀ r ∈ rs, Verdict.result (r (facts s)) = .ok ()) ∧
    t.book.current .steps = s.book.current .steps +
      (Verdict.sites (Verdict.ordered (rs.map fun (r : Rule) => r (facts s)))).length := by
  obtain ⟨pos,cap,value,log,cost⟩ := stationary lim (.checks rs) s t xs ok
  have yes := (pass lim (.checks rs) s t xs).mp ok
  have tests := (Verdict.all_pass (rs.map fun (r : Rule) => r (facts s))).mp yes.2.1
  exact ⟨pos,cap,value,log,fun r h => tests _ (List.mem_map.mpr ⟨r,h,rfl⟩),cost⟩

theorem schedule (lim : Vector) (dir : Coverage.Direction) (i : Located.Site)
    (parts : List Child) (tail : Policy) (rs : List Rule) (s t : StateAt) (xs : Log) :
    Accepts lim dir (scope i parts tail rs) s t xs ↔
      ∃ a b c ys zs, Accepts lim dir (.gate (.enter i)) s a [] ∧
        Accepts lim dir (children parts) a b ys ∧
        Accepts lim dir (finish i tail) b c zs ∧
        Accepts lim dir (.gate (.checks rs)) c t [] ∧ xs = ys ++ zs := by
  rw [scope,split_pair]
  constructor
  · rintro ⟨a,entryLog,rest,he,h,rfl⟩
    obtain ⟨b,ys,last,hb,k,rfl⟩ := (split_pair _ _ _ _ _ _ _).mp h
    obtain ⟨c,zs,checks,hc,hd,rfl⟩ := (split_pair _ _ _ _ _ _ _).mp k
    obtain ⟨_,_,_,rfl,_⟩ := stationary lim (.enter i) s a entryLog he
    obtain ⟨_,_,_,rfl,_⟩ := exits lim dir rs c t checks hd
    exact ⟨a,b,c,ys,zs,he,hb,hc,hd,by simp⟩
  · rintro ⟨a,b,c,ys,zs,he,hb,hc,hd,rfl⟩
    exact ⟨a,[],ys ++ zs,he,(split_pair _ _ _ _ _ _ _).mpr
      ⟨b,ys,zs,hb,(split_pair _ _ _ _ _ _ _).mpr
        ⟨c,zs,[],hc,hd,(List.append_nil _).symm⟩,rfl⟩,rfl⟩

theorem message (lim : Vector) (dir : Coverage.Direction) (k : Nat)
    (site : Edges.Site) (q : Nat) (seed : Bits) (i : Located.Site)
    (parts : List Child) (tail : Policy) (rs : List Rule) (s t : StateAt) (xs : Log)
    (ok : (observed lim dir k (.edge site q seed (scope i parts tail rs)) s).1 = .ok t xs) :
    let start := Edges.enter site q seed (Nesting.paid (CallFunds.prepare s k))
    ∃ a b c u ys zs, Accepts lim dir (.gate (.enter i)) start a [] ∧
      Accepts lim dir (children parts) a b ys ∧
      Accepts lim dir (finish i tail) b c zs ∧
      Accepts lim dir (.gate (.checks rs)) c u [] ∧ xs = ys ++ zs ∧
      (∀ r ∈ rs, Verdict.result (r (facts c)) = .ok ()) ∧
      u.pos = c.pos ∧ u.staged = c.staged ∧
      s.pos ≤ t.pos ∧ t.pos ≤ q ∧ t.pos = c.pos ∧ t.cap = s.cap ∧
      t.staged = Edges.restore site s.staged c.staged ∧ t.book = Nesting.popBook u.book := by
  rw [(correct _ _ _ _ _).1] at ok
  obtain ⟨_,path⟩ := (C2Node.success _ _ _ _ _ _ _).mp ok
  rw [build,Returns] at path
  obtain ⟨fit,_,u,child,rfl⟩ := path
  have bound := (CallStack.sound lim (build lim dir (scope i parts tail rs))).1
    (Edges.enter site q seed (Nesting.paid (CallFunds.prepare s k))) u xs fit.1
    ((returns _ _ _ _ _).mpr child)
  obtain ⟨a,b,c,ys,zs,he,hb,hc,hd,eq⟩ := (schedule lim dir i parts tail rs _ _ _).mp child
  obtain ⟨pos,_,frame,_,tests,_⟩ := exits _ _ _ _ _ _ hd
  exact ⟨a,b,c,u,ys,zs,he,hb,hc,hd,eq,tests,pos,frame,bound.1,
    Nat.le_trans bound.2.1 (Nat.le_of_eq bound.2.2),pos,rfl,
    congrArg (Edges.restore site s.staged) frame,rfl⟩

theorem trailing (lim : Vector) (dir : Coverage.Direction) (i : Located.Site)
    (rs : List Rule) (s : StateAt) (bad : s.pos ≠ s.cap) :
    exec lim (build lim dir (.pair (finish i .exactEnd) (.gate (.checks rs)))) s =
      .fail (freeze s (.trailing s.pos)) s.book [] := by
  simp [build,finish,tree,exec,step,plan,bad,Verdict.lower,Located.run,report,
    problem,stamp,Sequences.bind]

theorem failed (lim : Vector) (dir : Coverage.Direction) (k : Nat) (site : Edges.Site)
    (q : Nat) (seed : Bits) (i : Located.Site) (parts : List Child)
    (tail : Policy) (rs : List Rule) (s : StateAt) (d : Diagnostic) (b : Book) (xs : Log)
    (paidEq : scan lim s.book (CallFunds.tariff k) order = none)
    (fit : s.pos ≤ q ∧ q ≤ s.cap)
    (room : scan lim (CallFunds.prepare s k).book Nesting.demand order = none)
    (bad : exec lim (build lim dir (scope i parts tail rs))
      (Edges.enter site q seed (Nesting.paid (CallFunds.prepare s k))) = .fail d b xs) :
    let r := (observed lim dir k (.edge site q seed (scope i parts tail rs)) s).1
    Transaction.publish r = .error d ∧ (Sequences.unwind s r).staged = s.staged ∧
    (Sequences.unwind s r).pos = s.pos ∧
    (Transaction.spent r).held = s.book.held ∧
    (Transaction.spent r).current .live = s.book.current .live ∧
    (Transaction.spent r).current .depth = s.book.current .depth ∧
    Metered.usage (Transaction.spent r) = Metered.usage b := by
  have frozenEq := (frozen lim site q seed _ (CallFunds.prepare s k) d b xs fit room bad).1
  let p := Term.edge site q seed (scope i parts tail rs)
  have h := released lim dir k p s d (Nesting.popBook b) xs paidEq
    ((fails _ _ _ _ _ _).mp frozenEq)
  obtain ⟨_,pub,frame,pos,_,holds,live,depth,_,usage⟩ := h
  have same : Metered.usage (Nesting.popBook b) = Metered.usage b := by
    funext j
    cases mode : peak j <;> simp [Metered.usage,Nesting.popBook,Prefixes.release,mode]
  dsimp only
  rw [(correct _ _ _ _ _).1]
  exact ⟨pub,frame,pos,holds,live,depth,usage.trans same⟩

end C2Scope
