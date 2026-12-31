import SharedWord
import FieldRun

namespace Members
open Budget Sequences Coverage GroupMask

/- Consecutive GROUP_BITS members. The field declaration and static
   group admissibility are supplied by A2. Offset is a private index
   into the immutable saved word, never the physical cursor. Each
   checked scalar contributes one event in declaration order. -/
structure Cell where
  site : FieldRun.Site
  width : Nat
  test : List Bool → Bool
  supply : Option (List Bool)

def scalar {X : Type} (a : FieldRun.Site) (o : ScalarOrder.Order)
    (f : Scalars.Field X) (x : Option X) : Cell where
  site := a
  width := Scalars.width f
  test bits := (FieldRun.parse o f bits).isSome
  supply := x.bind (FieldRun.format o f)

def fixed (a : FieldRun.Site) (bits : List Bool) : Cell :=
  ⟨a,bits.length,fun ys => decide (bits = ys),some bits⟩

inductive Mode where
  | read (word : List Bool)
  | write

def part (m : Mode) (c : Cell) (i : Nat) : Option (List Bool) :=
  match m with
  | .read word => (Atomic.view word i c.width).filter c.test
  | .write => c.supply.filter fun xs => decide (xs.length = c.width)

theorem subview (word : List Bool) (c : Cell) (i : Nat) (bits : List Bool) :
    part (.read word) c i = some bits ↔
      i+c.width ≤ word.length ∧ bits = (word.drop i).take c.width ∧ c.test bits = true := by
  simp only [part,Atomic.view]
  split
  · rename_i h
    have fit : i+c.width ≤ word.length := by omega
    constructor
    · intro ok
      cases e : c.test ((word.drop i).take c.width) with
      | true =>
        simp only [Option.filter,e] at ok
        obtain rfl := Option.some.inj ok
        exact ⟨fit,rfl,e⟩
      | false => simp [Option.filter,e] at ok
    · rintro ⟨_,rfl,yes⟩
      simp [Option.filter,yes]
  · rename_i h
    have bad : ¬i+c.width ≤ word.length := by omega
    simp [bad]

theorem supplied (c : Cell) (i : Nat) (bits : List Bool) :
    part .write c i = some bits ↔ c.supply = some bits ∧ bits.length = c.width := by
  cases eq : c.supply with
  | none => simp [part,eq]
  | some xs =>
    by_cases h : xs.length = c.width
    · simp only [part,eq,Option.filter,decide_eq_true h,if_true,Option.some.injEq]
      exact ⟨fun e => ⟨e,e ▸ h⟩,fun t => t.1⟩
    · exact iff_of_false (by simp [part,eq,Option.filter,h])
        (fun e => h ((Option.some.inj e.1).symm ▸ e.2))

theorem typed {X : Type} (a : FieldRun.Site) (o : ScalarOrder.Order)
    (f : Scalars.Field X) (x : X) (word : List Bool) (i : Nat) :
    (∃ bits, part (.read word) (scalar a o f (some x)) i = some bits) ↔
      ∃ y, member o f word i = some y := by
  unfold part member
  simp only [scalar,FieldRun.parse]
  cases Atomic.view word i (Scalars.width f) with
  | none => simp
  | some bits =>
    cases h : Scalars.value f (ScalarOrder.number o bits) <;> simp [Option.filter,h]

theorem inverse {X : Type} (a : FieldRun.Site) (o : ScalarOrder.Order)
    (f : Scalars.Field X) (x : X) (left right : Parts) (i : Nat) (bits : List Bool)
    (decl : Types.legal (Scalars.decl f) = true)
    (ok : part .write (scalar a o f (some x)) i = some bits) :
    member o f (left ++ bits :: right).flatten left.flatten.length = some x := by
  have h := ((supplied _ _ _).mp ok).1
  change (Scalars.code f x).map (ScalarOrder.digits o (Scalars.width f)) = some bits at h
  obtain ⟨n,hc,rfl⟩ := Option.map_eq_some_iff.mp h
  exact member_inverse _ _ _ _ decl _ _ hc

abbrev Fault := List Nat × FieldRun.Cause
abbrev Check := Step Unit Ledger Fault (List Bool)
abbrev Index := State Unit Ledger

def debit (a : FieldRun.Site) (s : Ledger) : Ledger :=
  {s with book := commit s.book (FieldRun.fee a)}

def job (lim : Vector) (p : Nat) (m : Mode) (c : Cell) : Check := fun s =>
  match scan lim s.book.book (FieldRun.fee c.site) order with
  | some d => .fail (c.site.path,.denied (p+s.pos) d) s.book []
  | none =>
    match part m c s.pos with
    | none => .fail (c.site.path,.invalid (p+s.pos)) (debit c.site s.book) []
    | some bits => .ok ⟨s.pos+c.width,s.cap,(),debit c.site s.book⟩ [bits]

theorem one (lim : Vector) (p : Nat) (m : Mode) (c : Cell) (s t : Index) (xs : Parts) :
    job lim p m c s = .ok t xs ↔
      (∀ d, need s.book.book (FieldRun.fee c.site) d ≤ lim d) ∧
      ∃ bits, part m c s.pos = some bits ∧
        t = ⟨s.pos+c.width,s.cap,(),debit c.site s.book⟩ ∧ xs = [bits] := by
  rw [← grant]
  cases h : scan lim s.book.book (FieldRun.fee c.site) order with
  | some d => simp [job,h]
  | none =>
    cases e : part m c s.pos with
    | none => simp [job,h,e]
    | some b => simp [job,h,e,eq_comm]

