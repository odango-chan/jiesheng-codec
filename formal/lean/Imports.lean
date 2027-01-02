import OptionGroups

namespace Imports
open OptionGroups

/- A2-COMMON-001/003. Files and name tokens are interned relative to one
   pinned source identity. Each import points to the resolved file. Closure
   follows every import. Visibility follows direct imports, then public
   re-exports. One definition is scanned once even on a diamond. -/
structure Edge where
  target : Nat
  exported : Bool

structure Definition where
  file : Nat
  spellings : List Nat
  extensionId : Extension

structure Graph where
  files : List Nat
  imports : Nat → List Edge
  declarations : List Definition

inductive Mode where
  | closure | visible | exported

def descend : Mode → Mode
  | .closure => .closure
  | _ => .exported

def traverse : Mode → Edge → Bool
  | .exported, e => e.exported
  | _, _ => true

def verified (g : Graph) (r : Nat → Nat) : Bool :=
  g.files.all fun x => (g.imports x).all fun e =>
    decide (e.target ∈ g.files) && decide (r e.target < r x)

theorem verified_exact (g : Graph) (r : Nat → Nat) :
    verified g r = true ↔
      ∀ x ∈ g.files, ∀ e ∈ g.imports x, e.target ∈ g.files ∧ r e.target < r x := by
  simp [verified,List.all_eq_true]

inductive Route (g : Graph) : Mode → Nat → Nat → Prop
  | here {m x} : Route g m x x
  | step {m x y} {e : Edge} : e ∈ g.imports x → traverse m e = true →
      Route g (descend m) e.target y → Route g m x y

def reaches (g : Graph) : Nat → Mode → Nat → Nat → Bool
  | 0, _, x, y => x == y
  | n + 1, m, x, y => (x == y) || (g.imports x).any fun e =>
      traverse m e && reaches g n (descend m) e.target y

theorem route_sound (g : Graph) (n : Nat) (m : Mode) (x y : Nat)
    (h : reaches g n m x y = true) : Route g m x y := by
  induction n generalizing m x with
  | zero =>
    have eq : x = y := by simpa [reaches] using h
    subst y
    exact .here
  | succ n ih =>
    simp only [reaches, Bool.or_eq_true, beq_iff_eq, List.any_eq_true, Bool.and_eq_true] at h
    rcases h with eq | ⟨e,he,ht,hr⟩
    · subst y
      exact .here
    · exact .step he ht (ih _ _ hr)

theorem route_complete {g : Graph} {r : Nat → Nat} (hv : verified g r = true)
    {m : Mode} {x y : Nat} (h : Route g m x y) (hx : x ∈ g.files)
    (n : Nat) (hn : r x ≤ n) : reaches g n m x y = true := by
  induction h generalizing n with
  | here => cases n <;> simp [reaches]
  | @step m x y e he ht _ ih =>
    obtain ⟨hnext,hlt⟩ := (verified_exact _ _).mp hv x hx e he
    cases n with
    | zero => omega
    | succ n =>
      have hr := ih hnext n (by omega)
      simp only [reaches, Bool.or_eq_true, List.any_eq_true, Bool.and_eq_true]
      exact .inr ⟨e,he,ht,hr⟩

theorem route_exact {g : Graph} {r : Nat → Nat} (hv : verified g r = true)
    (m : Mode) {x : Nat} (hx : x ∈ g.files) (y : Nat) :
    reaches g (r x) m x y = true ↔ Route g m x y :=
  ⟨route_sound _ _ _ _ _, fun h => route_complete hv h hx _ (Nat.le_refl _)⟩

theorem route_bound {g : Graph} {r : Nat → Nat} (hv : verified g r = true)
    {m : Mode} {x y : Nat} (h : Route g m x y) (hx : x ∈ g.files) :
    y ∈ g.files ∧ r y ≤ r x := by
  induction h with
  | here => exact ⟨hx,Nat.le_refl _⟩
  | @step m x y e he _ _ ih =>
    obtain ⟨hnext,hlt⟩ := (verified_exact _ _).mp hv x hx e he
    obtain ⟨hy,hle⟩ := ih hnext
    exact ⟨hy,by omega⟩

theorem import_acyclic {g : Graph} {r : Nat → Nat} (hv : verified g r = true)
    {x : Nat} (hx : x ∈ g.files) {e : Edge} (he : e ∈ g.imports x) :
    ¬ Route g .closure e.target x := by
  intro h
  obtain ⟨hnext,hlt⟩ := (verified_exact _ _).mp hv x hx e he
  exact Nat.not_le_of_lt hlt (route_bound hv h hnext).2

def symbols (g : Graph) (r : Nat → Nat) : Symbols := fun f token =>
  (g.declarations.filter fun d =>
    decide (token ∈ d.spellings) && reaches g (r f) .visible f d.file).map
      Definition.extensionId

theorem visible_exact {g : Graph} {r : Nat → Nat} (hv : verified g r = true)
    {f : Nat} (hf : f ∈ g.files) (token : Nat) (e : Extension) :
    e ∈ symbols g r f token ↔
      ∃ d ∈ g.declarations, (token ∈ d.spellings ∧ Route g .visible f d.file) ∧
        d.extensionId = e := by
  simp only [symbols,List.mem_map,List.mem_filter,Bool.and_eq_true,decide_eq_true_eq,
    route_exact hv .visible hf, and_assoc]

def VisibleToken (g : Graph) (f token : Nat) (d : Definition) : Prop :=
  d ∈ g.declarations ∧ token ∈ d.spellings ∧ Route g .visible f d.file

