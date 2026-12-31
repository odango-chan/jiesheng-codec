> **Scope:** Worked engineering design for the Wire/Primitive/Sequence slice. Normative semantics are owned by [semantic-contracts.md](../language/semantic-contracts.md). This document supplies concrete representations, worked traces, Rust-oriented mapping, and test cases. It must not introduce a conflicting definition; reconcile any discrepancy against the semantic owner.

# Wire Primitives, Primitive Fields, and Sequence — Engineering Design

**Status:** engineering design proposal; ready for focused review, not frozen  
**Date:** 2026-12-29<br>
**Applies to:** generic Codec core; NAS first, PFCP reuse target  
**Reference evidence:** a historical Go wire implementation and the Jiesheng Rust bit-operation POC. The Go implementation is optional behavior evidence only; this document defines the intended contract independently.

## 1. Purpose and scope

This is the first concrete vertical slice of the generic Codec design. It closes enough detail to implement and test:
1. the canonical internal bit coordinate;
2. conversion from the NAS Schema bit coordinate;
3. bounded read/write operations;
4. unsigned fixed-width primitive fields;
5. contiguous Sequence execution and cursor behavior;
6. atomic failure and neighboring-bit preservation.

It does not claim that variable-length regions, conditions, Placement, repeated fields, or the full NAS grammar are closed. Those are later slices.

## 2. Coordinate contract: two coordinate systems, one internal representation

The system must not confuse a protocol/schema coordinate with an internal absolute bit offset.

### 2.1 Schema coordinate used by the current NAS descriptor contract

The current NAS wire.go documents the descriptor coordinate as:
- octet: one-based;
- bit number within an octet: one-based, where 1 means the least-significant bit and 8 means the most-significant bit.

Call this SchemaBitCoord(octet, bitNumberLSB). It is not the same as an MSB-first bit index.

### 2.2 Canonical internal coordinate

The generic runtime uses:
- BitPos(0) = most-significant bit of octet 0;
- BitPos(1) = next bit toward the least-significant side;
- BitPos(8) = most-significant bit of octet 1.

Conversion is:

    toBitPos(octet, bitNumberLSB)
      = (octet - 1) * 8 + (8 - bitNumberLSB)

Preconditions:
- octet >= 1;
- 1 <= bitNumberLSB <= 8;
- checked subtraction, multiplication, and addition.

Examples:

| Schema coordinate | Meaning | Internal BitPos |
|---|---|---:|
| octet 1, bit 8 | first / most-significant bit | 0 |
| octet 1, bit 1 | last / least-significant bit | 7 |
| octet 2, bit 8 | first bit of second octet | 8 |
| octet 2, bit 1 | last bit of second octet | 15 |
| octet 3, bit 5 | bit number 5 under LSB numbering | 19 |

