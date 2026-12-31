# Language V1 RC1 · Support and composition

> **Language V1 · FROZEN** · [#10 A](https://github.com/odango-chan/jiesheng-codec/issues/10) · [32435381](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/generic-codec/grammar-coverage.md)  
> The constructor vocabulary and its composition within the accepted scope. The finite witnesses below retain their original limits.

Use [declarations](../language/language-design.md) to write the values, [§§3–4](../language/semantic-contracts.md#closure) for meaning and [Load](../language/compilation-design.md) for admission. The eleven names describe historical needs. Under the ordered, bounded and causal contracts, five structural forms and one external action suffice for the rows below. Bare historical names omit assertions, absence and occurrence projections. No global minimality or protocol-wide result follows.

<a id="support"></a>
## Support matrix

Read A3 numbers as suffixes of A3-COMMON in the [ledger](../verification/traceability/TRACEABILITY.md#assurance-map). Apply 001, 011 and 012 to every row. The final column names proof duties, not results.

| Need | Declaration → source fact | Decision and reason | IR → physical responsibility | A3 |
|---|---|---|---|---|
| C1 Primitive | BITS, scalar, string → domain, width | Retain. Exactly one typed access. | Primitive → checked spans, masks, conversion | 002–003 |
| C2 Sequence | SEQUENCE, CHECK → order, exit predicates | Retain with checks. A guard cannot validate a later echo. | Sequence → slots, scoped folds | 004,017 |
| C3 BoundedRegion | FRAME, DERIVE → measured extent | Retain. A parent cap alone cannot identify a child end. | BoundedRegion → measured slice and return | 006,015 |
| C4 Choice | CHOICE, CASE, SET → decision | Retain. One decision determines the arm and its frame. | Choice → lookup, inverse and edge | 005,014,016 |
| C5 Presence | WHEN → guarded slot | C4 Project. A zero payload alone loses absence. | Choice → guard and presence bit | 007 |
| C6 Repeat | SEQUENCE_OF, ROW → stop, rank, projection | Retain with W and X. Kept length loses skipped ranks. | Repeat → loop, staged occurrence log, stable slots | 008–009,015 |
| C7 Placement | order, LAYOUT → ownership | Replace. The returned cursor identifies the anchor. | C2 + C1/C3/C4/C6 → offsets and masks | 003–004,006 |
| C8 Nested | message reference → imports | Typed edge. Retain frame identity without an extra instruction. | call edge → push, checkpoint, restore | 004,007 |
| C9 OpaqueBytes | OCTET_STRING → raw span | C1, no inner interpretation. | Primitive → preserve bytes | 010 |
| C10 Delegate | DELEGATE → signed-off interface identity | Retain only for actual external effects, conditional on contract. | Delegate → reserve, call, reconcile | 010,018 |
| C11 Dispatch | DISPATCH → typed entry | C4 Entry. Retain entry identity, miss and inverse. | Choice → DispatchTable, MessageEntry | 005,016 |

<a id="composition"></a>
## Composition matrix

Apply the union of the A3 columns to each interaction, with [Local, Link and Rank](../language/semantic-contracts.md#constructor-lift). Static ambiguity fails Load. A bad object fails Encode and malformed wire fails Decode unless the row authorizes specific recovery. The following witnesses retain the [RV cases](https://github.com/odango-chan/jiesheng-codec/blob/31179fa9a6173d9551f876736fa46030ffc6df58/docs/design/generic-codec/grammar-coverage.md#v1-checks) and [#28 counterexamples](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.md).

| ID | Composition | Admissible case | Counterexample and decision |
|---|---|---|---|
| RV-01 | C1 + C2 | High 3 bits 101 and low 5 bits 00011 produce A3. Read back 5 and 3. | 8 in the first slot fails Encode before mutation. Two primary writers for bit 2 fail Load. |
| RV-02 | C3 + message edge | Enter at 16 in [8,48). An 8-bit prefix of 2 bounds [24,40). Resume at 40. | Prefix 4 would end at 56. A longer outer input cannot rescue the read. Decode fails at 48. |
| NAS-R07 | C1 + C3 + C6 | Derive length 1 and count 0 from the selected body. | A checked zero contradicts that length but matches the count. No new wire constructor. |
| RV-03 | C4 + message edge | A previously bound flag permits a present zero. A skipped block exports no child facts. | A later flag that determines its own location through the block fails Load. A late equality check can run at exit. |
| RV-04 | C2 + C6 | Adjacent keys a,b pass the pair check. Two distinct slots with one present pass exclusivity. | a,c,b fails at the first broken pair. Two present slots fail even with identical values. Neither direction commits a prefix. |
| RV-05 · NAS-R01 | C6 + C4 | For repeatable A and singleton B, A1 B1 A2 yields A=[1,2], B=1. First(1) for B consumes A1 B1 B2 and keeps B1. | Strict rejects B2. Both reject two outgoing B values. Reject a zero-width exhaustion loop at Load. |
| RV-05 | C3 + C6 | For two-octet elements, stop before a sibling-owned FF marker. | Strict rejects one residual byte without a marker. Never search the next region. |
| NAS-R04 | C3 → C4 → C6 → C2/C4 | Select a count interval, consume exactly n items and hand the endpoint to the suffix. The parent checks exact consumption. | Global range alone admits (3,0) and (5,0). Exhausting the rule as a list steals the suffix. |
| NAS-R05 | C6 → C4 → C2 | Evaluate typed matches at the owner exit. Merge child counts only for the declared enclosing observation. | A flat search pairs unrelated instances. Counting parents loses multiplicity. Message input alone cannot establish UE-wide state. |
| RV-02/05 · NAS-R01 | C3 + C6 + message edge | FinishTail consumes a certified residual to the exact child end. Resume the sibling there. | The same residual cannot satisfy a count, a marker or a truncated outer extent. |
| RV-03/05 · NAS-R01 | C6 + C4 + C2 | Two counted entries, first excluded. Only index 1 exports a value. | A guard cannot reuse index 0. Exhaustion during Skip fails the call. |
| RV-06 | C4 + C1 | Synthetic A3 splits into key A and value 3. Either owner advances eight bits once. | Two owners or overlapping writers fail Load. Key A and branch B fail Encode. |
| NAS-R02 | C4 + C3 | Project the formatted key before L. A1 ends at bit 8. | Octet 0A cannot select Nibble A. Missing L differs from zero L. |
| NAS-R03 | entry C4 + C6 + local C4 + C3 | Bind direction at the use site. Classify the list before mapping ID to width and value. | A shared ID-only row loses the downlink branch. Eight markers miss 000D. |
| RV-07 | C2 + C3 | The empty block ends at the anchor. One owner takes the next byte. | Reject an overlapping trailer or a gap at Load. No implicit pruning. |
| RV-07 | C4 + dispatch | [LD-U](../language/compilation-design.md#ld-u) checks the decision before the excluded body. | Reject a late guard. A selected exclusion terminates without output. |
| RV-07 | C3 + C1 bytes/C10 | Preserve 00 02 as two opaque octets or require a contracted decoder to consume both. | A delegate returning one octet consumed fails. No implicit switch to opaque on failure. |

**Additional discriminators.** RV-01 uses the [type contract](../language/type-system.md). The three logical bits 101 occupy A0 in an MSB-first value buffer. Reject A1 under zero-unused-bit storage. Send only three bits. For the explicit enum map A→2, B→5, B must emit 5 even when its Protobuf ordinal is 1. Receive an unmapped 3 only with an explicit preservation policy.

**RV-02 budget boundary.** With all other limits sufficient, two fixed iterations of one octet each fit an instance cap of two. A cap of one rejects before entering item 2 at bit 8. Rollback leaves no list and one charged instance. If a parent retains 4 live bytes and two sequential children temporarily request 3 and 5, peak is 9 and cumulative allocation is 12. A peak cap of 8 prevents the second allocation.

| Joint premise | Success and observation | Reject or boundary |
|---|---|---|
| C2 + C3 + C6, fixed suffix | 8 count bits, two octet items and one octet trailer fit 32 bits. | 24 bits cannot fit even if count and length separately fit their carriers. |
| C2 + C8 + C6, lexical imports | Two parents with flags 0 and 1 export only the second child value. | A cached first-parent flag hides the second. Ban instance sharing. |
| C4 + C5 + C6, independent guard | A present wrapper selects a count-zero list and retains the arm. | An unguarded repeated field alone cannot distinguish absence. |
| C4 + C1 + C2, shared branch byte | Shared in packet.proto takes A3 FF, sees A and returns A3, then FF. | No first byte in a zero-length frame. FF must remain untouched. |
| C3 + C2, measure and emit | Two selected items below give length 08. | Reusing received 0E after projection fails the length assertion. |

<a id="packet"></a>
## One joint witness

[packet.proto](../../../tests/fixtures/language/layered/packet.proto) · [options](../../../tests/fixtures/language/layered/core/options.proto) · [finite checks](../../../tests/fixtures/language/layered/check_rc1.py)

```text
 A3 00 0E | 04  01 01 41  02 01 00  03 01 06  EE 01 F0  FF | 05
 5/3 0  L |  n    alpha     beta      alias    unknown   end | echo
 A3 00 08 | 02  01 01 41  02 01 00                      FF | 05
```

Receive the first line. Flags 3 require a present zero here. Body spans octets [3,17). Commit four physical observations, two kept values (41 and 0) and two excluded spans [10,13), [13,16) with reasons in R. K = 144 bits. Send the projection in retained order to obtain the last line. Supplying two beta values fails. Replace the first beta value with 08 and neither beta survives. Replace the last byte with 04 and the exit check rolls everything back. L=0D excludes FF. L=10 hex exceeds the input. Neither permits searching for the next tag.

### Boundary checks for the same rules

- For 02 AA FF with an eight-bit prefix including itself, b=0, payload starts at 8 and ends at 16. FF belongs to the successor. A zero prefix cannot cover the included bits.
- On the first packet line SIZE.FIXED 2 would pass after four framed items. SIZE.FIXED 4 fails after projection. Never swap the two counts.
- In the same list, 04 02 01 02 01 01 41 has a failed pair check followed by alpha. The framed item is skipped and alpha remains. Without the local check binding the call fails. Sending the unequal pair always fails.
- The empty child in EdgeCases still checks its parent. With flag zero its zero-width exit fails and no bits are published.

<a id="rc1-regressions"></a>

### Acceptance counterexamples · R1–R3

[Declarations](../../../tests/fixtures/language/layered/packet.proto) and [finite checks](../../../tests/fixtures/language/layered/check_rc1.py) supply objects and counterexamples. Use each proposed fragment separately.

| Composition | Positive witness | Distinguishing control |
|---|---|---|
| R1 · C2 + C4 [singleton](../language/semantic-contracts.md#unit-send) | UnitCase with explicit key 0 and unset group emits 00 alone. Key 1 selecting integer zero emits 01 00. | Reject missing key, key 0 with selected zero and key 1 without an arm. Receive 02 as a singleton but forbid sending it. A VALUE-only inverse loses 00. |
| R2 · C4 + C6 [lookup](../language/semantic-contracts.md#probe-order) | A0 05 01 02 01 00 FF 05 enters selection at bit 24. Once the key is ready two steps compare alpha then beta and select the row. | With one step left pay alpha and deny beta before row framing. A direct one-step success changes the result. EE reaches other after four comparisons. |
| R3 · C6 + C2 [marker](../language/semantic-contracts.md#marker-window) | Eight-bit items and FFFF. FF 00 FF FF stops only at bit 16. Return 32 if self-owned or 16 if parent-owned, then 32 after the successor. | FF FF FF and 00 FF FF FF match early at bits 0 and 8. Reject proposed items FF or 00 FF respectively. Still require a full marker at the limit. |

## Placement decision

For each active path take the single predecessor return as anchor, including the unchanged cursor for an empty block. Assign each active segment to the next slot or explicit spare, and fold [§4.4.4](../language/semantic-contracts.md#placement-invariant). Require exact child return or declared remainder. At joins disjoint guards may reuse bits. No second writer, silent gap or cursor reset. Decode may borrow a bounded view. Encode verifies the same partition against actual writes. An atomic octet cannot be split into two charged reads on a four-bit input. GROUP_BITS retains the single acquisition.

[Ten layouts](../profiles/nas/placement-vectors.json) cover 24 segments and 27 fields. [L and M](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#pe-nas) support the ordered construction. No required independent jump emerged. Two bytes with an uncounted list and an undecided one-byte suffix admit two cuts. An anchor cannot select one. Require independent evidence. Full path equivalence, QoS, SI6LLA and CE-18 stay with #7. Old and new schedules may differ at the first budget denial.

## Joint composition checks

[Library expansion](../language/compilation-design.md#protocol-expand) changes authoring obligations. The matrix above still governs every expansion. A tagged occurrence combines C4 selection, C3 content and C2 continuation. A condition binding for process applicability cannot choose its C4 path. A fixed-bit view in a shared half octet adds no extra read. A SEND row contributes a guarded C2 exit check. It cannot choose a receive arm. In a grouped boundary, a child that consumes the correct length but leaves a failed exit check cannot publish a partial parent. Apply the original placement, singleton, first-denial and full-window controls after each rewrite. No new core form follows from a protocol term.

<a id="review-cuts"></a>

### #10 · Targeted recheck

**[A-F1 through A-F3 closed in #10 A](https://github.com/odango-chan/jiesheng-codec/issues/10).** Keep the version string, descriptor numbers and six constructor families. Distinguish semantic and cost baselines by revision. Rebuild affected plans without reusing earlier decisions across revisions. Valid key mappings are unchanged. First faults and charges on bad payloads, receive domains after tail recovery and the stage of unknown option rejection can change. No new transmit format. See the [declarations](../../../tests/fixtures/language/layered/packet.proto) and [finite checks](../../../tests/fixtures/language/layered/check_rc1.py).

| Composition | Witness and counterexample | Scope |
|---|---|---|
| [A-F1](../language/semantic-contracts.md#candidate-keys) | Only equal pair values send. An unequal pair still probes four rows. beta.value 8 probes two first. UnitCase value 256 fails in the child. | Compare projected selection and check events at each cut for source rows, logical IR and index. Other costs are funded. |
| [A-F2](../language/semantic-contracts.md#measure-span) | SpanCase accepts 03 02 07 FF and rejects 02 02 07 FF. Tail denial never reaches the assertion. Clearing the old assertion emits 02 01 07. | Compare owned span sum, cursor difference and cached length. Also check short prefixes, forbidden tails and bit units. |
| [A-F3](../language/compilation-design.md#source-rejection) | Inject unknown field 99 into FRAME in an independent fragment and place zero width before or after it. | Check raw option retention, loss and source order under restricted and ordinary modes. |

Witnesses do not execute production Load or plans.

**Instance impact.** Retain the per-entry ROOT and library bindings of [NAS](../profiles/nas/nas-schema-mapping.md#guarded-review). Key prerequisites must still be available. Inverse lookup cannot advance SUCI ancestor reads, QoS tail checks or TV delegation. In [NEWNAS](../profiles/newnas/newnas-schema-mapping.md#guarded-review), plain distinguishes different codes for the same target by the complete entry key. The ap table uses retained entry_type and the selected member. Reject missing required columns without trial body measurement. In [PFCP](../profiles/pfcp/pfcp-schema-mapping.md#exit-review), association binds the separate zero length to EMPTY. Compatibility of a nonzero key with identifier still requires a later length check. Receive handling of length 5 does not make that assertion writable. None of the four PFCP declarations combines DERIVE.MEASURE and IGNORE_SUFFIX. The inspected NAS and NEWNAS entry generation rules introduce no such combination either. A-F3 covers unknown option negatives across these closures without changing classified valid inputs. Retain the accepted protocol scopes.
