import ItemWrites
import ProbeLoop

namespace MarkerCommit
open Budget Sequences

/- R3, §§4.7, 6 and 7. The C6 body and a mandatory parent-owned
   successor share one private output, physical ledger and ceiling.
   A fragment is an already selected bit payload. This execution
   charges its own physical attempt and the actual C1 output transfer.
   A failed body never invokes the outer window or tail check. -/
inductive Fault where
  | count (start : Nat)
  | empty (start : Nat)
  | collision (start : Nat)
  | access (cause : Access.Fault)

abbrev Bits := List Bool
abbrev Cursor := Access.Entry
abbrev Action := Step Access.Buffer Coverage.Ledger Fault Coverage.Hit
abbrev Reply := Result Access.Buffer Coverage.Ledger Fault Coverage.Hit

def put (lim : Vector) (p : ProbeLoop.Plan) (data : Bits) : Action := fun s =>
  match Access.step lim p.maxPos (.write data) s with
  | .ok t log => .ok t log
  | .fail err b log => .fail (.access err) b log

theorem put_ok (lim : Vector) (p : ProbeLoop.Plan) (data : Bits)
    (s t : Cursor) (log : List Coverage.Hit) :
    put lim p data s = .ok t log ↔
      Access.Fits p.maxPos s (.write data) ∧
      (∀ d, need s.book.book (Coverage.demand s.book (Access.hit s.pos (.write data))) d ≤ lim d) ∧
      t = Access.next s (.write data) ∧ log = [Access.hit s.pos (.write data)] := by
  rw [← Access.accepted]
  unfold put
  cases Access.step lim p.maxPos (.write data) s <;> simp

def attempt : Demand := ⟨fun d => if d = .instances then 1 else 0,zero⟩

def issue (s : Cursor) : Cursor :=
  {s with book := {s.book with book := commit s.book.book attempt}}

def one (lim : Vector) (p : ProbeLoop.Plan) (x : Bits) : Action := fun s =>
  match scan lim s.book.book attempt order with
  | some d => .fail (.access (.denied s.pos d)) s.book []
  | none =>
    if x.length = 0 then .fail (.empty s.pos) (issue s).book []
    else put lim p x (issue s)

def body (lim : Vector) (p : ProbeLoop.Plan) : List Bits → Action
  | [], s => .ok s []
  | x :: xs, s => bind (one lim p x s) (body lim p xs)

def windows (lim : Vector) (p : ProbeLoop.Plan) (items : List Bits) (start : Nat) :
    Action := fun s =>
  let verdict := Funding.actual lim s.book.book (ProbeLoop.validate p items start)
  let b := {s.book with book := verdict.1}
  match verdict.2 with
  | .result (.ok _) => .ok {s with book := b} []
  | .result (.error q) => .fail (.collision q) b []
  | .refused q d => .fail (.access (.denied q d)) b []

def transfer (lim : Vector) (p : ProbeLoop.Plan) (parent : Bool) : Action :=
  if p.parent = parent then put lim p p.marker else fun s => .ok s []

def close (lim : Vector) (p : ProbeLoop.Plan) : Action := fun s =>
  bind (transfer lim p false s) (transfer lim p true)

theorem once (lim : Vector) (p : ProbeLoop.Plan) (s : Cursor) :
    close lim p s = put lim p p.marker s := by
  cases h : p.parent <;> simp [close,transfer,h] <;>
    cases got : put lim p p.marker s <;> simp [Sequences.bind,Sequences.prepend,got]

def after (lim : Vector) (p : ProbeLoop.Plan) (xs : List Bits) (start : Nat) :
    Action := fun s => bind (windows lim p xs start s) (close lim p)

def send (lim : Vector) (p : ProbeLoop.Plan) (maximum : Nat) (xs : List Bits) : Action :=
  fun s => if xs.length ≤ maximum then bind (body lim p xs s) (after lim p xs s.pos)
    else .fail (.count s.pos) s.book []

