# PFCP Schema mapping and generic contract reuse

<a id="inputs"></a>

## Goal and inputs

[Final exit review](#exit-review) · [Second pass findings and declarations](#delta) · [Cross-protocol evidence](#reuse). The first pass below is retained at its original revision.

[Phase 4 #8](https://github.com/odango-chan/jiesheng-codec/issues/8) · **First pass record**. Can the existing language express two PFCP structures directly? Which receive policies need protocol-specific bindings?

[TS 29.244 V19.5.0](https://www.etsi.org/deliver/etsi_ts/129200_129299/129244/19.05.00_60/ts_129244v190500p.pdf) · Release 19 · ETSI TS 129 244 V19.5.0 (2026-03) · N4 · [RC1 a3561bf5](https://github.com/odango-chan/jiesheng-codec/commit/a3561bf5e01bfa77fcb71779a4722d547c0aeb0c)

The clauses below supply A0 sources and independent A1 requirements. Two independently authored restricted RC1 examples exercise A2 declarations and A3 composition. Neither represents an upstream PFCP Schema. The session example projects only the Create PDR subsequence of an establishment request. The complete request, full IE catalog, session state and vendor payloads remain outside this pass.

[heartbeat.proto](https://github.com/odango-chan/jiesheng-codec/blob/16a090fd8c54395d4bf1d7571f61fd80617cddc2/experiments/poc/phase4/heartbeat.proto) · [pdr.proto](https://github.com/odango-chan/jiesheng-codec/blob/16a090fd8c54395d4bf1d7571f61fd80617cddc2/experiments/poc/phase4/pdr.proto) · [core/options.proto](../../../design/generic-codec/fixtures/layered/core/options.proto) · [16a090fd](https://github.com/odango-chan/jiesheng-codec/tree/16a090fd8c54395d4bf1d7571f61fd80617cddc2/experiments/poc/phase4)

Reuse follows the [language](../../../design/schema/language-design.md), [encoding rules](../../../design/schema/encoding-rules.md), [semantic contracts §§4.2–4.7](../../../design/schema/semantic-contracts.md#closure) and [compilation design](../../../design/schema/compilation-design.md). Direct means an existing declaration and contract. Parameter means the site needs a policy binding. Open means a candidate or missing evidence. The plan column states required preservation. No production plan has been generated.

<a id="matrix"></a>

## From independent requirements to plan obligations

Lengths count octets. L is the 16-bit length of the enclosing frame and e its exclusive end. H and G denote the Request and Projection roots respectively. Field, table and rule names index back to the source clauses in the first column.

| Source and independent requirement | Declaration site and assessment | CoreSyntax → required plan behavior |
|---|---|---|
| §§7.2.2, 7.3, 7.4.2.1 · Node Heartbeat Request type 1. L counts everything after the first four octets | Direct · H.version through kind, body.FRAME, Remainder.sequence_number and last. send_spare and send_last apply on send. Spare bits do not reject reception | C1 bit group and 24-bit sequence number, C2 order, C3 establishes e after octet four. Measure the body once on send. Require exact root exit. Spare bits do not drive reception. Their public projection needs review |
| §§7.4.2.1, 8.1.2, 8.2.65 · Mandatory type 96, known prefix of four, legacy receivers tolerate extensions | Parameter · heartbeat.timestamp, 16-bit key and 16-bit prefix, LIMIT 1, FIRST, IGNORE_SUFFIX, require_timestamp. Optional Source IP Address excluded | C4 selects, C3 bounds first, C6 ranks complete occurrences, C1 takes 32 bits, C2 checks presence at exit. A short prefix cannot trigger suffix disposal. Charge and record discarded extensions on receive only |
| §§7.2.3.3–4, 7.5.2.1–2, 8.1.2 · At least one Create PDR, possibly several. Type definitions identify groups. Receive in any order | Direct · G.items → requests.create(1) → pdr.id(56), precedence(29), pdi(2) → pdi.source(20). END and require_* at each level. Only leaf widths checked | C6 repeats pure C4 with C3 measuring complete child frames. Reset ranks per parent. C2 checks mandatory members. Concatenating bare values or enforcing declaration order on receive fails. Session state belongs above the codec. PDR ID uniqueness within a session is unverified |
| §§7.6.9–10, 8.1.2 · Handle only the first unless repetition is specified. Discard a known unexpected IE, log and continue | Parameter · FIRST on each singleton. No such limit on requests.create. All four outside rows terminate with restricted UNSUPPORTED. Unexpected, other legitimate and unknown keys still need distinct classification | C6 validates the span before skipping excess. A terminal C4 complement cannot implement continuing Skip. Bind classifications and error precedence by scope. A later occurrence cannot replace a handled first one |
| §§7.2.1A, 7.2.2.3–4 · Session S=1. An unavailable peer SEID at establishment still occupies eight octets set to zero. MP controls priority and FO indicates another message | Open · Outside G. Candidate independent S, MP, FO bits and guarded fields. An outer layer delimits bundled messages individually | C1/C4 read owned bits. C3 includes the remaining 12 header octets in L. L=11 cannot fit them. A nonzero SEID test loses presence. Never consume a following message as a suffix |
| §§5.6.3, 8.1.2 · In Update PDR, zero-length URR ID(81) or QER ID(109) can request removal | Open · Modification site only. Candidate retained type and length with local CHOICE selecting EMPTY or a value. Check inverse send mapping and combinations with repeated items | C6 retains the framed occurrence. C4 distinguishes empty and valued branches. The empty item advances four. Absence, a null item and a four-octet numeric zero must stay distinct. Session procedures apply removals |
| §8.1.1 · With the type high bit set, L includes a two-octet Enterprise ID. Exclude 10415 | Open · Bound the value before reading the ID. L=1 is too short. L=2 fits the envelope only. Equal types from different enterprises require separate interpretation | C3 → C1 → C4 routes by enterprise and type. Bounded raw preservation is possible. Consider a versioned C10 only for interpreting vendor values, currently unsupported |
| §§7.2.3.2, 7.6.3, 7.6.6–10 · Send conditions, available receiver knowledge and procedure state differ. Missing conditional-optional items do not trigger the same error | Parameter and open · WHEN for wire prerequisites, directional CHECK for available message facts. State, logging and replies belong above the codec. Heartbeat Request has response exceptions for missing items and invalid length | C4 reads timely facts only. C2 exit cannot change earlier consumption. Combined recovery must preserve framing failures, first error, paid budget and rollback. Never catch truncation or budget refusal to continue |

<a id="witnesses"></a>

## Witnesses and reuse limits

[check.py](https://github.com/odango-chan/jiesheng-codec/blob/16a090fd8c54395d4bf1d7571f61fd80617cddc2/experiments/poc/phase4/check.py) · [Actions 52914180007](https://github.com/odango-chan/jiesheng-codec/actions/runs/52914180007) · [pfcp-descriptors](https://github.com/odango-chan/jiesheng-codec/actions/runs/52914180007/artifacts/18308023783)

Each descriptor closure compiles separately. The script checks four tables, six typed rows and the restricted exits. It inspects options statically and compares finite arithmetic and rank examples with these expectations. The artifact contains individual digests. These checks do not execute Load, Decode or Encode.

- A minimal structural H example is `20 01 00 0c 00 00 01 00 00 60 00 04 01 02 03 04`. Total 16, L=12. With child spans fixed, a parent allowance of 11 overruns and 13 leaves one. Increasing the timestamp value length to five with an extension octet fits 13 exactly. Missing timestamp fails the exit check.
- In G the PDI value spans five and its frame spans nine. Create PDR content spans 6 + 8 + 9 = 23, or 27 with its header. All six orders of three children fit. Changing the PDI limit to four or six with the same child gives overrun or residual data. The next group accepts its own first ID. An extra ID in one group cannot supply a missing PDI.
- Reuse the 13-octet [encoding rules](../../../design/schema/encoding-rules.md) example. 6+7 fits, 6+8 overruns and 6+6 leaves data. It tests spans alone and cannot stand for a valid Create PDR.

### Delta from Phase 3

| Reviewed evidence | Reuse and difference |
|---|---|
| [M–U1 and #28](../../../validation/nas/nas-schema-mapping.md#phase3-delta) | Reuse ownership, site-specific framing and progress. PFCP independently fixes two 16-bit prefixes and measurement origins. NAS LV/LV-E rulings and list maxima do not transfer. |
| [NAS reception](../../../validation/nas/nas-schema-mapping.md#nas-acceptance) and [occurrence contract](../../../design/schema/semantic-contracts.md#receive-policy) | Reuse framing before rank and local rollback. PFCP needs separate bindings for allowed repetition, excess, unexpected items and response exceptions. |
| [NEWNAS AP](../../../validation/newnas/newnas-schema-mapping.md#candidate-v05) and [support scope](../../../validation/newnas/newnas-schema-mapping.md#phase3-exit) | Reuse key ownership and parent bounds. PFCP groups depend on the enclosing table and the enterprise key lies inside the frame. Neither AP masks nor cross-message conventions carry over. |

**Initial finding.** Both projections use C1, C2, C3, C4 and C6 directly. No counterexample yet requires new syntax or a changed generic contract. Under the [current layers](../../../verification/formal/formal-verification.md#assurance-layers), A4 still requires comparison of independent requirements and actual declarations on identical scope. A5 admission and both A6 preservation steps remain unverified. Physical plan size, A7, A8 and interoperability are unassessed.

<a id="delta"></a>

## Second pass · nulls, recovery and special encodings

**Decision.** The restricted projections reuse RC1 with site-specific policies. No evidence requires a generic language change. These findings supersede corresponding open entries in the first pass. Other limits stand.

[ETSI PDF](https://www.etsi.org/deliver/etsi_ts/129200_129299/129244/19.05.00_60/ts_129244v190500p.pdf) · [SHA-256](https://github.com/odango-chan/jiesheng-codec/actions/runs/52915490101/job/163822870935) `43ff0908192aa7d0dc244a4ba5c8e5f3bafad2623c7e4562d5434c940df614ae`

[heartbeat.proto](../../../../experiments/poc/phase4/heartbeat.proto) · [pdr.proto](../../../../experiments/poc/phase4/pdr.proto) · [update.proto](../../../../experiments/poc/phase4/update.proto) · [session.proto](../../../../experiments/poc/phase4/session.proto) · [check.py](../../../../experiments/poc/phase4/check.py)

[b20b5f66](https://github.com/odango-chan/jiesheng-codec/tree/b20b5f66c5e848ebe4c86287e7cd010910ef282a/experiments/poc/phase4/) · [Actions 52915654161](https://github.com/odango-chan/jiesheng-codec/actions/runs/52915654161)

The same N4 edition supplies the challenges. Deletion tests explicit presence, reception tests bounded recovery, the two tunnel-related IEs test different layouts for similarly named flags, and vendor data tests domain and delegation boundaries. Reuse the M–U1, #28 and #39 premises and counterexamples above without importing NAS values or default actions. Artifact INPUTS pins four sources and the original RC1 options. SHA256SUMS pins four independent descriptor sets and sites.json. This index links actual oneofs, tables, rows and members back to the plan obligations below, including skips and stops. It generates neither IR nor executable plans.

### Three Update PDR inputs

§§5.6.3, 7.5.4.2 Table 7.5.4.2-1, 8.1.2, 8.2.36, 8.2.54, 8.2.75. Project one type 9 group in a modification request with mandatory PDR ID(56). URR ID(81) and QER ID(109) share Association. Each represents its complete list of associated identifiers. Examples show whole child frames in hex.

| Input | Actual declaration and external meaning | Plan obligation |
|---|---|---|
| No such type | No corresponding items member. Keep existing associations | C6 creates no occurrence. Do not manufacture a null item |
| `00 51 00 00` | Explicit urr.length zero, payload unset. Remove all URR associations for this PDR | C4 updates.urr reads the type. C1 alone owns L. Local C4 association.remove_all selects EMPTY. Total progress is still four |
| `00 51 00 04 00 00 00 00` | identifier is set to zero. Preserve the number without asserting a provisioned ID | association.identifier uses L to bound the 32-bit C1 under C3. No second prefix. Advance eight |
| `00 6d 00 00` | A qer null item affects only QER associations | Retain distinct parent member identities despite shared child structure |

**Parameterized** · [Unit send relation](../../../design/schema/semantic-contracts.md#unit-send). Reject a missing key, L=0 with a value, L=4 without a value and short L=1–3 bodies. With L=5 and only four octets available, fail containment first. With all five available, a legacy receiver can retain the four-octet value and record the discarded suffix. Retained L=5 conflicts with a four-octet send measurement. A newly supplied L=4 value can be sent. Never silently rewrite the retained key. One null item requests removal of all associations of its kind. Preserve type and order when null and valued items coexist. Do not infer last-wins or apply state updates. Procedure resolution of mixed commands is excluded.

### Receive recovery

| Clause and distinguishing case | RC1 binding | CoreSyntax → plan and responsibility |
|---|---|---|
| §§7.6.1, 7.6.9, 7.4.2.1 · New optional or conditional-optional vs known unexpected | heartbeat.future_optional_probe uses 32766 solely as a synthetic key for the former. unexpected_pdr_id uses known 56. Both RECEIVE_ONLY and SKIP | Parameterized · C4 preserves row identity, C3 checks the complete frame first, C6 advances to e and continues to 96. Silent for the former. The adapter logs the latter. Truncation stops both |
| §§7.4.2.1, 8.2.138 · Legal optional Source IP Address(192) omitted | heartbeat.outside is UNSUPPORTED | Unsupported · Stop after the complete key. This is a scope limit. Do not treat the entire complement as new optional items or claim arbitrary unknown coverage |
| §§7.2.3.3–4, 7.6.10 · Singleton repeats, permitted lists and reordering | timestamp and local_fteid bind LIMIT 1 and FIRST. Create PDR and association lists have no such cap | Parameterized · Frame before ranking per parent. Skip complete excess occurrences only. Locally ignored first items still occupy rank under RC1. The repetition clause alone does not prove all combined error priorities |
| §§7.5.2.2 Table 7.5.2.2-2, 7.6.8, 8.2.3 · Optional Local F-TEID(21) inside PDI | pdi.local_fteid catches only direct family and choose_dependency exit checks. Traffic Endpoint ID excluded | Parameterized · Roll back this item only on bounded semantic failure. A following Source Interface can survive. Propagate send errors, short bodies, unbound checks, unavailable dependencies and budget refusal. Never catch the identically named family on mandatory CP F-SEID |
| §§7.6.3, 7.6.6–8 · Short header, inconsistent length, missing mandatory IE and semantic errors | Separate root Exact, C3, require_* and C2 checks. Spare bits do not reject reception | Adapter · Distinguish a short header from inconsistent message length. Split requests and responses. Keep Heartbeat Request response exceptions for missing and invalid-length IEs. Do not silently substitute for Echo Request in §7.6.8. Logging, Cause, replies and retransmission are external |

### Special encodings

| Source and declaration | Witness and counterexample | Plan obligation and scope |
|---|---|---|
| §§7.2.1A, 7.2.2, 7.3, 7.5.2.1 · session.Header and Body, type 50 with no peer SEID available | S=1 still carries eight zero SEID octets. L=11 overruns, 12 fits only the remaining header and lacks mandatory CP. MP=1 permits priority 0–15 in the upper nibble. MP=0 sends it as zero. Always send the low nibble as zero | Direct · C1/C2/C3. Retain raw bits. Interpret priority only for MP=1. Single message FO=0. FO=1 bundling and session decisions are external |
| §§8.2.3, 8.2.37 · LocalFteid and FSeid | Flag 01 selects IPv4 with value length 9 in the former and IPv6 with length 25 in the latter. Dual stack lengths are 25 and 29. Both require at least one family | Parameterized · C1 splits bits, C4 evaluates WHEN before use, C2 checks on exit. For the former CH=1 removes TEID and addresses, 05 has length 1, 0d adds CHOOSE ID for length 2. CHID requires CH. The latter always carries a 64-bit SEID. Do not share a mask |
| §8.1.1 · session.vendor_probe, fixed test type 0x8001 | L=1 too short, 2 fits the enterprise number alone. Exclude 10415. With a minimal CP item of 17, subtract 12, 17, 4 and 2 to leave at most 65500 octets. 65501 overruns | Direct · C3 bounds enterprise and content first. C1 retains the enterprise number and raw REST. Other types such as 0x8002 stop. Envelope checks confer no vendor payload validity |

**Adapter / Delegate** · Retain the enterprise number even for equal types. No vendor value contract or C10 invocation here. Interpretation would require enterprise, type, version, domain, measurement, errors, budgets and transaction guarantees. Reject missing required bindings at Load. Never retry or fall back on short return. See [§4.11](../../../design/schema/semantic-contracts.md#v1-active). [#9](https://github.com/odango-chan/jiesheng-codec/issues/9) must preserve raw spans, row identity, first error, paid charges and ancestor rollback. No new public Context or protocol branch.

<a id="reuse"></a>

### Cross-protocol evidence and exit boundary

[Checks](https://github.com/odango-chan/jiesheng-codec/actions/runs/52915654161/job/163823406446) cover 22 row sites across seven tables including stops. They include 70 length/value combinations plus a missing key, 1,024 flag octet and direction combinations across two types, and 512 MP/final-octet pairs. PB serialization checks explicit presence and order only. The script reads options, evaluates finite Boolean expressions and checks projections over supplied spans and events. It does not derive faults from wire input or execute production Load, full compilation or budget rollback.

| Capability | Accepted NAS / NEWNAS evidence | PFCP bounded witness and exclusions | NGAP |
|---|---|---|---|
| SEQUENCE, nesting, length and bounds | NAS sites, NEWNAS AP | Groups and two levels of 16-bit framing. No arbitrary depth claim | Reference only |
| CHOICE, Selector and conditions | NAS directional selection, AP retained key | Nulls, bit positions, CH and CHID. External procedure state | Reference only |
| SEQUENCE OF, repetition and count | NAS lists, AP counts | END, physical rank and capped MATCH. Independent wire COUNT prefix untested | Reference only |
| Unknown items and recovery | NAS local recovery, AP restricted stop | Selected SKIP, FIRST and two checks. Not all overlapping errors | Unverified |
| Delegation and encoding rules | NAS bounded interface, restricted external domains | Enterprise envelope and raw value. Isolated C10 controls only, no actual PFCP delegate | Unverified |

Each reviewed family uses native wire rules. NGAP provides a structural reference only. BER and PER are neither validated nor implemented here. Reuse existing contracts first, then assess site parameters. Assign procedure state and external interpretation to adapters or delegates. Stop explicitly if reliable expression is unavailable. Consider a V1 extension or V2 only after independent review of a reproducible cross-protocol counterexample, impact and compatibility analysis.

<a id="exit-review"></a>

## #8 exit review

**Technical review passed. Recommend exit within the current scope.** The four restricted declarations are unchanged. No generic counterexample requires changing Language V1 or the Semantic Contracts. Inputs to [#10](https://github.com/odango-chan/jiesheng-codec/issues/10) are the [independent clauses and mapping](#matrix), [additional decisions](#delta), [capability matrix and extension rules](#reuse) and the bounded evidence below. Full PFCP, NGAP, BER/PER and actual interoperability remain outside the verdict.

[67838f2c](https://github.com/odango-chan/jiesheng-codec/commit/67838f2c7c14db596d9900946bf0dfd1a067f7e1) · [Actions 52917430047](https://github.com/odango-chan/jiesheng-codec/actions/runs/52917430047/job/163829232735) · [pfcp-descriptors](https://github.com/odango-chan/jiesheng-codec/actions/runs/52917430047/artifacts/18309667527) · [exit_review.py](../../../../experiments/poc/phase4/exit_review.py)

### Compilation and reverse tracing

Apply [compilation §§1–5](../../../design/schema/compilation-design.md#ld-v) and [observable equivalence §16.4](../../../design/schema/semantic-contracts.md#compilation-equivalence). Reuse the typed option and budget prefix tools from [NAS](../../../validation/nas/nas-schema-mapping.md#guarded-review) and [NEWNAS](../../../validation/newnas/newnas-schema-mapping.md#guarded-review). Retain M–U1, #28 and [#7 scope](../../../validation/README.md#phase3-review) without repeating the protocol audit.

| Trace entry | Correspondence in the artifacts | Failure conditions and decision |
|---|---|---|
| Declarations → CoreSyntax | In each of four `*-trace.json` files, source records fields, explicit presence, real groups, synthetic groups and ordered options by descriptor owner. From the root, core expands C1, C2, C3, C4, C6, guards and exit checks at call sites. Rows carry table ordinals and clause references. | 19 types, 59 fields, 61 field paths, 6 guards and 19 checks. Independently expand paths from the type graph, check declaration reachability and reject lost shared calls. |
| CoreSyntax → IR → Plan | ir.ops uses child-first indices and ordered edges. In plan.code, ir points back to the original node, arg selects a parameter pool entry and next contains ordered relative offsets. phases identifies receive, measure and write responsibilities. | 160 review instructions. Physical addresses do not define logical order. Check bounds, orphans, extra nodes, misdirection and duplicate use. This count does not estimate production plan size. |
| Plan → declarations | Follow next from entry to rows, members and calls. Recover IR and core. Use site to distinguish occurrences and source to reach the owner. Rebuild field frames, options, checks and rows independently from the plan and compare with the fixed descriptors. | Rejected 508 structural and parameter mutations. Additionally, substitute a second prefix for the URR and QER length references independently. Detect both faults. |
| Key domain and inverse selection | 7 tables and 22 original row sites. Two uses of association give 8 selection sites overall. Enumerate all 16-bit keys per site. Compare linear and indexed row identity, action, probe depth and writable member or EMPTY. | 524,288 site/key pairs. A miss retains all ordinary probes. No extra charge for the complement itself. Receive-only and restricted stops have no send inverse. This checks the key/member relation. Payload validity is separate. |

**Two failures retained.** The reverse checker at [9fb4e5aa](https://github.com/odango-chan/jiesheng-codec/actions/runs/52917228373) merged the two Association uses by definition before completing their frames. It now reconstructs each source row and use path separately. The recovery check at [1fe435d3](https://github.com/odango-chan/jiesheng-codec/actions/runs/52917309392) read PDI rows 20, 21 in physical order. C4 must follow declaration order, 21 then 20. A hit on 21 would otherwise pay one extra probe. The correction retains a negative control swapping the ordered edges. Both findings affected validation tools. Existing common contracts already specify the required behavior.

### Combined recovery and delegation

- **Receive.** 10 PDI scenarios with child regions, lengths and local events supplied by the enclosing projection. A framed invalid first occurrence rolls back locally and consumes rank. Excess still needs verified bounds. A subsequent Source Interface can survive. A new parent resets ranks. If a second parent lacks a required member, even the first parent's staged values remain unpublished. Short bodies, overruns, foreign checks and tails stop separately.
- **Send.** 6 Update PDR identifier list projections. Missing keys fail first. Inverse lookup validates explicit nulls or valued members. Private writing starts only after all measurements succeed. A second-item return mismatch delivers no first item. Retained length five still conflicts with a four-octet value.
- **Budget.** 16 projections and 242 events. The [prefix checker](../../../../experiments/poc/phase3/prefix_review.py) replayed 417 increases at one below the required limit. Compare the first refused action, path, dimension and previously paid prefix. Costs are illustrative. Arbitrary nesting, full parser access and actual allocations are untested.
- **Delegate.** The four declarations have zero actual C10 sites. session.vendor_probe retains bounded raw bytes. A private Vendor.opaque options copy uses a test interface to isolate [§4.11](../../../design/schema/semantic-contracts.md#v1-active). Missing binding, wrong version, non-private output, incomplete operations and missing reservation cap all reject. 40 bounded controls cover receive, measure and write including insufficient credit, short or excess return, wrong type, child error, unverifiable reporting and ancestor rollback. Settle trusted reports once. Retain the reservation as an upper bound for unverifiable usage. Controls supply interface reports and a single work dimension. No vendor implementation ran and no delegate was added to a Profile.

### Disposition

Keep the [overall layers](../../../verification/formal/formal-verification.md#assurance-layers) unchanged. A0–A4 remain scoped to the existing clauses, four declarations and restricted instances. A5–A6 gain the admission counterexamples and bidirectional structural and event projections above. The artifacts start at protoc descriptors. Full source checks, production Load, all-error equivalence and formal proof remain separate. A7–A8 were not run.

- **#8** meets technical exit criteria for the scoped challenges, support classifications, bidirectional evidence and extension rules. Zero unresolved Generic Gaps in scope. Delegate providers, session state, all vendor types and independent wire COUNT prefixes remain unverified or excluded per the [matrix](#reuse).
- **[#9](https://github.com/odango-chan/jiesheng-codec/issues/9)** should preserve ordered edges, site bindings, first failure and rollback, and verify real resource accounting and selected delegates. **#10** may review the language independently before all of #9 completes. #10 must also consider the separate NGAP ASN.1/PER architecture assessment in [#46](https://github.com/odango-chan/jiesheng-codec/issues/46). Full PFCP integration in [#47](https://github.com/odango-chan/jiesheng-codec/issues/47) and full NGAP integration in [#48](https://github.com/odango-chan/jiesheng-codec/issues/48) are deferred and are not freeze prerequisites. Freeze requires an independent language ACCEPT and explicit Owner acceptance. Engineering implementation needs separate authorization.

Reproduce with the four pinned protoc invocations and one temporary directory in the [workflow](../../../../.github/workflows/pfcp-schema-witness.yml). After generation run `PYTHONPATH="$out" python -B experiments/poc/phase4/exit_review.py "$out"`. Input/descriptor mismatch, reverse discrepancies, escaped mutations or budget prefix mismatches fail the check. Inspect INPUTS, SHA256SUMS, sites.json and exit.json. Reuse the [verified edition fingerprint](#delta).
