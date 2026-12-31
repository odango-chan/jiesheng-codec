# NEWNAS · Input closure and bounded mapping

**Phase 3 · #7 · same-revision dependency repaired, complete input compiled.** The [independent snapshot](../../../../tests/fixtures/upstream/README.md) remains 2.2.0 / v6. An [independent check](#reverse-v05) against the NewNAS v0.5 draft found two length defects and a selector gap now corrected in the [RC1 candidate](#candidate-v05). See the [final scope](#phase3-exit) for the restricted subset. A1 and full A4 remain open.

## Input defect and repair

[Both directions originally failed](https://github.com/odango-chan/jiesheng-codec/actions/runs/52878337536/job/163700615783) to resolve ExtendedProtocolDiscriminator. The [entry](https://github.com/odango-chan/ca-schemas/blob/b29c833f08218cb7d8f8616739a103a0f014f582/packages/ca/protocol/nas/v1/nas_newnas.proto) at b29c833f imported only the options and 5GMM common types. The temporary enum fixture isolated this fault. Its historical descriptor digest was `372d8d3d7e430bee6b98f7f223581501416885f8ff9b575b3cbd335a8c317b14` with 37 options.

[The repair](https://github.com/odango-chan/jiesheng-codec/commit/b92f1251f472c7076ba2f3325d2ba596f1c61323) includes the [complete 5GSM common file](../../../../tests/fixtures/upstream/NEWNAS/schema/nas_5gsm_common.proto) byte for byte from the same revision. The [entry](../../../../tests/fixtures/upstream/NEWNAS/schema/nas_newnas.proto#L10) adds only its direct import. Protocol fields, rules and v8 inputs are unchanged. Use [these hashes](../../../../experiments/poc/phase3/pins.json) and [dependencies](../../../../experiments/poc/nas-rc1/requirements.txt). Run `python -B experiments/poc/phase3/check.py NEWNAS` from the repository root in a fresh Python 3.14 process.

Only the negative control in [the probe](../../../../experiments/poc/phase3/check.py) removes the dependency and import. It verifies the original entry SHA-256, both failures at lines 56 and 185, and the absence of descriptor output. The positive check compiles the actual repository files, checks the dependency, enum origin and both field types, and round-trips EPD 126 through both generated objects. [Build record](https://github.com/odango-chan/jiesheng-codec/actions/runs/52879705877/job/163705141685).

## Repaired descriptors

libprotoc 35.1 / protobuf 7.37.1 yield descriptor SHA-256 `29131f6a117f0821343d1287800e99e201964328c32f39e29bc46edb75d0985a`. The serialized registry option digest remains `20d19036a647194d869f389f457012153315a22d8e9027d86b331c34fa49c85c`. The [option checks](../nas/nas-schema-mapping.md#phase3-delta) retain 38 options at 38 hosts. Of 496 rule IDs, eight are NEWNAS-specific and 488 are shared inventory. The entry source has 28 fields in eight messages.

| SourceContract | CoreSyntax and proposed ProfilePlan | Scope or counterexample |
|---|---|---|
| §§3.1–3.2, UL/DL #1–4 | Direct. C2 with four C1 octets. EPD 7E, full 00, E1 or E2, Message ID. | A four-bit security header changes the boundary. Protected wrappers are excluded. |
| §3.3, UL #5–7 and DL #5–6 | Normalize four conditions to five C4 guards in both directions. Match by owner and field. | ID 1 permits capabilities and UL OS type. ID 2 permits AP. Permission alone never forces presence. |
| §§4.2–4.5, three single-byte v6 IEs and AP | C3 bounds the value. AP tag 71 hex uses TLV-E. C6 consumes one or more entries to the parent end. | Each entry advances by 4 + L octets. A short tail cannot become a sibling. |
| §5.1, Entry #1–6 and Body #1–5 | C1 type, C3 two-octet length, C4 sibling key 256/512/768/4096 to intent/dialog/service/error, C2 body. Delegate only the value domain. C1 retains opaque bytes. | L counts 1 + 2 + 1 + 2 + payload octets. The payload ends with the entry. No callback or reassembly is inferred. |

Size probes use half-open octet offsets relative to the AP value. For lengths 7 and 8 the two payload spans are [10,11) and [21,23). Parent size 22 fails. L = 5 cannot hold the fixed body. One entry fits at most 65,525 payload octets in the two-octet outer length. This is a capacity bound. Key 257 falls outside this witness.

<a id="reverse-v05"></a>

## Independent reverse checks against v0.5

Source: NewNAS protocol specification v0.5 Draft, revision 34 of 2026-12-15. Record only clause locations and differences. The restricted original stays outside the repository. Later versions cannot replace this baseline. The [probe](../../../../experiments/poc/phase3/check.py) checks 28 fields in eight structures and nested offsets against v6 descriptors. The preceding table describes the snapshot.

| Source | v6 comparison and counterexample | Decision |
|---|---|---|
| §§3.1–3.4, 6.3 | Four defined direction and ID combinations. Each direction has 254 representable codes outside the two IDs. With all optional IEs absent the five guards cannot exclude unknown IDs. | Dispatch known messages separately. Reject duplicates at all five sites. Preserve send order. Unordered, unknown and mandatory cases remain under OI-01/06. Never inherit NAS duplicate recovery. |
| §§4.2–4.4 | Tag 10 selects UE or network capability by direction. The use, IE and inner value each fix size at one. The specification allows 1–255. OS Type at tag 18 does have size one. | Two Schema defects. Each direction loses 254 lengths. Minimal hex counterexample `10 02 00 01`. Keep bytes identity, use the TLV extent, remove the fixed inner bit width and update both upper bounds. An outer edit alone still rejects. |
| §§4.5, 5.1–5.3 | Three high-byte classes and exact error code 1000 classify 769 keys. Four exact arms miss 765 keys with a nonzero low byte. Hex 0102 survives PB round-trip but cannot select a current body. | Preserve all 16 bits during classification. Match the error code exactly. Class recognition grants no subtype send permission. The four keys support a restricted witness only. |
| §§5.4–5.5, 6–7 | An empty payload gives L=6 and a ten-octet entry. Verify empty spans and successors for all four arms. | Permission for empty payloads is unsettled in v0.5. Separate checks must cover error text, direction, procedure correlation and fragmentation. Opaque bytes cannot guarantee these. |

<a id="candidate-v05"></a>

## v0.5 candidate and evidence

The [generator](../../../../experiments/poc/phase3/newnas_profile.py) uses pinned v6 as a control and reuses [RC1 options](../../../../tests/fixtures/language/layered/core/options.proto). Retain the 496 rules, PB package, field numbers, types and oneof members. Use a separate output directory and Python descriptor pool. Reversing the bounded delta restores the original entry file descriptor. Upstream and pinned inputs stay unchanged. Both v6 and common options are dependencies. A v6-only loader has no implied support.

| Obligation | Candidate declaration | Checked scope |
|---|---|---|
| §§3.1–3.4 | DISPATCH previews the 32-bit plain header. Four exact keys route to two directional roots. The message still owns header octets. Keep the original conditions. | All 256 IDs per direction. Reject duplicates at all five sites. Stop on unknown IE, unknown ID or reordered input in this restricted witness. Unknown ID is unsupported under §4.1. Unknown IE and order handling are restricted choices. |
| §§4.2, 4.4 | Both TLV uses and IE types admit V of 1–255. Bind inner bytes only to the OCTET_STRING SIZE range. Remove the fixed eight-bit slice. | 510 complete frame round-trips including a following UL OS Type. Reject 0, 256, short parents and six single-layer rollbacks. OS Type stays at one. |
| §§5.1–5.3 | C4 reads the original 16-bit sibling entry_type. Mask 0100, 0200 and 0300 with FF00 and 1000 with FFFF. Remove four old discriminators. Terminate on unmatched keys. | All 65,536 codes. Preserve 769 keys across generated PB round-trips and exclude 64,767. Reject 1,538 absent or mismatched arms and four table mutations. |
| §§5.4–5.5, 7.1 | A C2 exit check admits only 00, 02 and 04. Check direction and UTF-8 for complete error text at the procedure layer, retaining raw bytes. | All 256 flag values. Even an error carrying OK remains an error. Classification cannot authorize a subtype or establish reassembly. |

**Bounds.** Check L ≥ 6 and contain 4 + L within the parent before body selection. A short unknown item fails its boundary first. A complete unknown item is unsupported. Failure of item two publishes no first item. Advance each prefix, payload and nested length within its own region. L=6 only establishes a bound. The selector never rewrites the low byte. The supplied raw key must match the outgoing arm. Never infer zero subtype bits from an arm name. Send permission remains separate.

**Reproduction.** The NEWNAS command above runs the [probe](../../../../experiments/poc/phase3/newnas_checks.py). Compare all three §10.1 vectors byte for byte through plain-frame projection, generated PB round-trip and reframing. Check two entries, apparent headers inside payloads and limits 65,525 and 65,526. The Actions artifact `newnas-rc1` includes the candidate proto, dependencies, descriptor set, Python classes, stubs and SHA256SUMS. Candidate descriptor SHA-256 is `3c67a81a02c6173e8e83c6bb62474abdbde1f77126f70f5c25207d2cadfeeadd`. This is a finite probe without a production Codec.

<a id="a4-acceptance"></a>

## NEWNAS A4 final acceptance review

**Restricted structural checks pass. Full instance acceptance remains open.** The baseline is NewNAS v0.5 Draft, revision 34 of 2026-12-15. Section 11 table 6 marks all seven items BLOCKING. Restrictions require protocol owner approval. Reuse the field identities, eight rules and directions from the [snapshot comparison](#reverse-v05) and [candidate witnesses](#candidate-v05). M–U1 and #28 supply the review method. Do not transfer NAS v8 duplicate recovery or presence relations to NEWNAS v6.

| Item and clauses | Actual RC1 declarations and observations | Support boundary and exit condition |
|---|---|---|
| OI-01 · §§3.3, 6.1–6.3 | Four BOTH conditions govern five optional fields across two roots. Of 24 presence combinations for both directions and IDs, 10 round-trip structurally and 14 fail guards on receive and send. | ID 1 permits absent capabilities. For ID 2 a bare header without 71 passes in each direction. The §6.2 request and response procedures use an actual container. Section 6.3 leaves universal mandatory presence open. The protocol owner must decide send and receive obligations on absence. |
| OI-02 · §§3.3, 4.3 | UL tag 18 binds OS Type. Its occurrence, IE and bytes field each require one octet. All 256 raw codes survive, including 00 and FF. | 01 is an example. Await assignments, reserved values and unknown handling. No invented enumeration or default mapping. |
| OI-03 · §5.4 | The body CHECK accepts exact 00, 02 and 04 in both directions. Reject combinations such as 06. Offset remains an independent 16-bit octet position. | 00 marks the last fragment, 04 promises more and 02 indicates no fragmentation. A flag alone cannot establish coverage. Mixed 02 and nonzero-offset procedure semantics remain open. |
| OI-04 · §§5.5, 8.3, 10.2 | PTI, payload_id and fragment_offset occupy 8, 16 and 16 bits. Each delegated payload consumes only the current entry remainder. There is no cross-message state declaration. | An outstanding pair cannot be reused on the same UE. Confirm origin, overlap, duplicates, gaps, timeout and cleanup. The [offline checks](#fragment-coverage) leave protocol status BLOCKED. |
| OI-05 · §§5.2, 5.5, 9.2 | The entries list must be nonempty. L=6 still identifies an explicit empty payload region. PB tracks presence and the wire region is mandatory. For all four arms reject missing input instead of synthesizing an empty field. Explicit empty bytes preserve the successor. | Empty values round-trip structurally only. LCP-1 rejects empty CLI input and does not fragment UL. The historical UL limit is 32 fragments. UL threshold, fragment size and empty permission remain open. |
| OI-06 · §§3.4, 4.1, 5.2 | Four-key DISPATCH excludes unknown IDs. All five sites forbid repetition. Encode by encoding_order. The strict projection stops on an unknown or reordered IE without publishing a good prefix. | Duplicate rejection is required. Stopping on unknown or reordered IEs is a restricted choice. Send order cannot define general receiver policy. No NAS skipping rule applies by analogy. |
| OI-07 · §§4.5, 5.2, 5.5 | Both lengths are two-octet big-endian. For k entries require `10k + Σ payload_octets ≤ 65535`. Debit remaining capacity before appending. Check totals 65534, 65535 and 65536 at 2, 3, 32 and 6553 entries. | Empty extents witness capacity only. Even empty entries cannot fit 6554 times. An inner length of 65535 cannot fit its parent. Protocol maxima and the precise AMF below-64-KB measure need confirmation. |

<a id="fragment-coverage"></a>

### Cross-message coverage and delivery

The [incremental checks](../../../../experiments/poc/phase3/newnas_acceptance.py) use the candidate descriptor, generated PB classes and [existing frame projection](../../../../experiments/poc/phase3/newnas_checks.py) in Actions. Check and round-trip each complete plain frame before the independent finite interval model. No production state machine runs. UE identity, outstanding requests and direction are test fixtures outside the public Codec interface.

1. Isolate UEs and correlate by (PTI, payload_id) within a UE. Distinguish a new request from a continuation. Changing type cannot bypass a busy pair. A reply may be 1000. Check another UE, wrong PTI or ID, mixed direction and a raw type change within a group.
2. Assume zero origin solely for the exercise. Compare half-open spans [offset, offset + N) using wide ends. Require one 00 at the final position and 04 elsewhere. Ordered spans must be contiguous from zero through the final end without overlap. Test 02 separately as a standalone entry. Ambiguous inputs produce no coverage witness. The model specifies no discard, wait, retransmit or timeout policy.
3. Check all six permutations of three fragments and 12 incomplete prefixes. The 15 nontrivial partitions of five bytes yield 260 arrival orders. Remove the last arrival from each and verify incomplete coverage. Also check two entries in one message combined with another message, 19 no-delivery controls and end 65536 without wraparound. Distinguish UL counts 31/32/33 from 33 independent entries in one frame.
4. Construct DL samples of 1499, 1500, 1501, 3000, 3001 and 48001 octets under the §5.5 example policy. The last spans 33 blocks at 1500, outside the scope of the UL limit. Treat 1000 as a downlink error under §7.1. Check split UTF-8 after complete coverage. Invalid text never yields success and text reading OK still signals error.

**Evidence.** The Actions artifact `newnas-rc1` includes `a4-review.json` with the descriptor digest and per-item status. Protocol fragmentation and reassembly under §10.2 remain BLOCKED. Keep the legacy single-entry path and proposed extension in §§9.2–9.3 separate. Prior §10.3.1 samples are unfragmented single entries. Live AMF / Handler success and error paths, large responses, registration and session regressions are NOT_RUN this round. The protocol owner must freeze semantics or explicitly approve the restricted scope. Then use actual fragment vectors and runtime results for acceptance. Real admission, IR and plan preservation remain with A5–A6.

<a id="phase3-witness"></a>

## Phase 3 · Evidence proposed for retention

**Reviewed subset. Full acceptance open.** See the [joint review index](../README.md#phase3-review). Keep the original v6 limits and four exact keys as negative controls. The RC1 comparison uses the corrected capability widths and class selector in [the candidate](#candidate-v05). Treat both as source corrections. They change the admitted domain.

The `phase3-NEWNAS` artifact contains schema.pb and source-spans.json. [Raw inspection](../../../../experiments/poc/phase3/source_spans.py) locates 38 options at 38 hosts and 496 ordered rule spans. Eight rules belong to NEWNAS. The other 488 remain in the imported inventory. Apply the [same eleven option-region controls](../nas/nas-schema-mapping.md#phase3-witness) in an independent process with v6 descriptors. A matching extension number does not authorize loading v8 metadata. The v6 process independently runs the [full-input failure check](../nas/nas-schema-mapping.md#atomic-snapshot). Initial load and replacement each reject seven mutations without affecting prior results.

[Local plan witnesses](../../../../experiments/poc/phase3/plan_witness.py) in plan-witness.json link 14 original field keys to 15 indexed slots under two AP uses. Entry type supplies both the raw scalar and the selector binding. It consumes bytes once. Check the digest against candidate.pb in `newnas-rc1`. The recorded slot count describes this projection only.

| Clauses | Mapping and reverse check | Limit |
|---|---|---|
| §§3.3, 4.5 | Keep separate UL and DL ID guards, positions and 71 TLV-E frames. Share the required C6 list bounded by the C3 parent end. | Only selected single-IE windows. A permitted ID cannot settle mandatory presence. |
| §§5.1–5.4 | Preserve the key, inner length, four C4 member identities, C2 field order and flags, and C1 payload remainder. Compare 14 windows against the existing frame projection. Check the raw subtype, second entry, outer cut, truncated and complete unknowns, wrong ID, empty list and invalid flags. | Delegate application bytes. The downlink error arm can be structurally represented even where procedure use is excluded. No fragmented delivery follows. |

The reverse walk rejects all eight graph mutations described in the NAS evidence. Full parser and compilation behavior remain unverified. Keep [all seven draft restrictions](#a4-acceptance) and the [offline coverage limits](#fragment-coverage).

<a id="compilation-audit"></a>

### RC1 declaration paths and C4 charge prefixes

Reuse [raw spans and local witnesses](#phase3-witness). In `phase3-NEWNAS`, `scope-review.json` checks the candidate in reverse by the [same method](../nas/nas-schema-mapping.md#compilation-audit). The A5-COMMON-004 and A6-COMMON-001/002/009 structural comparison covers two entries, eight business types, 28 fields, 17 type occurrences and 70 field paths. No path is missing or type orphaned. All five slot mutations fail. Only eight dedicated rules are referenced. The 488 imports remain inventory. All five named condition reads have earlier local providers. Two layouts have six steps with three field and one group references. Check C4 sources separately in object sets.

**A6-COMMON-004/007/008.** Following the [original row schedule](../../language/semantic-contracts.md#probe-order), the [checker](../../../../experiments/poc/phase3/charge_cuts.py) compares a linear scan with a masked index. Project only comparisons and send inverse events at each fixed site. The index retains hit depth. Sweep budgets from zero through one above the complete trace. Compare paid prefix, first denial, status and returned target.

| v0.5 source | Inputs | Check |
|---|---|---|
| §3.3 | 256 message IDs under each of two fixed directional prefixes | Retain original row identity even for a shared root. The complement adds no comparison after all ordinary misses. |
| §§4.5, 5.1–5.4 | All 65,536 raw AP keys | Receive checks 769 hits and 64,767 misses. Send retains the key. Request both the matching and a wrong arm on hits and intent on misses. A failed inverse stops there. Success triggers one forward check. |
| Evidence boundary | Missing, −1 and 65,536 in both directions | Stop before any row or inverse event. |

`charge-cuts.json` records 595,213 budget comparisons with 330,495 denials, 130,550 unsupported receives, 131,072 inverse failures, 12 evidence failures and 3,084 successes. Counts include multiple limits per input. Other resources are sufficient. Full 32-bit dispatch, all evidence and nesting costs, actual emission and cross-message reassembly remain outside this check. Retain [OI-01 through OI-07](#a4-acceptance) and existing proof status.

<a id="guarded-review"></a>

### A5–A6 · Guards and multi-item emission

Reuse the [C4 key domain](#compilation-audit) and [NAS declaration and threshold method](../nas/nas-schema-mapping.md#guarded-review). This adds bounded evidence for A5-COMMON-004/006 and A6-COMMON-001/002/004/007/008. See `declaration-plan.json` and `directional.json` in `phase3-NEWNAS`.

- **Declarations.** Recover eight business types, 28 fields, one real group, eight dedicated rules and nine direct rule references in both directions. Preserve the import inventory. Detect nine declaration mutations. Test both message IDs at five reads. All ten agree with the directional tag directories. Permission still does not imply mandatory presence.
- **Structural charges.** Project 70 paths across receive, measurement and emission for 210 traces with 1,620 events. Replay 1,782 denial thresholds and detect five trace mutations. Separate measurement and emission path counts authorize no double charging.
- **Multi-item measurement and emission.** For §§4.5 and 5.1–5.4 take masks and original rows from the indexed AP object set. Pair all four arms. Vary the second item across success, missing payload, illegal flags, mismatched member and unknown key. Distinguish explicit empty payload from absence. Add aggregate sizes 65,535 and 65,536. Check inverse, one forward check, measurement and staging per item. Emit the selected arms after all pass. Check every returned end against measurement. Of 82 cases, 17 emit and read back identically and 65 fail. Replay 1,465 denial thresholds. Separately inject failure before 919 actions, including interruption after writing the first item. No partial bytes escape.

The [checker](../../../../experiments/poc/phase3/prefix_review.py) executes only this AP list projection. Full message compilation, complete charging, arbitrary multiplicity and cross-message reassembly remain open. Protocol owners retain the seven decisions. Integration owners still need actual §10.2 traces.

<a id="phase3-exit"></a>

### Final support scope for #7 · NEWNAS

**Recommend acceptance of single-message structure.** Compare [NewNAS v0.5 revision 34](#reverse-v05) with fixed v6 and the [RC1 candidate](#candidate-v05). Two directional roots, four direction and ID keys. Capability TLV values occupy 1–255 octets. Keep the raw 16-bit AP key. Dispatch three high-byte classes and exact 1000 for 769 structural matches. Check parent and inner lengths before selection. A complete unknown entry is unsupported. Truncation takes precedence as a boundary error.

All [seven items in table 6](#a4-acceptance) retain protocol status BLOCKING. These decisions delimit the evidence for #7. Protocol approval remains with the draft owners. Tags and flags are hexadecimal.

| Item | RC1 support and stops | Outside the technical verdict for #7 |
|---|---|---|
| OI-01 | Apply directional ID guards at the five sites. Both ID 2 bare headers without 71 can round-trip structurally. Neither establishes successful §6.2 request or response. | Mandatory procedure presence and actual delivery. |
| OI-02 | Preserve all 256 raw OS values as one UL 18 octet without default mapping. | Assignments, reserved codes and peer interpretation. |
| OI-03 | Accept only 00, 02 and 04 in both directions. Reject 06. A flag alone cannot establish completeness. | Mixed fragments, final fragments and nonzero offsets in procedures. |
| OI-04 | PTI, payload_id and fragment_offset occupy 8, 16 and 16 bits. Hand off only the current Entry payload remainder. | Cross-message delivery, offset base, key reuse, overlaps, duplicates, gaps, timeouts and cleanup. |
| OI-05 | Require a nonempty list. Preserve explicit empty at L=6. Reject synthesis from an absent PB payload. | Application permission for empty data, UL size, fragmentation threshold and count. |
| OI-06 | Send unique ordered IEs. Reject duplicates on receive. Stop on unknown or unordered IEs under the restricted policy without publishing a prefix or importing NAS recovery. | General receive recovery and peer exceptions. |
| OI-07 | Enforce both lengths. Check `10k + Σ payload_octets ≤ 65535` before writing. Reject the entire staged result on overflow. | Protocol and assembled maxima and AMF deployment limits. |

**Delegation and reverse lookup.** `R-NEWNAS-APPLICATION-PAYLOAD` authorizes bounded bytes only at `NewNasApContainerEntryBody.payload`. Four arms per direction share this field, preserving eight call paths. Deduct six fixed body octets before handing off L−6 octets. Applications check error direction, text meaning and subtype permissions. The 488 imported rules confer no NAS contract.

In `scope-review.json`, `support.obligations` links the original OI identifiers to `newnas-rc1/a4-review.json` and the affected fields. §§3.1–3.3, 4.2/4.4 and 5.1–5.3 link headers, capabilities and dispatch. All 28 fields have reverse links. For example OI-04, 05 and 07 share payload field 5 for handoff, presence and capacity respectively. [Offline coverage](#fragment-coverage) cannot authorize reassembly. §10.2 remains BLOCKED. Live AMF, Handler, registration and session regression remain NOT_RUN. See the [joint review](../README.md#phase3-review).
