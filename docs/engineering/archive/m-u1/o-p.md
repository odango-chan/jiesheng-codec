[Study index](README.md) · [Original lines 628–680](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#L628-L680) · Historical evidence only


<a id="o-p-audit"></a>

## O→P · Independent typed input

**PROPOSED.** Start from O `d3d1ce46`, Schema 73b5a7c and Go 3cadb105. Use the same three pinned standards as [N→O](n-o.md#n-o-audit). The question is whether a compiler can load the full candidate without the 23-line supplement. Distinguish the native framing test from the comparison projection for Go.

### Ownership and cost

[All 23 decisions](o-p-ownership.csv) have one record each. The migration writes real PB options on the owning declarations. A separate process reads the resulting descriptor without any facts file. It resolves 618 existing rules over 461 structures and 1,930 fields. The comparison process alone reads the old facts and the decision ledger.

| O inputs | P treatment | Explicit option occurrences |
|---|---|---:|
| 2 Remote UE overrides | Remove both. Use the existing measured target | 0 |
| 2 branch expansions | Derive from an absent case, branch predicates and no shared outer guard | 0 |
| 3 QoS tail switches | One ordered prefix. Fields 9 and 10 share the second octet after field 8 | 1 |
| 1 ePCO lookahead | Replace with ordered lists and a directional object set | 1 |
| 15 other inputs | 3 octet sources, 4 widths, 3 selector encodings, 3 presence modes, 2 support limits | 15 |

There are zero standalone supplement lines and 17 option occurrences. One occurrence can contain a table. The compiler still produces 21 internal scheduling parameters plus the already derived fixed extent. Retain the predicates and both support limits. The field numbers in the prefix follow QosRule declarations. They contribute no tag bytes.

| Bytes | O | P expanded | P compact |
|---|---:|---:|---:|
| Message sources alone | 523,127 | 529,670 | 524,490 |
| All schema-directory PB sources | 1,572,260 | 1,579,985 | 1,574,889 |
| Separate supplement | 1,088 | 0 | 0 |
| DescriptorSet | 913,188 | 915,319 | 914,687 |

Exclude unchanged external option imports, generators and test oracles. O does not load the directional audit CSV as a profile input. P includes its key ranges and directional exceptions. The compact form saves 5,096 PB bytes against expanded P. It adds 1,541 bytes against O including its supplement. The compiled descriptor grows by 1,499 bytes. This is a source-ownership improvement with a measurable cost.

### Remote UE context

TS 24.501 §9.11.4.29 figure 9.11.4.29.2 gives the ID extent in octet 7. The ID starts in octet 8. Use R-LENGTH-REMOTE-UE-ID as the sole authority and return to the protocol octet at the measured end. The enclosing context has a separate end. O and the P comparison projection agree on 217 complete rules. Only RemoteUeContext changes. Both generate 218 plans, 932 steps and equal entry bindings.

Exercise UP and CP NAI (including multibyte UTF-8), IMEI, IMEISV and binary UP-PRUK with HPLMN. Test one context, a second context with IPv4, and a disconnected-list sibling. All 15 round-trip. Both backends reject the 30 selected ±1 mutations. Some fail at the following field. A corrupt length need not be detectable at its own offset. Identity contents, other selector combinations and the port indicator versus spare-bit conflict remain outside this evidence.

### ePCO

TS 24.501 §9.11.4.6 refers to TS 24.008 §10.5.6.3A and hence §10.5.6.3. Figure 10.5.136 and table 10.5.154 distinguish list membership from length width. Compare all 69 listed keys in each direction. The network uses two length octets for 0023, 0024, 0030, 0031, 0032, 0041, 0051 and 0056 in hex. Only the last three use two uplink. UL 0004 is explicitly unsupported. Classify 23 UL and 11 DL reserved keys separately.

The native P framing witness checks 131,072 direction/key pairs with a successor, header cuts and a transmit decision at the framing layer. It tests reverse order, long values, parent overflow and unsupported skips. For UL 0001, 0023, 0024, 0031 and 0032, send an empty indicator. Ignore unexpected contents on reception and retain the next unit. A bounded unknown unit alone does not establish the start of the second list. Assuming a common one-octet length for unlisted units is specific to this pinned profile. Require new evidence before extending it.

All 44 targeted ePCO frames reach the correct next boundary in P. The Go comparison adapter can represent only the historical eight-key marker. It round-trips 12 and rejects 32, including empty UL 0023. Round-trip alone does not establish the selected list. These inputs probe framing and include synthetic payloads. No claim is made that all 32 rejections are protocol errors or that delegated payload codecs are complete.

### Reproduction and decision

[Expanded P](https://github.com/odango-chan/jiesheng-codec/actions/runs/52692823064) · [Compact P](https://github.com/odango-chan/jiesheng-codec/actions/runs/52693124795). Inspect the typed-p Schema, rules, table and checks.csv in the workflow artifacts. The Python class ASTs agree. Pyright resolves 461 classes, 1,929 fields and one keyword adapter. Buf resolves 427 occurrences, 618 rule rows and all 17 new annotations. Numeric option values are checked by the compiler. They are outside the IDE reference count.

The comparison adapter preserves the [352 historical observations](n-o.md#n-o-audit). It cannot validate native ePCO semantics. Retain P as a design candidate pending content dispatch, rejection priority, resource and procedure checks. See [NI-P11 and NI-P12](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.md).

[Direct O/P comparison](https://github.com/odango-chan/jiesheng-codec/actions/runs/52693529294) includes 89 extra probes. All 14,017 decode outcomes and 1,957 same-input encode outcomes agree, including identical failures. Both Go paths reconstruct a cleared ID length in 15 cases and silently overwrite all 15 conflicting lengths. Agreement conceals that failure of the proposed input contract.

A separate preflight measures the selected raw byte-string branch before calling the encoder. It tests a missing, correct, explicitly zero and off-by-one supplied length on each of the 15 complete cases. Only the first two may emit bytes. The zero case relies on an explicit input-presence witness that the implicit PB scalar alone cannot retain. This check is local to the first connected context in the fixtures. It does not change the reference encoder or the public API.
