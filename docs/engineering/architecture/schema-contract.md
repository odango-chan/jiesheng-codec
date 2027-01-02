# RC1 · Schema and Descriptor input contract

> **Language V1 · FROZEN** · [#10 A](https://github.com/odango-chan/jiesheng-codec/issues/10) · [32435381](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/generic-codec/schema-contract.md)  
> The source boundary for abstract lowering. Artifact packaging and the production reader remain separate engineering decisions.

The versioned source boundary is the [author language](../language/language-design.md), its [type constraints](../language/type-system.md) and [encoding parameters](../language/encoding-rules.md). [Compilation](../language/compilation-design.md) specifies extraction and admission. [Semantic Contracts](../language/semantic-contracts.md) define S and its meaning. The sole public Load takes the closed FileDescriptorSet bytes. A valid file alone does not establish a supported root.

```sh
cd tests/fixtures/language/layered
protoc -I. -I/usr/include --include_imports --descriptor_set_out=/tmp/packet.pb packet.proto
```

Here /usr/include provides google/protobuf/descriptor.proto. A release manifest must identify that dependency too. Reject conflicting include roots. Multiple library modules may share a package, with one Profile owner, one option vocabulary and one closed object-set namespace. Retain declaration order and presence at every layer, including zero-valued option arms. Reject source conflicts before protoc can merge them. Classify missing evidence at its first observable stage. Never consult a generated Python class for an absent wire rule.

## Existing inputs

The [library fixtures](../../../tests/fixtures/language/layered/) show layered reuse. The [pinned snapshots](../../../tests/fixtures/upstream/README.md) are separate historical contracts. Keep NAS 2.4.0 v8 and NEWNAS 2.2.0 v6 in different closures. No implicit import of legacy M/C/O, rule numbers, placement coordinates or registry defaults. See the [prior contract and examples](https://github.com/odango-chan/jiesheng-codec/blob/a7241b06b2739ab7da7ec9769ac1e8b14a1e2d72/docs/design/generic-codec/schema-contract.md).


## 22. Existing NAS Schema baseline and change minimization

### 22.1 Baseline

The first real source instance is copied into `tests/fixtures/upstream/NAS/`. Its exact source commit and schema identity are recorded in [tests/fixtures/upstream/README.md](../../../tests/fixtures/upstream/README.md).

| Item | Pinned value |
|---|---|
| Upstream commit | `73b5a7cba27c92217933cec87d414cf408812888` |
| Local snapshot path | tests/fixtures/upstream/NAS/schema/ |
| Schema version | 2.4.0 |
| Local custom options | tests/fixtures/upstream/NAS/nascodec/v1/nas_options.proto |
| Rule registry | v8 / 833 rules |
| Messages | 58 (37 5GMM + 1 security wrapper + 20 5GSM) |
| IE definitions | 177 structurally complete |
| Content rows / IE occurrences | 669 / 427 |
| DescriptorSet | Not included in the vendored source snapshot |
| Descriptor SHA-256 | Not applicable to the source-only snapshot |
| Structural verification | PASS 10017 / FAIL 0 / SKIP 73 / PARTIAL 0 |

This is a structurally comprehensive Schema, not a completed Codec runtime. The package records three INCOMPLETE rules and 258 external-context presence conditions marked SEMANTIC_ONLY. Full NAS binary Decode/Encode is not implemented there. Its rights status remains review-required. The [workbook](../../archive/nas-workbook/README.md) preserves historical structural evidence. The [validation register](../profiles/README.md#phase3-review) records the accepted mapping scope. See the local [NAS Schema snapshot](../../../tests/fixtures/upstream/NAS/README.md), [copied source files](../../../tests/fixtures/upstream/NAS/schema/), and [provenance register](../../../tests/fixtures/upstream/README.md).

### 22.2 Mapping before modification

The generic design must be tested against the existing Schema before changing that Schema. Create a source-to-CoreSyntax mapping for every wire-affecting custom option, message/field metadata item, and rule payload in the 833-rule registry. Include conditions, external-context dependencies, layout steps, length/count derivation, Placement, delegation, consistency, fixed/spare/shared bit regions, discriminators, and direction-specific rules.

Use [derivation §15.3](derivation-and-instantiation.md) for both independent axes. Defective and Generic gap can coexist.

Do not infer support from the existence of an option field or successful Load. A rule kind is supported only when its Load, Decode, Encode, rejection, resource, and composition semantics are defined.

### 22.3 Minimal-change policy

Schema First starts with wire semantics and checks the source against them. Propose source corrections for errors, ambiguity, competing definitions and missing executable boundaries. Record the defect and migration impact even when Load can work around it. Do not redesign it to fit the first CoreSyntax proposal or a preferred Rust representation. Do not create a parallel NAS schema, duplicate rule catalogue, or message-specific Codec description.

Change the pinned local Schema snapshot only when the mapping audit proves a missing normative requirement, an unrepresentable semantic distinction, ambiguity/contradiction that cannot be resolved by lossless normalization, or a verified Schema correctness/provenance defect.

Before proposing a change, document the protocol clause, exact affected descriptor/rule, current representation, whether normalization preserves the contract, narrowest sound correction, compatibility impact, and required evidence updates. Preserve compatibility only if the corrected semantics permit it. Keep source corrections and local snapshot refreshes as separate, explicitly authorized reviews. Do not silently edit the pinned example.

### 22.4 Schema is a conformance fixture, not the generic language

NAS is the first real-world conformance fixture. It helps discover missing generic semantics. It does not define the names or internal structure of the generic engine. The generic model must preserve valid NAS semantics without NAS-specific branches. The [PFCP assessment](../profiles/pfcp/pfcp-schema-mapping.md#exit-review) tests reuse independently within the scope of #8.

<a id="change-class"></a>
## 23. Schema Language contract boundary

The Schema Language is a versioned source-description contract. It consists of the accepted Protobuf Descriptor subset, typed Custom Options, Registry schemas and reference rules, Profile declarations, provenance metadata, and compatibility rules. It is not identical to any one protocol Schema instance and is not the CoreSyntax grammar.

The contract must specify:
- accepted Protobuf field types, cardinalities, explicit-presence forms, oneof and nesting rules;
- each Custom Option's stable identity, type, legal attachment points, required/optional status, default semantics, and version;
- Registry key uniqueness, payload typing, reference resolution, ordering, and version compatibility;
- Profile selection and the exact association among DescriptorSet, Options, Registry, and protocol baseline;
- unknown extension preservation and fail-closed classification;
- static validation and reproducible generated-artifact identity.

Classify changes correctly. A new message/field expressed by existing description capabilities changes a Schema Instance. A reusable Option or Registry semantic changes the Schema Language/Contract and requires versioning and review. A new CoreSyntax constructor changes the generic engine language and requires a separate generic-sufficiency argument. These are not interchangeable changes.

NAS and NEWNAS must be loaded as separate SourceContracts. The pinned NEWNAS snapshot is Schema 2.2.0 / Registry v6 for NewNAS 6G UL/DL Cooperation Protocol v0.5; the pinned NAS snapshot is Schema 2.4.0 / Registry v8 for 3GPP TS 24.501 V19.6.2. Their Options, common types, and Registries must never be mixed. See tests/fixtures/upstream/README.md for exact provenance and include roots.

## Selecting a joint RC1 input

Use one [NAS entry](../profiles/nas/nas-schema-mapping.md#joint-nas) and its transitive imports. The common vocabulary and the pinned library form one versioned family. The generator emits an all-files inventory for audit only. Reject it as a Load request because it has 58 PROFILE owners. One valid request has one root, one registry and no legacy option import. A retained NasIeFormat **value enum** preserves the public type of the unknown IE observation. Do not load the historic and candidate generated modules into one global descriptor pool. A new source path, extension family or generated import requires a distinct artifact identity even with identical PB field numbers.

<a id="authoring-revision"></a>
## Proposed Language V1 revision boundary

**PROPOSED · [#68](https://github.com/odango-chan/jiesheng-codec/pull/68).** The [structural authoring revision](../language/language-design.md#authoring-v1) is an alternative interpretation for review under a distinct, positively identified encoding edition. The [frozen revision](../README.md#status) and all current production inputs retain their original interpretation. RC1, extension identities, the single Load entry and the one-root requirement are unchanged.

For this experiment compare the two interpretations explicitly against the pinned artifact. An eventual deployable edition must be uniquely recognizable from its validated source closure before applying any default. No such production binding is assigned here. A missing COMPONENT, an absent registry, a path name, a caller flag or successful PB compilation cannot select the revision. Do not retry a rejected old input under the proposal. The registry-free authoring corpus remains an experiment and gains no admission exception.
