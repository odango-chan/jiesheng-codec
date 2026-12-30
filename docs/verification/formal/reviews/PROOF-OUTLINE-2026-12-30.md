# How to establish correctness for Jiesheng Codec

**Draft for review**　For the supported protocol editions, encoding rules and platforms, establish two properties of `load`, `decode` and `encode` in the installed Python package. **Every outcome complies with the protocol and API contracts. Given sufficient budget, every required behavior is delivered.** Prove each direction separately because receivers may have to tolerate representations forbidden to senders.

## Which standards define the NAS requirements, and what has been checked? (A0)

**Key message table attributes have been checked. Completeness of the extracted requirements remains open.** The protocol defines expected behavior. NAS Schema 2.4.0 (Registry v8) is under review.

| Input | Scope | Evidence and gaps |
|---|---|---|
| TS 24.501 V19.6.2 | 5GMM, 5GSM, security wrapper, IE definitions and error handling | M/C/O, format and primary IEI checked at 669 positions across 58 tables in §§8.2 and 8.3. Table notes, internal IE semantics and directional rules still need individual review. |
| TS 24.007 | General L3 message structure, IE framing and presence | Framing was checked against V19.3.0. A PDU Session Identity delegation cites V19.5.0. Confirm applicability by clause. |
| Referenced standards | Examples include ePCO in TS 24.008, identity coding in TS 23.003 and geographical areas in TS 23.032 | Reference chains, editions and delegation boundaries remain partly unresolved. The snapshot marks 3 of 833 rules `INCOMPLETE`. |

<details>
<summary>Standard identifiers found in the snapshot and scope of the count</summary>

The scan covers 9 `.proto` files in the NAS snapshot (73b5a7c), including options, rules and comments. Identifiers are counted once. A mention establishes neither whole-document applicability nor exhaustive coverage.

- 3GPP TS (24, including the main standards above)　23.003, 23.032, 23.122, 23.501, 24.007, 24.008, 24.011, 24.193, 24.301, 24.501, 24.502, 24.526, 24.539, 24.554, 24.572, 26.522, 31.102, 31.115, 33.246, 33.501, 33.503, 36.323, 38.413, 38.509.
- RFC (12)　1332, 1334, 1661, 1994, 3232, 3748, 4291, 5795, 5905, 7542, 8285, 9562.
- Other identifiers　IEEE 802, 802.11, 802.1Q, 1588 and ITU-T E.212.

The snapshot explicitly cites TS 24.008 V19.5.0 and TS 23.003 V19.8.0. TS 26.522 and RFC 3232 appear only in comments. The 3 incomplete rules concern SOR geographical area shapes, unknown packet filter components and the non-3GPP delay budget list.

</details>

## How do we check for missing requirements?

| Dimension | NAS structures and behavior |
|---|---|
| Message and presence | Header, rest of the imperative part and non-imperative part. Check M/C/O and IEI at each occurrence. |
| Standard IE framing | Types 1 and 3 each use V or TV, Type 2 uses T, Type 4 uses LV or TLV, Type 6 uses LV-E or TLV-E. |
| Values and composition | Bit fields, shared octets, integers, enumerations, octet strings, sequences, alternatives, repetition and nesting |
| Boundaries and dependencies | Fixed sizes, length prefixes, counts, parent endpoints, selectors, presence conditions and cross-field constraints |
| Receive behavior | Acceptance, rejection, ignoring or local recovery for unknown or duplicate IEs, invalid lengths and reserved values |

**Enumerate finite categories.** Standard IEs have 7 formats, 5 types and 9 legal pairings. Only 6 formats occur at the 669 positions. T is absent. A claim covering all standard formats needs separate evidence for T.

**Check inferred categories against the protocol.** Determine applicability section by section from the standards independently of the Schema. Include notes, exceptions, annexes and procedural clauses affecting coding. Follow references to a concrete rule or explicit delegation boundary. Check each clause for omissions and trace each requirement back to its source and applicability conditions. Justify each exclusion.

Claim complete extraction only when every in-scope requirement is recorded, references are resolved and all consequential ambiguities have been settled. Interpretation of natural language and scope decisions still depend on independent review.

## How do we establish expressive power? (A1–A2)

Prove values, bit order and bounds for primitive fields. Assuming each component satisfies its contract, show that SEQUENCE elements hand off correctly, CHOICE can select a branch, SEQUENCE OF terminates correctly and nested structures stay within bounds. This reasoning up to whole messages is **structural induction**. It covers how existing constructs compose.

Compare each requirement with actual declarations, check composition premises at every occurrence and look for erroneous acceptance, rejection or transmission. If **one Schema satisfies all requirements and combinations for every applicable input**, that Schema conforms (A2). This concrete solution also establishes expressive completeness for that scope (A1). A failed candidate rules out only that candidate.

## How does the end-to-end argument work?

```mermaid
flowchart TD
    P["Format enumeration and clause coverage"] --> R["A0 Reviewed requirements"]
    R -->|Check actual declarations| S["A2 Schema conforms"]
    C["Primitive and composition proofs"] --> S
    S -->|Concrete solution| L["A1 Language covers the scope"]
    S -->|A3 Compilation preserves meaning| D["Plan conforms"]
    D -->|A4 Execution follows plan| E["Rust behavior conforms"]
    E -->|A5 Interface preserves behavior| F["Python package conforms"]
```

A0 gives the basis for judgment. A1–A5 group proof obligations. The arrows show reasoning dependencies. The numbers impose no implementation order.

- **A3**　Every supported valid Schema must load. Reject contradictions and unsupported required rules as specified. Preserve meaning and required metadata from source through the intermediate representation to the optimized ProfilePlan.
- **A4**　Match the pinned Rust loading and execution steps to abstract rules. Prove correct reads, writes, budget charges, error handling and safe termination. On failure, including exhaustion, check the first error, offset and budget consumed. Publish no partial result.
- **A5**　Verify that PyO3 conversions preserve values, presence, selected branches and exception meaning. Check wheel provenance per platform and verify the public API after installation.

With matching versions, input domains, delegation assumptions and per-call budgets, trace each result backwards to its justification and each required behavior forwards to delivery. PFCP and NGAP may reuse composition proofs under the same premises. Each needs independent coverage review and proofs for additional rules.
