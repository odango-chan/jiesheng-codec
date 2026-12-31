# Jiesheng Codec — Architecture

[English](architecture.md) · [简体中文](../../archive/zh-CN/reviews/44-c3403f21e6af73b58e01c4658f28d7b6fda24fda/design/generic-codec/architecture.zh-CN.md)

**Status:** design baseline, pending review  
**Date:** 2026-12-31<br>
**Scope:** protocol-neutral Rust Codec; NAS first, PFCP second

## 1. Objective

Jiesheng is a generic binary Codec engine driven by a protocol description. It loads a supported description, decodes wire bytes into structured values, and encodes structured values into protocol wire bytes.

The core must not know NAS/PFCP message names or protocol-specific field identities. It knows generic constructs and their parameters. Protocol adapters map standards and protocol metadata into those constructs.

The success criterion is that adding a message which uses only already-supported constructs requires a correct Schema/Descriptor instance and conformance evidence—not a new engine implementation or a fresh proof of the engine.

## 2. Design principles

1. Protocol-neutral core; no message-specific branches.
2. Standards and independently reviewed Schema contracts define correctness; neither Go nor Rust output does.
3. Encode and Decode have separate specifications and may be asymmetric.
4. Load checks static properties and compiles an immutable ProfilePlan; per-call state belongs to Decode/Encode.
5. Ambiguous boundaries, unsupported required constructs, and unresolved references fail closed.
6. Every field, nested container, repeated item, delegated payload, and message has an explicit region and consumption rule.
7. Prove generic constructs and composition once; validate protocol descriptors against those contracts.
8. Microbenchmarks are feasibility signals; only equivalent real protocol workloads support end-to-end comparisons.

## 3. Public lifecycle

### Load

Input: Protobuf DescriptorSet plus its versioned typed custom options/registry metadata.

Output: one immutable ProfilePlan for the uniquely identified, runtime-supported protocol/encoding-rule profile, or a typed Load error. The caller does not pass a separate Profile selector. If the source does not identify one compatible profile unambiguously, Load fails.

Load preserves field identity, type, presence, ordering, and wire-affecting metadata; resolves static references/scopes; compiles layouts and only wire-executable conditions, length/count rules, dispatch and ordered cursor schedules; preserves SEMANTIC_ONLY conditions as typed non-executable metadata; rejects contradictions, ambiguity, incompleteness, and unsupported required wire constructs; records profile and contract versions. A SEMANTIC_ONLY rule referenced by a wire-layout construct is invalid. Load must not silently drop unknown metadata that can affect wire semantics.

