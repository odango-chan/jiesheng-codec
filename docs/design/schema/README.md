# Schema Design

**Status:** In progress · proposed · not frozen.

This directory organizes the author-facing Schema Language and the protocol-profile instances that use it. Generic meaning has one normative owner; protocol-specific facts are instantiated separately.

## Reading order

1. [Language Design](language-design.md): authoring vocabulary, Protobuf representation and type layering.
2. [Type System](type-system.md): eight core abstract/value types and their candidate contracts.
3. [Encoding Rules](encoding-rules.md): Choice, Selector, collection, count, length, boundary, condition and constraint composition.
4. [Semantic Contracts](semantic-contracts.md): normative mathematical meaning of typed domains, CoreSyntax, Plan execution, Encode/Decode, rejection and resources.
5. [Compilation Design](compilation-design.md): parsing, static checks, Descriptor construction, Load and error ownership.
6. [NAS Profile](nas-profile.md): protocol-specific instantiation of the generic language and semantics.
7. [Language–Rust–formal crosswalk](language-implementation-proof.md): source-to-Rust mapping and derived assurance obligations.

## Ownership

- Language, types, encoding and compilation documents describe generic source/runtime contracts. They may link to concise protocol examples but must not make NAS-specific rules part of the generic engine.
- Semantic Contracts is the only normative owner of generic mathematical semantics. Other documents reference and instantiate it; they do not redefine it.
- NAS Profile owns NAS-specific framing, headers, M/C/O, selectors, values, source-clause mappings and NAS-specific open issues.
- `docs/validation/nas/` owns the detailed machine-readable field/rule audit and validation evidence.
- `docs/verification/formal/` owns proof methodology and the canonical theorem/traceability ledgers.

## Design state

All documents remain proposals. A document move or a passing Descriptor fixture is not a design freeze, runtime implementation result, proof result or authorization to start production Rust implementation. Overall design acceptance and explicit Owner authorization remain required.
