# How do we establish correctness from NAS requirements to delivered behavior?

**Brief · Method proposed for review**　[中文](PROOF-OUTLINE-2026-12-30.zh-CN.md) · [Discussion baseline #33](https://github.com/odango-chan/jiesheng-codec/blob/b6dae024b615f23ed3bcf33e2706a140f5c7f634/docs/verification/formal/formal-verification.md#assurance-layers)

For an agreed protocol edition, supported scope and resource conditions, we want to show that the Codec produces the required results for valid inputs and handles exceptional inputs as specified.

## One argument

**Establish the requirements.** Start from the standard’s message tables. Follow references to IE definitions, notes and receive rules. Record citations, disputes and scope decisions on the existing mapping. Trace the Schema back to its sources as well. Looking only at declared fields hides omitted requirements. Independent review is still needed to check coverage and interpretation of the text.

**Use the actual Schema as the construction.** In LV-E, two octets indicate the number of octets in the value. Check whether the occurrence requires LV-E, then check that the declaration expresses both the prefix width and what it measures. Interpret it using [Semantic Contracts](../../../design/schema/semantic-contracts.md) without constructing a second NAS model.

**Move from fields to a whole message.** Establish the behavior of basic constructs. Show that when composing them each child’s exit satisfies its successor’s entry conditions. Use structural induction over [CoreSyntax](../../../design/generic-codec/grammar-coverage.md) and check the premises wherever the rules apply in the same Schema. Verify sending and receiving separately, including required behavior, forbidden behavior and recovery.

> Suppose one mandatory octet follows LV-E. With `00 01 AA BB` the value is `AA` and the sibling receives `BB`. With `00 02 AA BB` the length matches the remaining bytes but the sibling has nothing to read. Checking LV-E alone misses the error.

**Draw two conclusions.** If one well-formed Schema jointly satisfies all in-scope requirements, it conforms to the protocol and witnesses that the Language can express those requirements. Generic composition rules justify the inference. Passing finite samples cannot replace this argument or establish adequacy for arbitrary protocols.

**Carry the result to the delivered artifact.** Show that compilation to IR and ProfilePlan preserves meaning. Establish that the pinned Rust implementation conforms to the plan. Check that the Python interface and installed artifact preserve values, consumption boundaries and error behavior. Versions, domains and assumptions must agree across steps. Limit the claim to the verified portion if a step is missing.

**Review question.** Which premise, if any, is missing between independent protocol evidence (A0), the joint argument for Language adequacy and Schema conformance (A1, A2), and compilation, implementation and delivery (A3–A5)?
