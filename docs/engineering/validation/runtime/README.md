# Runtime Validation

**Status:** BLOCKED BY PROJECT PHASE GATE · no production Rust runtime is claimed.

This directory is reserved for runtime validation evidence after the Owner accepts the complete generic design and explicitly authorizes implementation.

Planned evidence includes:
- Load fidelity and rejection tests;
- independent Encode and Decode conformance cases;
- boundary, malformed-input, and failure-atomicity tests;
- resource accounting, termination, and concurrency tests;
- differential checks against independent fixtures (Go may be supplementary, never normative);
- equivalent NAS/PFCP workload performance measurements.

Do not place design contracts here. Rust API and ownership design belong to [Rust Runtime Design](../../../design/generic-codec/rust-runtime.md). Formal proof obligations belong to [Formal Verification](../../../verification/formal/README.md).
