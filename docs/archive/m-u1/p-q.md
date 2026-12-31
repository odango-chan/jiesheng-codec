[Study index](README.md) · [Original lines 681–735](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#L681-L735) · Historical evidence only


<a id="p-q-audit"></a>

## P→Q · First error and receiver recovery

**PROPOSED.** Q is a finite receiver experiment over P at `93c2b896`. Keep Schema 73b5a7c, Go 3cadb105 and the typed P declarations fixed. The [338 decisions](p-q-adjudication.csv) identify exact wires and diagnostics. L and P are raw comparison results. The 306 changes are failures on both sides. The other 32 rows are P adapter rejections. Join on probe identity and wire before aggregating. The adapter cannot determine protocol truth.

### Sources and decision boundary

Use TS [24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf), [24.007 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf), [24.008 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf) and [24.193 V19.5.0](https://www.etsi.org/deliver/etsi_ts/124100_124199/124193/19.05.00_60/ts_124193v190500p.pdf). CI pins the four digests and checks selected passages. Clause interpretation remains a review decision.

Apply 24.501 §§7.1, 7.7.1 and 24.007 §11.4.2 to an independently bounded optional occurrence. Use a more specific inner rule first. Check the actual message tables in §§8.2.7.1, 8.3.7.1 and 8.3.9.1. The ledger separates first-unit transmission, local action, concurrent evidence and final generic view. PRESENT can contain only a surviving sibling. ABSENT removes the occurrence. Neither decides message acceptance. Preserve evidence for §§6.3.2.4 and 6.4.2.4. In particular, respect the sequence of UE checks, b) 2), b) 5) and note 5A where applicable. A structural count error alone cannot select cause 84.

### Diagnostic decisions

Use absolute zero-based [coordinates](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/design/schema/semantic-contracts.md). The code, anchor and read schedule below are project choices. An old local offset or −1 has no implicit absolute meaning.

| Rows | Sender constraint and evidence | First diagnostic and receiver |
|---:|---|---|
| 300 | §9.11.4.13 operation 6 requires count zero. Both directions, both DQR values, counts 1–15 and five suffixes (empty, 00, 01, 50, 0000) | Count at bit 84, frontier 11. Omit 7A. Keep 60 concurrent reserved precedence values and 30 DL zero QFI transmit exclusions. A dependent tail cannot replace this error |
| 4 | §9.11.4.31 and 24.008 §10.5.6.13. TMGI length 3 or 6, address width 4 or 16. Destination short by one | First missing bit at eight times the outer end. Omit 71. Destination starts at octet 10 plus both widths. Never borrow a following tag |
| 2 | §9.11.3.86 note 2. Both lists empty requires length 4. LCI selects a real zero length field in the observed length 6 entry | Entry length at bit 64, frontier 16. Omit 71 including any following entry. Treating these bytes as a selected field is a profile interpretation |

Example `2e0101c97a0005010002c150` has count 1 and reserved precedence 80. The count controls the tail. P reports a local offset of 5. Q records bit 84, frontier 11 and resume 12. A budget failure before the control read exposes no count. A later failed skip still aborts publication.

### ePCO decisions

24.501 §9.11.4.6 delegates to 24.008 §§10.5.6.3A and 10.5.6.3.1, figure 10.5.136 and table 10.5.154. Each cell covers the empty value and single octet 78, in that order. IDs are hexadecimal. Width is one octet for the first five UL keys and two for all others. Assume supported keys. A receiver lacking support applies the corresponding unit skip rule. A known syntax violation without a narrower disposition triggers optional omission in this profile.

