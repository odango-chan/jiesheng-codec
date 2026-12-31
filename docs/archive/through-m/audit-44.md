[Study index](README.md) · [Original lines 2788–2842](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L2788-L2842) · Historical evidence only


<a id="field-nas"></a>
### 4.1.44 W · Cost and evidence for removing NAS.F · PROPOSED / finite tests

Pin [NAS 2.4.0](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/README.md) at ca-schemas `73b5a7c`, Registry v8. R denotes the original snapshot. [V](audit-43.md#rel-nas) is the previous candidate. [W](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#field-author) removes the extension definition and every reference. Rewrite only [230 fields](field-options-v8.csv) in 177 owners. Leave the other 1,700 field declarations intact. Retain all 833 rules in each version. The matrix assigns each use to one primary category. Several properties can coexist.

| Category | Fields | Now bare | Field characters saved |
|---|---:|---:|---:|
| Domain | 106 | 0 | 1,141 |
| Ordinary source | 73 | 58 | 1,871 |
| Active list | 33 | 0 | 726 |
| Header | 4 | 4 | 144 |
| Alias off | 5 | 0 | 35 |
| Composite arm | 4 | 0 | -16 |
| Order | 2 | 0 | 14 |
| Singular layout | 1 | 0 | 7 |
| Decode only | 1 | 0 | 7 |
| Outer width | 1 | 0 | -7 |
| Total | 230 | 62 | 3,922 |

#### Declaration cost

* Of 230 declarations, 213 shrink and 17 grow. 62 lose all field options. 168 retain 222 option occurrences including 98 BIND, 56 WIRE, 33 MIN_ITEMS, 20 SOURCE and 15 others. Bare fields increase from 587 to 649. Annotated fields fall from 1,343 to 1,281. Remove one extension definition and introduce eight field and three message extensions. The net increase is ten extension kinds.
* Using V's single-line convention, field characters fall from 131,781 to 127,859. PACK and SELECT cost 2,674. Four new owner declarations cost 198. The comparable total falls from 134,455 to 130,731, saving 3,724 (2.77%). Savings against U at 151,931 are 13.95%. P95 remains 123. Fields over 120 characters fall from 115 to 112.
* Top-level proto bytes including option libraries fall from 1,766,505 to 1,763,357. Descriptor bytes with imports fall from 1,007,377 to 1,007,131. File size savings are small. Review W for clarity of independent properties. Keep extension numbers provisional and the snapshot unchanged.

#### Delegation and value origin

[All 123 references](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/delegated-structure-inventory.md) cover 115 rules. Keep the other 17 uses inside M/C/O as in V. The 106 F references cover 100 rules. Of these uses, 59 are length-delimited, 41 fixed, four unique remainders and two incomplete. Preserve INCOMPLETE for SOR shape descriptions and unknown packet filter components. Neither may silently consume a successor. Static BIND cannot replace open-type dispatch. ABBA retains one LV and two TLV uses of the same domain.

* Two DEFAULT_BIND declarations cover eight fields. Compared with appending BIND at each site, 356 characters fall to 122, saving 234. Each RegistrationWaitRange timer occupies one octet. Six PlmnIdentity nibbles share three octets. The NrCgi cell ID uses 36 bits with a spare final nibble in a five-octet carrier. Three of 41 fixed sites lack local bit widths. Seven of the other 38 cannot substitute rule octets for field width directly.
* The 93 bytes fields have 77 DELEGATED and 16 WIRE sources. The 13 integers have 12 WIRE and 1 DELEGATED. Carrier defaults need 17 overrides. Setting every source to DELEGATED would change 28. Three further SOURCE options preserve two IPv6 prefix arms and the six-bit identifier length in Non3gppDevice. Keep its length derivation.
* Of 73 ordinary origin sites, 58 need only the default, 14 keep bounds and one retains explicit source and bit layout. The bounds cover 13 bytes fields and 1 integer. Preserve their original limits and unit obligations. A universal octet interpretation is unsafe. Preserve missing origin on two ordinary RemoteUeContext children. Fixed-width members remain unaffected.
* The [first failed run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52636903655) exposed five fixed-width bytes with implicit WIRE origin. These are Tmgi.mbms_service_id, RemoteUeId64BitString.pruk_id_64bit and the key_domain_id, msk_id and msk members of MbsSecurityKeysSet. After correction, deleting each of 20 explicit SOURCE options individually produced an observable difference.

#### Repetition and use-site exceptions

Of 94 repeated fields, 34 carry the required-list flag. This trial covers 33. The remaining field is conditional ExtendedCagInformationListEntry.additional_info_items. Ten of 28 COUNT rules have minimum one. Only eight match required lists in this trial. UrspRuleEnforcementReport.connection_capability_identifiers and RemoteUeContextList.remote_ue_contexts retain optional repetition. Conversely, 25 of 33 lack that positive minimum evidence. Inferring the flag from the counter minimum would introduce 27 differences across these groups. Each active list must still meet applicable count bounds.

The 94 sites use 88 element types. The 33 required lists in scope use 30 element types. Moving repetition to each element type would remove only three declarations and affect future uses. Prefer the occurrence or a named list type.

Keep five suppressed sibling aliases, two order overrides, one singular layout, one decode-only store and one outer width. Preserve UNSET for all four PduSessionModificationRequest header members together. Retain V choices. The five composite arms include FQDN counted under delegation. CASE coexists with width or origin.

<a id="field-tests"></a>
#### Reproduction and evidence limits

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52637980546) · [proto / pyi / CSV](https://github.com/odango-chan/jiesheng-codec/actions/runs/52637980546/artifacts/18194970035) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/.github/workflows/nas-defaults.yml) · [Options](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/orthogonal.inc) · [W](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/orthogonal.py) · [Vectors](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/field_vectors.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/relation_lsp.py) · [Projection](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/project.py) · [Replay](https://github.com/odango-chan/jiesheng-codec/blob/1c86113eb26e16d9906274f3f161febaaadd7040/experiments/poc/nas-defaults/replay.go)

1. Compile in isolation with protoc 3.21.12, Python 3.12.3 and protobuf 4.21.12. All 461 message classes, 1,930 field probes, 501 stub class ASTs, 427 IE occurrences and normalized field metadata agree. W and V also agree on raw operational projections. Comparison with R excludes documentation origins and retains the existing 28 default-MSB normalizations. Descriptor files differ in bytes.
2. Pyright 1.1.405 resolved 461 classes, 1,929 direct members and one helper for `for`. Buf 1.76.0 resolved 960 NAS extensions, 1,388 properties, 27 selection properties, 502 public options, 1,286 public properties, 427 IE types, 310 other types, 436 frames and 55 PACK values. These are language-server definition requests. GUI behavior and navigation inside rule strings remain untested.
3. Check 152 extractions, 608 writes and 1,488 short prefixes on delegated bits. Independent fixtures cover PLMN `130062`, timer range `0103` and cell ID `1234567890`. Under the active nonempty assumption, test 1,155 list capacity cases per direction. Rerun 66,834 selector codes, 278,072 reverse compatibility checks, 82 length and 28 count associations, and 1,039 QoS parameter wire cases per direction. Local budget models retain [V's limitations](audit-43.md#rel-tests).
4. Compare R with a descriptor whose v8 field options are populated from W's own normalized output using the [Go reference engine](https://github.com/odango-chan/nas-codec/tree/3cadb1057beb3359c482086eae0d3fa986ab2e21). Supply [408 plain_hex inputs](https://github.com/odango-chan/skill-studio-next/blob/1b57bae367fff9d3caeb6e319bd444233f681e9e/testdata/nas-codec/samples.csv) with empty options. Compare decoded message type and deterministic PB value. Load the same structured input into each descriptor and compare encoded bytes. Compare error code, offset, rule ID and kind, field, context key and message type. No differential mismatch occurred.
5. Both runs produced 361 successful decodes and 47 rejections. Same-input Encode succeeded 342 times and rejected 19. Exactly 339 reproduced the input bytes. Three identical outputs across variants differed from the original. Counting data rows from one, row 303 NotificationResponse changed from 4 to 3 octets, row 405 ServiceRequest went from 29 to 29 and row 407 UlNasTransport from 40 to 40. Totals agree with the [archived classification](https://github.com/odango-chan/skill-studio-next/blob/1b57bae367fff9d3caeb6e319bd444233f681e9e/testdata/nas-codec/replay/858133E342/new/summary.json).
6. No differences across 8,442 proper prefixes and 598 appended inputs from 299 unique inputs. Both rejected 58 empty and 670 single-field default constructions. These constructions may collapse to identical PB values.
7. Successful decodes span 55 messages. Recursive PB traversal observed 589 distinct populated field declarations. These include 44 rewritten sites (31 domains, nine origins and four headers). The other 186 include all 33 required lists. Implicit zero can disappear from traversal. CSV unobserved does not imply unreachable. External domains, full list semantics, malformed combinations, resource traces and production Rust remain open under [FD-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#field-proof).
