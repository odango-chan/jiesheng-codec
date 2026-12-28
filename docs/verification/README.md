# Verification

This directory contains verification methods and evidence structures. It does not own the generic Codec engineering design.

- [Formal verification framework](formal/README.md): mathematical model, correctness properties, proof obligations, proof strategy, and future proof-assistant work.
- Protocol-specific validation is separate: see [Validation](../validation/README.md).
- Generic constructor and runtime semantics remain owned by [Generic Codec Design](../design/generic-codec/README.md).
- Mathematical proof goals, proof plans, theorem inventories, proof evidence, traceability, and formal-design review records belong under `docs/verification/formal/`. Project-authored formal evidence must not be stored under the transitional top-level `references/` tree.
