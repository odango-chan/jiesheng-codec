# Manual theorem-family reconciliation — 2026-12-28

**Status:** author-side source review; independent review still required.  
**NAS source baseline:** `odango-chan/nas-codec@e87ce8adf53550152b2f3858e69aecd599a373fd`.  
**Signature inventory:** 375 declarations / 88 theorem-bearing modules.  
**Premise worklist:** [THEOREM-ASSUMPTION-MATRIX.md](THEOREM-ASSUMPTION-MATRIX.md).  
**Purpose:** qualify what the existing theorem families actually establish, beyond module-name classification.

## 1. Disposition summary

The existing Lean chain contains useful and nontrivial mathematical assets, but it does not yet contain a closed generic Codec semantics. Its strongest reusable evidence is in bounded bit/field arithmetic, local length and boundary relations, lexical scope resolution, registry uniqueness, and small round-trip models. The key missing bridge remains the chain:

`Normative SourceContract → Load → NormalizedPlan → independent EncSpec/DecSpec → Rust execution`.

No legacy theorem family currently proves that complete chain.

## 2. Family-by-family reconciliation

| Family / source modules | Actual model domain and representative theorem content | Direct assumptions / domain restrictions | Reusable contribution | What it does not prove | F/T relevance |
|---|---|---|---|---|---|
| Bit/byte and Placement: `PlacementProof`, `SharedBufferProof`, `GoBitLoopProof`, `GoByteIndexProof`, `GoByteLoopProof`, `GoByteMaskProof`, `GoByteUpdateProof`, `GoUInt8BridgeProof` | Arithmetic over `Nat`, `List Bool`, `List (BitVec 8)`, `UInt8` views and Lean `ByteArray`; MSB-first bit-loop behavior, selected-bit update, preservation of disjoint bits, fixed-field extraction/insertion, placement ownership and shifts. | Theorems frequently require fit/bounds premises such as `index < bits.length`, width/range constraints, field non-overlap, or valid placement geometry. Some modules explicitly model Go-like helpers, not Go source. | Reuse the mathematical kernel for T2 primitives and fixed-layout parts of T3 after moving to bounded Octet/Wire and typed coordinate frames. | No complete Go source refinement; no Rust refinement; no general plan interpreter; no guarantee that every production caller supplies valid bounds. | F01 primary; T2 primary, T3 supporting. |
| Length/count/boundary: `LengthBoundaryProof`, `LengthMeasureProof`, `LengthWidthProof`, `LengthCountProof`, `LengthExactProof`, `LengthRead*Proof`, `CheckedUInt64*Proof`, `SliceWithinIffProof`, `FieldListPackingProof`, `ByteFieldList*Proof` | Arithmetic and Option-valued models for one/two-octet lengths, boundary formulas, count/remainder, exact divisibility, slices and field-list pack/unpack. | Some Go-oriented length lemmas require all input values in the list to satisfy `octet < 256`; callers constrain length width to 1 or 2; other lemmas require exact fit, positive widths or sufficient input. These are local premises, not global Wire invariants. | Reusable arithmetic and local success/failure characterizations for bounded-region and length constructors. | No complete dynamic Descriptor rule walk, no general cursor semantics for all constructors, no full count-driven repeated/nested decoder, no source-level caller precondition proof. | F02 primary; T4 primary, T3/T5/T6 supporting according to direction. |
| Conditions/branch/readiness: `ConditionPresenceProof`, `BranchSelectionProof`, `Readiness*Proof` | Three-valued condition evaluation, short-circuit/unknown behavior, necessary/sufficient/biconditional presence rules, first-true branch selection, and list-level readiness aggregation. | Results depend on explicit `some true`, `some false`, or `none` outcomes and on branch/rule-list ordering. A selected branch theorem is about the abstract AST/evaluator, not the complete Codec runtime. | Reuse truth-table and presence logic for T4; inform fail-closed selection behavior for T1. | No complete SourceContract-to-condition normalization, no proof that all required runtime facts are available before evaluation, no full-message Encode/Decode evaluator equivalence. | F04 primary; T4 primary, T1 supporting. |
| Scope/instance resolution: `ScopeResolutionProof`, `InstanceScopeProof`, `InstanceTree*Proof`, `InstanceResolution*Proof`, `CiotOccurrenceSnapshotProof` | Abstract lists of name/value bindings, nearest lexical scope, same-scope ambiguity, outer-scope fallback/shadowing, and abstract instance-tree paths/resolution. | Theorems depend on explicit tree/path/list membership and resolution premises. The binding model uses abstract Nat identities and values. | Reuse lexical resolution mathematics and nearest-scope ambiguity policy. | No actual Protobuf descriptor graph construction, no proof of source reference identity preservation, no complete repeated-instance runtime evaluator. CIoT occurrence snapshot is a fixture/model assertion. | F05 primary; T4 primary, T3 supporting. |
| Registry/dispatch: `RegistryValidationProof`, `RegistryCheckerProof`, `RegistryConstructionProof`, `RegistryDispatchProof`, `RegistryBuildDispatchProof`, `MessageDispatchProof`, `HeaderSelectorProof`, `DispatchOffsetProof`, `DispatchFoundIffProof` | Abstract dispatch entries, selectors/offsets, registry well-formedness, uniqueness and wire/registry consistency. | Usually requires registry checker success, unique selector/group constraints, or a selector offset that exists. | Reuse static uniqueness and selector consistency checks for Load/support design. | No actual DescriptorSet parser/option preservation; no general SourceContract-to-Plan theorem; no proof that the production loader's plan is exactly this registry. | F06 primary; T1 primary, T0 only as a supporting mathematical pattern—not Load evidence. |
| Generic core and variants: `GenericCoreSemanticsProof`, `GenericVariantSemanticsProof` | A deliberately small sequential language: fixed-width list values and one/two-octet length-prefixed byte fields; tagged variants with a first-octet tag and selected body. Local encode/decode and composition/round-trip theorems. | Wire and field values are `List Nat`. The length prefix constrains list length, but the generic wire type itself does not enforce every element < 256. Variant well-formedness requires tags < 256, body well-formedness and no duplicate tags. | A useful prototype for independent small-language Encode/Decode semantics and sequential composition. | Not the final CoreSyntax; not full octet semantics; no general choice/presence/condition/nesting/repetition/Placement; no generic Load; no Rust refinement. Also `GenericCoreSemanticsProof` imports the CIoT-specific module, so the module boundary is not neutral. | F02/F07 primary; T5/T6/T7 local model evidence only. |
| CIoT selected instance: `CiotContainerSemanticsProof`, `CiotContainerCharacterizationProof`, `CiotContainerValidityProof`, `CiotFirstOctetProof`, `CiotDescriptorInstantiationProof`, `CiotDescriptorRulesProof`, `CiotInstanceSummaryProof`, `CiotOccurrenceSnapshotProof` | A selected CIoT small-data-container value model, manually defined encoder/decoder, range/length/first-octet lemmas and literal descriptor/layout snapshots. | `CiotMessage` payloads are `List Nat`; `LegalCiot` explicitly separates payload octet-range validity; the decoder's public input is also `List Nat`. Snapshot theorems prove literal Lean records and projections. | A valuable selected protocol-instance witness for header arithmetic, payload-length constraints and expected field coordinates. | Not a generic theorem; not a bounded-byte Decode soundness proof; not proof that actual DescriptorSet bytes pass through production Load into the snapshot; not all NAS message semantics. | F07 plus F06/F05 supporting; T5/T6/T7 selected-instance evidence, T0 snapshot-only (not preservation). |
| Message/optional/field round trips: `MessageRoundTripProof`, `MessageReverseRoundTripProof`, `MessageRejectionProof`, `OptionalFieldProof`, `TwoFieldRoundTripProof`, `OctetFieldListProof`, `ByteFieldListProof` | Small fixed message/header, optional value, two-field, octet-list and byte-field-list functions; selected successful and rejected cases; local reverse/canonical round trips. | Each theorem has its own message shape, lengths, option state, exact/trailing-byte behavior and value domain. A theorem's conclusion must be read literally; a local round trip is not automatically a generic codec law. | Reusable examples for local Encode/Decode, optional presence, rejection and round-trip composition. | No all-NAS message proof; no general variable/nested/repeated/conditional plan semantics; no whole-plan soundness/completeness. | F07 primary; T5/T6/T7 local evidence. |
| Error/fuel/resource: `ErrorBoundaryProof`, `ErrorPropagationProof`, `FuelTraversal*Proof` | Checked arithmetic/slice bounds, Option/error algebra, traversal over finite lists with explicit fuel, and success/failure/length correspondence. | Fuel traversal proves a finite-list helper where each input item costs one unit; it does not measure bytes, allocations, nesting depth, output, or actual Rust runtime work. | Reuse algebraic error propagation and bounded traversal patterns. | No whole-runtime resource model, no constructor-specific multi-dimensional cost semantics, no Rust panic/overflow/allocator refinement, no global termination theorem for the Codec. | F08 primary; T1/T5/T6 supporting; T8 only abstract model inspiration, not refinement evidence. |
| Contract skeleton: `CodecModel.lean` | v0.43 declares types for profile, context, syntax, budgets and obligations. It labels itself a contract/type skeleton. | Many semantic predicates are placeholders; cost vectors are zero; `ModelEncode` and `ModelDecode` reject with unsupported profile. | Useful as a checklist of missing domains and obligation names. | No semantic theorem, no non-vacuous Encode/Decode completeness, no Load preservation, no runtime refinement. | No legacy F-unit equivalent; T0–T8 model vocabulary only, not proof evidence. |

