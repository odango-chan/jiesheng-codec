[Study index](README.md) · [Original lines 1220–1268](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1220-L1268) · Historical evidence only


<a id="storage-nas"></a>
### 4.1.30 Physical inventory of the full NAS snapshot · PROPOSED

**Question.** How much storage could sharing save before selecting production bindings? Use [the review baseline](https://github.com/odango-chan/jiesheng-codec/commit/2e5f28aea481f1a0bf483cf2eede4cec301ea934), [Schema 2.4.0 at 73b5a7c](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/README.md), Registry v8 and [the physical record proposal](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/rust-runtime.md#storage-runtime). This is a static source census and a conditional size model. The final executable plan is still undetermined.

[Types](profileplan-types.csv) · [Field slots](profileplan-fields.csv) · [Rules](profileplan-rules.csv) · [Bytes by section](profileplan-size.csv)

#### Coverage and independent counts

Read all eight protocol files and the matching options contract. Count application messages separately from option definitions. Resolve each declared type. Check field path, file, number, normalized type and order against all 669 wire rows. The single decoder-only field #100 and the eight fields of its two helper types retain storage but add no wire node. Of 1,930 declarations, 1,921 remain in the structural inventory. They include 735 typed child edges and 1,186 leaves. A child edge targets a body directly. It needs no wrapper node of its own.

- 58 messages reach 435 of 461 definitions, including the helpers. Of 177 IE definitions, 164 occur directly and seven more occur only below another type. The other six IE roots add 26 definitions. See the extra column. These roots provide inventory coverage only. They do not create new message codes.
- Follow all alternatives once per syntactic edge. Count a repeated field once. The longest path has 11 edges. For 58 roots, 64 coverage roots and all 235 message plus IE roots, type visits are 1,810, 1,839 and 2,468. Use 64 below. Both a root traversal and a sum of bottom-up subtree sizes give 1,839 type visits, 5,955 slots and 6,860 local headers. The 58-root case alone would miss 96 shared local headers.
- Match 833 Registry IDs, 291 distinct dependency edges and 2,148 origin/rule pairs. Count 1,023 type and field rule references including 14 plural rule_ids entries. They directly name 820 distinct rules. Do not discard indirectly reached rules. Retain the original 458 executable, 114 delegated, 258 semantic-only and three incomplete classifications. They are source statuses.

#### What can be shared?

427 message IE sites reduce to 164 declared target types. Of them 96 have several callers, 18 have several frame forms and 86 have several sampled binding keys. The 380 keys use target type, traffic direction, frame, role, presence, primary IEI, IEI width, aliases, minimum and maximum, condition and alias rules. They omit full scope and continuation. Equality is insufficient for bound-plan reuse.

ABBA is LV in Authentication Request and TLV in Authentication Result and Security Mode Command. Share a checked value template. Keep all three bindings. PlmnIdentity appears 55 times. Its six digits still require their group contract. Sharing its seven local headers could avoid 378 duplicates. A fully expanded Registration Accept alone visits 326 types and 1,060 fields. Never inline that subtree at every caller.

**Node convention.** For each nonempty wire body reserve one sequence header. The three empty types retain markers only. Reserve one leaf header per scalar or enum use, including placeholders for derived and delegated cases. Add one choice per declared oneof, one repeat per repeated declaration, one bounded frame for each LV, LV-E, TLV or TLV-E message field and one IE selector per message with identifiers. Add one profile dispatcher. Shared count = 456 + 1,186 + 35 + 93 + 335 + 39 + 1 = **2,145**. This estimates the physical skeleton. Guards, nested boundaries, projections and rule steps are priced as data. Any independently scheduled nodes they require after lowering must be added. Do not interpret the count as accepted CoreSyntax.

**Inlining screen.** Require a plain singular wire bool, uint32 or uint64 outside oneof, with no direct rule, tag or conditional presence, explicit positive bit octet, starting bit 1–8 and positive width within the scalar. 415 fields in 170 types qualify for evaluation. Their slots and error sites remain. Requiring all fields to pass and sorting the intervals with fixed regions from bit zero gives 51 contiguous bodies covering 1,912 bits. Use start = 8(octet−1)+8−msb. This proves coordinate coverage only. An overlapping mask, independent child exit, unresolved guard or changed failure prefix blocks the corresponding optimization.

#### Size calculation

| Model | Type rows | Slots | Physical headers | Parameter records | Bytes | KiB |
|---|---:|---:|---:|---:|---:|---:|
| Per-path copies | 1,839 | 5,955 | 6,861 | 34,678 | 852,036 | 832.1 |
| Shared templates | 461 | 1,930 | 2,145 | 34,678 | 518,108 | 506.0 |
| Typed pooling and inline candidates | 461 | 1,930 | 1,730 | 30,534 | 478,316 | 467.1 |
| Split direct IE bindings | 677 | 2,577 | 2,272 | 30,534 | 528,404 | 516.0 |

All alternatives share the original option inventory and rule tables. Apply [the counting method](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/generic-codec/grammar-coverage.md#storage-count). For type, field, header and parameter counts T, F, N and A, variable bytes are **24T + 56F + 16N + 8A**. Each field has 32 bytes plus two 12-byte phase references. The fixed part reserves the following.

- 320 bytes for the directory and 8 × 480 for the non-field option roots. Use 4-byte alignment with the single wide literal in its own 8-byte slot.
- Two 12-byte lookup entries per key for 58 message identities including the wrapper and 365 primary IEIs plus eight aliases. Reserve 24 bytes per rule, 4 per dependency edge and two 12-byte support indices per origin/rule pair. These are explicit capacity assumptions. A support index alone does not store every case or establish support.

**Parameter census.** Inside 2,410 option aggregates count each nested opening and each scalar once, excluding outer delimiters. The 43,539 items include 8,861 annotation items set aside by key (specification, field_number_policy, iei_mapping_policy, name, clause, table, mandatory_header_presence_policy, spec_clause, spec_table, spec_ref, notes, rules_registry_description, descriptor_identity_policy, summary, context_description). This is a storage partition. Keep required diagnostics and provenance reachable. The remaining 34,678 include 17,410 Registry items with 905 step openings, 14,679 field items and 2,589 others. These counts price operand capacity. They are not an instruction format.

Compare ordered field label/value sequences after this partition, retaining alternate IEI groups. The 1,245 literal groups would use 9,783 items. But 37 groups span different declared types, including two message type enums. Add declared type, singular/optional/repeated label and oneof membership flag to the key. The 1,379 typed blocks require 10,535 items. All original sequences compare equal after reverse lookup. Actual group identity, paths and resolved operands remain site-specific. The typed screen costs 6,016 bytes over literal-only pooling. It saves 33,152 bytes over unpooled fields. Removing 415 separate headers saves another 6,640 bytes. With pooling alone the estimate is 484,956 bytes.

**Sensitivity.** The last row clones just the immediate IE body for each extra sampled key. It adds 216 type rows, 647 slots and 542 compact headers while sharing descendants. The 50,088-byte penalty exceeds the 39,792-byte saving from pooling and inlining combined. Neither row is a bound. For a separate text-retention scenario, 7,717 distinct quoted option lexemes including delimiters occupy 634,198 UTF-8 bytes. Add two padding bytes, 8 bytes per string index and 8 per annotation. The resulting 766,824-byte annex raises the compact scenario to 1,245,140 bytes. It is an optional accounting scenario, not a full descriptor or a license to drop metadata.

**Checks and decision.** Reconstructing the 64-root graph from (type, tag, declared_type) gives 5,955 distinct root/tag paths and 5,192 unshared compact local headers. Field block 4 has identical literals on the two #4 message type enums. Their typed block IDs differ. Five of the 51 contiguous types still have rule references. These are negative controls against unsafe merges. Prefer shared templates and typed pools. They account for 367,080 of the 373,720 bytes saved against expansion. Keep inline selection conditional on the logical site proof. Parameter records still cost 244,272 bytes. The next useful measurement is typed operand payload size after complete lowering.

**Limit.** Count both operations on one shared skeleton. Add any operation-specific splits, unrepresented decision rows, retained descriptors, enum maps, external bindings, actual provenance and allocator overhead before reporting resident memory. Measure Load peak and per-call state separately. No Rust size, performance result or full support claim follows. Use [the storage obligations](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#storage-proof) before enabling a merge.
