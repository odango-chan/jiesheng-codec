# Documentation

Use formal methods in design, keep proofs independent, and use validation for protocol and test evidence. Define semantics once.

**PROPOSED** · [Joint design review](design/schema/language-implementation-proof.md) · [Evidence by feature](verification/formal/traceability/TRACEABILITY.md#codec-review) · [Acceptance gate](design/generic-codec/architecture.md)

| Area | Responsibility | Current entry |
|---|---|---|
| Design | Syntax, semantics, Rust mapping and contracts | [Generic Codec](design/generic-codec/README.md) · [Language–Rust crosswalk](design/schema/language-implementation-proof.md) |
| Verification | Proof obligations, theorems and proof evidence | [Formal verification](verification/formal/README.md) |
| Validation | Protocol mappings, coverage matrices and tests | [NAS](validation/nas/README.md) |
| Experiments | POC and performance exploration | [POC](experiments/poc/README.md) |
| Assets | Centralized module-specific figures | [assets](assets/) |

The current priority is NAS expressiveness of Schema semantics. Language, Rust implementation design and formal obligation discovery proceed concurrently; production implementation and proof completion remain separate gated activities. Design document migration is incomplete; existing entries remain authoritative.
