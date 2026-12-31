# 关键决策索引 / Key decision index

This index is the Markdown entry point for decisions D01–D12. The full eight-step arguments are in the Chinese and English chapters and in Appendix A of each PDF. A candidate marked **historical** was actually proposed; **author analysis** is a teaching or reopening hypothesis and is labelled as such in the text.

| ID | Chapter | Question | Strongest competitor | Decisive instance or counterexample | Ruling and limit |
|---|---|---|---|---|---|
| D01 | 3 | Should the source language be ASN.1 with automatic BER/PER, or borrow a typed subset? | Universal ASN.1 + automatic BER/PER | NAS TV `12 01` vs BER integer `02 01 01`; Relay LV vs LV-E region shift | Borrow X.680–X.683 vocabulary/relations in a declared subset; no implicit BER/PER. A0 is human evidence; no complete type-checker proof. |
| D02 | 4 | How do CHOICE, SEQUENCE and SEQUENCE OF compose? | PB oneof/type or independent field parsers | Shared octet `A3`: key A + value 3; two readers cover 16 bits | One typed C4 selection before access; one advancing owner; C2/C6 share returned cursor. Synthetic presence is not a wire key. |
| D03 | 5 | Are positions anchored by Placement, a parent cap or a returned cursor? | Remove all authored layouts and derive from PB order | Uncounted list + suffix has two cuts; `3+4` vs `3+5`; 51 V-1 nibble pairs | No Placement node; returned cursor is the anchor; explicit `LAYOUT` only for shared physical units. Ten-layout evidence is finite. |
| D04 | 6 | Does the public Codec need a protocol Context? | Caller supplies procedure state | 380 conditions: 122 executable, 258 semantic-only; hypothetical same-bytes/different-procedure-state counterexample | No public Context. Wire-executable conditions use internal sources; semantic-only conditions remain metadata for a higher layer. Procedure layer still evaluates. |
| D05 | 7 | How are missing, explicit zero and Presence distinguished? | Implicit scalar default; or wrap every field | `optional bool eea7` absent vs false; activated empty list vs absent; derived Checked/OutputOnly | `Presence(A)=Absent\|Present(A)`; PB carrier explicit only where observable. 691 pairs are carrier evidence, not a V1 semantic change. |
| D06 | 8 | How is a selector shared across layers? | Per-site SELECT/CASE; guards only (H); payload-type/merged dispositions (I/J) | Direction-dependent ePCO 0x7B/0x0023/0x0024; H 77 members/28 recovered; J 38 types/12 conflicts | One scoped typed `SelectorSpec`; direction, format and object set enter the key; one advancing owner. H/I/J are finite history. |
| D07 | 9 | Can Length, Count and Boundary be derived? | Hand-write each site; or omit all bodies/defaults | QC-06/P01: filter ends at octet 7, PQ suffix `[7,9)`; count 02 must reject before next QRI; 94 list rows/28 endpoints | C3/C6 + `FRAME`/`DERIVE`/`COUNT` derive from independent, timely premises. A parent endpoint is not a list endpoint. QC-04 correction remains Draft. |
| D08 | 10 | How do conditions, repetition, local recovery and delegation compose? | Try the next item/tag on any child error | P07 `01 00 00` locally legal but site-forbidden; RX-05 rank; R3 full marker window | WHEN decides before reads; CHECK at exit; Repeat has one finite termination; recovery only for registered local events; C10 binds a contract. Never retry. |
| D09 | 11 | Is Encode the inverse of Decode? | Round-trip is the sole correctness criterion | PFCP `00 51 00 00` empty item vs `00 51 00 04 00 00 00 00`; P07 decodable but unsendable; A-F2 stale assertion | Separate `EncSpec`/`DecSpec`; conditional round-trip only on compatible domains; `CanonEnc` is separate. A7/A8 unverified. |
| D10 | 12 | Should Schema brevity be the freeze goal? | Fewest characters; or derive/omit bodies | Audit 37: 833/757/653 explicit bodies; 135 exceptions, only 8 affect diagnostic slots; audit 40 characters 165,044/163,558/181,382 | No character or option-count freeze criterion. Keep sufficient explicit semantics; authoring work is #34. |
| D11 | 13 | What evidence suffices for acceptance? | Wait for all six Lean obligations; or use CI/round-trip instead | Phase 1 is 2/6 reviewed and 4/6 incomplete; 178 modules and 1,486 named results at PR #56 snapshot `00108462`; QC-04 Draft arithmetic checks | Layered, typed evidence; Lean is optional; A0 human, A1–A6 open, A7–A8 deferred. A local theorem does not close its parent. |
| D12 | 13 | Is Edition 2023 a language semantic or a carrier? | Continue proto3; or migrate equivalent syntax | 691 explicit present-state pairs: A/B distinguish 0, C distinguishes 691; 406 implicit overrides | #53 closed with GO C for the isolated NAS example and as preferred engineering target; production migration on hold. Reader/adapter and installed behavior remain unverified. Language V1 unchanged. |

## Reopening conditions

A conclusion can be reopened only with a reproducible semantic counterexample, an expressive gap or a normative source error under the repository's change control (#10 A). A shorter spelling, a new protocol's convenience or a modelling assumption is not enough. Concrete reopening conditions are in the “Open risks and reopening conditions” step of every decision in the PDF.

## Non-claims

- This index does not amend Language V1, the NAS Schema, #38, #44 or product code.
- It does not merge any proposal into an accepted decision.
- It does not turn a scoped protocol acceptance into full PFCP/NGAP support.
- It does not treat a finite check or a named Lean theorem as a general proof.
- It does not authorize production implementation, merge, release or issue closure.