def width : List Cell → Nat
  | [] => 0
  | c :: cs => c.width + width cs

def feeSum : List Cell → Nat
  | [] => 0
  | c :: cs => c.site.checks + feeSum cs

def checks (lim : Vector) (p : Nat) (m : Mode) (cs : List Cell) :=
  cs.map (job lim p m)

theorem split_at (xs : List Bool) (i n : Nat) :
    xs.take i ++ (xs.drop i).take n = xs.take (i+n) := by
  induction i generalizing xs with
  | zero => simp
  | succ i ih =>
    cases xs with
    | nil => simp
    | cons x xs =>
      rw [Nat.succ_add]
      exact congrArg (List.cons x) (ih xs)

theorem complete (lim : Vector) (p : Nat) (m : Mode) (cs : List Cell)
    (s t : Index) (xs : Parts) (ok : run (checks lim p m cs) s = .ok t xs) :
    t.pos = s.pos+width cs ∧ xs.length = cs.length ∧ xs.flatten.length = width cs ∧
    t.book.seen = s.book.seen ∧
    t.book.book.current .steps = s.book.book.current .steps + feeSum cs ∧
    ∀ word, m = .read word → xs.flatten = (word.drop s.pos).take (width cs) := by
  induction cs generalizing s xs with
  | nil =>
    change Result.ok (D := Fault) s [] = Result.ok t xs at ok
    obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
    exact ⟨rfl,rfl,rfl,rfl,rfl,fun _ _ => by simp [width]⟩
  | cons c cs ih =>
    change Sequences.bind (job lim p m c s) (run (checks lim p m cs)) = .ok t xs at ok
    obtain ⟨u,ys,zs,head,tail,rfl⟩ := (bind_ok_iff _ _ _ _).mp ok
    obtain ⟨_,bits,good,rfl,rfl⟩ := (one _ _ _ _ _ _ _).mp head
    obtain ⟨pos,count,len,seen,steps,stored⟩ := ih _ _ tail
    have size : bits.length = c.width := by
      cases m with
      | write => exact ((supplied _ _ _).mp good).2
      | read word =>
        obtain ⟨bound,rfl,_⟩ := (subview _ _ _ _).mp good
        rw [List.length_take,List.length_drop]
        omega
    refine ⟨pos.trans (Nat.add_assoc _ _ _),?_,?_,seen,
      steps.trans (Nat.add_assoc _ _ _),?_⟩
    · simp [count]
    · simp [size,len,width]
    · intro word eq
      have rest := stored word eq
      subst m
      obtain ⟨_,rfl,_⟩ := (subview _ _ _ _).mp good
      change _ ++ zs.flatten = _
      rw [rest,width]
      change (word.drop s.pos).take c.width ++ (word.drop (s.pos+c.width)).take (width cs) = _
      rw [← List.drop_drop,split_at]

theorem first_fault (lim : Vector) (p : Nat) (m : Mode) (cs : List Cell)
    (s : Index) (d : Fault) (b : Ledger) (xs : Parts)
    (bad : run (checks lim p m cs) s = .fail d b xs) :
    ∃ pre c post u, cs = pre ++ c :: post ∧
      run (checks lim p m pre) s = .ok u xs ∧
      u.pos = s.pos+width pre ∧
      ((∃ k, scan lim u.book.book (FieldRun.fee c.site) order = some k ∧
          d = (c.site.path,.denied (p+u.pos) k) ∧ b = u.book) ∨
        (scan lim u.book.book (FieldRun.fee c.site) order = none ∧
          part m c u.pos = none ∧ d = (c.site.path,.invalid (p+u.pos)) ∧
          b = debit c.site u.book)) := by
  induction cs generalizing s xs with
  | nil => simp [checks,run] at bad
  | cons c cs ih =>
    change Sequences.bind (job lim p m c s) (run (checks lim p m cs)) = .fail d b xs at bad
    cases h : job lim p m c s with
    | fail f l ys =>
      rw [h] at bad
      obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
      unfold job at h
      split at h
      · rename_i k refused
        obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj h
        exact ⟨[],c,cs,s,rfl,rfl,rfl,.inl ⟨k,refused,rfl,rfl⟩⟩
      · rename_i paid
        split at h
        · rename_i invalid
          obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj h
          exact ⟨[],c,cs,s,rfl,rfl,rfl,.inr ⟨paid,invalid,rfl,rfl⟩⟩
        · contradiction
    | ok u ys =>
      rw [h] at bad
      cases e : run (checks lim p m cs) u with
      | ok => simp [Sequences.bind,e,prepend] at bad
      | fail f l zs =>
        simp only [Sequences.bind,e,prepend] at bad
        obtain ⟨rfl,rfl,rfl⟩ := Result.fail.inj bad
        obtain ⟨pre,x,post,v,eq,recOk,_,reason⟩ := ih u zs e
        have prefixOk : run (checks lim p m (c :: pre)) s = .ok v (ys ++ zs) :=
          (bind_ok_iff (job lim p m c s) (run (checks lim p m pre)) _ _).mpr
            ⟨u,ys,zs,h,recOk,rfl⟩
        exact ⟨c :: pre,x,post,v,by rw [eq]; rfl,prefixOk,
          (complete _ _ _ _ _ _ _ prefixOk).1,reason⟩

end Members
