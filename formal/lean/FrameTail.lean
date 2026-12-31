import PrefixRun

namespace FrameTail
open Budget Comparisons PaidTail Decomposition Continuation PrefixRun Octets
open Funding (reference actual)

/- A-F2. The actor receives the admitted IgnoreSuffix policy for
   one target. The owner uses a separate, physically read length
   prefix. Neither an earlier nor a later assertion bounds this read.
   Discard work here is one step per bit. Storage is for evidence. -/
structure Target where
  frame : Envelope.Site
  units : 0 < frame.scale
  layout : Shape
  allocate : Nat
  live : Nat

def ticket (d : Target) (stop : Nat) (x : Output) : Site :=
  ⟨stop,stop-x.stop,d.allocate,d.live⟩

def close (bs : Bytes) (d : Target) (stop : Nat) (x : Output) : Effect :=
  if stop ≤ bs.length*8 then tail (ticket d stop x) x
  else .reject (.inner (.overrun stop))

def framed (bs : Bytes) (d : Target) (p : Nat) (s : Data) (w : Envelope.Window) : Effect :=
  plug (pass (close bs d w.stop))
    (run bs d.layout w.start w.stop (mark p d.frame.width s))

def target (bs : Bytes) (d : Target) (cap : Nat) : Child Data Reason := fun p s =>
  plug (pass (framed bs d p s)) (beginBox bs d.frame p cap s)

theorem unavailable (bs : Bytes) (d : Target) (stop : Nat) (x : Output)
    (lim : Vector) (b : Book) (missing : bs.length*8 < stop) :
    actual lim b (close bs d stop x) = (b,.result (.error (.inner (.overrun stop)))) := by
  rw [close,if_neg (Nat.not_le.mpr missing)]
  rfl

theorem stages {X Y D : Type} (op : Funding.Program X D) (k : X → Funding.Program Y D)
    (lim : Vector) (b c : Book) (y : Y) :
    actual lim b (plug (pass k) op) = (c,.result (.ok y)) ↔
      ∃ h x, actual lim b op = (h,.result (.ok x)) ∧
        actual lim h (k x) = (c,.result (.ok y)) := by
  rw [limited]
  cases actual lim b op with
  | mk h v =>
    cases v with
    | refused => simp [resume]
    | result x =>
      cases x <;> simp [resume,pass,actual,and_assoc]

theorem issued (bs : Bytes) (d : Target) (p cap : Nat) (s : Data)
    (lim : Vector) (b c : Book) (y : Output) :
    actual lim b (target bs d cap p s) = (c,.result (.ok y)) ↔
    ∃ h w j x,
      actual lim b (beginBox bs d.frame p cap s) = (h,.result (.ok w)) ∧
      actual lim h (run bs d.layout w.start w.stop (mark p d.frame.width s)) =
        (j,.result (.ok x)) ∧
      actual lim j (close bs d w.stop x) = (c,.result (.ok y)) := by
  rw [target,stages]
  constructor
  · rintro ⟨h,w,head,body⟩
    obtain ⟨j,x,tr,fin⟩ := (stages _ _ _ _ _ _).mp body
    exact ⟨h,w,j,x,head,tr,fin⟩
  · rintro ⟨h,w,j,x,head,tr,fin⟩
    exact ⟨h,w,head,(stages _ _ _ _ _ _).mpr ⟨j,x,tr,fin⟩⟩

theorem closed (bs : Bytes) (d : Target) (stop : Nat) (x y : Output)
    (lim : Vector) (b c : Book)
    (ok : actual lim b (close bs d stop x) = (c,.result (.ok y))) :
    x.stop ≤ stop ∧ stop ≤ bs.length*8 ∧ y.stop = stop ∧
    y.data.prefixValue = x.data.prefixValue ∧ Covers x.data y.data x.stop stop ∧
    y.data.records = if x.stop = stop then x.data.records
      else x.data.records ++ [⟨x.stop,stop,none⟩] := by
  rw [close] at ok
  split at ok
  · rename_i avail
    obtain ⟨fit,last,_,tr,recs⟩ :=
      CheckedTail.closes _ _ _ ((Funding.result_iff _ _ _ _ _).mp ok).2.2
    change x.stop ≤ stop at fit
    refine ⟨fit,avail,last,tr,?_,recs⟩
    by_cases same : x.stop = stop
    · have eq : x.stop = (ticket d stop x).stop := same
      rw [tail,if_pos (Nat.le_of_eq eq),if_pos eq,actual] at ok
      obtain rfl := Except.ok.inj (Funding.Verdict.result.inj (Prod.mk.inj ok).2)
      intro i
      exact ⟨Or.inl,fun h => h.resolve_right (by rintro ⟨j,_,_,_⟩; omega)⟩
    · have short : x.stop < (ticket d stop x).stop := Nat.lt_of_le_of_ne fit same
      obtain ⟨_,_,rfl⟩ := (saved _ _ _ _ _ _ short).mp ok
      intro i
      simp [save,Coverage.paid_seen,Coverage.touches,access,ticket,Nat.add_sub_of_le fit]
  · simp [actual] at ok

