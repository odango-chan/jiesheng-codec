import WireLedger

namespace WireCycles
open Sequences Budget Coverage WireLedger BitSlice Octets

/- §7.1–3. The same abstract bits used by ByteSpan are produced and
   consumed by the checked byte jobs. Packing describes their logical
   content, and does not request another runtime allocation. -/
theorem bytes_in (lim : Vector) (m n : Nat) (s t : Access.Entry) (xs : List Hit)
    (ok : Access.step lim m (.getBytes n) s = .ok t xs) :
    t.book.book.current .steps = s.book.book.current .steps + n ∧
    ∃ data : Bytes, data.length = n ∧ stream data = t.staged.value ∧
      decode s.staged.data s.pos (8*n) s.cap = some (⟨8*n,data⟩,t.pos) := by
  obtain ⟨fit,_,rfl,_⟩ := (Access.accepted _ _ _ _ _ _).mp ok
  let bits := slice s.staged.data s.pos (8*n)
  have len : bits.length = 8*n := slice_size _ _ _ fit.2.2
  have bytes : (pack bits).data.length = n := by
    rw [(packed bits).2.1,len]
    unfold count
    split <;> omega
  have wire : stream (pack bits).data = bits := by
    rw [(packed bits).2.2,len,((storage (8*n)).2.2).mpr (by omega)]
    simp
  refine ⟨rfl,(pack bits).data,bytes,wire,(ByteSpan.preserved _ _ _ _ _ _).mpr ?_⟩
  exact ⟨fit.2.1,fit.2.2,rfl,bytes,wire.trans (ByteSpan.saved_slice _ _ _ fit.2.2)⟩

theorem bytes_out (lim : Vector) (m : Nat) (data : Bytes)
    (s t : Access.Entry) (xs : List Hit)
    (ok : Access.step lim m (.putBytes data) s = .ok t xs) :
    t.book.book.current .steps = s.book.book.current .steps + data.length ∧
    encode s.staged.data s.pos (8*data.length) s.cap ⟨8*data.length,data⟩ =
      some (t.staged.data,t.pos) := by
  obtain ⟨fit,_,rfl,_⟩ := (Access.accepted _ _ _ _ _ _).mp ok
  have len : (stream data).length = 8*data.length :=
    (view_size data).trans (Nat.mul_comm _ _)
  refine ⟨rfl,(ByteSpan.transmitted _ _ _ _ _ _ _).mpr ⟨fit.2.1,fit.2.2,rfl,rfl,?_⟩⟩
  have h := copy_frame s.staged.data s.pos (stream data) (by rw [len]; exact fit.2.2)
  rw [len] at h
  exact h

/- Each successful counted iteration uses its actual entry and the
   width from Dynamic.Calls, including zero progress at a counted site.
   Recover the physical ledger from these occurrences. -/
def visits (jobs : Nat → Access.Job) : List Nat → Nat → Nat → List Hit
  | [],_,_ => []
  | w :: ws,i,p => Access.hit p (jobs i) :: visits jobs ws (i+1) (p+w)

def Mirrors (s : State View Book) (z : Ledger) :=
  s.staged.2 = z.seen ∧ (∀ d, s.book.current (dim d) = z.book.current (dim d)) ∧
  s.book.current .steps = z.book.current .steps

theorem one_iteration (s : State View Book) (z : Ledger) (old : Mirrors s z)
    (j : Access.Job) (i q : Nat) :
    let u := leave (Access.next (enter (Dynamic.narrow s (.instanceAt i s.pos) q)) j)
    Mirrors {u with cap := s.cap} (pay z (Access.hit s.pos j)) ∧
    u.book.current .instances = s.book.current .instances + 1 := by
  let l := (enter (Dynamic.narrow s (.instanceAt i s.pos) q)).book
  let h := Access.hit s.pos j
  have seen : l.seen = z.seen := old.1
  have fee : fresh l h = fresh z h := by simp only [fresh,SliceStep.fresh,seen]
  have left : ∀ d, l.book.current (dim d) = z.book.current (dim d) := by
    intro d
    cases d with
    | input => exact old.2.1 .input
    | output => exact old.2.1 .output
  refine ⟨⟨?_,?_,?_⟩,rfl⟩
  · change (pay l h).seen = (pay z h).seen
    simp only [pay,seen]
  · intro d
    change (pay l h).book.current (dim d) = (pay z h).book.current (dim d)
    rw [debit,debit,left,fee]
  · exact congrArg (fun x => x + h.work) old.2.2

