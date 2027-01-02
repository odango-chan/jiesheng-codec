# Runtime design and validation

[Rust runtime](rust-runtime.md) · [language and assurance](../language/language-implementation-proof.md) · [design alternatives](../decisions/runtime-studies.md) · [integrated proposal #44](https://github.com/odango-chan/jiesheng-codec/pull/44)

[Constructor responsibilities and acceptance cases](rust-runtime.md#constructor-review) · [Proposed view scope](rust-runtime.md#view-scope) · [Verification plan](../verification/formal-verification.md#constructor-proof)

## Implementation candidate

[Batch 01c–01f implementation record](rust-implementation-batch-01.md) · [Batch 02 descriptor reader record](rust-implementation-batch-02.md) · [Batch 03–04 implementation record](rust-implementation-batch-03-04.md) · [Batch 05–06 implementation record](rust-implementation-batch-05-06.md) · [Overnight handover](rust-overnight-handover.md) · Owner-authorized candidate work under [#65](https://github.com/odango-chan/jiesheng-codec/issues/65). This is an implementation handover pending independent review and Owner acceptance; it does not change any proof or delivery status.

## Runtime Validation

**Status:** BLOCKED BY PROJECT PHASE GATE · no production Rust runtime is claimed.

This section is reserved for runtime validation evidence after the Owner accepts the complete generic design and explicitly authorizes implementation.

Planned evidence includes:
- Load fidelity and rejection tests;
- independent Encode and Decode conformance cases;
- boundary, malformed-input, and failure-atomicity tests;
- resource accounting, termination, and concurrency tests;
- differential checks against independent fixtures (Go may be supplementary, never normative);
- equivalent NAS/PFCP workload performance measurements.

Do not place design contracts here. Rust API and ownership design belong to [Rust Runtime Design](rust-runtime.md). Formal proof obligations belong to [Formal Verification](../verification/README.md).