Convert fixed root positions to absolute BitPos at Load. For a nested or repeated use, normalize its unit and bind its frame at Load. Resolve the absolute BitPos from the live occurrence under the [runtime frame contract](../runtime/rust-runtime.md#frame-access). Execution never reinterprets Schema numbering or caches one occurrence's origin in the shared plan.

### 2.3 Important naming rule

Do not call the schema's bitNumberLSB parameter msb. The existing Go function uses the parameter name msb, but its documented coordinate convention is LSB-numbered (1 = LSB, 8 = MSB). Rust and the normalized plan should use unambiguous names:
- bit_number_lsb for source descriptor input;
- BitPos for canonical internal position;
- bit_order only for the order in which a multi-bit value is assembled.

This distinction prevents an off-by-seven or reversed-field bug.

## 3. Bit extraction and insertion semantics

### 3.1 Bit sequence

For a byte slice data, absolute bit position p maps to:

    octet_index = p / 8
    bit_index_from_msb = p % 8
    mask = 1 << (7 - bit_index_from_msb)

The bit at p is 1 iff data[octet_index] & mask != 0.

A field of width w is read in wire order, most-significant field bit first:

    value = 0
    for i in 0..w:
        value = (value << 1) | bitAt(data, p+i)

This defines bit order inside the field. Multi-octet integer byte order remains an explicit Primitive parameter; it is not inferred from this bit convention.

### 3.2 Supported numeric width for the first Rust slice

The current Go wire primitive and the existing Rust POC both return/store numeric bit fields in uint64/u64. Therefore the first numeric Primitive contract is:

    1 <= width <= 64
    value ∈ [0, 2^width - 1]   (width < 64)
    value ∈ [0, 2^64 - 1]      (width = 64)

Width zero is rejected during Load as an invalid numeric field definition. Width greater than 64 is not silently truncated and is not implemented by a u64 path. If a protocol field wider than 64 bits is required, represent it as a fixed-width byte sequence in this slice or add a separately specified wide-integer primitive later.

This is a first-profile engineering boundary, not a claim that all future generic Codec profiles must be limited to 64-bit numeric values.

### 3.3 Read contract

Input: immutable bytes, a bounded Region, current Cursor, width.

Preconditions:
- 1 <= width <= 64;
- cursor belongs to the active region;
- checked end = cursor.pos + width succeeds;
- end <= region.end;
- region.end <= input.len() * 8, with checked multiplication.

Success returns (value, cursorAt(end)). Failure returns a typed error and leaves the caller's cursor unchanged.

The implementation must check bounds before indexing. A truncated field is not a zero-valued field.

### 3.4 Write contract

Input: mutable output bytes, bounded Region, start position, width, value.

Preconditions:
- same width and region checks as Read;
- value fits width;
- output capacity already covers the region;
- active write ownership allows this bit range.

For each field bit, set or clear only the corresponding target mask. All bits outside [start, end) remain unchanged.

The operation validates every fallible precondition before mutating the output. Once mutation begins, the bit loop contains no fallible operation. Thus a rejected write leaves the output unchanged.

### 3.5 Scalar byte order versus bit order

A Primitive must state both when applicable:
- BitOrder: how consecutive wire bits map to the field's significance;
- ByteOrder: how a multi-octet scalar maps octets to numeric significance.

For the initial NAS bit-field path, consecutive bits are assembled MSB-first as above. For aligned multi-octet unsigned integers, the profile must declare big-endian or another explicit order. A byte sequence has no integer endianness.

Never implement endian conversion by reversing the bit-coordinate convention.

## 4. Worked example: two fields share one octet

Input octet:

    0xB2 = 1011_0010

Declare two adjacent fields:
- Field A: start = BitPos(0), width = 3;
- Field B: start = BitPos(3), width = 5.

Decode:
- A reads 101₂ = 5;
- B reads 10010₂ = 18;
- both occupy the same octet, but their bit ranges are disjoint.

Masks:
- A owns 1110_0000 (0xE0);
- B owns 0001_1111 (0x1F);
- 0xE0 & 0x1F = 0, so there is no overlap.

Encode A=5 and B=18 into an initially zero octet:
1. A writes 101 into the high three bits: 1010_0000 (0xA0);
2. B writes 10010 into the low five bits: 1011_0010 (0xB2).

Reverse write order produces the same result because the masks are disjoint.

Neighbor-preservation check:
- start with 0xFF;
- write A=5 only;
- result must be 1011_1111 (0xBF), not 0xA0;
- the low five bits were not owned by A and therefore remain 1.

This example is a required test. It demonstrates why byte-level ownership is too coarse: fields may share an octet while owning disjoint bits.

### 4.1 Overlap counterexample

If A owns [0,4) and B owns [3,8), both are active and bit 3 is owned twice. Load must reject this layout unless a separate explicit shared-bit rule defines compatible ownership. The writer must not resolve the conflict by whichever field happens to execute last.

## 5. Region and Cursor contract

A Region is a half-open interval [start,end) in absolute BitPos. A valid region satisfies:
- start <= end;
- end <= wire_bit_length for Decode;
- end <= declared_output_bit_limit for Encode;
- child region is contained in parent region.

A Cursor is (pos, active_region_id). It is valid iff region.start <= pos <= region.end.

A successful read of w bits changes pos to pos+w. A failed read does not change pos. A successful low-level write at an explicit BitPos does not itself change a semantic cursor. The layout parent supplies the address: Sequence supplies its current cursor within the active region. The Primitive semantic node does not carry an independent absolute offset. This keeps low-level wire addressing separate from layout addressing.

The runtime must distinguish:
- cursor consumption: the next sequential child starts at the previous child's end;
- positioned access: a field is read/written at a declared absolute or anchor-relative position and does not imply sequential consumption order.

Do not overload one cursor to represent both concepts.

## 6. Sequence contract

Sequence is a contiguous, ordered composition. It is not a general-purpose container for out-of-order or independently positioned fields.

Given children c1..cn and initial cursor p0:
- child ci receives the cursor returned by c(i-1);
- each successful child returns pi;
- p(i-1) <= pi <= region.end;
- the final cursor is pn;
- the sequence's tail policy decides whether pn must equal region.end, may leave a declared remainder, or must pass that remainder to an explicit child.

An absent conditional child may consume zero bits, but its condition must already be resolved according to the Presence contract. This does not permit an unbounded repetition with zero progress.

Sequence child order is semantic wire order. Each child receives exactly the predecessor's returned cursor. A sequential Primitive starts at that cursor and returns cursor + width. A C4 absence decision returns the same cursor. If the source describes fields at independently fixed offsets, gaps, or an order that differs from execution order, Load requires proof of cursor equality, complete coverage and preserved action order. Otherwise reject. The parent cursor after Sequence is the final child cursor, subject to the Sequence tail policy; Exact requires equality with region.end, while any permitted remainder must be represented explicitly.

Failure behavior:
- a child error stops the sequence;
- no successful partial message is returned;
- the public Encode API returns no partial Wire;
- Decode returns no successful partial Value;
- internal scratch state may have been mutated, but it is discarded or rolled back before returning failure.

The first implementation should use a staged output buffer or a writer checkpoint. It should not clone the entire output for every child.

## 7. Rust implementation contract

Proposed internal API (names are illustrative):

    struct BitPos(u64);

    struct Region {
        start: BitPos,
        end: BitPos,
    }

    struct Cursor {
        pos: BitPos,
        region: RegionId,
    }

    fn read_bits(
        input: &[u8],
        region: Region,
        cursor: Cursor,
        width: u8,
    ) -> Result<(u64, Cursor), DecodeError>;

    fn write_bits(
        output: &mut [u8],
        region: Region,
        start: BitPos,
        width: u8,
        value: u64,
    ) -> Result<(), EncodeError>;

Implementation rules:
- use checked_add for start + width;
- use checked conversion and checked multiplication for input.len() * 8;
- reject width outside 1..=64;
- for width 64, do not compute 1u64 << 64;
- for width <64, verify value < (1u64 << width);
- validate bounds and ownership before mutation;
- use 1u8 << (7 - (absolute % 8)) for the target mask;
- use try_from when converting lengths/offsets to usize;
- never use wrapping arithmetic for positions or lengths.

The public API should not expose a raw unbounded read_bits_at(data, start, width) as the only primitive. The bounded Region is part of the operation contract.

## 8. NAS Go reference: what is reused and what is not

The current NAS Go wire.go provides useful reference behavior:
- schema coordinates are one-based octet plus LSB-numbered bit 1..8;
- the runtime converts them to a zero-based MSB-first absolute bit offset;
- bit reads assemble field values MSB-first;
- bit writes set or clear individual masks and preserve neighboring bits;
- aligned integer reads are big-endian;
- the octet reader checks truncation before advancing.

The Rust design adopts these externally useful semantics, but strengthens the contract:
- coordinate names must make LSB/MSB convention explicit;
- all offset/length arithmetic is checked;
- every primitive is bounded by a Region;
- write width/value/bounds are validated before mutation;
- zero-width numeric fields are rejected at Load;
- the initial numeric width is explicitly capped at 64 bits;
- Low-level bit positions cannot override the semantic cursor.

Go behavior is not treated as proof of protocol correctness. Where the Go implementation is ambiguous or unchecked, this design contract takes precedence after protocol review.

## 9. Required test matrix for this slice

| ID | Input/operation | Expected result |
|---|---|---|
| WIRE-001 | Read first bit of 0x80 | 1 |
| WIRE-002 | Read last bit of 0x01 | 1 |
| WIRE-003 | Read 3 bits at pos 0 from 0xB2 | 5 |
| WIRE-004 | Read 5 bits at pos 3 from 0xB2 | 18 |
| WIRE-005 | Write A=5 and B=18 into zero octet | 0xB2 |
| WIRE-006 | Write A=5 into 0xFF | 0xBF; low 5 bits preserved |
| WIRE-007 | Write disjoint A/B in reverse order | same 0xB2 |
| WIRE-008 | Read width 1 at final valid bit | success |
| WIRE-009 | Read width 2 at final valid bit | Truncated/OutOfRegion |
| WIRE-010 | Numeric width 0 | Load rejects descriptor / primitive rejects invalid width |
| WIRE-011 | Width 65 numeric | UnsupportedWidth; no truncation |
| WIRE-012 | Width 64 with u64::MAX | success |
| WIRE-013 | Width 3 with value 8 | ValueOutOfRange; output unchanged |
| WIRE-014 | start+width overflows | ArithmeticOverflow; no indexing |
| WIRE-015 | Schema (octet=1, bitNumberLSB=1) | BitPos 7 |
| WIRE-016 | Schema (octet=2, bitNumberLSB=8) | BitPos 8 |
| WIRE-017 | Overlapping active fields [0,4) and [3,8) | Load rejects |
| WIRE-018 | Sequence child exceeds parent region | OutOfRegion; no successful result |
| WIRE-019 | Sequence leaves undeclared trailing bits | TailPolicy error |
| WIRE-020 | Failed write after value validation | Original output unchanged |

Property tests:
- for every width 1..=64 and every in-range value, read(write(initial,p,width,value),p,width) == value;
- for every bit outside the written interval, the output bit equals the initial bit;
- disjoint writes commute;
- adjacent writes compose to the same result as one combined write;
- reads and writes reject every region crossing;
- successful Sequence cursor equals the sum of child consumption widths.

These are implementation tests for the defined slice, not a claim that the full Codec is correct.

## 10. Exit criteria and known non-goals

This slice is ready for Rust implementation when a reviewer agrees that:
- the source-to-internal coordinate mapping is correct for the NAS descriptor convention;
- bit order and scalar byte order are not conflated;
- the numeric width boundary is explicit;
- reads/writes are region-bounded and checked;
- disjoint bit ownership preserves neighboring fields;
- Sequence is only contiguous cursor composition;
- positioned access is not smuggled into Sequence;
- all listed examples have deterministic expected outcomes.

Not included yet:
- signed integer encoding;
- wide numeric fields greater than 64 bits;
- variable-length byte strings and length prefixes;
- conditional Presence and forward dependencies;
- Repeat, message edges, entry Choice, C1 byte sequences, Delegate;
- actual DescriptorSet-to-plan compilation;
- NAS message end-to-end adapter.

Those are separate design slices. Their absence must be reflected in the supported-construct manifest.


## 11. Root output coverage and reserved-bit policy

A bit writer preserving neighboring bits is necessary but not sufficient to define a complete encoded message. The root Encode operation must also define every output bit in its declared output extent.

For each output bit, exactly one of these applies:
1. **FieldOwned:** one Primitive/child is the sole writer of the bit;
2. **ReservedConstant(value):** the profile declares the required fixed value, commonly zero;
3. **CopyFromBaseWire:** only in a future API that explicitly accepts a compatible base wire image;
4. **OpaquePreserved:** a bounded opaque value supplies the exact bit sequence;
5. **PermittedRemainder:** the enclosing framing contract explicitly permits the bit to remain outside the encoded message extent.

No bit may be silently uninitialized, silently zero-filled, or silently copied from unrelated input. For a fresh Encode with no base wire, CopyFromBaseWire is unavailable. The root plan must prove complete coverage by these policies before it can be accepted for Encode.

The low-level write_bits primitive is responsible for bounds, value range, and preserving all bits outside its target interval. The plan executor is responsible for static ownership/conflict checks and root coverage. Do not put plan-level ownership bookkeeping into the hot bit loop unless profiling proves it necessary.

## 12. Failure atomicity and cursor commit

The low-level reader receives the cursor by value and returns a new cursor only on success. It never mutates a shared cursor before all bounds checks pass.

The low-level writer validates width, value range, region bounds, and output capacity before the first bit mutation. After those checks, its loop is infallible with respect to the validated slice range. A failed validation leaves the output unchanged.

At the Sequence level, child state is committed only after the child succeeds. A practical implementation may:
- use a child-local cursor copied from the parent cursor;
- stage only the child value/result and commit the returned cursor after success;
- use an output writer checkpoint (length/bit position) and truncate/restore on failure;
- or write into a bounded child staging region when overlapping mutable borrows make checkpoints unsafe.

Do not clone the entire accumulated output buffer for every child. For a public Encode call, the whole output buffer is private until the root succeeds, so returning Err drops it and provides whole-message atomicity.

## 13. Error and boundary classification for this slice

| Condition | Stage | Error | State guarantee |
|---|---|---|---|
| Source octet < 1 or bit number outside 1..=8 | Load | InvalidDescriptorCoordinate | No Plan emitted |
| Numeric width = 0 or >64 in this slice | Load | UnsupportedWidth / InvalidFieldWidth | No Plan emitted |
| Runtime value does not fit width | Encode | ValueOutOfRange | Output unchanged for the attempted field |
| Cursor outside active Region | Decode/Encode | InvalidCursor | Cursor/output unchanged |
| Requested field crosses Region end | Decode | OutOfRegion or TruncatedInput | Cursor unchanged |
| Requested field crosses input extent | Decode | TruncatedInput | Cursor unchanged |
| Output slice does not cover target Region | Encode | OutputTooSmall | Output unchanged |
| Checked position/length arithmetic overflows | Load or execution | ArithmeticOverflow | No indexing/allocation/mutation occurs |
| Two active plan fields own the same bit without an explicit compatible rule | Load | OverlappingOwnership | No Plan emitted |
| Root output bit has no declared owner or fill/preserve policy | Load | IncompleteOutputCoverage | No encodable Plan emitted |

Load errors concern invalid static layout/profile metadata. Runtime errors concern actual values, input truncation, or supplied output capacity. Do not defer a statically knowable overlap or invalid width until a packet is being processed.

The names above are local diagnostics. For batch B use the [stable projection](../runtime/rust-runtime.md#error-one) to select the semantic class, public code and location. Invalid metadata differs from a valid feature outside the target.

## 14. Concrete NAS descriptor mapping checkpoint

The source-to-runtime mapping for this slice is:

| Source item | Normalized plan | Rust representation |
|---|---|---|
| custom option carrying source octet/bit coordinate | check units and bind frame during Load | absolute BitPos for fixed root positions, otherwise a typed relative offset resolved at the use |
| numeric Protobuf field with declared width | Primitive with field identity, unsigned width and bit order at the layout cursor | u64 value plus width metadata |
| fixed ordered V fields with adjacent cursor boundaries | Sequence(children, tail policy) | immutable child plan list |
| fixed subfields in a shared octet | C1 with C2 for sequential fields, one checked acquisition and shared views for an atomic group | disjoint masks and one advance |
| Byte-aligned byte field | [C1 bytes](../language/semantic-contracts.md#minimal-core) with checked octet count | Borrowed or owned slice, including a permitted empty sequence |
| unknown wire-affecting option | Load rejection | LoadError |

The final row is important: the DescriptorPool successfully exposing a custom option does not by itself prove that the option is understood. Every recognized option value must map to one typed plan parameter; unknown values fail closed.

The exact custom-option names and coordinate fields must be taken from the pinned NAS DescriptorSet/Schema contract when the loader slice is designed. Do not infer those names from this generic table.


## 15. Reference implementation audit: reuse behavior, strengthen contracts

The table records observations before the Rust POC correction. Preserve them as regression cases. See §§15.2–16 for the subsequent change and its validation.

| Observation in reference | Assessment | Required Jiesheng contract |
|---|---|---|
| Go schema coordinate converts one-based octet + LSB-numbered bit to zero-based MSB-first absolute position | Reuse the mapping | Give source and normalized coordinates different names/types; convert once in Load |
| Go readBitsAt assembles bits MSB-first | Reuse for the current NAS profile | State this independently and test with 0xB2 |
| Go writeBitsAt sets/clears individual masks | Reuse the bit-level behavior | Require explicit width/value/bounds checks before mutation |
| Go readUint reads 1..8 octets big-endian | Reuse only as the current aligned integer behavior | ByteOrder remains explicit; width/range are checked |
| Go readBitsAt returns zero for width zero | Do not inherit | Zero-width numeric fields are rejected by Load |
| Go readBitsAt uses uint64 but does not enforce width <=64 in that helper | Do not inherit | The first numeric profile explicitly rejects width >64; future wide values need another representation |
| Go writeBitsAt assumes caller supplied a sufficiently large buffer and has no error return | Do not expose as the public primitive | Rust write API validates Region and output capacity and returns a typed error |
| Go bitCapacity and start+width arithmetic are unchecked | Do not inherit | Use checked multiplication/addition before bounds checks |
| Rust POC already rejects widths >64 and uses checked_add for start+width | Reuse the direction | Also use checked_mul for byte length to bit length and add Region checks |
| Rust POC computes data.len() * 8 without checked multiplication | Strengthen | Use checked_mul(8) and return ArithmeticOverflow |
| Rust POC write_bits does not check that value fits width | Correct before relying on it | Width-3 value 8 must return ValueOutOfRange and leave output unchanged |
| Rust POC accepts width zero as a no-op | Do not inherit | Reject width zero |
| Rust POC checks the whole slice but not a parent Region | Strengthen | Every operation receives/derives the active Region and cannot cross it |

### 15.1 Important implementation defect to avoid: silent value truncation

For width 3, the only valid unsigned values are 0..=7. If the caller supplies 8 (binary 1000), a loop that writes only the three least-significant source bits emits 000 and silently loses the high bit.

The required behavior is:

    write_bits(output, region, start, width=3, value=8)
      -> Err(ValueOutOfRange)
      -> output unchanged

This check is independent of output bounds. Both must pass before any mutation.

### 15.2 Required corrections to the existing Rust POC before it can serve as a reference test harness

These POC-level corrections, not production Codec implementation, have been applied in src/lib.rs at commit 9d1aceb. The implementation adds BitRegion-bounded read/write helpers and tests for:
1. width zero rejection on read and write;
2. value-too-wide rejection on write;
3. checked byte-length-to-bit-length multiplication;
4. parent Region boundary enforcement;
5. failed write leaves the original output unchanged;
6. disjoint bit writes commute and preserve neighboring bits.

The existing masked round-trip workload remains useful for throughput, but the new direct negative test is what detects silent value truncation. The [isolated POC source](https://github.com/odango-chan/jiesheng-codec/blob/fbb5cae113cfb5f6dced18745459ae581859e95e/experiments/poc/rust/src/lib.rs) contains the expanded tests.

## 16. Review outcome for this slice

The [Actions job at fbb5cae1](https://github.com/odango-chan/jiesheng-codec/actions/runs/52926662646/job/163859304820) reports ten Rust tests passed, including value overflow without mutation, zero and oversized width rejection, checked capacity and region bounds. This run establishes the tested POC behavior at that revision. It does not certify a production Codec, complete Sequence execution or general refinement.

The [earlier review](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/generic-codec/wire-primitives-design.md#L443-L457) proposed a small Sequence experiment followed by variable-length regions. Treat that order as historical planning. The [project phase gate](../../../AGENTS.md) governs any implementation.


## 17. Primitive addressing reconciliation

The low-level wire API is intentionally position-based: read_bits/write_bits receive an absolute BitPos or bounded region. The semantic Primitive is not independently positioned.

- Under Sequence, the parent passes its current cursor as the Primitive start; the child returns the exact end cursor.
- A borrowed view preserves the cursor and cannot claim another write.
- The same Primitive value codec can therefore be reused in both contexts without embedding a second, potentially conflicting offset in PrimitiveSpec.

This rule is synchronized with semantic-contracts.md §§3.3, 4.2 and 4.3.


## 18. Sequence worked execution contract

Use the [ordered layout contract](../language/semantic-contracts.md#six-layout).

### 18.1 Minimal plan shape

A sequential plan contains:
- one parent Region;
- an ordered list of child plans;
- a terminal policy;
- no child-owned absolute start offset.

A child receives the cursor returned by its predecessor. For a fixed-width Primitive of width w, the child start is the incoming cursor and its successful end is incoming cursor + w. A C4 result whose resolved condition is No returns the same cursor. Reject an independent seek.

### 18.2 Worked success: two fields in one octet

Input: 0xB2 (10110010). Parent Region: [0,8). Plan:

    Sequence(
      Primitive(A, Unsigned(3)),
      Primitive(B, Unsigned(5)),
      ExactEnd
    )

Decode transitions:

| Step | Child | Incoming cursor | Read bits | Value | Returned cursor |
|---|---|---:|---|---:|---:|
| 0 | Sequence start | 0 | — | — | 0 |
| 1 | A | 0 | 101 | 5 | 3 |
| 2 | B | 3 | 10010 | 18 | 8 |
| 3 | ExactEnd | 8 | — | — | success at 8 |

The result contains A=5 and B=18; the consumed end is exactly 8. No child has a stored start offset. The low-level bit reader is called with the cursor supplied by Sequence.

Encode transitions use the same cursor starts and write ownership:
- A writes [0,3);
- B writes [3,8);
- the ranges are disjoint;
- final output is 0xB2;
- ExactEnd succeeds only when the plan's declared message extent is covered.

### 18.3 Worked success: absent child consumes zero

Parent Region: [0,4). Plan:

    Sequence(
      Primitive(A, Unsigned(3)),
      Choice(guard = No, branches = [Primitive(B, Unsigned(5))], result = Presence),
      Primitive(C, Unsigned(1)),
      ExactEnd
    )

If A reads 101, its cursor becomes 3. C4(No) returns Absent and cursor remains 3. C therefore reads bit position 3 and returns cursor 4. It does not skip five bits merely because the absent child's maximum width is five.

This example is valid only because the condition deciding No is already available from a declared earlier field or invocation fact. If it is Unknown, the Sequence fails at the C4 guard; it does not guess No.

### 18.4 Failure and parent commit

Parent Region: [0,7). The same A(3) then B(5) plan:
- A succeeds locally and returns cursor 3;
- B requires [3,8), which exceeds the parent Region;
- B returns OutOfRegion/TruncatedInput;
- Sequence returns failure and does not return a successful partial value or cursor 3;
- the parent sees only the failure.

For Encode, the root output buffer is private to the call. If any descendant fails, Encode returns Err and drops the unexposed output. No caller can observe a partial Wire. An internal checkpoint is needed only if the implementation intends to catch a child error and continue, which this Sequence contract does not permit.

### 18.5 Terminal policies

Sequence terminal policy is one of:
- ExactEnd: final cursor must equal parent.end;
- ReturnRemainder: return the exact unconsumed region to the parent; legal only when the parent declares how it will consume/retain it;
- ExplicitRemainder: execute the declared remainder child over [finalCursor,parent.end), and require that child to satisfy its own exact boundary contract.

At the root, ReturnRemainder is not silently accepted: the public message/framing API must either expose the remainder explicitly or reject it under the root framing contract.

### 18.6 Rust-facing execution interface

The illustrative interface keeps [the tail edge and ordered checks](../language/semantic-contracts.md#closure) visible to graph validation.

    struct SequencePlan {
        children: Vec<PlanNode>,
        tail: SequenceTailPolicy,
        tail_edge: Option<TailEdge>,
        checks: Vec<ExitCheck>,
    }

    struct DecodeOutcome {
        value: NodeValue,
        end: BitPos,
        retained: RetainedData,
    }

    fn decode_sequence(
        plan: &SequencePlan,
        state: &mut DecodeState,
        parent: Region,
        start: BitPos,
    ) -> Result<DecodeOutcome, DecodeError>;

The implementation should execute against a child-local cursor/value environment and publish the returned end/value only on success. If the broader call fails, the entire per-call result is discarded. The corresponding Encode path uses the same parent-supplied addressing rule and a private root writer.

This interface is illustrative; concrete Rust lifetimes and ownership should be chosen during implementation. The semantic contract above is normative for this slice.

### 18.7 Additional Sequence acceptance tests

| ID | Scenario | Expected |
|---|---|---|
| SEQ-001 | 3-bit A followed by 5-bit B in [0,8) | starts 0 then 3; ends 8 |
| SEQ-002 | C4(No) between A and C | absent child consumes 0; C starts at A's end |
| SEQ-003 | C4(Unknown) | fail; do not treat as absent |
| SEQ-004 | second child crosses parent end | Sequence failure; no successful partial result |
| SEQ-005 | ExactEnd with final cursor before parent.end | TailPolicy error |
| SEQ-006 | ReturnRemainder | exact remainder returned to parent, never silently dropped |
| SEQ-007 | ExplicitRemainder child consumes exact remainder | success at parent.end |
| SEQ-008 | child overrides the incoming cursor | Reject at Load |
| SEQ-009 | Encode child failure | no public partial output |
| SEQ-010 | disjoint sibling bit writes | order-independent result and unchanged unowned bits |
