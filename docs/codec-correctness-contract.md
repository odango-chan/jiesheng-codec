# Jiesheng Codec Correctness Contract (Draft)

Status: design draft for the Rust/Go POC. This is a proposed contract, not a claim that the current Rust demo implements or proves the full Codec.

## 1. Purpose and boundary

Jiesheng is a generic, Schema-driven protocol Codec. Protobuf DescriptorSet supplies message and field structure. Structured metadata supplies protocol wire semantics. NAS is the first validation target; PFCP is a later portability target.

The engine must not contain per-message or per-protocol parser branches. Adding a message should normally add or revise schema metadata, not engine code.

The existing Go NAS Codec is a useful executable reference and regression baseline. It is not the definition of protocol truth: protocol specifications, the frozen metadata contract, independently calculated vectors, and field-level expectations are the normative evidence.

## 2. Abstract model

Let:

- D be the Protobuf FileDescriptorSet bytes.
- R be the embedded structured rule/metadata set.
- O be load options, including any digest or version pins.
- S = Load(D, R, O) be a validated, immutable prepared schema, if loading succeeds.
- C be explicit operation context (for example direction or caller-supplied condition values).
- B be a finite byte sequence.
- M be a Protobuf message value.

The public conceptual operations are:

- Load(D, R, O) -> Result<S, LoadError>
- Decode(S, B, C) -> Result<(M, n), DecodeError>, where n is the number of bytes consumed by the requested framing boundary.
- Encode(S, M, C) -> Result<B, EncodeError>

A top-level complete-message API may require n = |B|. A nested value decoder may receive a bounded slice and must consume exactly the boundary established by its parent layout/framing rule. The API must not silently ignore trailing bytes.

S contains prepared descriptor references, validated rule references, and immutable execution plans. Per-operation cursors, temporary messages, contexts, captured lengths, and output buffers are not stored in shared S.

## 3. Required correctness properties

### C1 — Load validity and determinism

If Load(D, R, O) succeeds:

- every referenced message, field, extension and rule exists and has the declared kind;
- unsupported or incomplete rule forms are rejected before an operation relies on them;
- layout coordinates, widths, lengths, references and rule graphs satisfy the frozen static contract;
- the prepared schema is immutable after publication.

For fixed (D, R, O) and engine version, loading must produce equivalent prepared semantics. A digest pin, when supplied, must be checked against the exact input bytes.

### C2 — Decode soundness

If Decode(S, B, C) succeeds with (M, n), there must exist a derivation under the wire grammar defined by S and C such that:

- each decoded field value is the interpretation of the exact wire bits/octets assigned to that field;
- each consumed range is within the supplied boundary;
- ranges do not overlap unless the schema explicitly defines mutually exclusive alternatives or shared-octet composition;
- every variable-length or repeated structure is bounded by its declared count, length, terminator, or parent boundary;
- the returned n is the exact end of the parsed value/message, not merely the last field the implementation happened to inspect.

Successful Decode must not depend on guessed defaults for missing external context.

### C3 — Encode soundness

If Encode(S, M, C) succeeds with bytes B, there must exist a derivation under the same schema grammar such that:

- each emitted field represents the corresponding value in M;
- all field widths, ranges, lengths, counts, placement positions, presence rules and ordering constraints are satisfied;
- no undeclared bytes are inserted, omitted, truncated, or padded;
- output construction stays within checked bounds.

### C4 — Semantic round trip

For every message value M in the encodable domain:

Decode(S, Encode(S, M, C), C) = Normalize_S(M)

Normalize_S must be defined explicitly for default-valued fields, absent optional fields, repeated-field ordering, oneof selection and any schema-defined canonicalization. The contract does not assume that raw Protobuf object identity is the correct equivalence relation.

### C5 — Canonical wire round trip

For every accepted wire input B:

Encode(S, Decode(S, B, C).message, C) = Canonicalize_S(B)

Exact byte equality is required only when B is already canonical under the schema's ordering and representation rules. A non-canonical but valid input may normalize to canonical output. Tests must distinguish semantic equality from byte equality.

### C6 — Completeness over the supported fragment

