[Study index](README.md) · [Original lines 3644–3732](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L3644-L3732) · Historical evidence only


<a id="es-nas"></a>
### 4.1.54 M · Compiling all layouts from declarations · Proposed

Start from [L](audit-53.md#pe-nas). Test whether [ordered structural compilation](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#es-author) can replace explicit layouts. Keep 58 messages, 461 structures, 1930 fields and 35 CHOICE groups. Drop all authored layout rules and steps. Entry, scope and value-domain evidence must remain resolvable. No historical keys, step numbers or compatibility export are required.

The [owner inventory](sequence-owners-v8.csv) indexes 56 primary clauses across TS 24.501 V19.6.2 and TS 24.008 V19.5.0. Each row identifies the audit topic and clause link. The [step ledger](sequence-steps-v8.csv) preserves order, guards and boundary evidence. The plan_equal verdict covers program structure only. Checking primary clauses cannot establish all delegated and procedural semantics.

#### Measurement and inference

| Step | Count | Evidence |
|---|---:|---|
| FIELD | 447 | Declaration order, slices, source and nesting roles. Includes 48 former explicit child links. |
| LENGTH_FIELD | 79 | Join length rules by field. Distinguish values, prefixes and dynamic widths. |
| REPEATED_ELEMENT | 80 | 53 region ends, 26 counts and 1 lookahead. |
| ONE_OF_VARIANT | 29 | CHOICE and selector source. Another 2 groups expand by member and 4 are outside these programs. |
| DISCRIMINATOR_OCTET | 1 | Separate type octet for PacketFilterComponent. |
| CONDITIONAL_BLOCK | 64 | Binding expression, scope, presence relation and joint evaluation. |
| END | 205 | End of structural scope. |

Grouping guards by rule ID alone yields 898 steps and loses 7 branch boundaries. PayloadContainer shares a rule across event notification, multiple payloads and ordinary content. IPv4 and IPv6 addresses, prefixes and port lists can share rules too. After splitting by expression, retain 9 joint-evaluation links for IP header compression, ReceivedMbsInformation and EcsAddress. Joint evaluation still checks individual predicates.

The [residual inventory](sequence-facts-v8.csv) has 228 facts. There are 45 former layout owners without local additions. Facts are unordered and keyed by type or use site. This is a reproducible upper bound. Minimality remains unproved.

| Fact | Count | Meaning |
|---|---:|---|
| role / entry / bind | 129 / 14 / 1 | Entry-role overrides, standalone entries and a use-site binding. Start with 87 list element types excluding decode-only bags. |
| atomic / expand | 31 / 2 | Atomic values and member expansion. A type reference need not imply recursive execution. |
| from / width / scalar / size | 16 / 5 / 2 / 1 | Length-source overrides, widths, scalar lengths and fixed extent. |
| guard / joint | 11 / 9 | Standalone field guards and joint evaluation. |
| shared / tag8 / lookahead / counter | 2 / 1 / 1 / 1 | Shared nibbles, type octet, marker set and parent count scope. |
| status | 2 | Retain delegation and incomplete status. |

A minus sign suppresses the default inference at that site. Never guess length from field-name spelling. Entry, grouping and override evidence comes from migration. Plain PB types alone do not establish all semantics.

<a id="es-tests"></a>
#### Validation and independent counterexamples

Migrate L once. Recompile M from the reduced inputs to derive programs independently. Test backend T passes the generated result to the same experimental Go engine with fresh symbols. T is excluded from author inputs and the product. Read L programs as oracles only during comparison. Compare conditional trees, order, guards, shared bits, length sources, counts, termination, references and admission status. Ignore step names and prose. Supply omitted widths only for known whole octets with no dynamic width.
| Input | L | M | Reduction |
|---|---:|---:|---:|
| Registry rules | 823 | 618 | 205 |
| Authored steps | 905 | 0 | 905 |
| Field inputs B | 523127 | 523127 | 0 |
| Registry B | 1172562 | 924643 | 247919 |
| Widths and supplementary facts B | 172 | 9215 | −9043 |
| Total author inputs B | 1695861 | 1456985 | 238876 |
| Generated PB source B | 1846910 | 1572260 | 274650 |
| all.pb including imports B | 1042905 | 913188 | 129717 |

Author inputs fall by 14.09%. Removed descriptions, references and notes account for 66631 B. Charging all those bytes back still saves 172245 B. Measure declaration files only. The two PB rows exclude side inputs and lowered programs. Audit ledgers, backend and runtime memory are separate. Execution retains 905 logical steps.

Generated class stub ASTs agree 501/501 across L, M and T. All 1930 normalized fields and entry associations match. Pyright resolves 461 classes and 1929 fields directly plus 1 shim. The generated index resolves 34 selector sources, 149 ordinary members and 5 residual targets. Buf resolves 427 sites and 618 rule rows. Native navigation for supplemental facts remains untested.

| Suite | Inputs | Equal values and same-input encodes | Same rejection and diagnostic |
|---|---:|---:|---:|
| Corpus | 408 | 361 | 47 |
| Prefixes | 8442 | 492 | 7950 |
| Appends | 598 | 243 | 355 |
| G | 1653 | 326 | 1327 |
| H | 1388 | 280 | 1108 |
| I | 794 | 96 | 698 |
| J | 103 | 73 | 30 |
| L | 16 | 16 | 0 |

There are 13402 decode comparisons and 1887 same-input encode comparisons without cross-suite deduplication. Compare deterministic PB, value type, output bytes, nil output and structured diagnostics. Corpus replay gives 339 byte-identical cases, 3 changes and 19 encode failures. The experiment inherits L's local origins and diagnostic interventions. Budget traces and production Rust are untested.

#### Specification corrections and limits

Run corrections separately from the equivalence table. Distinguish normative text, interpretation and actual test scope.

**QoS** · [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) table and note 1. The second suffix octet requires precedence before it. Creation requires both, deletion neither and modifications permit lengths 0, 1 and 2. Across 6 operations and 4 carrier-presence combinations, 14 are structurally admissible. Operation 6 requires filter count 0. Its empty branch still reaches the suffix. Decimal 80 or `0x50` is reserved precedence. The network may send neither zero QRI nor zero QFI. Downlink segregation is spare. Structural permission for uplink zero remains subject to [procedure conditions](https://itecspec.com/3gpp/rel-19/24.501/s/6.4.2.2).

**Non-3GPP Delay Budget** · [9.11.4.37](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.37) figure and table. Follow the figure in placing the QFI count after flags. The table reference to octet 4 overlaps the delay value in the figure. QFIPI guards the count and list. Consume the raw count. Value 0 is reserved, 1–63 are assigned and spares have a specific ignore rule. Check the successor over 256 values.

Witness `000101310230113201013303400050` in the subset with PFPI 1 and QFIPI 0. After the first 3-octet header one can read 3 filters measuring 4, 3 and 5. Alternatively split after octet 7. The middle `320101` can be a bidirectional match-all filter or the delay and flags of another entry. Both partitions consume 15 octets. The referenced filter format supplies no count for this list. Keep INCOMPLETE without external framing. This witness concerns structural partitioning only.

**EPCO** · [24.008 §10.5.6.3.1](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) and [§10.5.6.3A](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3a). Width exceptions cover 8 downlink keys and 3 uplink keys. Enumerating 65536 keys gives 5 direction-dependent differences. Legal container key `0001` has a 1-octet length and falls outside the historical 8 lookahead values. Never infer complete boundaries from width exceptions. The new design requires directional container and protocol identifier sets. Ignore unsupported bounded units locally. Never guess ambiguous classes or lengths. The structural comparison retains the old marker set. Replacement by the complete set remains unverified.

The [receive ledger](sequence-receive-v8.csv) covers 58 cases using [L framing](audit-53.md#pe-tests). An invalid outcome denotes local failure. Decide outer disposition separately under [24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) and [24.501 §7.7](https://itecspec.com/3gpp/rel-19/24.501/s/7.7).

* [RTP](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.39) has 29 inputs including 4 double entries. Require SIZE(1) when present. Distinguish skip at description, information item and individual type levels.
* The 5 [NSSRG](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) inputs include a 17-value counterexample. Retain only the first 16. Separately check all 256 [S-NSSAI](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.8) length codes. Use local keys for 1 and 4, mapped keys for 2, 5 and 8. Two local slices mapped to one HPLMN key share a quota. Check keys with and without SD.
* For 24 [Extended CAG](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) inputs, interpret ordinary length using the figure and notes 2 and 4. Allow ordinary length 0 when LCI and CAILI are set and the additional list is nonempty. With no allowed IDs require content length 4. This enables 2 additional-only round trips. The zero-length exception remains an interpretation.
* For a connection capability count of 0 ignore the whole [URSP](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38) reports IE. Test 5 additional local vectors including suffix preservation and truncation.
**Experimental results** · [Pinned experiment](https://github.com/odango-chan/jiesheng-codec/tree/6d3b9135c38b474f945dee5f426bbe9f8afc270f/experiments/poc/nas-defaults) · [Actions](https://github.com/odango-chan/jiesheng-codec/actions/runs/52672773656). Separate Go disposition tests raise byte-exact J results from 73/103 to 77/103. The gains are 2 additional-only CAG cases and 2 short QoS tails. All 3 suffix lengths for operation 6 pass. Among 794 I cases, 112 decode, 110 encode and 48 preserve bytes. Uplink `0000` round-trips structurally. Sending the same downlink tail fails. Downlink `0141` normalizes to `0101`. Both directions reject `50` and `503f` at precedence. Experimental engine diagnostics do not prescribe final error categories.

**Decision** · Remove explicit layouts from author syntax. Preserve separate states for 203 executable programs, 1 delegated program and 1 incomplete program. Separate the boundary of UnknownAdditionalParameter from content interpretation. Successful generation cannot authorize unknown content. Disposition experiments still span local models and Go overlays. Complete EPCO classification, unbounded filter lists, procedural conditions and [ES-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#es-proof) remain open.

