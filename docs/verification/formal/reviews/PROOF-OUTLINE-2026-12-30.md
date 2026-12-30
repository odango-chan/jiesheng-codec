# How to establish correctness for Jiesheng Codec

**Proposed proof objective**　For the supported protocol editions, encoding rules and platforms, establish two properties of `load`, `decode` and `encode` in the installed Python package. **Every outcome complies with the protocol and API contracts. Given sufficient budget, every required behavior is delivered.** A receiver may have to tolerate a representation forbidden to senders. Prove the two directions independently and limit round-trip claims to compatible domains.

## How do we establish that the language can express the protocol?

**Expressive power asks whether a correct declaration exists. Schema conformance asks whether the actual declaration is correct.** One conforming Schema answers both questions, provided it works for all applicable inputs.

Consider a NAS IE where, by assumption, the first octet of V selects a CHOICE alternative and also belongs to its content. If both the selector and the alternative consume that octet, the cursor moves too far. One candidate lets the selector peek within V without advancing the cursor and leaves consumption to the alternative. We must still show that an empty V never borrows an octet from the next IE, each alternative ends exactly at the boundary of V, and the selected alternative agrees with the selector on encoding. **A failed candidate rules out only that candidate.** A language gap requires an argument that all other legal expressions also fall short.

Extending the argument from one IE to the protocol requires two checks.

- **Correct composition.** Establish values, bit order and bounds for primitive fields. Assuming the components meet their contracts, prove that SEQUENCE elements hand off correctly, CHOICE has sufficient information at the decision point, and SEQUENCE OF strictly decreases the remaining count or space and stops at the specified boundary. This reasoning from components to whole messages is structural induction.
- **Complete coverage.** Derive requirements from message tables, IE definitions and send and receive clauses independently of the available syntax. Locate the corresponding declarations, check the premises at every occurrence and look for erroneous rejection or acceptance. Record ambiguities, exclusions and gaps. Independently review the interpretation of the standard.

Structural induction alone cannot reveal structures missing from the language. **One Schema satisfying all requirements and their combinations in the agreed scope establishes expressive completeness for that scope.** NAS results do not automatically extend to PFCP or NGAP. Each protocol needs its own coverage review. Composition proofs can be reused wherever their premises hold.

## Proof framework and end-to-end conclusion

A0 supplies the basis for judgment. A1–A5 group the proof obligations into five categories. They can organize the proof outline without prescribing an implementation order.

| Category | Required conclusion |
|---|---|
| A0　Basis and scope | Identify protocol clauses, API contracts, applicable directions and delegation assumptions. Distinguish the public Codec from higher-level procedures. |
| A1　Expressive power | Every required structure and combination has a legal expression that meets its requirements. |
| A2　Schema conformance | The actual declarations jointly satisfy transmission, reception, rejection, ignore and recovery rules. |
| A3　Loading and compilation | Every valid supported Schema loads. Contradictions and unsupported required rules trigger the prescribed rejection. Meaning and required metadata survive translation from source through the intermediate representation to the optimized ProfilePlan. |
| A4　Rust implementation | Relate the pinned loader and executor step by step to the abstract rules. Justify reads, writes, branches, budget charges and error handling. Prove safe termination on all paths. |
| A5　Python delivery | PyO3 conversions preserve values, presence, selected alternatives and exception meaning in both directions. Verify wheel provenance per platform and check the public API after installation. |

With matching versions, input domains, delegation assumptions and per-call budgets, trace each Python result back to the rule that permits it. In the forward direction, show that compilation, execution and interface conversions preserve every required behavior. On failure, including budget exhaustion, verify the first error, offset and budget consumed. Publish no partial result.
