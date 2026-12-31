# Round-4 independent review — formal verification and mathematics

**Reviewer role.** Formal-verification/mathematical-proof reviewer. The reviewer did not participate in drafting. Reviewed the final Chinese PDF (71 pages) against the pinned authority (dev commit `9b60882e`): `formal-verification.zh-CN.md`, `semantic-contracts.zh-CN.md` §§5.4–5.5, §8.4, §16.3, §16.5, and `traceability/TRACEABILITY.md`; inspected the English source for consistency and the overview/notes.

**Scope.** Definitions and types, quantifiers, composition and well-founded induction, finite partition coverage, branch deletion, proof-tree reconstruction, demonstration-model statements, and proof/evidence status.

## Findings

### P0/P1

None. Equations (4)–(5), (8)–(10), (12)–(19), (20)–(24); `Act`, `First`, `Calls`, `Local`, `Rank`, `C_0`, `Cut`, `Need`, `Enough`, `F(S)`, `MapOK`, `Reverse`, `Conforms`, `Expressible`, `Supported`, and path-tagged `Split`/`Gen` agree with the pinned authority. Counts/status agree: 86 = 68 COMMON + 18 NAS; A0 manual; A1–A6 open; A7–A8 deferred; `A4-NAS-008`–`010` undecided; Language V1 unfrozen.

### P2

1. **`S_end` could not exit `ok` under the P-required tail premise.** **Resolved.** The final text defines `S_end` as also allowing `P` to be absent; the alternative reading (if `S_end` still requires `P`, it rejects and the rejection is outside the allowed singleton) is now explicitly stated. The figure label also says “P optional”.
2. **§10.4 referred to “the three clauses of the equation” without a numbered reference.** **Resolved.** It now cites `\eqref{eq:conform}` in both editions.

### P3

3. **Figure 21's leaf label “universal witness” was mathematically imprecise.** **Resolved.** It now reads “universal proof of Φ” in both editions.
4. **§11.6's scope omitted `M`, `π` and the §7.2.3 applicability premises.** **Resolved.** Both editions now state the full fixed tuple and premise.

## Re-review status

The reviewer's P2/P3 points were applied; the formal reviewer of the final snapshot reported no P0/P1 and no remaining blocking proof-structure findings. This is an internal independent review, not an external mechanised proof or third-party certification.
