# Earlier derivation notes at 32435381

Historical evidence for the [derivation workflow](../../engineering/architecture/derivation-and-instantiation.md). These extracts preserve review-era wording, including the pending status, old candidate lists, diagnostic distinctions and published input counts. Use the [engineering register](../../engineering/README.md) for current decisions. The DescriptorSet digest below does not identify a tracked binary in the vendored source snapshot.

[Original lines 183–197](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/generic-codec/derivation-and-instantiation.md#L183-L197)

### 6.1 Compiler responsibilities

Load compilation must:

1. Read the DescriptorSet, typed options, Registry, and version information.
2. Preserve unknown option data and provenance, or reject when relevant information has been lost or cannot be classified.
3. Establish stable identities for messages, fields, IEs, rules, and repeated instances.
4. Check types, value domains, rule payloads, and reference targets.
5. Resolve rule dependencies, direction, Scope, and fact availability.
6. Lower source descriptions into normalized CoreSyntax.
7. Check static constraints for boundaries, ownership, branch exclusivity, repeat progress, and resources.
8. Preserve source locations, standard clauses, Schema versions, and rule IDs.
9. Produce CoreSyntax IR, then instantiate Profile/message entries into a ProfilePlan; any stage failure returns a typed, source-locatable Load error.

Load must not guess, discard unknown fields, silently apply defaults, or weaken conditions merely to succeed.

---

[Original lines 230–249](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/generic-codec/derivation-and-instantiation.md#L230-L249)

### 7.1 Candidate C1–C4, C6 and C10

The current candidates are listed below. This is a review starting point, not an accepted sufficiency result.

| Candidate | Constructor | Requirement area currently targeted |
|---|---|---|
| C1 | Primitive | Atomic bit/octet/value representation |
| C2 | Sequence | Ordered composition and state threading |
| C3 | BoundedRegion | Length, regions, and boundaries |
| C4 | Choice | Branch selection and optional results |
| C6 | Repeat | Lists, counts, and repetition |
| C10 | Delegate | External structural delegation |

See [the reduction criteria](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/semantic-contracts.md#minimal-core). C7 layout follows ordered composition. C8 becomes a typed call edge, C9 a C1 value type and C11 an entry C4. None survives as executable input.

See [the structural audit](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/semantic-contracts.md#basis) for C5, active regions and the limits on exit checks. Presence remains a value distinction.

Whether these constructs should be split, merged, parameterized, or extended must be decided from requirements and composition counterexamples.

For example, cross-field consistency may be a zero-consumption assertion at a Sequence scope boundary rather than a new wire-layout constructor. An optional IE collection is not solved merely by naming Repeat and Dispatch: ordering, reordering, duplicates, unknown items, original-order retention, and projection into structured fields must also be specified.

---

[Original lines 338–385](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/generic-codec/derivation-and-instantiation.md#L338-L385)

## 10. Current NAS analysis baseline

The pinned NAS Schema is recorded under `examples/NAS/`. Its source commit is `73b5a7cba27c92217933cec87d414cf408812888`, Schema 2.4.0, Registry v8 (833 rules), 58 messages, and 177 structurally complete IE definitions. DescriptorSet SHA-256:

`858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca`

The current grammar inventory also records:

| Layer | Inventory | Interpretation |
|---|---:|---|
| Contract roots | 6 kinds | NAS Schema custom-option entry types, not six CoreSyntax constructors |
| Messages | 58 | Protocol instances |
| IE definitions | 177 | Reusable IE definitions |
| Outer frames | 7 formats | Also grouped into five categories and nine legal combinations; outer wire structure |
| Rules | 9 kinds, 833 definitions | Rule kinds and rule instances |
| Layout | 9 declared step kinds | 905 recursive steps across 205 layouts; seven kinds observed |
| CoreSyntax | 6 candidates, C5/C7/C8/C9/C11 retired | Sufficiency remains open |

These counts span different layers and must not be added. They describe inventory scope. They do not show that every protocol clause has been reviewed or that all 833 rules are executable.

Preserve the known limitations:

- Rule readiness: EXECUTABLE 458, DELEGATED 114, SEMANTIC_ONLY 258, INCOMPLETE 3.
- Three INCOMPLETE rules still need their protocol boundary/structure issues resolved.
- The 258 SEMANTIC_ONLY external-context conditions are not resolved wire conditions.
- Schema structural validation PASS=10017, FAIL=0, SKIP=73, PARTIAL=0 is structural Schema evidence only.
- A complete NAS binary Decode/Encode Runtime has not been implemented.
- rights_status remains review-required.

[Grammar Coverage](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/generic-codec/grammar-coverage.md#support) owns the constructor matrix. Use [NAS Schema Mapping](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/validation/nas/nas-schema-mapping.md) for the pinned inventories and dispositions.

## 11. How to read the current NAS mapping

Existing mappings are **candidate lowering relations**, not sufficiency conclusions:

| NAS source structure | Current generic candidate | Must still be validated |
|---|---|---|
| V/fixed-width fields | Primitive, with Sequence supplying the Cursor when ordered | Bit order, value domain, Presence, exact consumption |
| TV/TLV/LV outer formats | Primitive + Sequence + BoundedRegion, composed per concrete format | Identifier/length ownership, units, prefix inclusion, tail policy |
| ONE_OF_VARIANT | Choice | Selector source, branch exclusivity, unknown-branch policy |
| CONDITIONAL / CONDITIONAL_BLOCK | C4 + Condition, possibly a scope-exit assertion | Fact source, direction, unknown dependency, cross-field consistency |
| REPEATED_ELEMENT | Repeat, possibly composed with message edge/C4 | Ordering, reordering, duplicates, count/termination, unknown retention |
| PLACEMENT evidence | C1–C4 and C6 | Activation conditions, bit ownership, shared octets, gaps, directional differences |
| Nested messages/IEs | message edge + Scope | Parent boundary, referenced instance identity, recursive termination |
| DELEGATED_STRUCTURE | C1 bytes or Delegate plus explicit boundary | Whether inner values are understood, error/resource contract, exact retention |
| Message/IE identification and aliases | C4 | Key uniqueness, alias normalization, independent receive/send mapping |

For example, TLV must not be permanently defined as a new generic constructor, nor should all TLVs be assumed to have identical semantics. For each concrete NAS format, verify identifier width, length width, measured region, IE content, boundaries, and directional behavior before choosing constructors and parameters.

---

[Original lines 466–494](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/generic-codec/derivation-and-instantiation.md#L466-L494)

## 15.1 Unified decision on design objects and Load stages

### Three distinct objects

The object definitions and invariants are owned by [semantic-contracts.md](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/semantic-contracts.md) §§2.4 and 3. This section uses the objects only to identify the derivation boundaries:

| Object | Role in this workflow | Normative owner |
|---|---|---|
| CoreSyntax Grammar | Language accepted by lowering | [Semantic Contracts §3](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/semantic-contracts.md) |
| CoreSyntax IR | Output of Schema-to-CoreSyntax lowering | [Semantic Contracts §2.4](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/semantic-contracts.md) |
| ProfilePlan | Final Load result after instantiation and static checks | [Semantic Contracts §2.4](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/semantic-contracts.md) |

Load is the only public loading operation. Its internal stages are Descriptor frontend, Source Contract validation, Schema-to-CoreSyntax-IR lowering, and IR-to-ProfilePlan instantiation. Public Load returns only Loaded(ProfilePlan) or a typed LoadError. IR may be exported for diagnostics, audit, and tests, but is not a second public API.

### ProfilePlan granularity

V1 loads one ProfilePlan for the selected Profile. The exact contents, shared-subplan rules, CallState isolation, DAG constraint, and recursive-Schema policy are normatively defined in [semantic-contracts.md](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/semantic-contracts.md) §2.4. The derivation workflow must bind every selected message entry and shared reference before Load succeeds.

### Internal Load-stage contract

| Stage | Input | Output | Example failure |
|---|---|---|---|
| Descriptor frontend | Raw DescriptorSet artifact | Descriptor Graph retaining unknown options and provenance | Unknown extension bytes are lost |
| [Source Contract validation](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/compilation-design.md#source-rejection) | Descriptor Graph, Options, Registry, Profile | Validated SourceContract | Unknown codec subfield, unclassified option, type, version, provenance or source reference mismatch |
| Lowering | Validated SourceContract | CoreSyntax IR | Cannot lower known semantics losslessly. Never discard them |
| Instantiation and static checks | IR, Profile, Dispatch/shared structures | ProfilePlan | Plan entry-key collision, unbound plan edge, boundary or ownership conflict |
| Load return | Result above | Loaded(ProfilePlan) or LoadError | Any stage failure returns no partially executable plan |

Therefore Schema-to-CoreSyntax directly produces IR, not ProfilePlan. IR-to-ProfilePlan is a later internal Load stage. The public lifecycle remains Load/Decode/Encode only.

---

[Original lines 520–524](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/generic-codec/derivation-and-instantiation.md#L520-L524)

## 15.4 Scope and versioning of the Schema Language

The Schema Language is a versioned description contract, not merely a collection of Protobuf files. It comprises at least a Protobuf Descriptor subset, typed Custom Options, Registry structure/reference rules, Profile declaration, provenance metadata, and compatibility rules. It must define allowed type/cardinality/oneof usage, Option types and defaults, Registry uniqueness and reference resolution, version compatibility, unknown-extension retention, static validation, and generated-artifact identity.

A new protocol message or field that does not change description capability is a Schema Instance change. A reusable Option/Registry semantic change is a Schema Language/Contract change and must be versioned and reviewed. A new CoreSyntax constructor is a generic engine-language change with a higher acceptance bar. Do not collapse these into “add a Schema field.” Detailed source-input contracts remain owned by [Schema Contract](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/generic-codec/schema-contract.md).