theorem consumed (bs : Bytes) (d : Target) (p cap : Nat) (s : Data)
    (lim : Vector) (b c : Book) (y : Output)
    (ok : actual lim b (target bs d cap p s) = (c,.result (.ok y))) :
    ∃ w q, Envelope.read d.frame p cap bs = some w ∧
      Reads bs d.layout w.start y.data.prefixValue q ∧ q ≤ y.stop ∧
      y.stop = w.stop ∧ y.stop + d.frame.reserve ≤ cap ∧ y.stop ≤ bs.length*8 ∧
      Covers s y.data p y.stop ∧
      y.data.records = if q = y.stop then s.records else s.records ++ [⟨q,y.stop,none⟩] := by
  obtain ⟨h,w,j,x,head,body,fin⟩ := (issued _ _ _ _ _ _ _ _ _).mp ok
  have read := (opened _ _ _ _ _ _ d.units).mp ((Funding.result_iff _ _ _ _ _).mp head).2.2
  obtain ⟨_,start,_,_,_,_,_,bound,_,_⟩ := (Envelope.read_exact _ _ _ _ _ d.units).mp read
  obtain ⟨prefixRead,_,prev,inner⟩ := PrefixRun.sound _ _ _ _ _ _ ((Funding.result_iff _ _ _ _ _).mp body).2.2
  obtain ⟨fit,avail,last,tr,outer,recs⟩ := closed _ _ _ _ _ _ _ _ fin
  have entry : Covers s (mark p d.frame.width s) p w.start := by
    rw [start]
    exact marked _ _ _
  have low := (extent prefixRead).1
  have full := join _ _ _ _ _ _ entry inner (by omega) (by omega)
  refine ⟨w,x.stop,read,?_⟩
  rw [last,tr,recs,prev]
  exact ⟨prefixRead,fit,rfl,bound,avail,join _ _ _ _ _ _ full outer (by omega) fit,rfl⟩

/- The target may precede or follow its carrier. Check the final
   journal and also retain the actual target return before a later
   sibling can replace the most recent value slot. -/
theorem journal (bs : Bytes) (d : Target) (cap i : Nat) (rs : List Returns.Binding)
    (rest : List (Child Data Reason)) (s z : Exit Data) (lim : Vector) (b c : Book)
    (ok : actual lim b (schedule rs i (target bs d cap :: rest) s) = (c,.result (.ok z))) :
    ∃ h t w q, actual lim b (step rs i s (target bs d cap)) = (h,.result (.ok t)) ∧
      actual lim h (schedule rs (i+1) rest t) = (c,.result (.ok z)) ∧
      Envelope.read d.frame s.pos cap bs = some w ∧
      Reads bs d.layout w.start t.data.prefixValue q ∧ q ≤ t.pos ∧
      t.pos = w.stop ∧ t.pos + d.frame.reserve ≤ cap ∧ t.pos ≤ bs.length*8 ∧
      Covers s.data t.data s.pos t.pos ∧
      (t.data.records = if q = t.pos then s.data.records else
        s.data.records ++ [⟨q,t.pos,none⟩]) ∧
      (z.history i).start = s.pos ∧ (z.history i).stop = t.pos ∧
      ∀ r ∈ rs, r.target = i → r.carrier < i+1+rest.length → 0 < r.unit →
        t.pos = s.pos + (z.history r.carrier).value*r.unit := by
  obtain ⟨t,h,first,more⟩ := (sequential _ _ _ _ _ _ _ _ _).mp ok
  obtain ⟨start,last,_,_⟩ := cursor _ _ _ _ _ _ _ _ first
  have old := (history _ _ _ _ _ _ _ _ more).1 i (by omega)
  have done := (history _ _ _ _ _ _ _ _ ok).2
  obtain ⟨j,y,paid,rfl,_⟩ := (step_ok _ _ _ _ _ _ _ _).mp first
  obtain ⟨w,q,read,body,fit,stop,bound,avail,mask,records⟩ := consumed _ _ _ _ _ _ _ _ _ paid
  refine ⟨h,_,w,q,first,more,read,body,fit,stop,bound,avail,mask,records,?_,?_,?_⟩
  · rw [old]; exact start
  · rw [old]; exact last
  · intro r mem here earlier unit
    have matched := done r mem (by omega) (by rw [List.length_cons]; omega) unit
    rw [here,old,last,start] at matched
    exact matched

