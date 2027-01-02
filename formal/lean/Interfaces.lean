import BasisCases
import ProbeLoop

namespace Interfaces
open Structure Basis WireLedger Budget Sequences

/- IR-P6, successful local action projection at fixed bindings.
   Drop failed traces, validations, probes, static metadata and slot
   operations. Retain primary data sites in order, the number of
   attempted iterations and the number of charged inner-boundary
   derivations. An acquisition used for a discriminator alone is not
   a primary data operation. No helper may silently run another plan.

   Empty sequences, absent or singleton results and non-executing
   dispositions contribute no data actions. Fold a child list with seq,
   and a finite set of alternatives with alt. A typed call is unary.
   A bound includes both its main child and the optional remainder.
   A repeat with at least one attempt may have ANY projected effects.
   This over-approximation even allows a different word on every call.
   Direct child edges cannot consume a sibling or run a second root.
   C10's private events are external to the local projection. -/
inductive Shape where
  | silent
  | data (site : Nat)
  | call (a : Shape)
  | seq (a b : Shape)
  | bound (body tail : Shape)
  | alt (a b : Shape)
  | loop (body : Shape)
  | external

def free (k : Kind) : Shape → Prop
  | .silent | .external => True
  | .data _ => k ≠ .c1
  | .call a => free k a
  | .seq a b => k ≠ .c2 ∧ free k a ∧ free k b
  | .bound a b => k ≠ .c3 ∧ free k a ∧ free k b
  | .alt a b => k ≠ .c4 ∧ free k a ∧ free k b
  | .loop a => k ≠ .c6 ∧ free k a

structure Word where
  data : List Nat
  attempts : Nat
  bounds : Nat
  deriving DecidableEq

def merge (x y : Word) : Word :=
  ⟨x.data ++ y.data,x.attempts+y.attempts,x.bounds+y.bounds⟩

def guarded (x y : Word) : Word :=
  {merge x y with bounds := x.bounds + y.bounds + 1}

inductive Emits : Shape → Word → Prop
  | empty : Emits .silent ⟨[],0,0⟩
  | foreign : Emits .external ⟨[],0,0⟩
  | primary {i} : Emits (.data i) ⟨[i],0,0⟩
  | call {a x} : Emits a x → Emits (.call a) x
  | seq {a b x y} : Emits a x → Emits b y → Emits (.seq a b) (merge x y)
  | bound {a b x y} : Emits a x → Emits b y → Emits (.bound a b) (guarded x y)
  | left {a b x} : Emits a x → Emits (.alt a b) x
  | right {a b x} : Emits b x → Emits (.alt a b) x
  | stop {a} : Emits (.loop a) ⟨[],0,0⟩
  | attempted {a w} : w.attempts > 0 → Emits (.loop a) w

def spine : Shape → List Nat
  | .data i => [i]
  | .seq a b => spine a ++ spine b
  | .call a => spine a
  | _ => []

variable {p : Shape} {w : Word}

theorem no_attempt (h : Emits p w) (absent : free .c6 p) : w.attempts = 0 := by
  induction h with
  | empty | foreign | primary => rfl
  | call _ ih => exact ih absent
  | seq _ _ ih jh | bound _ _ ih jh =>
    change _ + _ = 0
    rw [ih absent.2.1,jh absent.2.2]
  | left _ ih => exact ih absent.2.1
  | right _ ih => exact ih absent.2.2
  | stop | attempted => exact False.elim (absent.1 rfl)

theorem no_boundary (h : Emits p w) (absent : free .c3 p) (zero : w.attempts = 0) :
    w.bounds = 0 := by
  induction h with
  | empty | foreign | primary | stop => rfl
  | call _ ih => exact ih absent zero
  | seq _ _ ih jh =>
    simp only [merge] at zero ⊢
    rw [ih absent.2.1 (by omega),jh absent.2.2 (by omega)]
  | bound => exact False.elim (absent.1 rfl)
  | left _ ih => exact ih absent.2.1 zero
  | right _ ih => exact ih absent.2.2 zero
  | attempted => omega

theorem quiet (h : Emits p w) (a : w.attempts = 0) (b : w.bounds = 0) :
    (free .c1 p → w.data = []) ∧
    (free .c2 p → w.data.length ≤ 1) ∧
    (free .c4 p → w.data = spine p) := by
  induction h with
  | empty | foreign | primary | stop => simp [free,spine]
  | call _ ih => exact ih a b
  | seq _ _ ih jh =>
    simp only [merge] at a b ⊢
    obtain ⟨l,_,u⟩ := ih (by omega) (by omega)
    obtain ⟨r,_,v⟩ := jh (by omega) (by omega)
    refine ⟨fun s => ?_,fun s => False.elim (s.1 rfl),fun s => ?_⟩
    · rw [l s.2.1,r s.2.2]; rfl
    · rw [spine,u s.2.1,v s.2.2]
  | bound => simp [guarded] at b
  | left _ ih =>
    obtain ⟨l,m,_⟩ := ih a b
    exact ⟨fun s => l s.2.1,fun s => m s.2.1,fun s => False.elim (s.1 rfl)⟩
  | right _ ih =>
    obtain ⟨l,m,_⟩ := ih a b
    exact ⟨fun s => l s.2.2,fun s => m s.2.2,fun s => False.elim (s.1 rfl)⟩
  | attempted => omega

