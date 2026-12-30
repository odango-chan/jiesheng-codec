# How do we establish correctness for Jiesheng Codec?

**Proposed method for review**

Suppose a message has three parts. Its first byte gives the size of the body in bytes, from 0 to 255. The body follows, then one mandatory trailing byte. Each pair of hexadecimal digits below represents one byte.

| Received message | How the rule applies |
|---|---|
| `01 AA BB` | The body is 1 byte long. Read `AA`, leaving `BB` as the trailer. |
| `02 AA CC BB` | The body is 2 bytes long. Read `AA CC`, leaving `BB` as the trailer. |
| `02 AA BB` | The entire body `AA BB` fits, but the trailer is missing. Reject the message. |

A reader that always takes one body byte gets the first case right. The second exposes that mistake. The third shows that reading every body byte correctly can still leave an invalid message.

For the promised protocol editions, encoding rules and platforms, we want to prove that after users install the Python package, **every call produces a permitted outcome and every required behavior is accounted for.** Even a program that always rejects its input would pass a check that every successful result is correct.

## Is the language too limited, or is the rule written incorrectly?

Decoding turns bytes into fields. Encoding turns fields into bytes. The protocol specifies the rules. Jiesheng provides a language to describe them. A concrete set of declarations in that language is a **Schema**. A generic engine reads the Schema to encode and decode messages.

Imagine a language that only permits sequences of fixed-size fields. The sum of fixed sizes is fixed. The first message has 3 bytes and the second has 4. **No single declaration in this language can describe both valid messages.** That limitation holds even if the engine executes every declaration correctly.

Now allow an earlier field to determine the size of a later field. One declaration can handle the variation. In plain language, it means the following.

> Read one byte and call its value L. Read L bytes for the body. Read one trailing byte. The message must end exactly there.

Let `n` be the message size in bytes. The length occupies 1 byte, the body `L` bytes and the trailer 1 byte. **The size is valid if and only if `n = L + 2`.** A shorter message runs out of bytes. A longer one leaves bytes over. This reasoning covers every possible length.

On transmission, use the actual body size as the length and reject bodies longer than 255 bytes. Suppose the API lets users omit the length. For body `AA`, derive `01` when omitted and reject an explicit `00`. Check sending and receiving separately. The same mistake in both directions can let a message round-trip unchanged.

One correct declaration establishes that the language can express this rule. If an author still fixes the body size at 1, that shows an error in this Schema. To establish a language limitation, explain why every permitted way of writing the rule must fail.

## How do we establish coverage of the agreed scope?

**Start with the protocol.** Fix the edition and scope. Check message tables, field definitions and error handling rules. Record ambiguities, exclusions and open questions. Starting only from the existing Schema could leave an omitted trailer out of the review entirely. The interpretation of the standard needs independent review. Higher-level procedures and the internals of external components are outside this claim.

**Prove how smaller structures compose.** First prove that individual fields read and write correctly, stay within bounds and stop precisely. Assume that the parts satisfy their rules. For each way of combining them, prove that these properties hold under its stated conditions. Each part must leave the right starting point for its successor. A branch decision needs enough information at the time of selection. Each repetition must strictly decrease the remaining count or space. Leaving a nested region must restore the outer read bounds. This reasoning from fields to complete messages is called structural induction.

**Check the actual Schema requirement by requirement.** Structural induction explains how existing expressions compose correctly. For coverage, start from each protocol requirement, find its declaration and check the conditions at every occurrence. Verify that the same Schema meets the send, receive, rejection, ignore and recovery rules for all applicable inputs. Then check for extra cases the declarations wrongly allow or reject. Uncovered or disputed requirements remain open.

If this argument holds, we get two conclusions. **This Schema conforms to the protocol. Its existence also demonstrates that the language can express every requirement in the agreed scope.** The second claim is what expressive completeness means here.

Check NAS first. Future work on PFCP and NGAP can reuse composition proofs under the same conditions. Each protocol still needs its own coverage review and proofs for additional encoding rules.

## How does correctness reach the user?

Users call a Python interface. A Rust engine performs the encoding and decoding. Consider the example with body `AA` again. If the interface converts both an omitted length and an explicit `00` to zero, the engine receives identical inputs but must succeed once and reject once. Even with a correct Schema, this interface cannot satisfy the requirement. The argument must therefore follow the delivery path.

| Proof framework | Question to answer |
|---|---|
| A0　Basis and scope | Which requirements come from the protocol and which from the public API? What assumptions and exclusions apply? |
| A1　Expressive power | Can the language express each requirement and the required combinations correctly? |
| A2　Actual Schema | Does the submitted Schema meet all the requirements together? |
| A3　Loading and compilation | Does `load` accept every valid, supported Schema and reject contradictions or unsupported required rules as specified? Are rules and required information preserved from declarations through the intermediate representation to the optimized execution plan? |
| A4　Rust engine | Can we match loading and execution steps to the rules, justifying every read, write, branch and resource charge and proving safe termination on every path? |
| A5　Python delivery | Do conversions between Python and Rust preserve presence, values, selected branches and error meaning in both directions? Can each platform package be traced to the code and build configuration checked? |

**A0 gives the basis for judgment. A1–A5 group the proof obligations.** These categories can organize a proof outline. The numbers impose no implementation order. Work can proceed in parallel.

Match versions, input domains, assumptions about external components and per-call budgets. Working backwards, trace every user-visible result to a rule that permits it. Working forwards, given sufficient budget, decoding (`decode`) must accept required messages, produce correct structured values and stop at the exact position. Encoding (`encode`) must produce permitted bytes for every required value. On failure, including budget exhaustion, check the first error, its position and the budget consumed. Publish no partial result.

Installation tests on Windows, macOS and Linux check particular versions and cases. Extending the conclusion to all inputs in the promised scope requires both directions of the argument.
