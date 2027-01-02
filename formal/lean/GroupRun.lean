import Members

namespace GroupRun
open Coverage Sequences BitSlice

/- §§4.4.4, 4.5.2 and 8.2. Start at a checked anchor with the active
   path selected. Absence is filtered before execution. Each active
   group emits one trace entry even when its bits form an empty list.
   The general geometry admits zero for sites that permit it. A loaded
   GROUP_BITS instance has positive width at most 64. -/
abbrev Spec := List Members.Cell
abbrev Event := GroupMask.Parts
abbrev Fault := Sum Access.Fault Members.Fault
abbrev Action := Step Access.Buffer Ledger Fault Event
abbrev St := Access.Entry

def validate (lim : Budget.Vector) (p : Nat) (cs : Spec) (m : Members.Mode) (b : Ledger) :=
  run (Members.checks lim p m cs) ⟨0,Members.width cs,(),b⟩

def read (lim : Budget.Vector) (maxPos : Nat) (cs : Spec) : Action := fun s =>
  match Access.step lim maxPos (.read (Members.width cs)) s with
  | .fail d b _ => .fail (.inl d) b []
  | .ok u _ =>
    match validate lim s.pos cs (.read u.staged.value) u.book with
    | .fail d b _ => .fail (.inr d) b []
    | .ok v parts => .ok {u with book := v.book} [parts]

def assemble (lim : Budget.Vector) (maxPos : Nat) (cs : Spec) : Action := fun s =>
  match validate lim s.pos cs .write s.book with
  | .fail d b _ => .fail (.inr d) b []
  | .ok u parts =>
    match Access.step lim maxPos (.write parts.flatten) {s with book := u.book} with
    | .fail d b _ => .fail (.inl d) b []
    | .ok t _ => .ok t [parts]

/- The declared group width is available before the first member.
   Do not use a speculative assembly to discover a missing extent. -/
def preflight (m : Nat) (cs : Spec) (s : St) : Option Access.Fault :=
  let e := min s.cap (s.staged.data.length*8)
  if s.pos ≤ m ∧ Members.width cs ≤ m-s.pos then
    if s.pos ≤ e ∧ Members.width cs ≤ e-s.pos then none else some (.region e)
  else some (.overflow s.pos)

def write (lim : Budget.Vector) (m : Nat) (cs : Spec) : Action := fun s =>
  match preflight m cs s with
  | some err => .fail (.inl err) s.book []
  | none => assemble lim m cs s

theorem preflight_iff (m : Nat) (cs : Spec) (s : St) :
    preflight m cs s = none ↔
      s.pos + Members.width cs ≤ m ∧ s.pos + Members.width cs ≤ s.cap ∧
      s.pos + Members.width cs ≤ s.staged.data.length*8 := by
  unfold preflight
  dsimp only
  split
  · split <;> simp <;> omega
  · simp; omega

theorem before_member (lim : Budget.Vector) (m : Nat) (cs : Spec) (s : St)
    (bad : m < s.pos + Members.width cs ∨
       min s.cap (s.staged.data.length*8) < s.pos + Members.width cs) :
    write lim m cs s =
      .fail (.inl (if m < s.pos + Members.width cs then .overflow s.pos
        else .region (min s.cap (s.staged.data.length*8)))) s.book [] := by
  unfold write preflight
  dsimp only
  by_cases h : m < s.pos + Members.width cs
  · rw [if_neg (by omega),if_pos h]
  · rw [if_pos (by omega),if_neg (by omega),if_neg h]

