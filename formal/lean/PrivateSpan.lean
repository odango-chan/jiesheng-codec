import PrivateCall

namespace PrivateSpan
open Budget Coverage Metered DelegateRules PrivateCall CoveredHandoff

/- §4.11. The external environment has already supplied a resolved
   binding with pure or isolated effects. The measurement result
   stays private and fixes the token of the second pass. Only the
   second pass holds an interval of the parent output. -/
variable {A T : Type} {w : Nat}

def site (c : Contract) (path : List Nat) (n : Nat) : Handoff.Site :=
  ⟨path,n,cap c⟩

def update (s : Entry) (b : Book) : Entry :=
  {s with book := {s.book with book := b}}

def producer (c : Contract) (codec : Codec A T w) (input : A) (token : T)
    (_ : List Bool) (budget : Vector) :=
  inspect c (codec.produce input token budget)

inductive Stage (T : Type) where
  | stopped (m : Delegate.Result T)
  | written (m : Delegate.Result T) (reply : CoveredHandoff.Reply)

def both (lim : Vector) (c : Contract) (path : List Nat) (s : Entry)
    (codec : Codec A T w) (x : A) : Stage T :=
  let m := PrivateCall.run lim c s.book.book s.pos w (codec.measure x)
  match m.verdict with
  | .staged token => .written m (send lim (site c path w) (producer c codec x token)
      (update s m.book))
  | _ => .stopped m

theorem passes (lim : Vector) (c : Contract) (path : List Nat) (s : Entry)
    (codec : Codec A T w) (x : A) (m : Delegate.Result T) (r : CoveredHandoff.Reply) :
    both lim c path s codec x = .written m r ↔
      PrivateCall.run lim c s.book.book s.pos w (codec.measure x) = m ∧
      ∃ token, m.verdict = .staged token ∧
        send lim (site c path w) (producer c codec x token) (update s m.book) = r := by
  constructor
  · intro h
    unfold both at h
    dsimp only at h
    split at h
    · rename_i token eq
      obtain ⟨rfl,rfl⟩ := Stage.written.inj h
      exact ⟨rfl,token,eq,rfl⟩
    · contradiction
  · rintro ⟨rfl,token,h,rfl⟩
    simp only [both,h]

theorem evidence (lim : Vector) (c : Contract) (path : List Nat) (s : Entry)
    (codec : Codec A T w) (x : A) (m : Delegate.Result T) (r : CoveredHandoff.Reply)
    (ok : both lim c path s codec x = .written m r) :
    ∃ token xs, (codec.measure x (cap c)).reply = .success w token ∧
      (codec.measure x (cap c)).evidence = some xs ∧ Spend.Path initial xs ∧
      (∀ d, Prefixes.required initial xs d ≤ cap c d) ∧
      send lim (site c path w) (producer c codec x token) (update s m.book) = r := by
  obtain ⟨rfl,token,staged,sendOK⟩ := (passes _ _ _ _ _ _ _ _).mp ok
  obtain ⟨_,⟨xs,eq,legal,fit⟩,good⟩ := (returned _ _ _ _ _ _ _).mp staged
  exact ⟨token,xs,good,eq,legal,fit,sendOK⟩

theorem denial (lim : Vector) (c : Contract) (path : List Nat) (s : Entry)
    (codec : Codec A T w) (x : A) (m : Delegate.Result T) (token : T)
    (paid : PrivateCall.run lim c s.book.book s.pos w (codec.measure x) = m)
    (yes : m.verdict = .staged token) (fit : Fits (site c path w) s)
    (d : Dim) (cut : scan lim m.book
      (total (update s m.book) (region (site c path w) (update s m.book) .output) (cap c))
      order = some d) :
    both lim c path s codec x = .written m
      (.fail (.exhausted path s.pos d) (update s m.book).book []) := by
  refine (passes _ _ _ _ _ _ _ _).mpr ⟨paid,token,yes,?_⟩
  exact CoveredHandoff.denied lim (site c path w) .output
    (Handoff.encode w (producer c codec x token)) (update s m.book) fit d cut

theorem copied (lim : Vector) (c : Contract) (path : List Nat) (s t : Entry)
    (codec : Codec A T w) (x : A) (m : Delegate.Result T) (log : List Handoff.Log)
    (ok : both lim c path s codec x = .written m (.ok t log)) :
    t.pos = s.pos + w ∧ t.pos ≤ s.cap ∧
      ∃ bits : List Bool, bits.length = w ∧
        BitSlice.stream t.staged.data = (BitSlice.stream s.staged.data).take s.pos ++
          (bits ++ (BitSlice.stream s.staged.data).drop t.pos) := by
  obtain ⟨_,token,_,good⟩ := (passes _ _ _ _ _ _ _ _).mp ok
  let a := site c path w
  let exec := producer c codec x token
  let u := update s m.book
  let h := region a u .output
  change CoveredHandoff.resolve u h
    (Handoff.step lim a (Handoff.encode w exec) (prepare u h)) = .ok t log at good
  cases sent : Handoff.step lim a (Handoff.encode w exec) (prepare u h) with
  | fail d b xs => cases xs <;> simp [sent,CoveredHandoff.resolve] at good
  | ok v xs =>
    rw [sent,CoveredHandoff.resolve] at good
    obtain ⟨rfl,rfl⟩ := Sequences.Result.ok.inj good
    exact Handoff.send_frame _ _ _ _ _ _ sent

end PrivateSpan
