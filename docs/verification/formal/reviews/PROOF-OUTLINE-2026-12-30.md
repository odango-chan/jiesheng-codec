# How do we establish correctness for Jiesheng Codec?

**Brief · Method proposed for review**　[中文](PROOF-OUTLINE-2026-12-30.zh-CN.md) · [Project architecture](../../../design/repository/repository-architecture.md) · [Detailed plan #33](https://github.com/odango-chan/jiesheng-codec/blob/b6dae024b615f23ed3bcf33e2706a140f5c7f634/docs/verification/formal/formal-verification.md#assurance-layers)

**Goal.** For every supported protocol edition, encoding rule and platform, users of the installed Python package should be able to call `load` to accept a valid supported Schema or reject invalid input as specified. Given sufficient budget, `decode` and `encode` must meet the receive and send requirements respectively. Errors and budget exhaustion must also follow the contract.

## How can one engine cover different protocols?

Start from each standard and use the existing mapping to check sources, omissions and exclusions. Express the requirements in the actual Schema and interpret it through [Semantic Contracts](../../../design/schema/semantic-contracts.md). Establish properties of basic constructs, then use structural induction over [CoreSyntax](../../../design/generic-codec/grammar-coverage.md) to show that compositions preserve those properties when their premises hold.

| Protocol | Question that tests the generic rules |
|---|---|
| NAS · first target | When LV-E counts only the value, does consumption stop exactly before the next field? |
| PFCP · future target | Do repeated children of a grouped IE finish within the parent boundary and return the cursor to the sibling? |
| NGAP · future target | Under the selected PER rules, can an identifier select the open type while respecting alignment and boundaries? |

Check composition premises at every occurrence and verify the requirements jointly in one Schema. If established, this shows that the Schema conforms and witnesses that the Language can express those requirements (A0–A2). **Reuse generic theorems where their premises hold. Check coverage and conformance independently for each protocol.** New behavior introduced by an encoding rule needs additional justification. The table poses questions and makes no claim of cross-protocol acceptance.

## How does the argument reach users?

| Architecture boundary | Required correspondence |
|---|---|
| Load and compilation contracts (A3) | Preserve meaning and required metadata at each step from self-describing SchemaSource through CoreSyntax IR to ProfilePlan. |
| Rust Core implementation (A4) | The pinned loader and execution code follow the contracts for values, bytes, consumption boundaries, errors and resource behavior. |
| Public Python API ↔ private PyO3 binding ↔ Rust Core (A5) | Preserve values, presence, alternatives and error meaning across both conversions. Verify wheel provenance for each target platform and exercise the public API after installation. |

For example, suppose an omitted length must be derived and an explicit zero must be checked. If the binding converts both to zero, even a correct Rust implementation cannot recover the distinction. Limit the delivery claim to the scope supported by compatible evidence across all boundaries.

**Review question.** Where does the argument from protocol requirements to the installed Python package still need justification?
