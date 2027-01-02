import InstanceReads

namespace AncestorFrames
open InstanceReads SourceDecl Lexical

/- A2-COMMON-003 / historical AV-P1. Resolve an explicit ancestor
   in the physical occurrence stack, including repeated calls.
   Distinct uses of the same message type keep distinct prefixes.
   Looking for activation instead of value cannot retarget a name. -/
theorem ascends {e : Context} {c : Check} {start : Cursor} {calls : Path}
    {fs : List Cursor} (active : Active e c start calls fs)
    (n : Nat) (f : Cursor) (h : fs[n]? = some f) :
    ∃ pre post, calls = pre ++ post ∧ post.length = n ∧ f.path = start.path ++ pre := by
  induction active with
  | here =>
    cases n with
    | zero =>
      have eq := Option.some.inj h
      subst f
      exact ⟨[],[],rfl,rfl,by simp⟩
    | succ => simp at h
  | @next parent i j child rest frames entered inner ih =>
    by_cases lt : n < frames.length
    · rw [List.getElem?_append_left lt] at h
      obtain ⟨pre,post,eq,len,path⟩ := ih h
      have ext : child.path = parent.path ++ [(i,j)] := by
        rw [enter] at entered
        split at entered
        · obtain ⟨_,_,rfl⟩ := (Codebooks.mapped _ _ _).mp entered
          rfl
        · contradiction
      exact ⟨(i,j) :: pre,post,by rw [eq]; rfl,len,by simp [path,ext]⟩
    · rw [List.getElem?_append_right (Nat.le_of_not_gt lt)] at h
      obtain ⟨x,xs,shape,_,len⟩ := call_path inner
      have size : frames.length = rest.length + 1 := by simp [shape,len]
      cases off : n - frames.length with
      | zero =>
        rw [off] at h
        have eq := Option.some.inj h
        subst f
        exact ⟨[],(i,j) :: rest,rfl,by rw [List.length_cons]; omega,by simp⟩
      | succ => simp [off] at h

theorem actual_path {e : Context} {c : Check} {root : Nat} {calls : Path}
    {d : TextLookup.Dictionary} {s : Names.Word} {t : Target}
    (hd : (d.map Prod.fst).Nodup) (h : InstanceReads.read e c root calls d s = some t) :
    ∃ p : Names.Path, Names.render p = s ∧ ∃ pre post suffix : Path,
    calls = pre ++ post ∧ post.length = p.up ∧ t.owner = pre ++ suffix ∧
    ∀ q ∈ suffix, q.2 = 0 := by
  obtain ⟨p,_,eq,_,_,_,act,f,hf,_,_,suffix,down,singular⟩ := actual hd h
  obtain ⟨pre,post,parts,up,path⟩ := ascends act _ f hf
  exact ⟨p,eq,pre,post,suffix,parts,up,by simpa [path] using down,singular⟩

def asKind (c : Check) (p : Purpose) := {c with purpose := p}

theorem same_stack (e : Context) (c : Check) (p : Purpose) (f : Cursor) (calls : Path) :
    walk e (asKind c p) f calls = walk e c f calls := by
  induction calls generalizing f with
  | nil => rfl
  | cons x xs ih =>
    obtain ⟨i,j⟩ := x
    have same : enter e (asKind c p) f i j = enter e c f i j := rfl
    rw [walk,walk,same]
    cases enter e c f i j with
    | none => rfl
    | some y =>
      simp [ih]

theorem last {c : Check} {f k i : Nat} (h : Typed c f [k] i) :
    candidates c.source f k = [i] := by
  cases h with
  | last matchName _ _ =>
    cases h : c.purpose <;> simpa [terminal,finalSource,h,candidates,membersOf] using matchName
  | more _ _ _ tail => cases tail

theorem same_field (c : Check) (p : Purpose) (f : Cursor) (ks : List Nat) (x y : Target)
    (hx : follow c f ks = some x) (hy : follow (asKind c p) f ks = some y) : x = y := by
  induction ks generalizing f with
  | nil => simp [follow] at hx
  | cons k ks ih =>
    cases ks with
    | nil =>
      rw [follow] at hx hy
      obtain ⟨u,hu,rfl⟩ := (Codebooks.mapped _ _ _).mp hx
      obtain ⟨v,hv,rfl⟩ := (Codebooks.mapped _ _ _).mp hy
      have a := last ((seek_exact _ _ _ _).mp hu)
      have b := last ((seek_exact _ _ _ _).mp hv)
      have eq : u = v := (List.cons.inj (a.symm.trans b)).1
      rw [eq]
    | cons j rest =>
      rw [follow] at hx hy
      obtain ⟨i,hi,hx⟩ := Option.bind_eq_some_iff.mp hx
      obtain ⟨u,hu,hy⟩ := Option.bind_eq_some_iff.mp hy
      have eq := Option.some.inj (hi.symm.trans hu)
      subst u
      obtain ⟨a,ha,hx⟩ := Option.bind_eq_some_iff.mp hx
      obtain ⟨b,hb,hy⟩ := Option.bind_eq_some_iff.mp hy
      have e := Option.some.inj (ha.symm.trans hb)
      subst b
      exact ih _ hx hy

theorem same_read (e : Context) (c : Check) (p : Purpose) (root : Nat) (calls : Path)
    (d : TextLookup.Dictionary) (s : Names.Word) (x y : Target)
    (hx : InstanceReads.read e c root calls d s = some x)
    (hy : InstanceReads.read e (asKind c p) root calls d s = some y) : x = y := by
  simp only [InstanceReads.read,Option.bind_eq_some_iff] at hx
  simp only [InstanceReads.read,Option.bind_eq_some_iff,same_stack] at hy
  obtain ⟨u,hu,ks,hk,fs,hf,f,ha,hx⟩ := hx
  obtain ⟨v,hv,ls,hl,gs,hg,g,hb,hy⟩ := hy
  have eu := Option.some.inj (hu.symm.trans hv)
  subst v
  have ek := Option.some.inj (hk.symm.trans hl)
  subst ls
  have ef := Option.some.inj (hf.symm.trans hg)
  subst gs
  have ea := Option.some.inj (ha.symm.trans hb)
  subst g
  exact same_field _ _ _ _ _ _ hx hy

end AncestorFrames
