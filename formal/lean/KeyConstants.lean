import Expressions

namespace KeyConstants
open Vocabulary Expressions

/- Partial evaluation for static ObjectSet keys. Dynamic inputs stay
   dynamic. A computed integer must fit its promoted domain at every
   selected operation. The full tree is typed separately, including
   unselected branches. Short circuit does not observe their errors. -/
inductive Value where
  | dynamic
  | invalid
  | flag (b : Bool)
  | integer (signed : Bool) (x : Int)
  deriving DecidableEq

abbrev inRange (s : Bool) (v : Int) : Prop :=
  (s = true ∧ -(2^63 : Int) ≤ v ∧ v < 2^63) ∨ (s = false ∧ 0 ≤ v ∧ v < 2^64)

def checked (s : Bool) (v : Int) :=
  if inRange s v then
    Value.integer s v
  else .invalid

theorem exact_integer (s : Bool) (v x : Int) :
    checked s v = .integer s x ↔ inRange s v ∧ v = x := by
  by_cases h : inRange s v <;> simp [checked,h]

def arithmetic (s : Bool) (a b : Int) : Nat → Value
  | 0 => .flag (decide (a = b))
  | 1 => .flag (decide (a < b))
  | 5 => checked s (a+b)
  | 6 => checked s (a-b)
  | 7 => checked s (a*b)
  | 8 => if b ≠ 0 ∧ a % b = 0 then checked s (a/b) else .invalid
  | 9 => if s then .invalid else checked false (Int.ofNat (a.toNat &&& b.toNat))
  | _ => .invalid

theorem division (s : Bool) (a b x : Int) :
    arithmetic s a b 8 = .integer s x ↔
    b ≠ 0 ∧ a % b = 0 ∧ inRange s (a/b) ∧ a/b = x := by
  rw [arithmetic]
  split
  · rename_i ok
    rw [exact_integer]
    simp [ok.1,ok.2]
  · rename_i bad
    exact ⟨by intro h; contradiction,fun h => False.elim (bad ⟨h.1,h.2.1⟩)⟩

def operation : Nat → List Value → Value
  | 10,[.flag c,x,y] => if c then x else y
  | 10,[.dynamic,_,_] => .dynamic
  | 2,[.flag a,b] => if a then b else .flag false
  | 3,[.flag a,b] => if a then .flag true else b
  | 4,[.flag a] => .flag (!a)
  | 4,[.dynamic] => .dynamic
  | 0,[.flag a,.flag b] => .flag (a == b)
  | _,[.invalid,_] => .invalid
  | _,[.dynamic,_] => .dynamic
  | _,[_,.dynamic] => .dynamic
  | op,[.integer s a,.integer t b] => if s = t then arithmetic s a b op else .invalid
  | _,_ => .invalid

def term : Child → Value
  | (3,.atom (.unsigned v)) => checked false (Int.ofNat v)
  | (4,.atom (.signed v)) => checked true v
  | (5,.atom (.boolean b)) => .flag b
  | _ => .dynamic

def evaluate : Nat → Tree → Value
  | 0,_ => .invalid
  | _+1,.atom _ => .invalid
  | n+1,.node xs =>
    match classify (xs.filter fun p => decide (p.1 ≠ 10)) with
    | .term p => term p
    | .op code => operation code ((values xs 10).map (evaluate n))
    | .invalid => .invalid

def fits (w : Nat) : Value → Bool
  | .dynamic => true
  | .integer false v => decide (0 ≤ v ∧ v < 2^w)
  | _ => false

theorem bounded (w n : Nat) (t : Tree) :
    fits w (evaluate n t) = true ↔ evaluate n t = .dynamic ∨
    ∃ v : Int, evaluate n t = .integer false v ∧ 0 ≤ v ∧ v < 2^w := by
  cases evaluate n t with
  | integer s v => cases s <;> simp [fits]
  | _ => simp [fits]

def literal (v : Nat) : Tree := .node [(3,.atom (.unsigned v))]
def op (code : Nat) (args : List Tree) : Tree :=
  .node ((6,.atom (.code code)) :: args.map fun t => (10,t))

theorem folded_controls :
    let one := literal 1
    let zero := literal 0
    let addition := op 5 [one,one]
    let divideZero := op 8 [one,zero]
    evaluate 4 addition = .integer false 2 ∧
    fits 1 (evaluate 4 addition) = false ∧
    fits 2 (evaluate 4 addition) = true ∧
    evaluate 4 (op 6 [zero,one]) = .invalid ∧
    evaluate 4 (op 5 [literal (2^64-1),one]) = .invalid ∧
    evaluate 4 (op 8 [one,addition]) = .invalid ∧
    evaluate 4 (op 10 [op 1 [zero,one],addition,divideZero]) = .integer false 2 ∧
    evaluate 4 (op 10 [op 1 [one,zero],addition,divideZero]) = .invalid := by decide

end KeyConstants