theorem along (lim : Vector) (m site suffix a : Nat) (jobs : Nat → Access.Job)
    (ws : List Nat) (i : Nat) (s t : State View Book) (xs : List Dynamic.Event)
    (z : Ledger) (old : Mirrors s z)
    (calls : Dynamic.Calls lim suffix a (fun k => action lim m site (jobs k)) ws i s t xs) :
    Mirrors t (finish z (visits jobs ws i s.pos)) ∧
    t.book.current .instances = s.book.current .instances + ws.length := by
  induction ws generalizing i s xs z with
  | nil =>
    rw [Dynamic.Calls] at calls
    obtain ⟨rfl,_⟩ := calls
    exact ⟨old,rfl⟩
  | cons w ws ih =>
    rw [Dynamic.Calls] at calls
    obtain ⟨q,u,ys,zs,_,_,child,pos,_,rest,_⟩ := calls
    have eq := ((success _ _ _ _ _ _ _).mp child).2.2.1
    have first := one_iteration s z old (jobs i) i q
    dsimp only at first
    rw [← eq] at first
    have recursed := ih (i+1) _ zs _ first.1 rest
    change Mirrors t (finish (pay z (Access.hit s.pos (jobs i))) (visits jobs ws (i+1) u.pos)) ∧
      t.book.current .instances = u.book.current .instances + ws.length at recursed
    rw [pos,first.2] at recursed
    exact ⟨recursed.1,by rw [List.length_cons]; omega⟩

theorem counted (lim : Vector) (m site suffix a : Nat) (jobs : Nat → Access.Job)
    (n i : Nat) (s t : State View Book) (xs : List Dynamic.Event)
    (ok : Dynamic.counted lim suffix a (fun k => action lim m site (jobs k))
      n i s = .ok t xs) :
    ∃ ws : List Nat, ws.length = n ∧ t.pos = s.pos + ws.sum ∧
      t.book.current .instances = s.book.current .instances + n ∧
      let hits := visits jobs ws i s.pos
      let z := (enter s).book
      t.staged.2 = (finish z hits).seen ∧
      t.book.current .steps = (finish z hits).book.current .steps ∧
      ∀ d, t.book.current (dim d) = s.book.current (dim d) + (charges d z hits).length ∧
        (charges d z hits).Nodup := by
  obtain ⟨ws,len,_,_,calls⟩ := (Dynamic.paid_path _ _ _ _ _ _ _ _ _).mp ok
  obtain ⟨trace,instances⟩ := along lim m site suffix a jobs ws i s t xs (enter s).book
    ⟨rfl,fun _ => rfl,rfl⟩ calls
  rw [len] at instances
  exact ⟨ws,len,(Dynamic.call_endpoint _ _ _ _ _ _ _ _ _ calls).1,instances,
    trace.1,trace.2.2,fun d => ⟨(trace.2.1 d).trans (cumulative _ _ d),once _ _ _⟩⟩

def exampleState : Access.Entry :=
  ⟨7,16,⟨[0#8,128#8],[]⟩,Coverage.initial⟩

def limit (n : Nat) : Vector := fun d => if d = .input then n else 64

def attempt (n : Nat) : Access.Action :=
  run [Access.step (limit n) 16 (.peek 0 2),Access.step (limit n) 16 (.read 2),
    Access.step (limit n) 24 (.read 8)]

theorem retry_control :
    let s := exampleState
    let t := unwind s (attempt 2 s)
    let u := Access.last (Access.step (limit 2) 16 (.read 2) t)
    attempt 1 s = .fail (.denied 7 .input) s.book [] ∧
    attempt 2 s = .fail (.truncated 16) t.book
      [Access.hit 7 (.peek 0 2),Access.hit 7 (.read 2)] ∧
    t.pos = 7 ∧ t.staged = s.staged ∧ t.book.book.current .input = 2 ∧
    t.book.book.current .steps = 4 ∧
    u.book.current .input = 2 ∧ u.book.current .steps = 6 :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl,rfl,rfl⟩

theorem overflow_before_truncation :
    let s := exampleState
    let ops := [Access.step (limit 2) 16 (.peek 0 2), Access.step (limit 2) 16 (.read 2),
      Access.step (limit 2) 16 (.read 8)]
    run ops s = .fail (.overflow 9) (unwind s (run ops s)).book
      [Access.hit 7 (.peek 0 2),Access.hit 7 (.read 2)] := rfl

end WireCycles