theorem copy_join (bs : Octets.Bytes) (p : Nat) (x y : Bits) :
    BitSlice.copy bs p (x ++ y) =
      BitSlice.copy (BitSlice.copy bs p x) (p+x.length) y := by
  induction x generalizing bs p with
  | nil => rfl
  | cons b xs ih =>
    simp only [List.cons_append,BitSlice.copy,List.length_cons,ih]
    rw [show p+1+xs.length = p+(xs.length+1) by omega]

theorem written (lim : Vector) (p : ProbeLoop.Plan) (xs : List Bits)
    (s t : Cursor) (log : List Coverage.Hit)
    (ok : body lim p xs s = .ok t log) :
    (∀ x ∈ xs, 0 < x.length) ∧ t.pos = s.pos + xs.flatten.length ∧ t.cap = s.cap ∧
    t.staged.data = BitSlice.copy s.staged.data s.pos xs.flatten ∧
    t.staged.data.length = s.staged.data.length ∧
    t.book.book.current .instances = s.book.book.current .instances + xs.length := by
  induction xs generalizing s log with
  | nil =>
    obtain ⟨rfl,_⟩ := Result.ok.inj ok
    exact ⟨by simp,rfl,rfl,rfl,rfl,rfl⟩
  | cons x xs ih =>
    obtain ⟨u,ys,zs,first,rest,_⟩ := (bind_ok_iff _ _ _ _).mp ok
    unfold one at first
    split at first
    · contradiction
    · split at first
      · contradiction
      · rename_i nonzero
        obtain ⟨_,_,rfl,_⟩ := (put_ok _ _ _ _ _ _).mp first
        obtain ⟨pos,endPos,cap,data,len,bill⟩ := ih _ zs rest
        change t.pos = s.pos+x.length+xs.flatten.length at endPos
        change t.staged.data = BitSlice.copy (BitSlice.copy s.staged.data s.pos x)
          (s.pos+x.length) xs.flatten at data
        change t.staged.data.length = (BitSlice.copy s.staged.data s.pos x).length at len
        change t.book.book.current .instances =
          s.book.book.current .instances+1+xs.length at bill
        refine ⟨List.forall_mem_cons.mpr ⟨by omega,pos⟩,?_,cap,?_,?_,?_⟩
        · rw [List.flatten_cons,List.length_append]; omega
        · rw [List.flatten_cons,copy_join,data]
        · rw [len,BitSlice.copy_size]
        · rw [List.length_cons]; omega

theorem checked (lim : Vector) (p : ProbeLoop.Plan) (xs : List Bits) (start : Nat)
    (s t : Cursor) (log : List Coverage.Hit) (ok : windows lim p xs start s = .ok t log) :
    ∃ b, Funding.actual lim s.book.book (ProbeLoop.validate p xs start) =
        (b,.result (.ok ())) ∧
      t = {s with book := {s.book with book := b}} ∧ log = [] := by
  unfold windows at ok
  cases test : Funding.actual lim s.book.book (ProbeLoop.validate p xs start) with
  | mk b v =>
    rw [test] at ok
    cases v with
    | refused => contradiction
    | result ret =>
      cases ret with
      | error => contradiction
      | ok u =>
        obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
        exact ⟨b,rfl,rfl,rfl⟩

