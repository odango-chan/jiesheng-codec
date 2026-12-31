[Study index](README.md) · [Original lines 515–569](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#L515-L569) · Historical evidence only


<a id="m-n-audit"></a>
## M → N supplement audit (2026-12-30)

**PROPOSED / finite POC TESTED / normative closure OPEN.** Evidence: [run 52676126499](https://github.com/odango-chan/jiesheng-codec/actions/runs/52676126499), head `7b982bedb7ec1bc02d807923d83074ef23d52df3`. Reference Go 3cadb105; pinned Schema 73b5a7c / Registry v8. Candidate source M is generated and the T backend materializes legacy layouts for reference execution; the refined 24-fact input is called N. No production source or vendored Schema changed.

### Inventory and reduction

The [228-row fact ledger](m-n-facts-v8.csv) joins every source fact to its historical layout owner's clause and readiness. It records candidate dispositions, not individual clause acceptance. 129 role, 14 entry and one binding declaration (144 total) require no explicit supplement under the candidate. Of 84 other facts, 60 are inferred and 24 remain. Explicit input falls from 228 to 24 (-89.47%) and 9,043 to 1,137 bytes (-87.43%). Retained: 6 guards; 4 length-source links; 4 length widths; 2 shared octets; 2 expansions; 2 readiness states; one each size, scalar, tag, lookahead. 205 historical layouts / 905 steps are all covered by 218 generated plans / 932 steps. Thirteen new wrappers/entries are not extra author declarations. Effective call-edge normalization matches historical programs for the 205 owners. This is not a proof of observable behavior.

### Differential evidence

A selective wrapper projection reproduces 13,928 Decode outcomes and all 1,897 same-input Encode outcomes, including historical errors. The explicit wrapper plus measured-length preflight allows the isolated empty Extended LADN correction (one intentional Encode difference; all Decode outcomes unchanged). Across 408 corpus rows the final combined candidate still reports 339 exact, 3 changed re-encodes, 19 send errors and 47 matched rejects. No new corpus Decode/Encode differential. Prefix (8,442) and append (598) probes agree with reference. The [416-row difference ledger](m-n-policy-differences.csv) contains all changed observations: 370 diagnostic, 29 Decode gains, 4 Decode losses, 11 Encode differences, 2 value differences. They are not 416 distinct defects, nor automatically acceptable changes.

| Family | Observations | Candidate disposition |
|---|---:|---|
| Extended CAG | 4 | 2 gains, 2 diagnostic changes; stride and presence policy review |
| QoS rule | 399 | 392 suffix, 2 qos6, 1 qos, 4 successor probes; independent Rx/Tx and diagnostics open |
| Nested type-6 LADN | 1 | explicit empty list correction |
| Received MBS/TMGI | 12 | 4 gains, 4 changed diagnostics on truncation, 4 Encode corrections |

### Clause checks and residual differences

Target: [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf). The official PDF body was not accessible in this session. The corresponding clause mirror, rather than a full official-edition comparison, was used for the following focused checks.

- [9.11.3.96](https://itecspec.com/3gpp/24.501/s/9.11.3.96): transmit 0–8 entries; each child has its own DNN, S-NSSAI and TAI length. At reception retain the first eight and skip the remaining octets of the IE. This is not symmetric SIZE rejection. The ninth-entry, malformed eighth-entry and following-sibling oracle must be checked separately. The old phantom byte for an explicitly empty list is not required.
- [9.11.4.13](https://itecspec.com/3gpp/24.501/s/9.11.4.13): create requires both tail octets; delete requires neither; modify supports prefix lengths 0/1/2 subject to operation/count constraints. Downlink segregation is spare; network sender cannot assign QRI/QFI zero. Precedence 80 is reserved, but that alone does not prove the receiver must reject. Four success-to-reject differences and all 370 diagnostic changes require an explicit independent rejection/offset oracle (including the 364 QoS diagnostic changes).
- [9.11.3.86](https://itecspec.com/3gpp/24.501/s/9.11.3.86): ordinary CAG IDs occupy four octets each; the LCI/CAILI flags delimit separate lists. Empty ordinary-list cases and ignoring superfluous bytes must follow the exact entry region. Do not infer a receive rejection solely from the sender constraint. Cases still returning UNSUPPORTED_RULE are not conformance passes.
- [9.11.4.30](https://itecspec.com/3gpp/24.501/s/9.11.4.30) and [9.11.4.31](https://itecspec.com/3gpp/24.501/s/9.11.4.31): requested and received TMGI use the referenced TS 24.008 form. The received source/destination pair is present together under IPAE; each address is 4 or 16 octets from IPAT. A fixed address never consumes the next entry. The 526 MBS probes include 14 exact successful round trips and 512 rejected cases. The latter have not all been independently adjudicated.
- [9.11.3.82](https://itecspec.com/3gpp/24.501/s/9.11.3.82) independently demonstrates a receive cap (16 NSSRG values) and bounded skipping. Generalize the mechanism, not message-specific Go branches.

### Public model and gate

Python 3.12.3/protobuf 4.21.12 generated 461 model classes and 1,930 fields. M/L/T stub AST equivalence covers 501 classes including support declarations; all 1,930 normalized field entries are compared. Actual Pyright queries hit 461 classes, 1,929 fields and one keyword access shim (`for`). Buf hit all 427 message sites and 618 Registry rows; group-index navigation is checked separately. The M source directory contains the N facts; T is a compatibility projection for testing only. These checks do not establish production Python/Rust package behavior.

Language and compilation proposal: [language](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/design/schema/language-design.md), [compilation](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/design/schema/compilation-design.md), [semantics](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/design/schema/semantic-contracts.md). Proof plan: [NI-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.md). Retain the 24 facts as candidates until individually justified against source clauses; do not claim that 204 inferred facts are already normatively proved. Independent review, exact receiver policies, unsupported-domain closure and resource/diagnostic refinement remain open.

### Second-pass disposition of retained facts

The 24 explicit rows in the fact ledger now carry focused clause-mirror review notes. The number 24 is a count of the current sidecar input, not a minimality theorem or a demand for 24 new language features. Keep the information, not the historical syntax.

- Four length widths and one fixed SIZE belong to carrier/value type declarations. This relocates information; it does not remove it.
- Three ciphering length links should be typed LENGTH relations to the actual following values. The fourth source fact (Remote UE ID) and the scalar override expose competing representations of one length carrier. Reconcile ownership before eliminating either.
- Shared CIoT/AA octets, tags and two expansions require a unique bit partition or selector/object-set mapping, not a manual program-entry binding.
- Six guards should become typed occurrence presence or branch/phase relations. A guard scheduling switch is not the same as the condition's meaning.
- ePCO's width table must not substitute for container-membership and phase dispatch; unknown alternatives require an independent bounded policy.
- INCOMPLETE and DELEGATED describe the Profile support domain, not abstract type syntax. Preserve the two status facts until independently discharged.

The 144 inferred facts rely on existing typed source metadata, including IE/WIRE framing roles and use positions; ASN.1 abstract types alone cannot determine NAS encoding roles. The closure inferred 23 local scheduling adjustments in the generated backend. Neither the generated compatibility projection nor its message-name-specific test overlays should be included in the normative Runtime. The subsequent O experiment tests a separate fixed-extent inference.

### Receive quota intervention

[Run 52684501061](https://github.com/odango-chan/jiesheng-codec/actions/runs/52684501061) (head `5c04cf9d57d3bff23340312984cff23e2a205c17`) cross-checked 24 real Registration Accept/Type-6 paths against the independent LADN oracle: 22 matched; the ninth entry was retained and malformed bytes after eight caused unexpected rejection. The eighth truncated record was correctly rejected. The [24-row receiver ledger](m-n-ladn-receiver.csv) records before and after observations.

[Run 52685041704](https://github.com/odango-chan/jiesheng-codec/actions/runs/52685041704) (head `a0e435aaf40c01e5bb6fcd4de16a3e07c1151f18`) verifies the isolated bounded-remainder intervention: 24/24 matched, a ninth transmit item was rejected, and the preceding 416-observation ledger still matched exactly after full regression. The policy is configured for this independently bounded occurrence in the test overlay. It is not production Runtime code or evidence of generic resource correctness. The whole supported domain and the other receiver policies remain open.
