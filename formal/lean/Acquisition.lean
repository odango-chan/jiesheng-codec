import Located
import Components
import Phases
import Following

namespace Acquisition
open Budget Located ObjectRows Components

/- CL-P2 and R2. A loaded instruction owns a new prefix, or
   projects existing evidence with zero advancement. Each word
   may feed multiple columns. Prior views are already acquired.
   The schedule fixes the charging site of each evidence node. -/
inductive Source where
  | saved (word : Option (List Bool))
  | cursor (width : Nat)

structure Part where
  source : Source
  site : Site
  columns : List Column
  widths : List Nat
  work : Nat

def width : Source → Nat
  | .cursor w => w
  | .saved _ => 0

structure State where
  pos : Nat
  seen : Coverage.Direction → Nat → Bool
  key : Key

def hit (s : State) (a : Part) : Coverage.Hit :=
  ⟨.input,s.pos,width a.source,a.work,0,0⟩

def ledger (s : State) : Coverage.Ledger := ⟨initial,s.seen⟩

def tick (s : State) (a : Part) : Tick :=
  ⟨{a.site with pos := some s.pos},
    ⟨s.pos,zero,zero,Coverage.demand (ledger s) (hit s a)⟩⟩

def advance (s : State) (a : Part) (k : Key) : State :=
  ⟨s.pos + width a.source,(Coverage.pay (ledger s) (hit s a)).seen,s.key ++ k⟩

def word (bs : Octets.Bytes) (s : State) : Source → Option (List Bool)
  | .cursor w => some (BitSlice.slice bs s.pos w)
  | .saved x => x

def project (bs : Octets.Bytes) (s : State) (a : Part) :=
  (word bs s a.source).bind fun bits => Components.key bits a.columns

inductive Fault where
  | truncated (p : Nat)
  | region (p : Nat)
  | missing (site : Site)
  | domain (site : Site)

def fits (bs : Octets.Bytes) (cap : Nat) (s : State) (a : Part) :=
  s.pos + width a.source ≤ min cap (bs.length*8)

instance (bs : Octets.Bytes) (cap : Nat) (s : State) (a : Part) :
    Decidable (fits bs cap s a) := by unfold fits; infer_instance

def read (bs : Octets.Bytes) (cap : Nat) : List Part → State → Plan State Fault
  | [],s => .done (.ok s)
  | a :: rest,s =>
    if fits bs cap s a then .action (tick s a) fun _ =>
      match project bs s a with
      | none => .done (.error (.missing (tick s a).whereAt))
      | some k => if ObjectRows.within a.widths k then read bs cap rest (advance s a k)
        else .done (.error (.domain (tick s a).whereAt))
    else .done (.error (if cap < bs.length*8 then .region cap else .truncated (bs.length*8)))

inductive Evidence (bs : Octets.Bytes) (cap : Nat) :
    State → List Part → State → List Tick → Prop where
  | finish {s} : Evidence bs cap s [] s []
  | more {s a rest bits k t xs}
      (bound : fits bs cap s a)
      (get : word bs s a.source = some bits)
      (columns : Corresponds bits a.columns k)
      (domain : ObjectRows.within a.widths k = true)
      (next : Evidence bs cap (advance s a k) rest t xs) :
      Evidence bs cap s (a :: rest) t (tick s a :: xs)

theorem exact_read (bs : Octets.Bytes) (cap : Nat) (s t : State) (as_ : List Part)
    (xs : List Tick) :
    trace (read bs cap as_ s) = (xs,.ok t) ↔ Evidence bs cap s as_ t xs := by
  induction as_ generalizing s xs with
  | nil =>
    constructor
    · intro h
      obtain ⟨rfl,eq⟩ := Prod.mk.inj h
      obtain rfl := Except.ok.inj eq
      exact .finish
    · intro h; cases h; rfl
  | cons a rest ih =>
    constructor
    · intro h
      rw [read] at h
      split at h
      · rename_i ok
        rw [trace] at h
        cases proj : project bs s a with
        | none => simp [proj,trace] at h
        | some k =>
          obtain ⟨bits,get,key⟩ := Option.bind_eq_some_iff.mp proj
          cases dom : ObjectRows.within a.widths k with
          | false => simp [proj,dom,trace] at h
          | true =>
            simp only [proj,dom,if_true,Prod.mk.injEq] at h
            rw [← h.1]
            exact .more ok get ((Components.complete _ _ _).mp key) dom
              ((ih _ _).mp (Prod.ext rfl h.2))
      · simp [trace] at h
    · intro h
      cases h with
      | @more _ _ _ bits k _ ys bound get cols domain next =>
        have proj : project bs s a = some k :=
          Option.bind_eq_some_iff.mpr ⟨bits,get,(Components.complete _ _ _).mpr cols⟩
        simp only [read,if_pos bound,trace,proj,domain,if_true,(ih _ _).mpr next]

theorem paid (lim : Vector) (b c : Book) (bs : Octets.Bytes) (cap : Nat)
    (s t : State) (ps : List Part) :
    run lim b (read bs cap ps s) = (c,.done (.ok t)) ↔
    ∃ xs, Evidence bs cap s ps t xs ∧
      (∀ d, Prefixes.required b (xs.map Tick.cost) d ≤ lim d) ∧
      Prefixes.finish b (xs.map Tick.cost) = c := by
  rw [full]
  constructor
  · rintro ⟨ok,last,out⟩
    exact ⟨_,(exact_read _ _ _ _ _ _).mp (Prod.ext rfl out),ok,last⟩
  · rintro ⟨xs,ev,ok,last⟩
    rw [(exact_read _ _ _ _ _ _).mpr ev]
    exact ⟨ok,last,rfl⟩

theorem once {bs : Octets.Bytes} {cap : Nat} {s t : State} {ps : List Part} {xs : List Tick}
    (ev : Evidence bs cap s ps t xs) :
    t.pos = s.pos + (ps.map fun a => width a.source).sum ∧ xs.length = ps.length := by
  induction ev with
  | finish => simp
  | more _ _ _ _ _ ih => simp [ih.1,ih.2,advance,Nat.add_assoc]

theorem too_short (lim : Vector) (b : Book) (bs : Octets.Bytes) (cap : Nat) (s : State)
    (a : Part) (ps : List Part) (short : ¬ fits bs cap s a) :
    run lim b (read bs cap (a :: ps) s) =
      (b,.done (.error (if cap < bs.length*8 then .region cap else .truncated (bs.length*8)))) := by
  rw [read,if_neg short,run]

end Acquisition