theorem child_failed (bs : Bytes) (d : Target) (cap i : Nat) (rs : List Returns.Binding)
    (rest : List (Child Data Reason)) (s : Exit Data) (lim : Vector) (b h c : Book)
    (w : Envelope.Window) (err : Comparisons.Fault Reason)
    (head : actual lim b (beginBox bs d.frame s.pos cap s.data) = (h,.result (.ok w)))
    (bad : actual lim h (run bs d.layout w.start w.stop (mark s.pos d.frame.width s.data)) =
      (c,.result (.error err))) :
    actual lim b (schedule rs i (target bs d cap :: rest) s) = (c,.result (.error err)) := by
  apply no_bypass
  rw [step]
  apply forward_failure
  rw [target,pass_to_parent _ _ _ _ _ _ head,framed]
  exact forward_failure _ _ _ _ _ _ bad

theorem denied (bs : Bytes) (d : Target) (cap i : Nat) (rs : List Returns.Binding)
    (rest : List (Child Data Reason)) (s : Exit Data) (lim : Vector) (b h c : Book)
    (w : Envelope.Window) (x : Output) (dim : Dim)
    (head : actual lim b (beginBox bs d.frame s.pos cap s.data) = (h,.result (.ok w)))
    (body : actual lim h (run bs d.layout w.start w.stop (mark s.pos d.frame.width s.data)) =
      (c,.result (.ok x)))
    (short : x.stop < w.stop)
    (cut : scan lim c (fee (ticket d w.stop x) x).demand order = some dim) :
    actual lim b (schedule rs i (target bs d cap :: rest) s) = (c,.refused x.stop dim) := by
  have read := (opened _ _ _ _ _ _ d.units).mp ((Funding.result_iff _ _ _ _ _).mp head).2.2
  obtain ⟨_,_,_,_,_,_,_,_,avail,_⟩ := (Envelope.read_exact _ _ _ _ _ d.units).mp read
  rw [schedule,step]
  apply no_catch
  apply no_catch
  rw [target,pass_to_parent _ _ _ _ _ _ head,framed,pass_to_parent _ _ _ _ _ _ body,
    close,if_pos avail]
  exact PaidTail.refused _ _ _ _ _ short cut

def sample : Target := ⟨Envelope.octet,by decide,.raw 8,0,0⟩

def exampleRun (wire : Bytes) (early : Bool) (limit : Nat) :=
  let scalar := CheckedTail.octet wire 32
  let owner := target wire sample 32
  let script := if early then schedule [⟨0,1,8⟩] 0 [scalar,owner] CheckedTail.start
    else schedule [⟨1,0,8⟩] 0 [owner,scalar] CheckedTail.start
  actual (fun dim => if dim = .steps then limit else 4) Budget.initial script

theorem controls :
    let before := [3#8,2#8,7#8,255#8]
    let after := [2#8,7#8,255#8,3#8]
    let view := fun r : Book × Funding.Verdict (Exit Data) (Comparisons.Fault Reason) =>
      match r.2 with
      | .result (.ok t) => some (t.pos,t.data.records.map (fun x => (x.first,x.stop)))
      | _ => none
    view (exampleRun before true 38) = some (32,[(24,32)]) ∧
    view (exampleRun after false 38) = some (32,[(16,24)]) ∧
    (exampleRun [2#8,7#8,255#8,2#8] false 38).2 = .result (.error (.length 24)) ∧
    (exampleRun before true 36).2 = .refused 24 .steps ∧
    (exampleRun before true 37).2 = .refused 32 .steps ∧
    (actual (fun _ => 50) Budget.initial (target [1#8] sample 16 0 CheckedTail.start.data)).2 =
      .result (.error (.inner (.overrun 0))) :=
  ⟨rfl,rfl,rfl,rfl,rfl,rfl⟩

end FrameTail
