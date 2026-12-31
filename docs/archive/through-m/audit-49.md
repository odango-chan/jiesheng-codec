[Study index](README.md) · [Original lines 3164–3282](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L3164-L3282) · Historical evidence only


<a id="jr-nas"></a>
### 4.1.49 Joint CHOICE reachability and direction · Proposal and finite tests

Use the [member baseline](audit-48.md#cu-nas), Schema 2.4.0, Registry v8 and reference Go 3cadb105. Clauses below refer to TS 24.501 V19.6.2 unless stated. U means sent by the UE, D sent by the network and I an independent IE entry. Sender role is independent of codec operation.

#### From type graph to occurrences

* The [35 groups](choice-joint-v8.csv) use real oneofs. The [171 paths](choice-paths-v8.csv) list outer role, outer value length interval, repetition depth and condition references on path fields. Length field capacity caps the upper bound. Lists are symbolic. Recheck parents and bounds per instance.
* The 58 messages reach 435 definitions, 31 groups and 167 paths (76 U, 91 D). Adding 6 standalone IE roots covers 461 definitions. UPU and ECS supply the extra 4 groups. Delegated payloads do not automatically create typed PB edges.
* Each of 6 identity sites excludes 2 SUCI subpaths. SOR acknowledgement excludes 1 CMCI path. Packet filter partitioning remains open on 1 non-3GPP delay budget path. This leaves 157 candidates. Absent optional parents, empty lists and zero-length clears read no nested key.
* Multiply paths by explicit logical keys, including the 252 Type 6 complement values and excluding fallback. Count shared headers separately per group. Selected sender roles and necessary gates give 1,137 → 980, down 157 (13.8%). Distinct members summed per path give 674. These counts exclude new corrective rows. Retained candidates may still violate procedure, delegated payload or joint length constraints.

#### Generated relations and retained declarations

Reverse the 489 target bindings in the Registry under the [compilation rules](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#jr-load) to restore 97 member condition references. The unique intersection of member guard reads supplies a primary selector in 27 groups covering 92 members, including both Remote UE groups. The intersection identifies only the primary source. Keep composite guards, complements, direct codes and direction restrictions.

Retain sources for 8 groups. Type6IeContainerEntry preserves its internal namespace and omission state. PacketFilterComponent reads a wire octet. QosFlowParameter has only a direction constraint. AdditionalParameter, MulticastMbsSessionInformation, ServiceLevelAaParameter, ServiceLevelAaServerAddress and Non3gppDevice lack a unique predicate source.

Counting source kind, field and owning message gives 405 → 102 → 21. This saves another 81 (79.4%) after grouping and 384 (94.8%) against v8. The denominator is normalized metadata attributes. Do not add savings to G line, byte or condition-key reductions. Clearing and rebuilding sources and condition keys on 154 members reproduces G's Go input byte for byte under deterministic serialization.

#### Directional reuse in EPCO

Apply §9.11.4.6 and TS 24.008 V19.5.0 [§10.5.6.3.1](https://itecspec.com/3gpp/rel-19/24.008/s/10.5.6.3.1) and §10.5.6.3A. Resolve protocol versus container namespace first. The table uses hexadecimal container codes. Width w counts octets in the item length field.

| Code | U | D | w U/D |
|---|---|---|---|
| 0023 | Support indicator | QoS rules | 1/2 |
| 0024 | Support indicator | QoS flow descriptions | 1/2 |
| 0030 | ATSSS request | ATSSS response | 1/2 |
| 0031 | DNS security indicator | DNS security information | 1/2 |
| 0032 | ECS support indicator | ECS address | 1/2 |
| 0041 / 0051 / 0056 | AA / SDNAEPC EAP / UE policy | Same | 2/2 |

* Other lengths default to width 1. Registry widths agree over 131,072 directional keys. Width does not determine payload meaning. Across 7 U and 8 D paths remove only 16 downlink indicator bindings, 45 → 29. Keep downlink codes and add bounded value rows. Negotiated support is a procedure premise.
* Send 0023/0024 uplink with zero length. Ignore excess contents on receipt. Downlink carries values. Modeling lengths 0–7 followed by 0041 gives 2 indicators, 14 ignored contents, 9 meeting the minimum and 7 short. All 224 cuts stayed bounded. Never infer the item end from the next identifier.
* Go round-trips empty contents both ways. Excess uplink contents and downlink shape probes `010006313101010101` and `012041010109` give `INVALID_LENGTH`. A 0032 downlink probe gives `ONEOF_SELECTION`. In §9.11.4.34 the ECS figure and table disagree on nibble order. Swapping changes the member or hit state for 108 of 256 headers. Require an explicit layout decision.

#### Identity chain and SUCI

Apply [§9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4), §5.5.1.2.2, §5.5.1.3.2, §5.5.2.2.1 and §9.11.3.89. Retain SUCI candidates in primary registration identity, UE-initiated deregistration, identity response and the SUCI branch of relay key request. Exclude additional GUTI, two assigned GUTIs, the service request temporary identity and both PEI sites in security mode complete. Project by representative length and role. Exclude 5G-S-TMSI from primary registration and deregistration identity. The three layers give 80 → 28, 40 → 16 and 70 → 28.

1. Interpret SUCI only if the low 3 bits equal 1. Send bits 8 and 4 as zero. Bits 5–7 give SUPI format. Formats 1–3 select NAI without reading a scheme. Interpret 4–7 as 0 on receive. Keep raw codes and preserve the ordinary transmit domain.
2. IMSI schemes 0, 1, 2 and 12–15 have structural branches. Codes 3–11 are reserved. All 4 × 16 original identity responses reported trailing bytes. Rewriting interpretation bits in a copy gave 28 structural round trips and 36 selection failures. This tests neither scheme contents nor raw preservation. Across 4 sites normalization adds 144 potential reserved paths outside the 927.
3. Relay request selects the UE ID before entering an identity with its own length. Resolve the LV in §8.2.34 against type 6 and the two-octet diagram in §9.11.3.89. With v8's 1-byte outer length, `20 + 2 + n ≤ 255` limits n to 233. Do not use the table maximum of 65537 directly.

#### Remote UE composite keys

[§9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) figure and table .2 apply to both connected and disconnected uplink lists. Rebind both keys per entry.

* Use the low 3 ID bits and bit 4 together. Format 0 of types 1 and 2 selects NAI. Only type 1 format 1 defines a 64-bit string with HPLMN. Type 2 format 1 lacks a value encoding. An HPLMN condition cannot supply it. Types 3 and 4 map to IMEI and IMEISV. Matching both format bits does not authorize both on send.
* The low 3 protocol bits, UDP bit 5 and TCP bit 4 form the other key. IPv4 takes `4 + 4U + 4T` bytes with UDP before TCP. An IPv6 prefix takes 8, Ethernet takes 6 and protocols 0 and 4 carry no address. The table also marks bits 4–8 spare. Prefer the figure and four detailed IPv4 branches for review. Leave port flags on other protocols open.
* Partition 16 × 32 headers in order into 352 with a reserved value, 20 undefined, 84 pending non-IPv4 flags, 21 IPv4 with ports and 35 unflagged candidates. Go round-trips 224, including 84 reserved protocols. Here 84 = 7 × 12, a different set from the pending flags.
* The v8 entry body length is `3 + n + address + h` with h equal to 0 or 3. Enumerating nonempty NAI octet strings by length and fixed identities gives 9,878 in 11–255, 296 too long and 126 too short. A list value minimum of 13 cannot entail an entry minimum of 11. Entry sizes 6/11 and 11/6 fail range checks and 11/11 passes. This counterexample is arithmetic only. For both lists test counts 0, 1, 2 and length ±1. Only correct bounds pass.

#### Joint restrictions on other groups

| Groups and clauses | Parent, direction or local shape |
|---|---|
| SOR §9.11.3.51, UPU §9.11.3.53A, transport §9.11.3.39–40 | The 4 SOR and 2 UPU groups reuse bit 1 of their respective headers. Downlink update is 0 and uplink acknowledgement is 1. Acknowledgement body 17, update prefix 19. Only updates reach CMCI or data sets. Transport types 4 and 6 omit the initial 3 IE octets. All 8 outer probes pass including 4 directional conflicts |
| PEIPS / LP-WUSPS §5.3.25, §5.3.27, §9.11.3.80, §9.11.3.111 | Project request probability 1 and negotiated or updated subgroup ID 0 on send. Each group gives 6 → 3. LP-WUSPS update length 0 reads no key. Check value domains separately |
| TAI / service area §9.11.3.9, §9.11.3.49 | Receive count code c as min(16,c+1). Partial list lengths for types 0, 1, 2 are 4+3n, 7, 1+6n. Type 3 is reserved in TAI. In service area ignore its count and interpret the allowed bit as 0. Aggregate storage limit 16 |
| PDU §6.4.1.2, §9.11.4.10 | The suggested interface identifier in establishment request uses IPv6 with SI6LLA 0 and length 9. Downlink shapes use 5, 9, 13 plus optional 16. Shapes still require session checks |
| Non-3GPP device §9.11.4.41 | Parent session selects connection type. IPv6 further selects address or prefix. Of 64 dual-stack headers, 28 include reserved indicators. Expand the rest with port counts 1 and 255. With one identifier byte 36 fit and 45 overflow |
| ODACD §9.11.3.38, N3QAI §9.11.4.36 | One DNN component with count and common length 1–255 gives 1,171 fitting cases, 21 outer-only overflows and 63,833 criteria overflows. With one QFI and parameter count and common width 0–255, 65,278 fit total bounds, 257 are short and 1 overflows. Individual value constraints remain separate |
| CIoT §9.11.3.18B, N3IWF §9.11.3.93, MBS §9.11.4.30 | Ignore spare uplink CIoT types. Downlink N3IWF IP values take 4, 16, 20 bytes with FQDN bounded separately. Uplink MBS shares the low 2 ID type bits with the operation in one octet. Source and destination addresses occur together |
| AA §9.11.2.10, §9.11.2.12, Type 6 §9.11.3.98 | AA matches 16 A- headers by high nibble. Select an address only within the address parameter. Type 6 requires the inner IEI and TLV-E end. Outer IEI cannot substitute |

#### QoS direction counterexample and rule proposals

[§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) gives 512 combinations of operation, count and two tail presence bits. Exclude in order 128 reserved operations, 120 nonzero counts for operations 2/6, 51 create or delete tail conflicts and 8 zero counts for operations 3/5. This leaves 205 structural candidates. Create and replace-all allow zero filters. Deleting filters takes an identifier list. Establishment accept keeps only create for normal sending under §6.4.1.3. After supplying the PDU address, Go still round-trips delete and operations 0 and 7. Create probes hit `R-QOSRULE-TRAILER-OCTETS`.

[§9.11.4.12](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.12) gives 189 active flow operation, E and count combinations, 1 deletion without a list and 834 exclusions. UE transmission of parameter 07H is forbidden. Replace the biconditional in `R-QFD-EPS-BEARER-IDENTITY-MO` by `present(07H) ⇒ D` and select the parameter type by identifier. Propose `NECESSARY_ONLY / ENCODE` for sending. Decide receive errors separately by procedure.

Changing only the relation with BOTH or switching to ENCODE removes 4 erroneous downlink mandatory diagnostics. The modification command with 5QI is the independent counterexample. The other 3 establishment accept probes also contain erroneous rule operations. BOTH still rejects uplink 07H during decode. ENCODE permits decode and rejects re-encoding. Exclude these changes from migration equivalence.

#### Per-key reserved disposition

The [571 records](choice-reserved-v8.csv) use the 14 groups from the [clause classification](audit-48.md#cu-nas). Rows include clause, ordered key, candidate site distribution, full probe, zero-based byte offset, hexadecimal raw octet and Go observation. Independent offsets and masks read back every key. Test one representative frame per key. The routes column counts retained paths and review identifies the review entry point. D- in outcome denotes decode failure regardless of message direction.

| Clause | Control | Reserved keys (decimal) | Count |
|---|---|---|---:|
| [9.11.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.4) | SUCI scheme | 3–11 | 9 |
| [9.11.3.9](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.9) | TAI | 3 | 1 |
| [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | ODACD | 3–255 | 253 |
| [9.11.3.53A](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.53a) | UPU | 0, 6–15 | 11 |
| [9.11.3.80](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.80) | PEIPS | 2–7 | 6 |
| [9.11.3.93](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.93) | N3IWF | 0, 5–255 | 252 |
| [9.11.3.111](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.111) | LP-WUSPS | 2–7 | 6 |
| [9.11.4.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.10) | PDU | 0, 4–7 | 5 |
| [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | QoS | 0, 7 | 2 |
| [9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) | Remote ID | {0,5,6,7} × {0,1} | 8 |
| [9.11.4.29](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.29) | Remote protocol | {3,6,7} × {0,1} × {0,1} | 12 |
| [9.11.4.30](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.30) | MBS | 0 | 1 |
| [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | PDU type | 0, 4, 6, 7 | 4 |
| [9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41) | I6APPI | 3 | 1 |

[TS 24.007 §11.4.2](https://itecspec.com/3gpp/rel-19/24.007/s/11.4.2) includes reserved values in IE syntax errors. Check specific clauses, version compatibility and excess suffix exceptions before assigning responsibility under TS 24.501 [§7.5](https://itecspec.com/3gpp/rel-19/24.501/s/7.5) and [§7.7](https://itecspec.com/3gpp/rel-19/24.501/s/7.7). The common Codec returns bounded evidence and disposition. It sends no procedure message.

| Site | Incidences | Receive review |
|---|---:|---|
| O | 871 | §7.7.1 treats the optional IE as absent. Do not silently drop only an inner member. A guard does not turn O into C |
| M | 36 | 9 SUCI schemes across 4 sites. Under §7.5.1 the network may attempt treatment or ignore, with cause #96 recommended on ignore |
| T6 | 3 | §7.7.3.1 treats the bounded inner optional IE as absent. Preserve siblings in the same container |
| Q-O / Q-M | 4 / 2 | Check direction, default rule and syntax under §6.4.1.3, §6.3.2.4 and §8.3.7. Distinguish QoS #84, filter #45 and semantic #83. On the §7.5.3 establishment accept error path the UE requests release with #96 |
| I-IE | 11 | UPU needs a downlink update handoff contract. Outer success cannot establish inner acceptance |

Total 927 incidences. Of 560 typed probes, 532 failed selection, 13 left trailing bytes (PDU 5, Remote ID 8) and 15 round-tripped exactly. The last group covers QoS operations 0 and 7, Remote protocols 3, 6 and 7 with 4 flag pairs each, and I6APPI=3. Classify reserved codes before allowing empty payloads. The remaining 11 UPU probes round-tripped only at the outer layer. All 11 nearby controls round-tripped. A separate 231 reserved packet filter identifiers reaching fallback all gave `UNSUPPORTED_RULE`. They lie outside the 571 misses and have no independent component length for skipping.

<a id="jr-tests"></a>

#### Differential verification and scope

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52658875276) · [CSV / PB](https://github.com/odango-chan/jiesheng-codec/actions/runs/52658875276/artifacts/18203106896) · [Go logs](https://github.com/odango-chan/jiesheng-codec/actions/runs/52658875276/artifacts/18202309326) · [joint.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/joint.py) · [cones.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/cones.py) · [joint_vectors.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/joint_vectors.py) · [verdict.py](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/verdict.py) · [replay.go](https://github.com/odango-chan/jiesheng-codec/blob/4c434cd2392fec2cc3105b6a5acca24f23e725cb/experiments/poc/nas-defaults/replay.go)

* Check extraction and reconstruction for 33 groups times 256 octets, giving 8,448 checks. Test direct wire reads and two-octet EPCO separately. Logical key count remains 68,032.
* G passed for 461 Python classes and 1,930 fields. Set, serialize and read 830 member instances along paths and clear 2,571 parent edges. Pyright located 461 classes, 1,929 fields and 1 keyword adapter. Buf located 427 sites and 833 rules. These are language server tests. Editor access to the new reverse index remains unimplemented.
* Comparing R with reconstructed G, 325 of 1,653 targeted probes decode and re-encode exactly and 1,328 are rejected. Message type, deterministic PB value, encoded result and structured diagnostics agree. The 408 corpus rows contain 299 distinct inputs, 361 successful decodes, 342 successful encodes and 339 exact round trips. Compare another 8,442 prefixes and 598 appended samples. No migration differences observed.
* [JR-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#jr-proof) remain open. Prioritize splitting EPCO rows, SUCI receive interpretation and the QoS send constraint. Keep Remote flags, ECS bit order, relay length and delegated payloads open. Equivalence covers declaration reconstruction. Protocol corrections need separate acceptance domains.