theorem committed (lim : Vector) (p : ProbeLoop.Plan) (maximum : Nat) (xs : List Bits)
    (s t : Cursor) (log : List Coverage.Hit)
    (ok : send lim p maximum xs s = .ok t log) :
    let payload := xs.flatten ++ p.marker
    xs.length ≤ maximum ∧ (∀ x ∈ xs, 0 < x.length) ∧
    Marker.seek p.marker maximum (xs.map List.length) payload 0 s.pos =
      .hit xs.length (s.pos+xs.flatten.length) ∧
    t.pos = s.pos + payload.length ∧ t.cap = s.cap ∧
    t.pos ≤ s.cap ∧ t.pos ≤ s.staged.data.length * 8 ∧ t.pos ≤ p.maxPos ∧
    t.book.book.current .instances = s.book.book.current .instances + xs.length ∧
    BitSlice.stream t.staged.data =
      (BitSlice.stream s.staged.data).take s.pos ++ (payload ++ (BitSlice.stream s.staged.data).drop t.pos) := by
  unfold send at ok
  split at ok
  · rename_i count
    obtain ⟨u,ys,zs,primary,tail,_⟩ := (bind_ok_iff _ _ _ _).mp ok
    obtain ⟨positive,whereAt,cap,data,len,inst⟩ := written _ _ _ _ _ _ primary
    obtain ⟨v,_,writes,checks,final,_⟩ := (bind_ok_iff _ _ _ _).mp tail
    obtain ⟨b,paid,rfl,_⟩ := checked _ _ _ _ _ _ _ checks
    obtain ⟨hit,_,_,same⟩ := ProbeLoop.send_marker_fit _ _ _ _ _ _ _ positive count paid
    rw [once] at final
    obtain ⟨fit,_,rfl,_⟩ := (put_ok _ _ _ _ _ _).mp final
    change u.pos+p.marker.length ≤ p.maxPos ∧ u.pos+p.marker.length ≤ u.cap ∧
      u.pos+p.marker.length ≤ u.staged.data.length * 8 at fit
    have fitAll : s.pos+(xs.flatten ++ p.marker).length ≤ s.staged.data.length * 8 := by
      rw [List.length_append]; omega
    have pos : u.pos + p.marker.length = s.pos + (xs.flatten ++ p.marker).length := by
      rw [List.length_append]; omega
    dsimp only
    refine ⟨count,positive,hit,pos,cap,?_,?_,fit.1,?_,?_⟩
    · exact Nat.le_trans fit.2.1 (Nat.le_of_eq cap)
    · exact Nat.le_trans fit.2.2 (Nat.le_of_eq (congrArg (· * 8) len))
    · exact same.trans inst
    · change BitSlice.stream (BitSlice.copy u.staged.data u.pos p.marker) =
        (BitSlice.stream s.staged.data).take s.pos ++
          ((xs.flatten ++ p.marker) ++ (BitSlice.stream s.staged.data).drop (u.pos+p.marker.length))
      rw [pos,data,whereAt,← copy_join]
      exact BitSlice.copy_frame _ _ _ fitAll
  · contradiction

theorem body_first (lim : Vector) (p : ProbeLoop.Plan) (n : Nat) (xs : List Bits)
    (s : Cursor) (err : Fault) (b : Coverage.Ledger) (log : List Coverage.Hit)
    (count : xs.length ≤ n) (failed : body lim p xs s = .fail err b log) :
    send lim p n xs s = .fail err b log := by
  rw [send,if_pos count,failed]
  rfl

theorem rollback (lim : Vector) (p : ProbeLoop.Plan) (n : Nat) (xs : List Bits)
    (s : Cursor) (err : Fault) (b : Coverage.Ledger) (log : List Coverage.Hit)
    (failed : send lim p n xs s = .fail err b log) :
    unwind s (send lim p n xs s) = {s with book := b} := by
  rw [failed]
  rfl

def stages (lim : Vector) (p : ProbeLoop.Plan) (n : Nat) (xs : List Bits)
    (s : Cursor) : Except Fault Nat :=
  match send lim p n xs s with
  | .ok t _ => .ok t.pos
  | .fail d _ _ => .error d

def tiny (parent : Bool) : ProbeLoop.Plan :=
  ⟨[true],by decide,by decide,parent,64,1,2,3⟩

def sample (cap : Nat) : Cursor :=
  ⟨0,cap,⟨[0#8],[]⟩,Coverage.initial⟩

theorem owner_control (parent : Bool) :
    let p := tiny parent
    stages (fun _ => 10) p 1 [] (sample 0) = .error (.access (.region 0)) ∧
    stages (fun _ => 10) p 1 [] (sample 1) = .ok 1 ∧
    stages (fun _ => 1) p 1 [] (sample 1) = .error (.access (.denied 0 .steps)) ∧
    stages (fun _ => 10) p 1 [[false]] (sample 1) = .error (.access (.region 1)) ∧
    stages (fun _ => 10) p 1 [[true]] (sample 1) = .error (.collision 0) ∧
    stages (fun _ => 0) p 1 [[true]] (sample 1) = .error (.access (.denied 0 .instances)) := by
  cases parent <;> exact ⟨rfl,rfl,rfl,rfl,rfl,rfl⟩

end MarkerCommit
