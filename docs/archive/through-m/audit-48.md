[Study index](README.md) · [Original lines 3109–3163](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L3109-L3163) · Historical evidence only


<a id="cu-nas"></a>
### 4.1.48 Full CHOICE domains and unit values · PROPOSED / finite tests

Use [G](audit-46.md#rg-nas) with Schema 2.4.0, Registry v8 and 461 definitions. Can the source be declared once? What happens when no member matches? Clause numbers refer to TS 24.501 V19.6.2 unless stated. EPCO uses TS 24.008 V19.5.0.

#### Selection and cost

The [154 members](choices-v8.csv) form 35 real groups after excluding synthetic optional groups. Every real group in this snapshot has at least 2 members. CSV empty marks only the three verified empty types. In predicate a vertical bar denotes a set, ! exclusion and & conjunction. Count hits per member and group_misses once per group.

| Item | Result |
|---|---|
| Source kind, field and message | 154 + 128 + 123 = 405 occurrences, grouped into 35 + 34 + 33 = 102, saving 303 (74.8%). Deterministic serialization agrees after per-member reconstruction |
| Declaration evidence | 86 condition only, 52 discriminator only, 11 both and 5 residual. Of the dual declarations 10 agree as sets. QoS flow 07H has a separate transmit direction restriction (§9.11.4.12). Downlink does not imply mandatory presence |
| Selection domains | 33 single-component and 2 composite groups. Direct predicates and Cartesian product tables agree on 68,032 keys and 350,584 key/member pairs including unset. No overlaps. Every member has structural hits |
| Outcome | 420 explicit hits (including the 252 Type 6 complement), 66,503 residual candidates and 1,109 misses across 19 groups. The remaining 16 groups have no holes |

The denominator covers three v8 attributes. G already uses SELECT for 10 groups. The other 25 can also share sources. This experiment uses normalized metadata. Savings overlap earlier work and do not estimate repository bytes. Both evaluators share extracted predicates. Counts use raw logical field widths before parent reachability, shared keys across groups, wire masks and direction. Send pairs compare only structural membership. Unset has no automatic match.

#### Clause classification of 1,109 misses

| Action | Count | Basis and change |
|---|---:|---|
| Defined key with no payload | 17 | [SOR](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) 04–08 and FF give 6. QoS Rule operations 2 and 6 give 2 with count 0 (§9.11.4.13). IPv4v6 I6APPI=0 gives 1 (§9.11.4.41). Remote UE protocols 0 and 4 each have 4 indicator pairs (§9.11.4.29). The last 8 imply no address only. The spare-bit conflict at bits 4–5 remains open |
| Interpret on receive | 4 | [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) interprets SUPI formats 4–7 as IMSI. Current SUCI predicates cover only 0–3. Add receive rows, retain original codes and check ancestor conditions. Keep the transmit domain separate |
| Ignore on receive | 516 | Spare SOR rules 247, spare CIoT data types 5 (§9.11.3.18B), whole ECS address IEs 12 (§9.11.4.34), spare service-level AA server address types 252 (§9.11.2.12). Scope follows each clause. ECS 15 passes remaining contents up |
| Reserved | 571 | Under §9.11.3, SUCI scheme .4 gives 9, TAI .9 gives 1, access category .38 gives 253, UPU .53A gives 11, PEIPS .80 gives 6, N3IWF .93 gives 252 and LP-WUSPS .111 gives 6. Under §9.11.4, PDU .10 gives 5, QoS .13 gives 2, Remote UE .29 gives 8 + 12, MBS .30 gives 1 and non-3GPP .41 gives 4 + 1. Reservation alone does not determine the receive action |
| Unspecified combination | 1 | [§9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) leaves CP-PRUK ID with 64-bit format without a value encoding. Keep unsupported |

There are 4 existing explicit unit members. NoIdentity retains 1 contents octet (§9.11.3.4). MatchAllComponent retains the component type (§9.11.4.13). Two EpcoSupportIndicator members retain 0023H or 0024H and zero length. Only uplink indicators use this form. Ignore excess contents on receipt. The same downlink codes can carry values. Select by direction first ([§10.5.6.3.1](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1), §10.5.6.3A). A single PB member can also represent multiple keys such as IMEI and IMEISV. Preserve inverse evidence.

#### Unknown members and partial support

* The 5 residual members cover EPCO 65,533, packet filter components 231, QoS flow 249, service-level AA 249 and N3QAI 241. These are structural candidates only. Resolve EPCO direction and length width first. Packet filter components lack independent extent and remain [INCOMPLETE](audit-47.md#rp-nas). Match `A-` by high nibble. Comparing the logical AA key 0AH directly to the full octet is unsound. §9.11.2.10 requires ignoring unknown parameters. Framing still needs evidence.
* §9.11.4.12 and §9.11.4.36 discard unsupported parameters. Count the Type 6 NOT_IN row separately. Under §7.6.4.1, 8.2.7.54.1 and 9.11.3.98 use container namespace, comprehension requirements and TLV-E extent. Do not import outer IEI coding. Known incomplete delegates cannot use an unknown row.

<a id="cu-tests"></a>
#### Receive experiment and regression

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52655922525) · [CSV + PB](https://github.com/odango-chan/jiesheng-codec/actions/runs/52655922525/artifacts/18200049540) · [choice.py](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/choice.py) · [sor_regions.py](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/sor_regions.py) · [unit.py](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/unit.py) · [replay.go](https://github.com/odango-chan/jiesheng-codec/blob/75ef874d4e682caf50d036faa54b2465a464de13/experiments/poc/nas-defaults/replay.go)

Use complete Registration Accept frames after [prior](audit-47.md#rp-tests) GAD preflight deferral and two minimum changes. Fixed external contents are structural placeholders. Sweep 256 codes with only timer and type. Separately supply one complete SST octet.

| Unit enabled | SST coordinates (5,8,8) supplied | Exact header-only replays | Complete SST 0 and 1 |
|---|---|---:|---|
| No | No | 0 | UNSUPPORTED_RULE |
| No | Yes | 0 | Both exact |
| Yes | No | 6 | UNSUPPORTED_RULE |
| Yes | Yes | 6 | Both exact |

With both enabled, 247 spare codes still yield ONEOF_SELECTION and 3 short payloads yield TRUNCATED. Forcing SST on type 04 yields CONDITION_VIOLATION. A separate receive-only build skips excess within the rule length, retains raw rule headers and filters the semantic view separately. It ignores all 247 spares, retains 6 units and still rejects 3 short values. Raw `[4,9,5]` retains `[4,5]`. `00030104aa00020105` yields `[4,5]`. `0002010200020104` fails on the first rule as truncated. Empty after filtering cannot establish clear.

The independent Python framing model accepts 9 and rejects 1,015 of 1,024 send pairs. It checks 768 neighbor cases, 3,096 truncations and 8 short values before a complete item. All 154 G members pass setting, serialization, selection and clearing. All 501 stub classes match. Pyright resolves 461 classes, 1,929 fields and 1 keyword accessor. Buf resolves 427 sites and 833 rule keys.

Unmodified R/G projections compare 408 samples, 8,442 prefixes, 598 appended inputs and encode diagnostics on the same Go reference. Of the samples, 361 decode and 47 reject. Of the 342 encode successes, 339 match bytes. There are 19 encode rejections. No differences were observed between projections. Interventions change support and are counted separately. Full parent paths, procedure conformance, budget equivalence and lossy replay remain unverified. See [obligations](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#cu-proof).
