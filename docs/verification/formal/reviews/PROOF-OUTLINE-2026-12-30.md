# How do we establish correctness for Jiesheng Codec?

**Proposed method for review**　Derive expectations from the protocol. Use one Schema to show that the language can express the requirements together and that the actual declarations do so correctly. Then show that compilation, Rust execution and Python delivery preserve them.

**Working backwards, justify every observed result. Working forwards, account for every required behavior.**

## 1　What makes a call correct? (A0)

Fix the protocol edition, encoding rules and supported scope. Start with message tables, information element definitions and receive rules. Independently review ambiguities, omissions and exclusions. A Schema declares message structure and encoding and decoding rules. Reviewing only existing declarations would miss requirements omitted entirely.

| Public API | What must hold for every in-scope input given sufficient budget? |
|---|---|
| `load` | Every valid, supported Schema must load. Reject contradictory declarations or unsupported required semantics at the prescribed stage without publishing a partial plan. |
| `decode` | Every message requiring acceptance must yield a permitted structured value and end at the exact bit or byte position. Reject, ignore or recover locally as prescribed, retaining required information. |
| `encode` | Every required input value must yield a permitted byte string. Reject values forbidden for transmission. |

If both encoder and decoder mistake a two-byte length for a one-byte length, short messages may still round-trip. A receiver may also have to tolerate representations a sender must never produce. Prove each direction independently against the protocol.

## 2　How do we prove that fields compose into correct messages? (A1–A2)

Consider a simplified message consisting of a one-byte length `L`, a value of `L` bytes and one mandatory trailing byte. Let `n` be the total size in bytes. The length and value occupy `1 + L` bytes, and the trailer occupies exactly one. **The length is valid if and only if `n − 1 − L = 1`.**

| Input | Result derived from the rule |
|---|---|
| Decode `01 AA BB` | The value is `AA`, leaving exactly `BB` for the trailer. |
| Decode `02 AA BB` | The value fits, but the trailer is missing. Reject the entire message. |
| Encode value `AA` and trailer `BB` | Suppose an omitted length is derived from the value. The result is `01 AA BB`. An explicit `00` conflicts with the value size and must be rejected. |

**Generic rules (A1).** The core grammar (CoreSyntax) organizes declarations into a tree. Each node has specified inputs, outcomes and bounds. Use structural induction. First prove that primitive fields read and write the right bits, stay within bounds and end precisely. Assume each child satisfies its rules and show that each way of combining children preserves these properties.

- In sequences and nested structures, each exit must meet the next entry conditions. Here exactly one byte must remain. Restore the parent bounds and scope on exit from a child region.
- A CHOICE needs sufficient information at the decision point to select its branch. A SEQUENCE OF needs a strictly decreasing measure, such as the remaining item count, and must stop at the prescribed boundary.

**Actual declarations (A2).** Check the premises at every occurrence. Check the same Schema against each requirement for all applicable inputs and directions. If it supplies every required behavior and permits only authorized outcomes, it both conforms and demonstrates that the language can express the scope. A failed candidate rules out only that candidate.

## 3　How does the argument reach the installed Python package? (A3–A5)

| Boundary | Method |
|---|---|
| A3 Loading and compilation | From source declarations to the intermediate representation and then to the execution plan (ProfilePlan), show that every translation and optimization preserves send and receive rules, rejection conditions and required metadata. |
| A4 Rust engine | Relate the pinned loader and executor step by step to the loading rules and plan semantics. Prove that every read, write, branch and budget charge is permitted, all paths terminate safely and calls requiring success succeed given sufficient budget. |
| A5 Python delivery | Verify that conversions in both directions through the private PyO3 binding preserve values, field presence, selected alternatives and error meaning. For each Windows, macOS and Linux target, verify the wheel’s source, dependencies and build configuration, then test the public API after installation. |

If Python passes both an omitted length and an explicit `00` as zero, Rust receives identical inputs but must succeed for one and reject the other. **This pair alone disproves correctness at the delivery boundary.**

**Conditions for the conclusion.** Fix matching versions, input domains, delegation assumptions and per-call budgets. Each Python result must correspond to a Rust execution, then to behavior permitted by the plan and the Schema, and ultimately to an outcome allowed by the protocol or API. In the other direction, preserve all required behavior at every step. On failure, including budget exhaustion, check the first error, offset and budget consumed. Publish no partial result. Installation tests cover only the cases exercised.

**Limits of reuse.** First check NAS lengths and field boundaries. Later, PFCP grouped information elements can reuse nesting and repetition proofs under the same premises. NGAP using PER needs additional proofs for open type selection and alignment. Review coverage independently for each protocol. The claim excludes higher-level procedures and the internals of external delegates.
