# Round-4 independent review — NAS/protocol engineer reader

**Reviewer role.** Senior NAS/TLV/3GPP/codec engineer with no formal-proof background. The reviewer did not participate in drafting. Reviewed the final Chinese PDF (71 pages), the one-page overview PDF and the Chinese speaker notes; used rendered pages and LaTeX where needed.

**Review scope.** Whether an engineer can follow QC-04 from six concrete octets to the mathematical objects, then to parameterisation, arbitrary-input coverage, structural induction, obligation generation, local-to-global reconstruction, same-Schema conformance and declaration-versus-product correctness; whether demonstration models are clearly separated from real Schemas and evidence.

## Findings

### P1

1. **`H_QC` changed scope between the demonstration and the parameterised proof.** The §7.2.5 demonstration fixed a P-only tail, which forces `r=1` and `L=3+n`, while Figure 19 also placed `r=0` and `r>=1` under the same `H_QC`, and §7.1 discussed `0<=n<=L-2` generally. **Resolved.** The final text distinguishes the family `H_QC^fam` (tail rules branch by table) from its P-only demonstration branch `H_QC^P` (`r=1`); the tree, caption, §7.1 bounds and §10.3 use the corresponding branch. The P-only derivation gives `n<=L-2` and the half-open legal domains (`0<=n<=15`, `0<=L<=65535`) are stated.
2. **Figure 26 used bidirectional arrows for A4, A6 and A7**, obscuring that A4 is a containment comparison, A6 mutual preservation and A7 one-way refinement. **Resolved.** A4 now has a one-way `subset` arrow, A6 a two-way `simeq` arrow, A7 a one-way `sqsubseteq` arrow; the caption still distinguishes their objects.

### P2

3. **Figure 19 routed a rejection branch into accepted leaves.** **Resolved.** The figure was redrawn: `L<1` and `n>L-1` terminate in rejection; accepted cases branch from a separate “space fits” guard; the caption states that a rejection branch must not flow into an acceptance branch.
4. **Figure 2 used implication arrows between non-implying claims.** **Resolved.** The arrows were replaced by explicit non-implication symbols, matching the caption.
5. **Figure 9's red dashed box appeared to cover the whole octet** while the text described the high nibble. **Checked.** The source rectangle spans only the four high bits (x = 37.4..88.6 for four cells of 12.5 mm); the final render was checked and the text remains “被误改的高四位”. No change to the bit geometry was required.
6. **Overview notation collisions (`A1` vs `0xA1`; `S` as source model).** **Resolved.** Header now uses `0xA1`; the zone-2 rail uses `SourceContract`; notes refer to the source model as `SourceContract`.
7. **Ten-minute plan vs dense one-page map.** **Resolved by clarification and simplification.** The overview now has three bullets per zone, larger type, a status footer, and a note in both speaker-note files that slide text is for pointing/lookup and not to be read verbatim.

## Remaining non-blocking points

- Figure 15's language-specific line wrapping differs between Chinese and English, but the final renders were checked and both are legible.
- The term “声明” and `S` are used at both source and model level in the literature; the final text and notes make the SourceContract mapping explicit at each handoff.

## Final re-review status

The reviewer's revised P1 cabinet (`H_QC` split, Fig. 26 arrows) and P2 findings were applied; the editor and design reviewers' independent final re-review found no remaining P0/P1/P2. This record is an internal independent-review artifact, not an external certification.
