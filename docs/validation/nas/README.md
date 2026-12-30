# NAS Validation

**Status:** mapping baseline exists · clause-level reconciliation and complete conformance remain open.

## Canonical documents

- [NAS Schema mapping](nas-schema-mapping.md): source inventory, readiness, per-item mapping requirements, and minimal-change procedure.
- [NAS framing facts](nas-framing.md): frame categories, byte/bit consumption, and source-derived examples.
- [SEMANTIC_ONLY condition audit](semantic-only-condition-audit.md): Registry v8 classification, no-Context boundary, and the 258-rule machine-readable inventory.
- [INCOMPLETE rule impact audit](incomplete-rule-impact-audit.md): exact nested message/field paths and conditional coverage impact for all three Registry v8 incomplete rules.
- [Delegated Structure inventory](delegated-structure-inventory.md): Registry v8 readiness/boundary counts and the 123 field-level references to 115 delegated-structure rules.

## Evidence indexes

[Rules](schema-rules-v8.csv) · [Fields](schema-fields-v8.csv) · [Origin paths](schema-paths-v8.csv) · [Step 8 reading guide](nas-schema-mapping.md)

[Registry v8 ASN.1 audit](nas-schema-mapping.md#registry-asn1) · [833 per-rule decisions](registry-asn1-v8.csv) · [Proof plan](../../verification/formal/formal-verification.md#registry-proof)

[Rule payloads and decision tables](nas-schema-mapping.md#residual-nas) · [Bytes by rule](registry-payload-v8.csv) · [Steps](registry-steps-v8.csv) · [Bitmaps](registry-decisions-v8.csv)

[Condition availability](nas-schema-mapping.md#availability-nas) · [Rules](condition-rules-v8.csv) · [Targets](condition-bindings-v8.csv) · [Operands](condition-operands-v8.csv) · [Blocks](condition-blocks-v8.csv) · [Imports](condition-imports-v8.csv)

[Directional presence and M/C/O](nas-schema-mapping.md#presence-nas) · [231 bindings](presence-audit-v8.csv) · [2,519 comparisons](presence-vectors-v8.csv)

[Joint satisfiability](nas-schema-mapping.md#joint-nas) · [710 paths](joint-paths-v8.csv) · [11 revision switches](joint-switches-v8.csv)

[Length sets and child boundaries](nas-schema-mapping.md#extent-nas) · [205 layouts](extent-spectra-v8.csv) · [888 paths](extent-paths-v8.csv) · [7,494 probes](extent-edges-v8.csv)

[Declaration reconstruction](nas-schema-mapping.md#rebuild-nas) · [833 identities](rebuild-manifest-v8.csv) · [315 structural checks](rebuild-checks-v8.csv) · [230 traces](rebuild-traces-v8.csv)

[Retained syntax](nas-schema-mapping.md#syntax-nas) · [PB examples](nas-schema-mapping.md#syntax-pb) · [653 rules](syntax-rules-v8.csv) · [1,930 declarations](syntax-declarations-v8.csv)

[M · Implicit structure](nas-schema-mapping.md#es-nas) · [205 types](sequence-owners-v8.csv) · [905 steps](sequence-steps-v8.csv) · [Facts](sequence-facts-v8.csv) · [Receipt](sequence-receive-v8.csv)

[L and sequential execution](nas-schema-mapping.md#pe-nas) · [24 segments](choice-recovery-v8.csv) · [Differential](choice-direct-v8.csv) · [Receive disposition](choice-quota-v8.csv)

[J and path termination](nas-schema-mapping.md#ub-nas) · [59 entries](choice-bindings-v8.csv) · [205 layouts](choice-layouts-v8.csv) · [24 segments](choice-placements-v8.csv) · [Probes](choice-anchors-v8.csv)

[I and object sets](nas-schema-mapping.md#oc-nas) · [57 entries](choice-cases-v8.csv) · [Actions](choice-actions-v8.csv) · [Wire comparisons](choice-tails-v8.csv)

[H and open types](nas-schema-mapping.md#ot-nas) · [35 sources](choice-sources-v8.csv) · [Open items](choice-open-v8.csv) · [15 reserved keys](choice-policy-v8.csv)

[Joint selection](nas-schema-mapping.md#jr-nas) · [35 groups](choice-joint-v8.csv) · [171 paths](choice-paths-v8.csv) · [571 reserved keys](choice-reserved-v8.csv)

[35 CHOICE groups](nas-schema-mapping.md#cu-nas) · [154 members](choices-v8.csv) · [Receive controls](nas-schema-mapping.md#cu-tests)

[94 lists](nas-schema-mapping.md#rp-nas) · [Inventory](repeated-v8.csv) · [Incomplete paths and witnesses](nas-schema-mapping.md#rp-tests)

[Single-source Registry](nas-schema-mapping.md#rg-nas) · [833 rows](registry-targets-v8.csv) · [34 lists](nas-schema-mapping.md#rg-size) · [Inventory](list-size-v8.csv) · [Differential replay](nas-schema-mapping.md#rg-tests)

[W extension audit](nas-schema-mapping.md#keys-nas) · [Five declaration variants](binding-options-v8.csv) · [CI and replay](nas-schema-mapping.md#keys-tests)

[Removing NAS.F](nas-schema-mapping.md#field-nas) · [230 sites](field-options-v8.csv) · [Differential tests and coverage](nas-schema-mapping.md#field-tests)

[Rule audit](nas-schema-mapping.md#rel-nas) · [Fields](rel-fields-v8.csv) · [Groups](rel-choices-v8.csv) · [Links](rel-links-v8.csv) · [Extents](rel-extents-v8.csv) · [Code domains](rel-domains-v8.csv)

[Public options](nas-schema-mapping.md#scalar-nas) · [Fields](scalar-fields-v8.csv) · [Owners](scalar-types-v8.csv) · [Roles](scalar-roles-v8.csv) · [Size trial](scalar-sizes-v8.csv) · [Properties](scalar-params-v8.csv)

[Bit audit](nas-schema-mapping.md#bit-nas) · [Fields](bit-fields-v8.csv) · [Owners](bit-types-v8.csv) · [Enums](bit-enums-v8.csv) · [Fixed regions](bit-fixed-v8.csv) · [Pairs](bit-pairs-v8.csv)

[Three PB surfaces](nas-schema-mapping.md#surface-nas) · [Field declarations](surface-fields-v8.csv) · [Mutations](surface-errors-v8.csv)

[Inheritance and Python evidence](nas-schema-mapping.md#inherit-nas) · [Prefix example](nas-schema-mapping.md#inherit-pb) · [461 owners](inherit-inventory-v8.csv) · [1,930 fields](inherit-fields-v8.csv) · [427 sites](inherit-domains-v8.csv)

[Forward dependencies and SCCs](nas-schema-mapping.md#cycles-nas) · [Reads](dependency-reads-v8.csv) · [Paths](dependency-paths-v8.csv) · [Graphs](dependency-graphs-v8.csv) · [Cycles](dependency-cycles-v8.csv) · [Vectors](dependency-vectors-v8.csv)

[Layout and count audit](nas-schema-mapping.md#layout-count-audit) · [205 layouts](element-layout-v8.csv) · [28 counts](count-v8.csv)

[Nested child scope](nas-schema-mapping.md#child-scope-audit) · [28 field decisions](child-scope-v8.csv)

[Joint extent audit](nas-schema-mapping.md#extent-audit) · [82 lengths](length-boundary-v8.csv) · [53 loops](container-end-v8.csv) · [126 bindings](boundary-sites-v8.csv) · [384 map cases](partial-count-map-v8.csv)

- [Placement segments and boundary cases](placement-vectors.json) records candidate mappings, inputs and expected offsets for ten rules.
- [NAS source inventory](inventory/README.md): 54 numbered workbook sheets, framing detail, and source-workbook provenance.
- [NAS grammar source records](grammar/README.md): extracted Options, Rule, Layout Step, and reference records.

## Inputs

Use the pinned local Schema snapshot at [examples/NAS](../../../examples/NAS/README.md), with provenance recorded in [examples/README.md](../../../examples/README.md). Do not use a floating external branch as an input dependency.

## Evidence boundary

The recorded Descriptor/Schema structural verification results are Schema evidence only. They do not establish complete NAS binary Decode/Encode correctness or prove the generic engine. Preserve INCOMPLETE, SEMANTIC_ONLY, DELEGATED, and rights-status caveats in every readiness report.

The generic constructors and their semantics are owned by [Generic Codec Design](../../design/generic-codec/README.md). The proof obligations are owned by [Formal Verification](../../verification/formal/README.md).
