[Study index](README.md) · [Original lines 3283–3364](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L3283-L3364) · Historical evidence only


<a id="ot-nas"></a>
### 4.1.50 H · Eliminating explicit SELECT and framing open types · Proposal and finite tests

Use the fixed [joint audit](audit-49.md#jr-nas) inputs. R is the original snapshot, G the preceding Registry projection and H the [candidate without explicit selectors](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#ot-author). Preserve v8 behavior first and test protocol corrections separately. Clauses refer to TS 24.501 V19.6.2 unless stated. TS 24.007 and TS 24.008 use V19.5.0.

#### Full declarations and recoverable information

G has 10 SELECT options covering 77 members. Only 7 overlap the previous 8 exceptions. Both IPv6 choices and N3QAI already have guards. The 5 Type 6 members still carry embedded source declarations. H removes 92 member source attributes across 25 groups plus all 10 SELECT options and the extension definition. It keeps 57 CASE options.

[Evidence for 35 groups](choice-sources-v8.csv) lists source, legacy kind, fallback tag and member count. Guard intersection supplies 28 fields including Type 6 which still needs an embedded namespace marker. Width links supply 2, a discriminator octet step supplies 1 and explicit enum type associations supply 4.

| Previous 8 groups | Source evidence and limits |
|---|---|
| AdditionalParameter | Length derivation refers to a width rule. All 16 directional rows read container_identifier. Separate protocol and container first |
| ServiceLevelAaParameter | The width rule reads parameter_type. The A- value shares the key header |
| PacketFilterComponent | The layout reads 1 discriminator octet immediately before the same group. No sibling field |
| Type6IeContainerEntry | Guard intersection gives iei. Specify embedded scope and preserve omission of the legacy owner attribute |
| QosFlowParameter | Bind QosFlowParameterIdentifier. Keep the 07H direction constraint separate |
| MulticastMbsSessionInformation | Bind MulticastMbsSessionIdType. Under §9.11.4.30 the low 2 bits select ID type and bits 3–4 hold operation. Width cannot select a field |
| ServiceLevelAaServerAddress | Bind ServerAddressType. Spare values have a receive action under §9.11.2.12 |
| Non3gppDevice | Bind Non3gppPduSessionType in the immediate parent instance. Do not search across device lists |

H adds 11 domain lines to the same Registry input. Keep 4 type associations, 1 namespace marker, 9 legacy kinds and 5 fallback targets. A row may carry several columns. These additions count toward cost. The original 833 rules stay unchanged. Generated links use file options. The experiment covers a fixed single package and checked expression fragment. The original 833 rules alone cannot entail all semantics.

| Measure in bytes | G | H | H − G |
|---|---:|---:|---:|
| Message and IE inputs | 528,540 | 524,283 | −4,257 |
| Registry input | 1,180,429 | 1,181,436 | +1,007 |
| Combined inputs above | 1,708,969 | 1,705,719 | −3,250 |
| Generated PB sources in schema directory | 1,857,734 | 1,854,618 | −3,116 |
| Descriptor set including imports | 1,049,234 | 1,047,791 | −1,443 |

The message input delta comprises 1,400 for SELECT and 2,857 for member attributes. Combined net savings are 0.19% with original comments. Each layer uses an independent denominator. Compiler code is excluded. The main benefit is removing repeated sources. Keep the [V example](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#rel-author) for migration comparison.

#### Five fallback members and independent bounds

The [member table](choices-v8.csv) gives logical domains. The 5 fallback members have 66,503 logical hits. The table separates candidate carriers and protocol receive actions. Type 6 has a separate explicit complement.

| Group | Fallback hits | Bounds and revision |
|---|---:|---|
| AdditionalParameter | 65,533 | Resolve length width by direction and ID. Ignore unsupported units only in an established container domain. Downlink 0023H and 0024H must leave the indicator branches |
| PacketFilterComponent | 231 | [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) defines 25 codes and reserves the rest. Never skip an unknown component independently |
| QosFlowParameter | 249 | [§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) defines 01–07. Length takes 1 byte. Discard unsupported parameters individually and consume their raw count |
| ServiceLevelAaParameter | 249 | A- in [§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) covers 16 headers. Only 234 full octets are unlisted. Frame by IEI shape first |
| N3qaiParameter | 241 | [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) defines 01–0F. Discard unsupported parameters by their 1-byte contents length and preserve following parameters for the same QFI list |

**EPCO.** Under [TS 24.008 §10.5.6.3A](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3a) and [table 10.5.154](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1), each direction lists 69 individual container codes. Uplink reserves 23 and marks 0004H unsupported. Downlink reserves 11. FF00H–FFFFH covers 256 operator codes. Track protocol IDs C021H, C023H, C223H and 8021H separately. The remaining 65,207 values are unlisted in the model. This does not classify them all as containers or reserved. Protocol units have a 1-byte length. See the [direction table](audit-49.md#jr-nas) for container widths. Never trial both lengths to guess the phase.

**Packet filters.** The filter length covers all components. Of the known codes, 24 have fixed value lengths. Code 91H uses entry count and internal lengths. Match-all 01H must occupy the entire filter of length 1. Follow each reserved identifier with 40H and two bytes. All 231 probes reported unsupported. The 40H might be unknown data. It cannot establish a port field. Escalate to the filter and owning rule. Distinguish filter syntax from rule syntax under §6.4.1.3 and §6.3.2.4.

**AA.** Modeling the 5GS shapes in [TS 24.007 §11.2.4](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.4) gives 112 single octets, 107 short lengths and 15 extended lengths among unlisted values. This establishes framing only. Check disposition scope under §7.6.1 and §9.11.2.10 separately. The low 4 bits of A- are outside the identifier. [§9.11.2.17](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.17) sets bits 2–4 to zero on send and reserves zero in bit 1. Of 16 headers, 8 have that low bit clear. A0 gives an additional reserved-bit counterexample. Use A1 as the ordinary sending control.

**Type 6.** [§9.11.3.98](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.98) permits inner IEIs 00–FF, all TLV-E. Under [table 8.2.7.54.1.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.7.54.1), total lengths for 01, 02, 03, 04 are 15–1787, 17–38611, 3–808, 3–808 respectively. Even a high bit of 1 requires a two-byte length.

[§7.6.4](https://itecspec.com/3gpp/rel-19/24.501/s/7.6) and [TS 24.007 §11.2.5](https://itecspec.com/3gpp/rel-19/24.007/s/11.2.5) split 252 complement values into 250 bounded ignores and 2 comprehension-required IEIs (7E, 7F). Escalate the latter to §7.5. Older receivers have separate compatibility considerations for 7C and 7D. Process only the first occurrence when repetition is unauthorized. Ignore out-of-order items without comprehension requirements. For malformed known optional items roll back only that item under §7.7.3.1. Revise the blanket ignore description of R-TYPE-6-IE-CONTAINER-VARIANT. Raw retention cannot authorize retransmission.

#### Disposition experiment for 15 reserved keys

The [per-key ledger](choice-policy-v8.csv) records clause, enclosing field, zero-based offset, raw octet, input, send decision, receive projection and control with a sibling IE. Keys are decimal. Hexadecimal frames are synthetic.

| Control domain | Site | Clause and decision |
|---|---|---|
| Operations 0, 7 | Uplink modification request 7A | §9.11.4.13 reserves these values in bits 6–8. Operations 2 and 6 have specific zero-filter rules. A reserved operation cannot imply an absent list |
| Protocols 3, 6, 7 × 4 flag pairs | Uplink Remote UE Report 76 | The low 3 bits establish reservation in [§9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29). Order keys by protocol, UDP and TCP. The conflict on bits 4 and 5 cannot change these 12 findings. Only protocols 0 and 4 explicitly omit the address |
| I6APPI = 3 | Uplink modification request 7C | [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) reserves 11 in dual-stack bits 4–5. Codes 00, 01 and 10 give no value, address and prefix respectively |

* [TS 24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) classifies reserved values as syntax errors. [§8.3.7](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.7) and [§8.3.19](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.19) list these occurrences as O. Apply the general rule in [§7.7.1](https://itecspec.com/3gpp/rel-19/24.501/s/7.7) to remove the whole optional IE in the effective view. Preserve evidence for the procedure layer. A static key cannot choose a §6.4.2.4 rejection cause. Downlink authorized rules and mandatory IEs require separate decisions.
* The reference round-trips all 15 exactly. An isolated adapter inspects decoded enum fields and rejects before sending with no output. On receive it clones the message and clears the offending IE. Test each original and a version with a sibling IE. All 30 match control values and bytes with that IE absent. The original object stays unchanged. This experiment handles successfully decoded fixtures only. Recovery inside a generic decoder remains unimplemented.
* Of 11 nearby controls, 9 round-trip exactly. For operation 6 the reference reports missing precedence without a tail and invalid length with two tail octets. Neither reaches the adapter. Separate AA and both EPCO directions also round-trip A0 exactly. A2–AF re-encode as A0 or A1. This bit-domain issue lies outside the 15 and remains uncorrected in the adapter.

<a id="ot-tests"></a>

#### Experiment checks

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52661623232) · [PB / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52661623232/artifacts/18203447771) · [Go / IDE](https://github.com/odango-chan/jiesheng-codec/actions/runs/52661623232/artifacts/18203023805) · [domains.py](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/domains.py) · [open_rows.py](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/open_rows.py) · [h_nav.py](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/h_nav.py) · [replay.go](https://github.com/odango-chan/jiesheng-codec/blob/8aa14da428be0785d36bc8d38bd830e25dcc2ce4/experiments/poc/nas-defaults/replay.go)

1. Compare R and H classes, fields, oneof shapes and presence directly. The G versus H shape comparison finds oneof option changes in exactly 10 messages. All 1,930 normalized fields and 501 stub class syntax trees agree. Reject 8 malformed contracts. Substituting equal-width MbsOperation still resolves but changes 3 sources. Protocol review must check semantic roles.
2. Pyright locates 461 classes, 1,929 fields and 1 keyword adapter. A generated index separately tests 34 source fields, 149 ordinary members and 5 fallback members. The wire octet has no PB field. Buf locates 427 IE sites and 833 rule keys. Direct navigation from Registry strings is untested.
3. The framing model checks 132,048 adjacent pairs and 527,270 cuts. EPCO assumes the container phase. The Type 6 model also tests 252 complement keys, repetition, order, short length and truncation. Go round-trips all complement entries followed by 03, including 7E and 7F. Another short 01 followed by 04 changes on re-encode.
4. [Open item observations](choice-open-v8.csv) cover 1,388 probes, 280 successful decodes, 265 byte round trips and 1,108 rejections. All 249 unknown flow parameters fail selection. The 241 N3QAI probes report unsupported. Both EPCO directions reject all 76 middle-item shape probes each. Fixed contents do not establish valid payloads. There are 4 separate single-item controls. A rejection class alone cannot establish root cause.
5. With the same reference engine, R and H agree on the new probes, the previous 1,653 probes, 408 original rows, 8,442 prefixes and 598 appended samples. The original corpus still has 47 decode failures, 19 encode failures and 339 exact round trips. Compare message type, deterministic PB values, encoded results and structured errors. Count policy experiments separately. [OT-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#ot-proof) remain open.
