[Study index](README.md) · [Original lines 2892–2995](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L2892-L2995) · Historical evidence only


<a id="rg-nas"></a>
### 4.1.46 G · Registry authority and list audit · PROPOSED / finite tests

Fix [K](audit-45.md#keys-nas) at Schema 2.4.0, Registry v8, 58 messages, 177 IE types and 226 helpers. Which links follow from existing payloads? After supplying irreducible targets, can application fields omit duplicate rule keys?

#### Declaration authority

The [ledger](registry-targets-v8.csv) connects [source rows](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto), kinds, readiness, generated keys, numbers, extra targets, layout types, publication roles, field references and ordered outgoing edges. `@` marks a role. Vertical bars separate items. The legacy nested alternate IEI reference also uses the name condition. Count by target kind. E means executable, S semantic only, D delegated and I incomplete.

| Kind | Rows | Field references | Outgoing occurrences | Status |
|---|---:|---:|---:|---|
| CONDITIONAL | 380 | 489 | 0 | 122 E + 258 S |
| ELEMENT_LAYOUT | 205 | 94 | 297 | 203 E + 1 D + 1 I |
| DELEGATED_STRUCTURE | 115 | 123 | 0 | 113 D + 2 I |
| LENGTH_DERIVATION | 82 | 82 | 3 | 82 E |
| COUNT | 28 | 28 | 0 | 28 E |
| PLACEMENT | 10 | 27 | 0 | 10 E |
| ALTERNATE_IEI | 8 | 8 | 0 | 8 E |
| LENGTH_WIDTH | 3 | 3 | 0 | 3 E |
| CONSISTENCY | 2 | 4 | 0 | 2 E |
| Total | 833 | 858 | 300 | 458 E + 258 S + 114 D + 3 I |

* The [associated table](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/type-system.md#rg-types) generates all 833 nonzero symbols and version-local numbers. Preserve the 117 numbers used by K. The 300 foreign key occurrences span 291 distinct ordered pairs. They reference 128 layouts, 79 lengths, 26 counts, 64 conditions and 3 widths. Keep step order and selections in the bodies. Evidence does not justify removing all internal foreign keys.
* The 205 layouts have unique types. Only WIRE is published by 109 rows, only IE by 40, both by 1 and neither by 55. Reconstructing 151 legacy IDs takes 150 publication markers. SorTransparentContainer publishes both. Type matching alone would incorrectly publish PlmnIdentity.
* Fields reach 716 rows and type publication adds 103. These 819 roots reach the other 14 in one step. Each single-row removal has a missing reference witness. This establishes structural reachability. Execution remains gated by readiness.
* Reverse joins recover 27 strings on 24 M/C/O fields comprising 10 trailers, 7 lengths, 5 counts, 3 consistency checks and 2 widths. They also recover 1 conditional repeated layout. Removing 119 explicit keys moves 118 targets into rows. The 115 individual delegation targets and 2 owner defaults expand to 123 delegations. Keep a separate singular layout target for `ReceivedMbsInformation.tmgi`. The 48 singular parent steps cannot all be published back to fields.
* Substituting `D_TMGI` at `Abba#1` passes carrier and kind checks. The independent legacy projection detects the wrong binding. Names, summaries and byte types cannot recover external domains. Retain 20 origin overrides, 5 counter alias exceptions and 34 SIZE markers.

#### Savings and cost

| Comparable measure | K | G |
|---|---:|---:|
| Fields in scope | 1,930 | 1,930 |
| Field option uses | 1,333 | 1,234 |
| Bare fields | 651 | 709 |
| Field length P95 / over 120 characters | 121 / 106 | 118 / 86 |
| Field, PACK, SELECT and owner characters | 129,357 | 123,653 |
| Old type reference lines / new target and publication characters | 8,552 | 6,926 |
| Sum of preceding two rows | 137,909 | 130,579 |
| Generated top-level proto bytes | 1,766,120 | 1,857,734 |
| Descriptor bytes with imports | 1,007,004 | 1,049,234 |

Rewrite 139 fields. The application side saves 5,704 characters. With LF, charge 4,303 target characters and 2,623 publication characters and remove the old type lines. Selected declarations save 7,330 characters (5.32%). The denominator excludes unchanged Registry bodies. Complete generated files grow by 91,614 bytes and descriptors by 42,230 bytes. The trial adds 1 generated file option ROW. K option definitions remain for the adapter. Review [G as the single source](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#rg-author) and keep the complete navigation table in tooling. A trimmed runtime package remains unmeasured.

<a id="rg-size"></a>
#### Clause audit of 34 lists

Use [TS 24.501 V19.6.2](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf). Links below point to corresponding clauses of this edition. Check each [field and layout](list-size-v8.csv). Gates assume a reached parent. IE means that IE is present. Local cardinalities remain subject to parent boundaries, item widths and business constraints. `*` omits an upper bound here. `?` leaves the lower bound open. Evidence supports active nonemptiness in 28 cases comprising 15 text, 3 count mappings and 10 figure or length inferences. There are 2 zero counterexamples and 4 open cases. A receive retention limit alone cannot justify message rejection.

| No. | Field | Clause | Gate | Items | Evidence and treatment |
|---:|---|---|---|---|---|
| 1 | `OperatorDefinedAccessCategoryCriteria.components` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `criteria` | `1..*` | text · The outer list allows 0 definitions. Selected criteria require a component. |
| 2 | `OperatorDefinedDnnCriteria.dnn_pairs` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `DNN` | `1..255` | text · One octet counts DNN length/value pairs. |
| 3 | `OperatorDefinedOsAppCriteria.app_ids` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `OS_APP` | `1..255` | text · One octet counts app entries. Measure embedded octets separately. |
| 4 | `OperatorDefinedSnssaiCriteria.snssai_pairs` | [9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) | `S_NSSAI` | `1..255` | text · Count S-NSSAI length/value pairs. |
| 5 | `PayloadContainerEventNotification.indicators` | [9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) | `event` | `1..255` | text · Event notification requires an indicator. Handle extensions separately. |
| 6 | `PayloadContainerMultiplePayloads.entries` | [9.11.3.39](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.39) | `multiple` | `1..255` | figure · Figure .2 starts at entry 1. Match the total. Review single-entry transmission separately. |
| 7 | `PduSessionReactivationResultErrorCause.entries` | [9.11.3.43](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.43) | `IE` | `1..256` | figure · Minimum 5 includes header 3. Each pair uses 2 octets. Capacity follows from 515. |
| 8 | `RejectedNssai.rejected_snssais` | [9.11.3.46](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.46) | `IE` | `1..*` | text · At least 1 rejection. UE keeps the first 8 and ignores the rest. |
| 9 | `ServiceAreaList.partial_lists` | [9.11.3.49](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.49) | `IE` | `1..*` | text · At least one partial list. The aggregate limit is 16 TAIs. UE retains the first 16. |
| 10 | `ServiceAreaListPlmnTacs.tacs` | [9.11.3.49](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.49) | `type=00` | `1..16` | count · Nonconsecutive TACs. Wire 0 means 1. Receive 16..31 as 16. |
| 11 | `ServiceAreaListDifferentPlmnTais.tais` | [9.11.3.49](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.49) | `type=10` | `1..16` | count · Same mapping for TAIs across PLMNs. Branch 11 ignores the count. |
| 12 | `SorCmci.rules` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `AP+SI` | `0..*` | zero · Figure .7 distinguishes absence from length 0. Preserve zero rules under C.4.1. |
| 13 | `SorSnpnList.snpn_identities` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSI+CLSI` | `?..*` | open · Starred first item in figure .10. Each takes 9 octets. Nonempty presence remains open. |
| 14 | `SorGinList.gins` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSI+CLGI` | `?..*` | open · GIN stride is 9 in figure .12. The flag cannot establish a lower bound. |
| 15 | `SorSnpnInfoList.snpn_infos` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSLI+CLSLSI` | `?..*` | open · The first item in figure .10A is starred. Figure .10B has its own length. |
| 16 | `SorGinInfoList.gin_infos` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `SSSLI+CLGLSI` | `?..*` | open · The first item in figure .12A is starred. Figure .12B has its own length. |
| 17 | `SorTacList.tacs` | [9.11.3.51](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.51) | `TA+TAC` | `1..255` | text · Figure .11F and table .5 require TACs for selected tracking area data. Apply note 2 on missing indication. |
| 18 | `ExtendedRejectedNssai.partial_lists` | [9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) | `IE` | `1..*` | text · At least one partial list. UE keeps the first 8 rejected slices. |
| 19 | `ExtendedRejectedNssaiPartialList.rejected_snssais` | [9.11.3.75](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.75) | `partial` | `1..8` | count · Add 1 to codes 0..7. Receive 8..15 as 8. |
| 20 | `NssrgInformation.nssrg_values_for_snssai` | [9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | `IE` | `1..*` | figure · Figure .1 and minimum 7 support a first entry. Check configured set completeness separately. |
| 21 | `NssrgValuesForSnssai.nssrg_values` | [9.11.3.82](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.82) | `per_slice` | `1..16` | text · Each slice requires a value. UE retains only the first 16. |
| 22 | `ExtendedCagInformationListEntry.additional_info_items` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `LCI+CAILI` | `1..*` | figure · Figure .3 requires a first item. The outer IE can clear. Ignore the affected entry on SVII. |
| 23 | `ExtendedCagTimeValidityInformation.time_periods` | [9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86) | `TVII` | `1..255` | figure · Figure .5 requires a first period plus 1 count octet. Figure .4 shows a different endpoint. |
| 24 | `NsagInformation.nsag_entries` | [9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | `IE` | `1..32` | figure · First NSAG and minimum 9 octets. At most 32 entries. |
| 25 | `NsagSnssaiList.snssais` | [9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87) | `NSAG` | `1..*` | text · At least one configured slice per group. TAI list is optional. |
| 26 | `SnpnList.snpn_identities` | [9.11.3.92](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.92) | `IE` | `1..15` | figure · Subtract 2 from 11..137 total octets and divide by 9. |
| 27 | `AlternativeNssai.entries` | [9.11.3.97](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.97) | `RA_or_CUC` | `0..8` | zero · Clear with length 0. Updates carry 1..8 pairs. Absence is distinct. |
| 28 | `Type6IeContainer.entries` | [9.11.3.98](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.98) | `IE` | `1..*` | figure · First TLV-E in figure .2 takes at least 3 octets. Container minimum is 6. |
| 29 | `SnssaiLocationValidityInformation.entries` | [9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) | `IE` | `1..16` | figure · First entry and minimum 17 octets. At most 16 slices. |
| 30 | `SnssaiLocationValidityNsAos.nr_cgis` | [9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) | `NS_AoS` | `1..300` | text · Count uses 2 octets. This release limits NR CGIs to 300. |
| 31 | `SnssaiTimeValidityInformation.entries` | [9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) | `IE` | `1..16` | text · Time validity covers 1..16 slices. |
| 32 | `SnssaiTimeValidityBlock.time_windows` | [9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) | `time_block` | `1..*` | figure · Figure .3 requires the first window. Recurrence in figure .4 is optional. |
| 33 | `OnDemandNssai.information` | [9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) | `IE` | `1..16` | text · An information entry is required. Its timer is optional. |
| 34 | `PacketFilter.components` | [9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) | `full_filter` | `1..*` | text · Only full filters require components. A deletion identifier list does not activate this bound. |

**12** · [TS 23.122 V19.6.0 C.4.1](https://itecspec.com/3gpp/rel-19/23.122/s/c.4.1) requires stopping the relevant timers on receiving zero rules over N1. Plain text with the store instruction also requires deleting stored rules. Allow 0 items in `SorCmci.rules`. Preserve SI and the two-octet length. Keep absence distinct from clear. Timers and storage belong to procedures.

**27** · [5.5.1.2.4](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.2.4) / [5.5.1.3.4](https://itecspec.com/3gpp/rel-19/24.501/s/5.5.1.3.4) / [5.4.4.2](https://itecspec.com/3gpp/rel-19/24.501/s/5.4.4.2) require length 0 Alternative NSSAI when all replaced slices become available. Apply [4.6.2.2](https://itecspec.com/3gpp/rel-19/24.501/s/4.6.2.2) on reception without mappings. Amend `C-9.11.3.97-ALTERNATIVE-NSSAI-MIN-LENGTH` and the layout description. Keep optional parent presence. Encode clear as `4C 00` and updates as 1..8 pairs. Reject incomplete pairs.

**13..16** · Indicators govern presence. All four first entries are starred. The existing length minimum 9 and required repetition cannot serve as protocol evidence for each other. Retain the legacy mapping pending review of transmission, deletion and zero lengths. Reconcile the diagram endpoints for 23 as well. The frozen snapshot stays unchanged.

<a id="rg-tests"></a>
#### Differential results and counterexamples

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52645471913) · [Artifacts](https://github.com/odango-chan/jiesheng-codec/actions/runs/52645471913/artifacts/18196867397) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/.github/workflows/nas-defaults.yml) · [Registry](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/registry.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/relation_lsp.py) · [v8](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/project.py) · [Go](https://github.com/odango-chan/jiesheng-codec/blob/96cd77a478503ec30e743a16b0ac5c583717bf71/experiments/poc/nas-defaults/replay.go)

1. Extract targets once from K. Generate G from stripped modules and augmented rows. Compile separately. Use [K's method](audit-45.md#keys-tests) to check 461 application types, 1,930 fields, 501 stub class ASTs, 427 IE sites and normalized metadata. Exclude only the 2 relocated delegation defaults from owner option comparison. The original Registry descriptor matches. Test 0, 1 and 2 elements for each of 34 lists in 102 Python round trips. No repeated field supports `HasField`.
2. Pyright resolved 461 classes, 1,929 fields and 1 keyword helper. Buf resolved 427 IE types, 310 other types and 833 generated row-to-enum definitions. Application declarations lose the previous 119 explicit key references. Direct field-to-original-row navigation and GUI behavior remain untested. The ledger supplies source lines.
3. G reruns 66,834 selector checks, 278,072 reverse checks, 1,719 extent cases per direction, 34,380 budget cuts and 1,039 wire cases per direction. Project G to v8 by the [Go reference method](audit-44.md#field-tests). Compare against R on 408 samples (299 unique, 55 successfully decoded message types), 8,442 prefixes, 598 appended inputs, 58 empty and 670 single-field inputs. No differential mismatch. Both show 47 decode rejections, 19 encode rejections, 339 exact reproductions and 3 re-encodings differing from input. Successful samples populate 589 distinct fields including 30 of the 139 rewrites and none of the 34 lists.
4. Append an empty suffix, `4c00`, `4c0401010102`, `4c0100` and `4c04010101` to each of `7e00420101` and `7e0054`. Both R and G reject decoding clear and encoding explicitly empty parents with `MISSING_MANDATORY`. Absence and single pairs round-trip exactly.
5. A separate experiment changes only 12 and 27 to optional repetition. Both clear cases decode, re-encode and encode from explicit parents. Bad lengths and truncation still fail. Aggregate results on 408 samples stay unchanged. This run uses the same amended descriptor on both sides. Compare outputs to the previous trial. It establishes neither domain equivalence nor an independent maximum of 8.
6. All 10 SOR probes in both trials first hit `INCOMPLETE_RULE` for `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION` before reaching cardinality checks. Whole-message acceptance remains unverified. See [RG-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#rg-proof).