theorem singleton_of_nodup_forall {α : Type} {xs : List α} {a : α}
    (hmem : a ∈ xs) (hnodup : xs.Nodup) (hall : ∀ x ∈ xs, x = a) : xs = [a] := by
  induction xs with
  | nil => simp at hmem
  | cons x xs ih =>
    have hx : x = a := hall x (by simp)
    subst x
    cases xs with
    | nil => rfl
    | cons y ys =>
      have hy : y = a := hall y (by simp)
      subst y
      have hnot : a ∉ a :: ys := (List.nodup_cons.mp hnodup).1
      exact False.elim (hnot (by simp))

theorem symbols_eq_singleton_iff_unique_visible
    {g : Graph} {r : Nat → Nat} (hv : verified g r = true)
    {f token : Nat} (hf : f ∈ g.files) (hd : g.declarations.Nodup)
    {e : Extension} :
    symbols g r f token = [e] ↔
      (∃ d, VisibleToken g f token d ∧ d.extensionId = e) ∧
      (∀ d d', VisibleToken g f token d → VisibleToken g f token d' → d = d') := by
  let l := g.declarations.filter fun d =>
    decide (token ∈ d.spellings) && reaches g (r f) .visible f d.file
  have sym : symbols g r f token = l.map Definition.extensionId := rfl
  have memL : ∀ d, VisibleToken g f token d → d ∈ l := by
    intro d h
    obtain ⟨hmem,hspell,hroute⟩ := h
    refine List.mem_filter.mpr ⟨hmem,?_⟩
    simp [hspell,(route_exact hv .visible hf d.file).mpr hroute]
  have lVisible : ∀ d ∈ l, VisibleToken g f token d := by
    intro d hdL
    obtain ⟨hmem,hpred⟩ := List.mem_filter.mp hdL
    simp only [Bool.and_eq_true,decide_eq_true_eq] at hpred
    exact ⟨hmem,hpred.1,(route_exact hv .visible hf d.file).mp hpred.2⟩
  constructor
  · intro hsym
    have hlen : l.length = 1 := by
      have := congrArg List.length hsym
      simpa [sym,List.length_map] using this
    obtain ⟨a,ha⟩ := List.length_eq_one_iff.mp hlen
    have existsExt : ∃ d, VisibleToken g f token d ∧ d.extensionId = e := by
      have hmem : e ∈ symbols g r f token := by simp [hsym]
      obtain ⟨d,hdmem,hpair,hext⟩ := (visible_exact hv hf token e).mp hmem
      obtain ⟨hspell,hroute⟩ := hpair
      exact ⟨d,⟨hdmem,hspell,hroute⟩,hext⟩
    refine ⟨existsExt,?_⟩
    intro d d' hd hd'
    have hdL := memL d hd
    have hd'L := memL d' hd'
    have hda : d = a := by
      have : d ∈ [a] := by rwa [ha] at hdL
      simpa using this
    have hd'a : d' = a := by
      have : d' ∈ [a] := by rwa [ha] at hd'L
      simpa using this
    exact hda.trans hd'a.symm
  · rintro ⟨⟨d0,hd0,hext⟩,unique⟩
    have hd0L := memL d0 hd0
    have hall : ∀ d ∈ l, d = d0 := fun d hdL => unique d d0 (lVisible d hdL) hd0
    have hnodupL : l.Nodup := hd.filter _
    have hl : l = [d0] := singleton_of_nodup_forall hd0L hnodupL hall
    rw [sym,hl]
    simp [hext]

/- A rank certificate can vary independently of import visibility. No
   ordered assignment or source location may change with that choice. -/
theorem symbols_stable {g : Graph} {r t : Nat → Nat}
    (hr : verified g r = true) (ht : verified g t = true)
    {f : Nat} (hf : f ∈ g.files) (token : Nat) :
    symbols g r f token = symbols g t f token := by
  have eq : ∀ y, reaches g (r f) .visible f y = reaches g (t f) .visible f y := by
    intro y
    exact Bool.eq_iff_iff.mpr ((route_exact hr .visible hf y).trans
      (route_exact ht .visible hf y).symm)
  simp only [symbols, eq]

theorem bindings_stable {g : Graph} {r t : Nat → Nat}
    (hr : verified g r = true) (ht : verified g t = true)
    {α : Type} (xs : List (Raw α)) (h : ∀ x ∈ xs, x.file ∈ g.files) :
    bindAll (symbols g r) xs = bindAll (symbols g t) xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    have head := symbols_stable hr ht (h x (by simp)) x.spelling
    have tail := ih (fun a ha => h a (List.mem_cons_of_mem _ ha))
    simp only [bindAll, tail, bindOne, head]

def diamond : Graph where
  files := [0,1,2,3,4]
  imports := fun
    | 4 => [⟨3,false⟩,⟨2,false⟩]
    | 3 => [⟨1,true⟩,⟨0,false⟩]
    | 2 => [⟨1,true⟩]
    | _ => []
  declarations := [⟨1,[9,10],.bits⟩,⟨0,[9],.frame⟩]

theorem import_controls :
    verified diamond id = true ∧ verified diamond (fun _ => 0) = false ∧
    reaches diamond 4 .closure 4 0 = true ∧ reaches diamond 4 .visible 4 0 = false ∧
    symbols diamond id 4 9 = [.bits] ∧ symbols diamond id 4 10 = [.bits] ∧
    symbols diamond id 3 9 = [.bits,.frame] ∧
    verified {diamond with files := [1,2,3,4]} id = false := by decide

end Imports