## 3. Important correction to theorem-count interpretation

The 375 declarations must not be counted as 375 Codec correctness theorems. They include:
- arithmetic helper lemmas;
- iff characterizations of local Option/Bool functions;
- abstract data-structure resolution properties;
- selected model round trips;
- selected CIoT fixture assertions;
- bounded traversal facts;
- placeholder contract-model declarations.

The evidence unit is the exact theorem proposition plus its definitions, imports, premises, axiom dependencies and model domain—not the theorem name or module count.

## 4. Crosswalk decision

The canonical F01–F08 ↔ T0–T8 table remains in [TRACEABILITY.md §6](../traceability/TRACEABILITY.md). This file adds the semantic boundary behind that mapping. In particular:

- **T0:** no current theorem establishes DescriptorSet → SourceContract → actual Load output preservation.
- **T1:** registry/selector and local rejection facts are reusable, but the unified support/WF/fail-closed Load contract is absent.
- **T2:** strong abstract bit/byte mathematical assets exist; no Rust refinement.
- **T3:** fixed Placement/composition assets exist; dynamic constructor composition is incomplete.
- **T4:** local condition/length/scope semantics exist; no complete unified evaluator.
- **T5/T6:** local Decode/Encode results exist; whole-plan soundness/completeness are absent.
- **T7:** local round trips exist; no generic compatibility/canonicalization theorem over the full plan.
- **T8:** no Rust source refinement, runtime safety, error mapping or resource theorem.

## 5. Next manual review sequence

1. Review every theorem in the matrix with its source definitions and direct/transitive imports; correct any misclassified premise.
2. Resolve the 18 missing explicit axiom audit entries and replace the hand-maintained allowlist with generated theorem enumeration.
3. Define the protocol-neutral bounded Octet/Wire domain and coordinate frames before reusing old `List Nat` results.
4. Isolate GenericCore from CIoT imports and state its exact supported subset.
5. Define generic Load/Plan and independent EncSpec/DecSpec/RejectSpec/ResourceSpec contracts.
6. Select the Rust source-refinement verifier and trusted computing base before T8 implementation.

**Disposition:** no T0–T8 obligation is closed; no F01–F08 unit is closed; design remains CHANGES REQUIRED.