def bounds : List Dynamic.Event → Nat
  | [] => 0
  | .boundary _ :: xs => bounds xs + 1
  | _ :: xs => bounds xs

/- Resolve the operation role at each structural occurrence, before
   erasing any events. Distinct occurrences cannot alias a site id.
   Marker tests and transfers, peeks and selector-only reads retain I/O
   accounting but are not primary data operations. -/
inductive Role where
  | payload | probe | marker | selector
  deriving DecidableEq

def project (role : Nat → Role) (xs : List Dynamic.Event) : Word :=
  ⟨((sites xs).map Prod.fst).filter (fun i => role i == .payload),count xs,bounds xs⟩

def assigned (i : Nat) : Role := if i = 7 then .selector else .payload

theorem marker_roles (lim : Vector) (p : ProbeLoop.Plan) (role : Nat → Role)
    (probe : role p.probeId = .probe) (marker : role p.readId = .marker)
    (s u t : ProbeLoop.Cursor) (xs ys : List Dynamic.Event)
    (peek : ProbeLoop.peek lim p s = .ok u xs)
    (read : ProbeLoop.takeMarker lim p u = .ok t ys) :
    project role (xs ++ ys) = ⟨[],0,0⟩ := by
  obtain ⟨_,_,_,rfl⟩ := (success _ _ _ _ _ _ _).mp peek
  obtain ⟨_,_,_,rfl⟩ := (success _ _ _ _ _ _ _).mp read
  simp [project,sites,probe,marker,count,bounds]

def markerSample : ProbeLoop.Plan :=
  ⟨List.replicate 8 false,by decide,by decide,false,8,1,2,9⟩

theorem immediate_marker :
    let s : ProbeLoop.Cursor := ⟨0,8,(⟨[0#8],[]⟩,fun _ _ => false),Budget.initial⟩
    let result := ProbeLoop.receive BasisCases.limit markerSample (fun _ u => .ok u []) 0 0 s
    (match result with
    | .ok t xs => t.pos = 8 ∧ sites xs = [(1,8),(2,8)] ∧
        project (fun i => if i = 1 then .probe else .marker) xs = ⟨[],0,0⟩ ∧
        t.book.current .input = 1
    | .fail _ _ _ => False) := ⟨rfl,rfl,rfl,rfl⟩

def sample : Kind → Node View
  | .c4 => .pair 6 (BasisCases.get 7 1)
      (.choose 0 (fun v => v.1.value.head?) (BasisCases.get 1 7) (BasisCases.get 2 7))
  | k => BasisCases.witness k

def start (k : Kind) (bit : Bool) : State View Book :=
  if k = .c4 then
    ⟨0,8,(⟨[if bit then 128#8 else 0#8],[]⟩,fun _ _ => false),Budget.initial⟩
  else BasisCases.input (BasisCases.ceiling k) false

def observed (k : Kind) (bit : Bool) : Option Word :=
  match eval BasisCases.limit (sample k) (start k bit) with
  | .fail _ _ _ => none
  | .ok _ xs => some (project assigned xs)

theorem concrete :
    observed .c1 false = some ⟨[3],0,0⟩ ∧
    observed .c2 false = some ⟨[1,2],0,0⟩ ∧
    observed .c3 false = some ⟨[1],0,1⟩ ∧
    observed .c4 true = some ⟨[1],0,0⟩ ∧
    observed .c4 false = some ⟨[2],0,0⟩ ∧
    observed .c6 false = some ⟨[1],1,0⟩ := ⟨rfl,rfl,rfl,rfl,rfl,rfl⟩

theorem explicit_tail :
    Emits (.bound (.data 1) (.data 2)) ⟨[1,2],0,1⟩ ∧
    ¬ Emits (.bound (.data 1) (.data 2)) ⟨[1,2],0,0⟩ := by
  refine ⟨.bound .primary .primary,?_⟩
  intro h
  have impossible : 2 ≤ 1 := (quiet h rfl rfl).2.1 (by simp [free])
  omega

theorem separate (k : Kind) (q : Shape) (missing : free k q) :
    ¬ ∀ bit w, observed k bit = some w → Emits q w := by
  intro simulate
  obtain ⟨a,b,c,d,e,f⟩ := concrete
  cases k with
  | c1 =>
    have bad : [3] = ([] : List Nat) := (quiet (simulate _ _ a) rfl rfl).1 missing
    contradiction
  | c2 =>
    have bad : 2 ≤ 1 := (quiet (simulate _ _ b) rfl rfl).2.1 missing
    omega
  | c3 =>
    have bad : 1 = 0 := no_boundary (simulate _ _ c) missing rfl
    contradiction
  | c4 =>
    have x := (quiet (simulate _ _ d) rfl rfl).2.2 missing
    have y := (quiet (simulate _ _ e) rfl rfl).2.2 missing
    have bad : ([1] : List Nat) = [2] := x.trans y.symm
    exact (by decide : ([1] : List Nat) ≠ [2]) bad
  | c6 =>
    have bad : 1 = 0 := no_attempt (simulate _ _ f) missing
    contradiction

end Interfaces