| ID | UL request | DL command | Content authority |
|---|---|---|---|
| 0023 | Keep indicator / discard contents only | Both short, rule needs at least 4 | 24.501 §9.11.4.13 |
| 0024 | Same indicator rule | Both short, flow needs at least 3 | 24.501 §9.11.4.12 |
| 0030 | Missing control / reserved ST 8 and spare LL 11 | Missing control / ASI set without status. Spare bits do not decide | 24.193 §§6.1.6.2–3. The handover exception for PDN Connectivity Request does not apply here |
| 0031 | Same indicator rule | Missing type / unassigned type without a parameter | 24.008 §10.5.6.3.1. Reject 78 under the selected type set. No universal reserved-value rule inferred |
| 0032 | Same indicator rule | Missing selector / ignore ECS on spare selector 8 | 24.501 §9.11.4.34. Prefer explicit ignore once bounded and readable, even below the normal minimum. Interpretive |
| 0041 | Empty / ignore unknown 78 | Same | 24.501 §§9.11.2.10, 7.6.1. Unknown non-comprehension-required IEI, no length follows. Stop at the enclosing unit end. This scope is interpretive. Do not manufacture a length or emit the unknown parameter |
| 0051 | Both lack the four-octet EAP header | Same | 24.501 §9.11.2.2 |
| 0056 | Ignore both short policy messages | Same | 24.501 D.5, D.6.1 and D.8.2.1. PTI alone cannot contain a complete message type |

Of 32 first units, 4 are valid, 4 retain an indicator despite forbidden content, 4 discard a short policy message, 2 discard an unknown AA parameter, 1 ignores ECS and 17 trigger omission. The original 0001 successor has zero length. UL permits the request. DL needs a 16-octet IPv6 address. Record this second fault even after a primary omission. Thus 11 UL views retain ePCO and 21 total views omit it. With a valid DL successor, 4 additional views retain it (0032/78, 0041/78 and both 0056). An ignored value gives no authority to send it.

### Test method and limits

Run the NAS defaults workflow on this audit branch. Inspect q-trace.csv and q-0.log / q-1.log in joint-results. The opt-in overlay attaches at the first optional occurrence in the reference reader. The driver restricts eligibility to the audited shapes. The decoder uses input bytes and the enclosing direction. It has no access to expected rows. It advances the existing reader once and leaves ordinary suffix decoding and message validation in place. As a control only, decode the mandatory prefix plus the sibling separately. Compare its fields and regenerated bytes. The raw wire stays unchanged. A separate canonical ePCO span represents retained units that the historical PB alternatives cannot express.

For every row test a complete sibling, a cut sibling, an outer cut with and without header allowance, retry and six exact and one-short resource limits in each direction. Append 7B after the QoS or MBS occurrence, 7D after CAG and 7A after ePCO. Force each inner successor across the ePCO end with a real outer sibling present. Test all proper step prefixes. Failure may report diagnostic work but exposes no completed message, public cursor or partial send buffer.

In trace order count input consumed or output written, steps, repeated instances, cumulative allocation, peak live bytes and depth. Count a reservation as one step. Charge an occurrence and each unit for logical 16-byte scope storage. Reuse the unit slot. Charge retained bytes separately. Encode charges one private result allocation, each nonempty part and each octet written. Independently reconstruct these vectors from the fixtures. The boundary covers the audited occurrence and the send assembly. It excludes fixture selection, tracing, surrounding Go work, PB allocation and actual heap overhead. [NI-P13–15](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.md#recovery-q) remain open.

### Measured scope

The disabled hook reproduces all 14,017 P decode observations and 1,957 same-input encode outcomes. With recovery active, 1,957 values and 11,422 rejections remain equal. All 1,957 same-input encode outcomes remain equal. Exactly 638 raw failures become generic receiver views. In addition to the 338 ledger entries, 300 operation 6 cases have the same count contradiction with suffixes 503f, 0101, 0141, 0181 and ff3f. The grid has 2 directions × 2 DQR values × 15 counts × 10 suffixes. The extra 300 were outside the diagnostic delta set. Check every wire and multiplicity. The 408 external samples still have 339 exact round trips, 47 decode failures, 19 encode failures and 3 different outputs.

The 338 detailed trials cover 338 sibling successes and late aborts, 16 repaired DL controls, 2,028 single-axis shortfalls per direction and 1,538 decode plus 2,142 send step prefixes. The full Schema includes 58 messages, 461 structures and 1,930 declarations. Python generation and navigation remain under the P gates. This supports equality on the unchanged domain and a scoped change on the remaining cases. It establishes neither unconditional equivalence nor conformance of a general ePCO backend.
