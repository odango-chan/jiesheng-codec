import WireLedger

namespace BasisCases
open Structure Budget Sequences Basis WireLedger

/- IR-P6 at local transfer points after common entry and fact costs.
   The two contexts differ only in an acquired guard fact. Observations
   are local primary effects and attempts. Equality of all observable
   prefixes necessarily preserves this projection. -/
def limit : Vector := fun _ => 64

def input (cap : Nat) (yes : Bool) : State View Book :=
  ⟨0,cap,(⟨[31#8,0#8,0#8],[yes]⟩,fun _ _ => false),Budget.initial⟩

def observe (cap : Nat) (yes : Bool) (p : Node View) : Option (Hits × Nat) :=
  match eval limit p (input cap yes) with
  | .fail _ _ _ => none
  | .ok _ xs => some (sites xs,count xs)

theorem necessary {cap n : Nat} {yes : Bool} {p : Node View} {xs : Hits}
    (h : observe cap yes p = some (xs,n)) :
    Trace (shape p) cap xs n := by
  unfold observe at h
  cases a : eval limit p (input cap yes) with
  | fail => simp [a] at h
  | ok t ys =>
    rw [a] at h
    obtain ⟨rfl,rfl⟩ := Prod.mk.inj (Option.some.inj h)
    exact projection limit p _ _ _ (Nat.zero_le _) a

def get (i w : Nat) := primary limit 24 i (.read w)
def writer := primary limit 24 3 (.write [true,false,true])
def pair := Node.pair 0 (get 1 3) (get 2 5)
def limited := Node.region 0 ⟨0,0,8,2,255,0⟩ (get 1 16)
def branch := Node.choose 0 (fun s : View => s.1.value.headD false) (get 1 8) (get 2 8)
def counted := Node.many 0 0 8 (fun _ => 1) (get 1 8)

def output : Option Octets.Bytes :=
  match eval limit writer (input 8 false) with
  | .fail _ _ _ => none
  | .ok t _ => some t.staged.1.data

theorem actual :
    output = some [191#8,0#8,0#8] ∧
    observe 8 false writer = some ([(3,8)],0) ∧
    observe 8 false pair = some ([(1,8),(2,8)],0) ∧
    observe 24 false limited = some ([(1,16)],0) ∧
    observe 8 true branch = some ([(1,8)],0) ∧
    observe 8 false branch = some ([(2,8)],0) ∧
    observe 8 false counted = some ([(1,8)],1) := by
  exact ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

def witness : Kind → Node View
  | .c1 => writer
  | .c2 => pair
  | .c3 => limited
  | .c4 => branch
  | .c6 => counted

def ceiling : Kind → Nat
  | .c3 => 24
  | _ => 8

theorem restricted (k : Kind) (p : Node View) (free : without k (shape p)) :
    ¬ ∀ bit, observe (ceiling k) bit p = observe (ceiling k) bit (witness k) := by
  intro same
  obtain ⟨_,a,b,c,d,e,f⟩ := actual
  cases k with
  | c1 => exact Basis.c1.2 ⟨_,free,necessary ((same false).trans a)⟩
  | c2 => exact Basis.c2.2 ⟨_,free,necessary ((same false).trans b)⟩
  | c3 => exact Basis.c3.2 ⟨_,free,necessary ((same false).trans c)⟩
  | c4 => exact Basis.c4.2.2 ⟨_,free,necessary ((same true).trans d),
      necessary ((same false).trans e)⟩
  | c6 => exact Basis.paid_witness.2 ⟨_,free,necessary ((same false).trans f)⟩

end BasisCases
