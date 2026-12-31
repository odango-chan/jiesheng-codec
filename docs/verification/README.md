# Verification

This directory contains verification methods and evidence structures. It does not own the generic Codec engineering design.

- [Formal verification framework](formal/README.md): mathematical model, correctness properties, proof obligations, proof strategy, and future proof-assistant work.
- Protocol-specific validation is separate: see [Validation](../validation/README.md).
- [Semantic Contracts](../design/schema/semantic-contracts.md) defines generic behavior. The [design register](../design/generic-codec/README.md) identifies the engineering owners.
- Mathematical proof goals, proof plans, theorem inventories, proof evidence, traceability, and formal-design review records belong under `docs/verification/formal/`. The [historical special audit](../engineering/archive/formal/AUDIT-2026-12-28.md) retains its original scope. Project-authored formal evidence must not be stored under the transitional top-level `references/` tree.