For the explicitly declared supported rule/layout fragment, every input satisfying the schema grammar and all protocol constraints must be accepted by Decode, and every in-domain message must be encodable.

This is a bounded claim about the implemented rule fragment. It is not a claim that all NAS or all future protocol constructs are supported. Unsupported constructs must fail closed and be reported as unsupported, not silently approximated.

### C7 — Error safety

For arbitrary byte inputs and malformed descriptors:

- no panic, out-of-bounds access, integer overflow, unbounded allocation, or infinite recursion is permitted;
- truncated, overlong, ambiguous, duplicate, invalid-length, invalid-count and unsupported cases return classified errors;
- errors retain the relevant field/rule and wire offset where available.

### C8 — Concurrency and lifecycle

A successfully loaded schema may be shared by concurrent operations. For independent inputs and contexts, concurrent Decode/Encode results must be observationally equivalent to serial execution.

The schema and prepared plans are shared read-only. Message values, byte buffers, cursors, evaluation scopes and temporary state are operation-local. Reloading a new schema generation creates a new prepared object; it does not mutate an object already in use.

## 4. Proof decomposition

The proof/evidence chain is split into reusable engine obligations, not one proof per NAS message.

| Layer | Contract to establish | Main evidence |
|---|---|---|
| Descriptor and rule loading | C1, C7 | malformed descriptor tests, rule-reference checks, deterministic load |
| Bit primitives | C2, C3, C7 | bounded bit-vector model, exhaustive small widths, boundary/property tests |
| Fixed and variable layout | C2–C7 | independent layout model, generated vectors, exact consumed-boundary checks |
| Length/count/framing | C2, C3, C6, C7 | equations for each supported measure, min/max and overflow vectors |
| Placement/segments | C2, C3, C5, C7 | segment partition model, non-zero base offsets, overlap/gap and tail tests |
| Conditions/presence/scopes | C2–C6 | expression semantics, scope-resolution tests, context-missing and branch coverage |
| Composition | C2–C8 | nested and end-to-end vectors, differential tests, concurrency and fuzzing |

The proof target is the generic interpreter and the contracts of its rule operators. A newly added message should require schema validation and representative conformance vectors, not a new mathematical proof of the interpreter.

## 5. Evidence strategy

Use several independent forms of evidence:

1. Protocol-derived examples: record the specification clause, expected field names/values, bit coordinates, lengths and expected consumed boundary. Do not rely only on Decode followed by Encode.
2. Independent reference vectors: hand-calculated or separately generated vectors with field-level expected values.
3. Property-based tests: generate values and bounded layouts for the supported fragment; check C2–C5 and invariants.
4. Negative and mutation tests: truncate, extend, alter length/count, overlap fields, change discriminators and remove required context.
5. Differential tests: compare Go and Rust on the same inputs. Treat disagreement as a defect to investigate, not automatic proof that one implementation is correct.
6. Fuzzing and bounded exhaustive checks: target malformed inputs, offsets, widths, lengths, nesting and state isolation.
7. Formal model: prove primitive bit/length/segment properties in a small independent model first. Only then connect the model to implementation-level tests or refinement obligations.

## 6. Implementation sequence

1. Freeze this semantic contract and explicitly list the supported rule subset.
2. Verify the bit-coordinate and integer primitives against an independent mathematical model.
3. Implement one generic fixed-layout interpreter slice in Rust and Go with identical descriptors and field-level golden vectors.
4. Add variable-length and length/count boundaries.
5. Add Placement segments, including non-zero base offsets and shared-octet cases.
6. Add conditional presence, evaluation scopes and explicit context.
7. Compose the supported operators into representative real NAS Decode/Encode.
8. Repeat representative conformance tests on PFCP to test protocol independence.

At each step, correctness gates precede performance claims. Performance is measured separately for cold Load and warm Decode/Encode against the same prepared schema.

## 7. Explicit non-goals

- Proving every NAS message separately.
- Treating Decode(Encode(x)) as sufficient evidence of correctness.
- Treating byte-for-byte round trip as universally required for non-canonical input.
- Using Go output as the normative protocol specification.
- Claiming completeness for rule kinds that have not been implemented and validated.
- Requiring DescriptorSet reload on each message.
