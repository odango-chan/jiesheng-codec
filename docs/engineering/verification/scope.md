# Verification

This directory contains verification methods and evidence structures. It does not own the generic Codec engineering design.

- [Formal verification framework](README.md): mathematical model, correctness properties, proof obligations, proof strategy, and [active Lean work](formal-verification.md#proof-start).
- Protocol-specific validation is separate: see [Validation](../profiles/README.md).
- [Semantic Contracts](../language/semantic-contracts.md) defines generic behavior. The [design register](../architecture/README.md) identifies the engineering owners.
- Mathematical proof goals, proof plans, theorem inventories, proof evidence, traceability, and formal-design review records belong under `docs/engineering/verification/`. The [historical special audit](../../archive/formal/AUDIT-2026-12-28.md) retains its original scope. Project-authored formal evidence must not be stored under the transitional top-level `references/` tree.
