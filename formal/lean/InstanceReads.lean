import Guards
import TextLookup

namespace InstanceReads
open SourceDecl Lexical

/- A2-COMMON-003 and A3-COMMON-007. A current invocation is an
   actual message instance. Repeated-message calls supply an ordinal
   chosen by the enclosing traversal. The ordinal cannot come from
   an expression. Singular descent appends the unique index zero. -/
abbrev Path := List (Nat × Nat)

structure Context where
  childFrame : Nat → Option Nat
  count : Path → Nat → Nat

structure Cursor where
  frame : Nat
  path : Path
  deriving DecidableEq

def enter (e : Context) (c : Check) (f : Cursor) (i j : Nat) : Option Cursor :=
  if canEnter c.source c.consumer.active f.frame i then
    let target := match (c.source.field ⟨i⟩).shape with
      | .message t => if j = 0 then some t.index else none
      | .repeated el => if j < e.count f.path i then e.childFrame el else none
      | .scalar _ => none
    target.map fun t => ⟨t,f.path ++ [(i,j)]⟩
  else none

def walk (e : Context) (c : Check) (f : Cursor) : Path → Option (List Cursor)
  | [] => some [f]
  | (i,j) :: rest =>
    (enter e c f i j).bind fun next =>
      (walk e c next rest).map fun inner => inner ++ [f]

inductive Active (e : Context) (c : Check) : Cursor → Path → List Cursor → Prop
  | here {f} : Active e c f [] [f]
  | next {f i j child rest frames} : enter e c f i j = some child →
      Active e c child rest frames → Active e c f ((i,j) :: rest) (frames ++ [f])

theorem active_exact (e : Context) (c : Check) (f : Cursor) (calls : Path) (fs : List Cursor) :
    walk e c f calls = some fs ↔ Active e c f calls fs := by
  constructor
  · induction calls generalizing f fs with
    | nil =>
      intro h
      have eq : [f] = fs := Option.some.inj h
      subst fs; exact .here
    | cons p calls ih =>
      obtain ⟨i,j⟩ := p
      intro h
      rw [walk] at h
      obtain ⟨child,he,hr⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨inner,hw,rfl⟩ := (Codebooks.mapped _ _ _).mp hr
      exact .next he (ih child inner hw)
  · intro h
    induction h with
    | here => rfl
    | next he _ ih => simp [walk,he,ih]

theorem call_path {e : Context} {c : Check} {f : Cursor} {calls : Path} {fs : List Cursor}
    (h : Active e c f calls fs) :
    ∃ x xs, fs = x :: xs ∧ x.path = f.path ++ calls ∧ xs.length = calls.length := by
  induction h with
  | here => exact ⟨_,[],rfl,by simp,rfl⟩
  | @next f i j child rest frames he _ ih =>
    obtain ⟨x,xs,rfl,hpath,hlen⟩ := ih
    have eq : child.path = f.path ++ [(i,j)] := by
      rw [enter] at he
      split at he
      · obtain ⟨_,_,rfl⟩ := (Codebooks.mapped _ _ _).mp he
        rfl
      · contradiction
    exact ⟨x,xs ++ [f],rfl,by simp [hpath,eq],by simp [hlen]⟩

structure Target where
  field : Nat
  owner : Path
  deriving DecidableEq

def follow (c : Check) (f : Cursor) : List Nat → Option Target
  | [] => none
  | [k] => (seek c f.frame [k]).map (fun i => ⟨i,f.path⟩)
  | k :: j :: tail =>
    (Declarations.step (environment c.source c.consumer c.rank) f.frame k).bind fun i =>
      (childOf (c.source.field ⟨i⟩).shape).bind fun t =>
        follow c ⟨t,f.path ++ [(i,0)]⟩ (j :: tail)

theorem erased (c : Check) (f : Cursor) (ks : List Nat) :
    (follow c f ks).map Target.field = seek c f.frame ks := by
  induction ks generalizing f with
  | nil => rfl
  | cons k ks ih =>
    cases ks with
    | nil =>
      rw [follow]
      cases seek c f.frame [k] <;> rfl
    | cons j tail =>
      rw [follow,seek]
      cases Declarations.step (environment c.source c.consumer c.rank) f.frame k with
      | none => rfl
      | some i =>
        change ((childOf (c.source.field ⟨i⟩).shape).bind (fun t =>
          follow c ⟨t,f.path ++ [(i,0)]⟩ (j :: tail))).map Target.field =
          (childOf (c.source.field ⟨i⟩).shape).bind fun t => seek c t (j :: tail)
        cases childOf (c.source.field ⟨i⟩).shape with
        | none => rfl
        | some t => exact ih ⟨t,f.path ++ [(i,0)]⟩

