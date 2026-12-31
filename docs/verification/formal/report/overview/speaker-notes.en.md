# Speaker Notes for the One-Page Overview (about 10 minutes)

[中文讲稿](speaker-notes.zh-CN.md) · [Overview PDF](out/jiesheng-proof-overview.zh-CN.pdf) · [Overview PPTX](out/jiesheng-proof-overview.zh-CN.pptx) · [Mapping and PPT plan](MAPPING.en.md) · [Editable source](overview.tex)

This script accompanies the 31 December 2026 16:9 Chinese overview. The page is an argument map for the question: how do we prove that one Schema conforms to NAS within a stated scope? The four zones are A0–A1, A2–A3, A4 and A5–A8; the bottom bands C1 and C2 are the two compositions. Small text on the page is there for on-slide pointing and lookup, not for reading aloud; the ten-minute talk follows the four zones and the two bands. Every box and formula denotes an argument position or a proof obligation, not a completed proof. The Chinese slide is the visual master; this English text and the terminology check support presentation in English.

## 0. Opening (0:00–0:45)

The page answers one question: how do we prove that the same Schema conforms to NAS within a stated scope? Three argument disciplines matter. First, the protocol input domain is fixed independently of the Schema under test. Second, all inputs are partitioned into finitely many condition branches, and each leaf carries a universally quantified claim with parameters. Third, local conclusions are composed only under the same S, the same scope and shared assumptions. The running example is the six-byte QC-04 fragment, under the condition family `H_QC^fam`; it is not the whole QoS Rules element and proves no product correct.

## 1. Left: independent specification (0:45–2:15)

Point to zone 1. A0 extracts requirements and records decisions; A1 writes them as an input partition and permitted observations. The input domain `U_Γ(d)` contains `I_Γ(d)`, the inputs this layer must dispose of, together with justified exclusions, unspecified cases and undecided cases; `I_Γ(d)` is then divided into `J_Γ(d)` assigned to the Schema and `B_r(d)` assigned to named entries. Undecided cases are never counted as covered. For every `u∈I_Γ(d)`, at least one rule must be effective and the allowed set `Allow_Γ(d,u)` is the nonempty intersection of the effective rules' allowed sets. If two rules require acceptance and rejection for the same input, the intersection is empty: an issue for protocol reconciliation. If no rule applies, coverage has a gap. For QC-04, `H_QC^P` fixes version, procedure, role, direction and tail rule; in this branch the correct reading permits only `y* = (ok,1,[3],9,absent,6)`. A0 is manual evidence only and A1 remains open.

## 2. Centre-left: declaration and composition (2:15–4:00)

Point to zone 2. A2 asks what the declaration says; A3 derives its composed behaviour. A legal source interprets uniquely into a source model (SourceContract). A local contract includes not only the value but the exact cursor, region, failure atomicity, usage and recovery. In the structural induction, the parent checks entry, exits and state connection for every first transition and requires a strictly decreasing well-founded measure. If every child satisfies `C_0`, the parent satisfies `C_0`. The QC-04 parameterised derivation moves from a concrete value to a parameterised structure: the list starts at offset 4, each item is one octet, `p_i=4+i`, `n−i` items remain, and `r_i` counts all remaining required octets. Space is checked before every read. QC-04 is the point `(L,n)=(3,1)`; the same branch covers all other `n,L`, but not other opcodes, undecided tails or recovery policies.

## 3. Centre-right: the first composition at A4 (4:00–6:20)

Point to zone 3. For fixed `u` and `S`, Conforms has three clauses: at least one agreed representation; every representation has a result; every result projected by `π` lies in `Allow_Γ`. Full `F(S)` is not merely result inclusion: it includes WF, MapOK, Reverse and Conforms for all directions and inputs; V1's source-ambiguity discipline is a shared external premise. In the QC-04 demonstration, `S*` stops the list by count and yields `o*=y*`; `S_end` takes 09 as a second item and its result lies outside Allow, failing the third clause; a candidate with no matching branch has `Out=∅` and fails the second; an interface omitting the representation has `M=∅` and fails the first. `S*` and `S_end` are mathematical demonstration models, not real NAS Schemas; no A4-NAS evidence is closed here.

## 4. Right: tool-chain preservation and delivery (6:20–8:00)

Point to zone 4. A5 checks that the actual loader reads the same S: accept with an invariant plan, or reject at the specified stage and error class, never publishing a partial plan. A6 checks two-way preservation from SourceContract through IR into the plan for all observable results, failure sites and budget prefixes; it may not delete a permitted choice. A7 fixes revision, configuration, policy σ, environment e and budget Q, then checks that Rust refines the plan and preserves the first denial, usage and recovery. A8 checks that Python, FFI, the wheel and the Rust build correspond to the same build. State the dependencies explicitly: A2/A3→A5 and A3→A6. A4's conclusion does not flow through A5–A8; the two sides meet only in the second composition at the bottom.

## 5. Bottom: the two compositions (8:00–9:20)

Point to C1 and C2. The first composition at A4 fixes one S, Γ, L, M, π, direction and input domain; when WF, MapOK, Reverse and universal Conforms all hold, S conforms on that scope. The second composition combines A4's same S with A5–A8's preservation and delivery of that same S, under matching Γ, L, P, M, π, T, σ, e, κ, inputs and budgets, to obtain A8-COMMON-004 for the actual package, platform and calls. This is a target still to be proved; if any link is missing, the conclusion stops at the last object for which evidence exists.

## 6. Close and limits (9:20–10:00)

Close with four statements: the protocol side is fixed independently; local guarantees compose through structural induction and a well-founded measure; a finite proof tree covers parameterised inputs only through complete partitions, universal/inductive leaves and every Split proof; and one witness S carries all requirements. Read the footer: A0 is manual evidence, A1–A6 are open, A7–A8 deferred, A4-NAS-008–010 undecided, Language V1 unfrozen. The page does not claim that Lean, Rust/Python or any product is correct.

## Back-pocket questions

- “Why is one passing input insufficient?” Point to the quantifiers in clauses 2 and 3: `∀v∈M` and `∀o∈Out` cover every agreed representation and every result, while MapOK and Reverse cover the whole interface.
- “How can a finite proof cover infinitely many inputs?” Point to the parameterised derivation in zone 2 and the statement that `S*` is not enumeration; the finite tree in Chapter 7 discharges universal or inductive leaves and proves coverage and restoration at every Split.
- “If A4 passes, is the product correct?” Point to C2 and zone 4: A4 does not flow through A5–A8; both must use the same S, versions, scope, mappings, budgets, policies and assumptions.
- “Language expressiveness versus one conforming candidate?” Expressiveness is a scoped existential statement. A failed candidate excludes only that candidate; refuting expressiveness requires excluding every well-formed spelling under the fixed language version.
