# PFCP Schema mapping and generic contract reuse

<a id="inputs"></a>

## Goal and inputs

[Phase 4 #8](https://github.com/odango-chan/jiesheng-codec/issues/8) · **In progress**. Can the existing language express two PFCP structures directly? Which receive policies need protocol-specific bindings?

[TS 29.244 V19.5.0](https://www.etsi.org/deliver/etsi_ts/129200_129299/129244/19.05.00_60/ts_129244v190500p.pdf) · Release 19 · ETSI TS 129 244 V19.5.0 (2026-03) · N4 · [RC1 a3561bf5](https://github.com/odango-chan/jiesheng-codec/commit/a3561bf5e01bfa77fcb71779a4722d547c0aeb0c)

The clauses below supply A0 sources and independent A1 requirements. Two independently authored restricted RC1 examples exercise A2 declarations and A3 composition. Neither represents an upstream PFCP Schema. The session example projects only the Create PDR subsequence of an establishment request. The complete request, full IE catalog, session state and vendor payloads remain outside this pass.

[heartbeat.proto](../../../experiments/poc/phase4/heartbeat.proto) · [pdr.proto](../../../experiments/poc/phase4/pdr.proto) · [core/options.proto](../../design/generic-codec/fixtures/layered/core/options.proto) · [16a090fd](https://github.com/odango-chan/jiesheng-codec/tree/16a090fd8c54395d4bf1d7571f61fd80617cddc2/experiments/poc/phase4)

Reuse follows the [language](../../design/schema/language-design.md), [encoding rules](../../design/schema/encoding-rules.md), [semantic contracts §§4.2–4.7](../../design/schema/semantic-contracts.md#closure) and [compilation design](../../design/schema/compilation-design.md). Direct means an existing declaration and contract. Parameter means the site needs a policy binding. Open means a candidate or missing evidence. The plan column states required preservation. No production plan has been generated.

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

[check.py](../../../experiments/poc/phase4/check.py) · [Actions 52914180007](https://github.com/odango-chan/jiesheng-codec/actions/runs/52914180007) · [pfcp-descriptors](https://github.com/odango-chan/jiesheng-codec/actions/runs/52914180007/artifacts/18308023783)

Each descriptor closure compiles separately. The script checks four tables, six typed rows and the restricted exits. It inspects options statically and compares finite arithmetic and rank examples with these expectations. The artifact contains individual digests. These checks do not execute Load, Decode or Encode.

- A minimal structural H example is `20 01 00 0c 00 00 01 00 00 60 00 04 01 02 03 04`. Total 16, L=12. With child spans fixed, a parent allowance of 11 overruns and 13 leaves one. Increasing the timestamp value length to five with an extension octet fits 13 exactly. Missing timestamp fails the exit check.
- In G the PDI value spans five and its frame spans nine. Create PDR content spans 6 + 8 + 9 = 23, or 27 with its header. All six orders of three children fit. Changing the PDI limit to four or six with the same child gives overrun or residual data. The next group accepts its own first ID. An extra ID in one group cannot supply a missing PDI.
- Reuse the 13-octet [encoding rules](../../design/schema/encoding-rules.md) example. 6+7 fits, 6+8 overruns and 6+6 leaves data. It tests spans alone and cannot stand for a valid Create PDR.

### Delta from Phase 3

| Reviewed evidence | Reuse and difference |
|---|---|
| [M–U1 and #28](../nas/nas-schema-mapping.md#phase3-delta) | Reuse ownership, site-specific framing and progress. PFCP independently fixes two 16-bit prefixes and measurement origins. NAS LV/LV-E rulings and list maxima do not transfer. |
| [NAS reception](../nas/nas-schema-mapping.md#nas-acceptance) and [occurrence contract](../../design/schema/semantic-contracts.md#receive-policy) | Reuse framing before rank and local rollback. PFCP needs separate bindings for allowed repetition, excess, unexpected items and response exceptions. |
| [NEWNAS AP](../newnas/newnas-schema-mapping.md#candidate-v05) and [support scope](../newnas/newnas-schema-mapping.md#phase3-exit) | Reuse key ownership and parent bounds. PFCP groups depend on the enclosing table and the enterprise key lies inside the frame. Neither AP masks nor cross-message conventions carry over. |

**Initial finding.** Both projections use C1, C2, C3, C4 and C6 directly. No counterexample yet requires new syntax or a changed generic contract. Next, test both directions for null and unexpected items before session headers and delegation. Under the [current layers](../../verification/formal/formal-verification.md#assurance-layers), A4 still requires comparison of independent requirements and actual declarations on identical scope. A5 admission and both A6 preservation steps remain unverified. Physical plan size, A7, A8 and interoperability are unassessed.