theorem below (c : Check) (f : Cursor) (ks : List Nat) (t : Target)
    (h : follow c f ks = some t) :
    ∃ suffix : Path, t.owner = f.path ++ suffix ∧ ∀ p ∈ suffix, p.2 = 0 := by
  induction ks generalizing f with
  | nil => simp [follow] at h
  | cons k ks ih =>
    cases ks with
    | nil =>
      rw [follow] at h
      obtain ⟨_,_,rfl⟩ := (Codebooks.mapped _ _ _).mp h
      exact ⟨[],by simp,by simp⟩
    | cons j tail =>
      rw [follow] at h
      obtain ⟨i,_,hc⟩ := Option.bind_eq_some_iff.mp h
      obtain ⟨child,_,hr⟩ := Option.bind_eq_some_iff.mp hc
      obtain ⟨ps,hp,hz⟩ := ih ⟨child,f.path ++ [(i,0)]⟩ hr
      exact ⟨(i,0) :: ps,by simpa using hp,List.forall_mem_cons.mpr ⟨rfl,hz⟩⟩

def fact (c : Check) (t : Target) := Guards.key c t.owner t.field

theorem distinct (c : Check) (parent : Path) (f g i j k : Nat)
    (xs ys : List Nat) (a b : Target)
    (ha : follow c ⟨f,parent ++ [(i,j)]⟩ xs = some a)
    (hb : follow c ⟨g,parent ++ [(i,k)]⟩ ys = some b)
    (diff : j ≠ k) : fact c a ≠ fact c b := by
  obtain ⟨ps,hp,_⟩ := below _ _ _ _ ha
  obtain ⟨qs,hq,_⟩ := below _ _ _ _ hb
  intro same
  have he : a.owner = b.owner := congrArg Guards.Fact.path same
  rw [hp,hq] at he
  have eq : (i,j) :: ps = (i,k) :: qs := by simpa using he
  exact diff (Prod.mk.inj (List.cons.inj eq).1).2

def read (e : Context) (c : Check) (root : Nat) (calls : Path) (d : TextLookup.Dictionary)
    (s : Names.Word) :=
  (Names.parse s).bind fun p =>
  (TextLookup.intern d (p.names.1 :: p.names.2)).bind fun ks =>
  (walk e c ⟨root,[]⟩ calls).bind fun fs =>
  fs[p.up]?.bind fun f => follow c f ks

theorem actual {e : Context} {c : Check} {root : Nat} {calls : Path}
    {d : TextLookup.Dictionary} {s : Names.Word} {t : Target}
    (hd : (d.map Prod.fst).Nodup) (h : read e c root calls d s = some t) :
    ∃ p : Names.Path, Names.safe p.names = true ∧ Names.render p = s ∧
    ∃ ks, TextLookup.Tokens d (p.names.1 :: p.names.2) ks ∧
    ∃ fs, Active e c ⟨root,[]⟩ calls fs ∧
    ∃ f, fs[p.up]? = some f ∧ Typed c f.frame ks t.field ∧
    c.rank ((terminal c).field ⟨t.field⟩).producer < c.rank c.consumer.event ∧
    ∃ suffix : Path, t.owner = f.path ++ suffix ∧ ∀ q ∈ suffix, q.2 = 0 := by
  simp only [read,Option.bind_eq_some_iff,Names.exact_spelling,TextLookup.tokenized _ _ _ hd,
    active_exact] at h
  obtain ⟨p,⟨safe,render⟩,ks,ht,fs,hw,f,hf,hr⟩ := h
  have typed : Typed c f.frame ks t.field := by
    exact (seek_exact _ _ _ _).mp ((erased c f ks).symm.trans (congrArg (Option.map Target.field) hr))
  exact ⟨p,safe,render,ks,ht,fs,hw,f,hf,typed,(type_and_event typed).2,below _ _ _ _ hr⟩

theorem instance_controls :
    let e : Context := ⟨fun _ => some 1,fun _ _ => 2⟩
    let c := demo (.value 3)
    let d : TextLookup.Dictionary := [("item".toList,8),("x".toList,9)]
    read e c 0 [(1,0)] d "x".toList = some ⟨2,[(1,0)]⟩ ∧
    read e c 0 [(1,1)] d "x".toList = some ⟨2,[(1,1)]⟩ ∧
    read e c 0 [(1,2)] d "x".toList = none ∧
    read e c 0 [(1,0)] d "../item.x".toList = none ∧
    read e c 0 [(1,1)] d "item[0].x".toList = none := by decide

end InstanceReads