[NAS-R06](../language/semantic-contracts.md#support-domain) makes admission atomic for the declared scope. A restricted revision must expose its exclusions at Load. A call reaching one stops without output. The parent scope remains a separate claim.



### 3.1 Internal Load stages and output granularity

Load is the only public loading operation. Internally it performs loss-preserving Descriptor parsing → SourceContract validation → lossless Schema-to-CoreSyntax-IR lowering → IR-to-ProfilePlan instantiation and static checks. Public Load returns only Loaded(ProfilePlan) or a typed LoadError. CoreSyntax IR is an internal intermediate representation, not a separate public API.

A V1 ProfilePlan covers one [admitted scope](../language/semantic-contracts.md#support-domain) with a ROOT or a DISPATCH entry. Preserve the operation and reachable exclusions for each use. Share immutable bodies with explicit provenance. Each call owns an isolated CallState. See the [freeze review](../runtime/rust-runtime.md#freeze-review).

Apply the [six-form contract](../language/semantic-contracts.md#minimal-core) at the root as well. For a multi-entry Profile the root C4 uses DispatchTable as its index. Each branch names the MessageEntry and a typed call edge. Root selection and scoped selection follow the same rules. Bind any required direction from validated plan data or available evidence. Only C10 can cross an external codec boundary.

### Decode

Input: immutable ProfilePlan, bounded wire input, and resource budget. No caller-supplied protocol Context is accepted in V1.

Output: structured value plus contractually observable consumption/retention information, or typed error.

Decode reads only within the current parent boundary; distinguishes absent, zero, unknown, and malformed; executes only wire-executable receive-side conditions; preserves SEMANTIC_ONLY protocol-applicability metadata without evaluating it; preserves repeated ordering; rejects ambiguous framing and truncated required content; and uses residual length for optional presence only under a declared guard at an independently established boundary.

### Encode

Input: immutable plan, structured value, and resource budget. No caller-supplied protocol Context is accepted in V1.

Output: protocol wire bytes or typed error.

Encode writes authorized active fields and their required derivations, checking supplied assertions and wire-executable conditions. It does not infer procedure intent or evaluate SEMANTIC_ONLY applicability metadata. Such metadata remains available to a separately scoped protocol-conformance layer.

Encode independently enforces wire-level send-side admissibility; it does not claim higher-level protocol-applicability validation. It writes only authorized regions; calculates lengths/counts consistently; preserves required order/reserved bits/canonicalization; and never returns partial output as a successful message.

There is no separate public Parse or Validate operation. Static checks belong to Load; value/input-dependent checks belong to Decode or Encode.

## 4. Logical component model

| Component | Responsibility |
|---|---|
| Descriptor frontend | Read Protobuf descriptors and custom options without semantic loss |
| Contract normalizer | Convert source metadata into protocol-neutral CoreSyntax |
| Load checker | Well-formedness, support, references, ambiguity, static bounds |
| Plan compiler | Instantiate CoreSyntax IR into a ProfilePlan with MessageEntry values and precomputed dispatch and mask information |
| Wire primitives | Checked bit/byte access, offsets, lengths, bounded cursors |
| Layout interpreter | Sequence, fixed/variable fields, choice, repeated and nested regions |
| Rule engine | Conditions, presence, counts, length derivation, scoped references |
| Protocol profile | Standard-derived protocol metadata and explicit external contracts |
| Value bridge | Typed X and checked PB projections, with separate K and required R |
| Error/resource layer | Typed errors, progress, budget accounting, safe termination |

These are responsibility boundaries, not a requirement to create one Rust crate per component. A single crate is preferred initially unless dependency direction or build isolation requires a workspace.

<a id="output-boundary"></a>
### 4.1 One execution, multiple views · PROPOSED

A generated object can answer “which values survived?” A wire dump also needs to answer “where did this item occur?” Two occurrences can share the same value and compiled type. Preserve their separate identities through the [Runtime boundary](../runtime/rust-runtime.md#runtime-flow).

```mermaid
flowchart TD
  S["Descriptor + SourceContract"] --> L["Load"]
  L --> P["ProfilePlan"]
  P --> E["Encode"]
  P --> D["Decode"]
  B["Bounded input"] --> D
  D --> R["Committed X, K, R"]
  D -.-> T["Optional capture"]
  R --> A["Value adapter"]
  A --> G["Python PB"]
  G --> M["Editable input + assertions"]
  M --> E
  E --> W["Wire bytes"]
  R --> V["Read-only projection"]
  T -.-> V
  V --> J["JSON / Tree / Dump"]
```

Arrows show successful data dependencies. The dotted path is optional. The [Value Model](../runtime/rust-runtime.md#value-model) separates effective content X, endpoint K and required observations R. Preserve K and R alongside the PB projection when promised. A caller can also construct a fresh send directly. The [formatter](../runtime/rust-runtime.md#formatted-output) is downstream of Decode. It has no authority to select a branch, retry a failed parse, change a result or supply Encode input. No extra public lifecycle operation or protocol Context is introduced.

The [public API proposal](../runtime/rust-runtime.md#public-api) returns one immutable snapshot. Export a fresh generated object for editing or format a view of the original. A new generated message can enter Encode directly. The typed result, optional evidence and exported object have distinct lifetimes.

The [format review](../runtime/rust-runtime.md#format-contract) separates value order from physical occurrence order. The five views share a disclosure decision. [NAS, PFCP and NGAP examples](../runtime/rust-runtime.md#format-examples) exercise the output contract without extending the admitted protocol scope.

The [hierarchical dump](../runtime/rust-runtime.md#dump-layout) takes physical order from committed evidence and local labels from the visible ancestor chain. Never infer the parent from indentation when decoding. Detail JSON keeps the full path.

The [dump role](../runtime/rust-runtime.md#format-decision) is independent of disclosure. The [Python binding](../repository/repository-architecture.md#python-rust-binding) preserves status and lifetime. SKILL Python resolves the Schema publisher’s generated types through its workspace.

**Scheduling · 2026-12-31.** Under #9 and #43 the Runtime architecture, Value Model and presentation design may proceed during #7. #8 keeps its own prerequisites. Close #9 only after Phases 1–4 and reconciliation with both protocol reviews. The whole-design gate in §12 remains in force.

## 5. Source description and execution plan

Let S be the source DescriptorSet plus custom contract metadata, I the CoreSyntax IR, and D the final ProfilePlan. Load first produces I and then instantiates D. The compiler must provide traceability:
- every wire-relevant source field maps to a stable field identity;
- every wire-affecting option is represented in D or causes Load failure;
- source ordering, presence, oneof membership, and nested ownership are preserved;
- every plan node carries source provenance;
- unsupported rules are never silently weakened.

Do not introduce a second free-form DSL by default. First determine whether Protobuf descriptors plus typed custom options can express each required construct unambiguously. Add syntax only after documenting a real semantic gap and alternatives.

## 6. State and execution boundaries

The engine is stateless across calls. A call may hold cursor and parent end, current message/field instance, repeated index, decoded values available to conditions, lexical scope, bounded write set/output, and resource counters.

No previous-call protocol history is implicit. If a protocol decision depends on session history, the caller supplies the required fact or handles it outside the Codec.

A child layout cannot cross its parent boundary. Returning from a child restores parent scope and cursor contract. Repeated execution requires a strict progress measure such as remaining count or bounded bytes.

## 7. Protocol adapters

**NAS first.** NAS exercises bit-level headers, shared octets, IE framing, conditional presence, oneof/discriminator, length/count derivation, nested/repeated structures, ordered suffixes, security wrappers, and directional rules. Its adapter maps applicable 3GPP semantics and versioned NAS options into generic constructs; it does not add a NAS parser to the core.

**PFCP second.** PFCP independently maps its message framing, IE types/lengths, grouped/repeated IEs, conditional rules, and protocol-specific semantics. It reuses a generic theorem only where construct semantics and assumptions are identical. NAS field constraints and descriptor facts do not transfer.

## 8. Go reference boundary

The historical Go baseline may be consulted for edge cases, regression vectors, differential tests, and equivalent performance workloads. It is optional reference evidence. It is not normative truth or a prerequisite for understanding the local design and Schema snapshots.

It is not used to define EncSpec/DecSpec, decide protocol meaning against standards, justify Go-specific abstractions, or turn matching outputs into proof.

Disagreements are triaged against standards, independently reviewed Schema metadata, and explicit golden expectations. The result may require changing Rust, Go, or Schema.

## 9. Support evidence

For each construct, report separately: protocol clause; source expressibility; Load behavior; Decode; Encode; independent semantics; Lean theorem; Rust refinement; positive/negative/boundary/differential tests. A code branch or enum variant alone does not mean supported. Unsupported forms are listed and rejected.

## 10. Current status

The repository contains the first measurement POC. Production Rust architecture, complete source contract, formal semantics, and protocol adapters are design work, not implemented features. The initial benchmark is not evidence of end-to-end NAS performance.

## 11. Design-to-implementation synchronization

The architecture and Rust implementation are a single traceable contract, not independent descriptions. A semantic change must update the relevant design section and formal obligation before or in the same PR as the Rust implementation. Each requirement/constructor must map to its source Schema option, CoreSyntax semantics, Rust module/function, and tests in one traceability ledger. A Lean obligation may be linked as optional future assurance.

If the implementation and design disagree, do not assume the implementation is correct. Resolve the conflict against the protocol standard and accepted source contract, update the formal model independently, then align Rust and tests. Code-only changes are acceptable only for demonstrated behavior-preserving refactors. Every PR must state the affected requirement IDs, document sections, exact Rust paths, proof/test evidence, and compatibility decision. See [Generic Codec Design Agent instructions](AGENTS.md) §12.


### 11.1 Joint design and separate acceptance

For each [feature](../language/language-implementation-proof.md), review author intent, mathematical relations, Rust state and proof obligations together. A conflict in any view reopens the affected rows, including their callers. Resolve it in the owning contract. Keep previous evidence tied to its original revision.

For this proposal, #6 covers composition, #7 source fidelity, #8 independent reuse and #9 runtime refinement. Their earlier serial schedules describe historical planning. They can inform each other during design. #10 still requires the combined evidence and an independent reviewer. A reviewable proposal may contain disputed alternatives with falsifiable examples. Acceptance requires a disposition for every blocking finding.

The [Python object](../repository/repository-architecture.md) owns the loaded plan handle. For one bounded message the caller supplies bytes to `codec.decode(binary)` or a typed value to `codec.encode(value)`. The [Rust design](../runtime/rust-runtime.md) makes the handle and limits explicit. The [compiler](../language/compilation-design.md) derives the profile from the versioned source. No external procedure state participates in either operation.

## 12. Overall design gate

The complete generic design must be finished and accepted before Rust implementation begins. This gate applies to the whole design, not to individual constructors or vertical slices.

The design must cover the complete constructor inventory, all constructor interactions, source Schema mapping, independent Load/Encode/Decode/Reject/Resource semantics, Rust-facing contracts, NAS conformance scope, and PFCP reuse analysis. Cross-document consistency and an independent overall review are mandatory. Lean theorem development is optional future assurance. It is not a prerequisite for design acceptance.

A locally complete Primitive, Sequence, or other constructor does not authorize implementation. The Owner must explicitly accept the complete design and authorize the transition.


## 13. Overall design objective and success criteria

Jiesheng Codec is one protocol-neutral, Schema-driven binary Codec engine implemented in Rust. It consumes Protobuf DescriptorSets and typed protocol-specific custom options. Load validates the source description and compiles an immutable execution plan. Decode converts bounded protocol wire input into structured values. Encode converts admissible structured values into protocol wire output.

The engine uses a finite set of generic, composable wire-semantic constructs. Protocol-specific meaning belongs in standards-derived metadata and adapters. The generic core must not contain message-name or field-identity branches for NAS or PFCP.

The primary reuse criterion is: a new message that uses already-supported generic constructs is enabled by adding or updating its Schema/Descriptor metadata and conformance evidence. It does not require a message-specific engine implementation or a new proof of the generic engine. A new generic construct is justified only when a standards-derived wire behavior cannot be represented clearly and safely by composition of existing constructs.

Correctness is established in layers: (1) Source Schema faithfully records protocol requirements; (2) Load preserves all wire-relevant source semantics in the normalized ProfilePlan or rejects unsupported/ambiguous metadata; (3) independent constructor and composition contracts define Encode and Decode behavior; (4) Rust execution refines those contracts; (5) NAS and PFCP adapters conform to their standards. Encode and Decode are specified independently. Go differential results are supplementary evidence, not the correctness definition.

The design is ready for implementation only when the full constructor inventory, typed contracts, required compositions, Schema-to-CoreSyntax mapping, Rust API/resource/error/ownership contracts, NAS mapping, PFCP reuse analysis, examples/counterexamples, reviewed English engineering records and bilingual LaTeX sources for accepted editions, and independent overall review are complete. The Owner must accept the complete design and explicitly authorize implementation.

## 14. Existing NAS Schema baseline and minimal-change policy

NAS is not a hypothetical future Schema exercise. The full 5GS NAS Protobuf Schema is copied into this repository under `tests/fixtures/upstream/NAS/`. It is Schema 2.4.0 with custom options and Registry v8 containing 833 rules. The exact source commit, source paths, and copied files are recorded in [tests/fixtures/upstream/README.md](../../../tests/fixtures/upstream/README.md). The local snapshot is the design input; no external repository is required to read it.

The package describes 58 messages (37 5GMM, one security-protected wrapper, 20 5GSM), 177 structurally complete IE definitions, 669 message-content rows, and 427 IE occurrences. Its full-schema structural verification reports PASS=10017, FAIL=0, SKIP=73, PARTIAL=0 against pinned TS 24.501 V19.6.2 material. These are Schema validation results, not Codec runtime correctness results.

The Schema is structurally comprehensive but not a fully executable NAS Codec. The pinned Registry v8 records three INCOMPLETE rules and 258 CONDITIONAL rules marked SEMANTIC_ONLY. A direct audit confirms that all 258 are higher-level protocol-applicability metadata: 172 have encode scope and 86 have both scope; none is decode-only. All 258 contain external context flags, but none is referenced by any of the 64 wire CONDITIONAL_BLOCK layout steps. All 64 layout references target EXECUTABLE rules, and the 122 EXECUTABLE conditions contain no context flags. Therefore these 258 rules are not prerequisites for stateless wire Decode/Encode. The base Codec must preserve them as typed metadata without evaluating them. A separate protocol-conformance layer may evaluate them against its own state model. This audit does not prove the normative correctness of every condition or runtime implementation correctness. NAS binary Decode/Encode runtime is not implemented there. Its rights status remains review-required. The three incomplete rules affect conditional nested paths, not entire messages by default; see [the exact impact audit](../profiles/nas/incomplete-rule-impact-audit.md). Preserve these limitations in the design and conformance matrix.

Use the existing NAS Schema as the first real protocol instance. Do not redesign NAS from scratch. Do not create a parallel NAS schema, duplicate metadata catalogue, or message-specific Codec model. First map the existing .proto sources, custom-options contract, embedded rule registry, DescriptorSet identity, and readiness evidence into generic CoreSyntax. Classify every option/rule as directly represented, losslessly normalized, requiring a generic construct, delegated with known boundary, unsupported/incomplete, or a Schema defect.

Schema First starts with wire semantics and checks the source against them. Propose source corrections for errors, ambiguity, competing definitions and missing executable boundaries. Record the defect and migration impact even when Load can work around it. Do not change Schema to fit a preferred Rust type or incomplete CoreSyntax proposal. Any proposed change must identify the protocol clause, exact affected metadata, whether normalization preserves the contract, narrowest sound correction, compatibility impact, and evidence updates. Keep the pinned local Schema snapshot unchanged. Any source correction or snapshot refresh requires a separate, explicit review and a provenance update.

The NAS Schema is a conformance fixture, not the definition of the generic language. PFCP must be inventoried independently. Reuse generic constructs only where semantic assumptions match.

Reference: [local pinned NAS Schema](../../../tests/fixtures/upstream/NAS/README.md) and [snapshot provenance](../../../tests/fixtures/upstream/README.md).
