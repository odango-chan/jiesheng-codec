import InspectBridge

namespace InspectedList
open ActualInspect ActualProbe InputBudget Budget InspectBridge Receivers

/- ER-P3. Retain the complete irreversible ledger and the exact
   refusal. The pending diagnostic is hidden in this comparison,
   since the ordinary receiver has no prior fault. -/
abbrev Trace := Ledger × Option (Nat × Dim)

def observed (answer : Ledger × End) : Trace :=
  (answer.1,match answer.2 with
    | .refused p d => some (p,d)
    | _ => none)

def normal {X : Type} (answer : Ledger × Funding.Verdict X Error) : Trace :=
  (answer.1,match answer.2 with
    | .refused p d => some (p,d)
    | _ => none)

def continueAt (next : Ledger → Entry → Trace) : Ledger × Done → Trace
  | (b,.terminal) => (b,none)
  | (b,.refused p d) => (b,some (p,d))
  | (b,.kept x) => next b x

def close (next : Ledger → Entry → Ledger × End) : Reply → Ledger × End
  | (b,.error why) => (b,why)
  | (b,.ok x) => next b x

theorem inspection (next : Ledger → Entry → Ledger × End) (reply : Reply) :
    observed (close next reply) =
      continueAt (fun b x => observed (next b x)) (check reply) := by
  obtain ⟨b,v⟩ := reply
  cases v with
  | ok => rfl
  | error why => cases why <;> rfl

def step (next : Entry → Program NestedItems.ResultList) :
    Except Error (Receipt NestedItems.Value Unit) → Program NestedItems.ResultList
  | .error d => .reject d
  | .ok x => next x.item

theorem execution (lim : Vector) (s : Ledger) (op : Program (Receipt NestedItems.Value Unit))
    (next : Entry → Program NestedItems.ResultList) :
    normal (execute lim s (follow op (step next))) =
      continueAt (fun b x => normal (execute lim b (next x))) (ordinary (execute lim s op)) := by
  cases h : execute lim s op with
  | mk b v =>
    cases v with
    | refused j d =>
      rw [InspectBridge.refused _ _ _ _ _ _ _ h]
      rfl
    | result ret =>
      rw [resume _ _ _ _ _ _ h]
      cases ret <;> rfl

theorem same (r : Rule) (lim : Vector) (wire : Bits) (cap : Nat) (pending : Diagnosis.Fault)
    (k : Nat) (s : Ledger) (p : Nat) (xs : List Entry) (fit : cap ≤ CheckedWire.maximum) :
    observed (inspect r lim wire cap pending k s p xs) =
      normal (execute lim s (NestedItems.repeatList (site r wire) cap (minimum r)
        k xs.length p xs)) := by
  induction k generalizing s p xs with
  | zero =>
    rw [inspect,NestedItems.repeatList]
    split <;> rfl
  | succ k ih =>
    simp only [inspect,if_pos fit,NestedItems.repeatList]
    cases Counted.ceiling p cap 0 k (minimum r) with
    | none => rfl
    | some q =>
      by_cases room : minimum r ≤ q-p
      · simp only [if_pos room,call,execute]
        let e := NestedItems.charge xs.length p
        cases scan lim (Prefixes.release s.book (price s (NestedItems.charge xs.length p)))
            (price s (NestedItems.charge xs.length p)).demand order with
        | some => rfl
        | none =>
          let next := fun (b : Ledger) (x : Entry) =>
            if p + minimum r ≤ x.stop then
              inspect r lim wire cap pending k b x.stop (xs ++ [x])
            else (b,End.invalid (.invariant p))
          let more := fun (x : Entry) =>
            if p + minimum r ≤ x.stop then
              NestedItems.repeatList (site r wire) cap (minimum r) k (xs.length+1) x.stop (xs ++ [x])
            else Funding.Program.reject (.invariant p)
          change observed (close next (inspectAt r lim wire (advance s e) xs p q pending)) =
            normal (execute lim (advance s e)
              (follow (request (site r wire) xs.length p q ⟨xs,()⟩) (step more)))
          rw [inspection,execution,framed]
          have equiv : (fun b x => observed (next b x)) =
              (fun b x => normal (execute lim b (more x))) := by
            funext b x
            unfold next more
            split
            · simpa only [List.length_append,List.length_cons,List.length_nil] using
                ih b x.stop (xs ++ [x])
            · rfl
          rw [equiv]
      · simp only [if_neg room] <;> rfl

def root (r : Rule) (wire : Bits) (cap k p : Nat) :=
  RepeatCoverage.program r.sites wire 0 r.path p cap k

theorem refusal {X : Type} (a : Ledger × End) (b : Ledger × Funding.Verdict X Error)
    (h : observed a = normal b) (i : Nat) (d : Dim) :
    a.2 = .refused i d ↔ b.2 = .refused i d := by
  obtain ⟨s,x⟩ := a
  obtain ⟨t,y⟩ := b
  have eq := congrArg Prod.snd h
  cases x <;> cases y <;> simp [observed,normal] at eq ⊢ <;>
    obtain ⟨rfl,rfl⟩ := eq <;> rfl

theorem accounting (r : Rule) (lim : Vector) (wire : Bits) (cap : Nat)
    (pending : Diagnosis.Fault) (k : Nat) (s : Ledger) (p : Nat)
    (fit : cap ≤ CheckedWire.maximum) :
    let answer := inspect r lim wire cap pending k s p []
    let program := root r wire cap k p
    answer.1 = (execute lim s program).1 ∧ Exact s answer.1 (paid lim s program) ∧
    (∀ i d, answer.2 = .refused i d ↔ (execute lim s program).2 = .refused i d) := by
  have eq : observed (inspect r lim wire cap pending k s p []) =
      normal (execute lim s (root r wire cap k p)) := same _ _ _ _ _ _ _ _ _ fit
  have ledger : (inspect r lim wire cap pending k s p []).1 =
      (execute lim s (root r wire cap k p)).1 := congrArg Prod.fst eq
  refine ⟨ledger,?_,refusal _ _ eq⟩
  change Exact s (inspect r lim wire cap pending k s p []).1 _
  rw [ledger]
  exact all_paths _ _ _

end InspectedList