theorem preflight_controls (lim : Budget.Vector) :
    let site : FieldRun.Site := ⟨[1],lim,64,1⟩
    let nibble := Members.fixed site [true,false,false,false]
    let s : St := ⟨0,4,⟨[0#8],[]⟩,Coverage.initial⟩
    write lim 64 [nibble,nibble] s = .fail (.inl (.region 4)) s.book [] ∧
    write lim 7 [nibble,nibble] s = .fail (.inl (.overflow 0)) s.book [] := by
  exact ⟨rfl,rfl⟩

def job (lim : Budget.Vector) (maxPos : Nat) (d : Direction) (cs : Spec) : Action :=
  match d with
  | .input => read lim maxPos cs
  | .output => write lim maxPos cs

def Frame (d : Direction) (s t : St) (bits : List Bool) :=
  t.cap = s.cap ∧
  Adjacent.Frame s.staged.data t.staged.data s.pos bits.length s.cap t.pos ∧
  (d = .input → t.staged.data = s.staged.data) ∧
  slice t.staged.data s.pos bits.length = bits

theorem receive (lim : Budget.Vector) (m : Nat) (cs : Spec) (s t : St) (log : List Event)
    (ok : read lim m cs s = .ok t log) :
    ∃ parts, log = [parts] ∧ parts.length = cs.length ∧
      parts.flatten.length = Members.width cs ∧ Frame .input s t parts.flatten := by
  unfold read at ok
  split at ok
  · contradiction
  · rename_i u xs wire
    split at ok
    · contradiction
    · rename_i v parts good
      obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
      obtain ⟨_,size,len,_,_,full⟩ := Members.complete lim s.pos _ cs _ _ _ good
      have all := full u.staged.value rfl
      obtain ⟨fit,_,rfl,_⟩ := (Access.accepted _ _ _ _ _ _).mp wire
      have span : (slice s.staged.data s.pos (Members.width cs)).length = Members.width cs :=
        slice_size _ _ _ fit.2.2
      change parts.flatten = ((slice s.staged.data s.pos (Members.width cs)).drop 0).take
        (Members.width cs) at all
      rw [List.drop_zero,List.take_of_length_le (Nat.le_of_eq span)] at all
      refine ⟨parts,rfl,size,len,rfl,⟨?_,fit.2.1,fit.2.2,rfl,fun _ _ => rfl⟩,
        fun _ => rfl,?_⟩
      · rw [len] <;> rfl
      · rw [len]; exact all.symm

theorem send (lim : Budget.Vector) (m : Nat) (cs : Spec) (s t : St) (log : List Event)
    (ok : write lim m cs s = .ok t log) :
    ∃ parts, log = [parts] ∧ parts.length = cs.length ∧
      parts.flatten.length = Members.width cs ∧ Frame .output s t parts.flatten := by
  unfold write at ok
  split at ok
  · contradiction
  unfold assemble at ok
  split at ok
  · contradiction
  · rename_i u parts good
    split at ok
    · contradiction
    · rename_i v xs wire
      obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
      obtain ⟨_,size,len,_,_,_⟩ := Members.complete lim s.pos _ cs _ _ _ good
      obtain ⟨pos,_,saved,away,_⟩ :=
        SharedWord.sole_commit lim m parts _ _ _ parts.flatten
          ((Masks.pack_exact _ _).mpr (GroupMask.assigned parts)) wire
      obtain ⟨fit,_,rfl,_⟩ := (Access.accepted _ _ _ _ _ _).mp wire
      exact ⟨parts,rfl,size,len,rfl,
        ⟨pos,fit.2.1,fit.2.2,copy_size _ _ _,away⟩,by intro h; contradiction,saved⟩

theorem join (d : Direction) (s u t : St) (xs ys : List Bool)
    (a : Frame d s u xs) (b : Frame d u t ys) : Frame d s t (xs ++ ys) := by
  obtain ⟨cap,⟨pos,_,fit,size,away⟩,same,saved⟩ := a
  obtain ⟨cap',⟨pos',high,fit',size',away'⟩,same',saved'⟩ := b
  have stable := Adjacent.slice_agrees u.staged.data t.staged.data s.pos xs.length
    (by omega) size' (fun i _ hi => away' i (.inl (by omega)))
  refine ⟨cap'.trans cap,⟨by rw [List.length_append]; omega,by omega,by omega,
    size'.trans size,fun i h => (away' i (by omega)).trans (away i (by omega))⟩,
    fun h => (same' h).trans (same h),?_⟩
  rw [List.length_append]
  unfold slice
  rw [← Members.split_at,List.drop_drop,← pos]
  change slice t.staged.data s.pos xs.length ++ slice t.staged.data u.pos ys.length = _
  rw [stable,saved,saved']

def groups (lim : Budget.Vector) (m : Nat) (d : Direction) (cs : List Spec) :=
  cs.map (job lim m d)

def bits : List Event → List Bool
  | [] => []
  | e :: es => e.flatten ++ bits es

def extent : List Spec → Nat
  | [] => 0
  | c :: cs => Members.width c + extent cs

theorem series (lim : Budget.Vector) (m : Nat) (d : Direction) (cs : List Spec)
    (s t : St) (log : List Event) (inCap : s.pos ≤ s.cap) (inWire : s.pos ≤ s.staged.data.length*8)
    (ok : run (groups lim m d cs) s = .ok t log) :
    log.length = cs.length ∧ (bits log).length = extent cs ∧ Frame d s t (bits log) := by
  induction cs generalizing s log with
  | nil =>
    change Result.ok (D := Fault) s [] = Result.ok t log at ok
    obtain ⟨rfl,rfl⟩ := Result.ok.inj ok
    exact ⟨rfl,rfl,rfl,⟨rfl,inCap,inWire,rfl,fun _ _ => rfl⟩,fun _ => rfl,by simp [bits,slice]⟩
  | cons c cs ih =>
    change Sequences.bind (job lim m d c s) (run (groups lim m d cs)) = .ok t log at ok
    obtain ⟨u,xs,ys,left,right,rfl⟩ := (bind_ok_iff _ _ _ _).mp ok
    have localFrame : ∃ parts, xs = [parts] ∧ parts.length = c.length ∧
        parts.flatten.length = Members.width c ∧ Frame d s u parts.flatten := by
      cases d with
      | input => exact receive _ _ _ _ _ _ left
      | output => exact send _ _ _ _ _ _ left
    obtain ⟨parts,rfl,_,len,head⟩ := localFrame
    have ⟨cap,⟨_,fit,physical,size,_⟩,_⟩ := head
    obtain ⟨count,total,tail⟩ := ih u ys (by omega) (by omega) right
    refine ⟨?_,?_,join d s u t parts.flatten (bits ys) head tail⟩
    · simp [count]
    · simp [bits,extent,len,total]

theorem path (lim : Budget.Vector) (m : Nat) (d : Direction) (path : List (Option Spec))
    (s t : St) (log : List Event) (inCap : s.pos ≤ s.cap) (inWire : s.pos ≤ s.staged.data.length*8)
    (ok : run (groups lim m d (path.filterMap id)) s = .ok t log) :
    log.length = (path.filterMap id).length ∧ t.pos = s.pos + extent (path.filterMap id) ∧
    ∀ bit, s.pos ≤ bit → bit < t.pos →
      ∃ j, Masks.Claims (GroupMask.ranges s.pos log.flatten) bit j ∧
        ∀ k, Masks.Claims (GroupMask.ranges s.pos log.flatten) bit k → k = j := by
  have equal : ∀ es : List Event, bits es = es.flatten.flatten := by
    intro es
    induction es with
    | nil => rfl
    | cons x xs ih => simp [bits,ih]
  obtain ⟨count,len,_,⟨pos,_⟩,_⟩ := series _ _ _ _ _ _ _ inCap inWire ok
  rw [equal] at pos len
  refine ⟨count,by rw [pos,len],?_⟩
  intro bit lo hi
  rw [pos] at hi
  exact Masks.ownership (GroupMask.layout _ _) lo hi

theorem aborted (lim : Budget.Vector) (m : Nat) (d : Direction) (cs : List Spec)
    (s : St) (cause : Fault) (b : Ledger) (log : List Event)
    (bad : run (groups lim m d cs) s = .fail cause b log) :
    unwind s (run (groups lim m d cs) s) = {s with book := b} ∧
    ∃ left f right u xs ys,
      groups lim m d cs = left ++ f :: right ∧ Path left s u xs ∧
      f u = .fail cause b ys ∧ log = xs ++ ys := by
  rw [bad]
  exact ⟨rfl,(first_failure _ _ _ _ _).mp bad⟩

end GroupRun
