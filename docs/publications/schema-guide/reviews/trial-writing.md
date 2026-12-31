# Independent trial writing record

Date: 2026-12-31

Subject: PDU Session Release Request (5GSM)

Status: **limited independent AI cold-read trial**. One fresh-context AI reader completed one pass. This is not an external human reader, a protocol peer test or a product acceptance.

## Scope and method

The reader was asked to use the guide and the following protocol facts only:

- 5GSM PDU Session Release Request; EPD 46 (0x2E), message type 209 (0xD1), UE to network.
- Mandatory one-octet PDU session identity, procedure transaction identity and message type.
- Optional 5GSM cause: TV, IEI 0x59, one-octet value.
- Optional extended protocol configuration options: TLV-E, IEI 0x7B, opaque externally delegated value.

The reader was instructed not to open `examples/NAS/nas_5gsm.proto`, the exercise answers or `sources.csv` until its first draft was frozen. It was allowed to use the main chapters, front matter, figures and Authentication Request example. It deliberately included a plausible wrong optional format in the first draft, then repaired it.

The reader's exact tool and model context is not a product claim; this record captures the observable output and limits.

## First draft and concrete value

The entry fixed `edition = "2023"`, package, RC1, root and `RESTRICTED:true`. The first message draft used six occurring fields in order: EPD, PDU session identity, procedure transaction identity, message type, 5GSM cause and extended protocol configuration options. It chose:

- PDU session identity 5, PTI 2, message type 0xD1;
- 5GSM cause 0x1A;
- EAPCO absent.

The header value was **2E 05 02 D1** (four octets). The reader correctly derived that the optional 5GSM cause is **59 1A** (six octets total), because it is TV: tag 0x59 followed by a one-octet value, with no length. If EAPCO appears it would be TLV-E: IEI 0x7B, two length octets and the opaque value.

## Planted mistake and repair

The first draft wrote:

```protobuf
FiveGsmCause five_gsm_cause = 5 [(O) = {iei: 0x59 format: TLV}];
```

That would have produced `59 01 1A` (seven octets). Chapter 3's TV/TLV distinction identified the error: a TV occurrence has no length octet. Under the correct TV rule, `59` is the type and `01` is the 5GSM cause; `1A` would become trailing data. The corrected line is:

```protobuf
FiveGsmCause five_gsm_cause = 5 [(O) = {iei: 0x59 format: TV}];
```

This is a real wire-semantic repair: the field value changed from a wrong two-octet cause (`01`) plus trailing data to the intended one-octet cause (`1A`).

## Comparison with the actual Schema

The reader then inspected `examples/NAS/nas_5gsm.proto:426-441` and the entry file.

It got right: the six PB field numbers and order, field names, M/O occurrence classes, the 5GSM-cause TV repair, EAPCO TLV-E, message metadata (clause 8.3.12, table 8.3.12.1.1, type 209, EPD 46, direction UE to network) and the four-octet mandatory header.

It differed from the actual Schema in these ways:

| Difference | Kind | Correction |
|---|---|---|
| Draft typed PDU session identity and PTI as `features.field_presence = IMPLICIT` | Semantic observation difference | Actual Schema leaves these header scalars at the Edition 2023 EXPLICIT default. They are variable caller inputs, not fixed carrier headers. |
| Draft guessed `Nas5gsmMessageType` | Compile/type-reference error | Actual 5GSM message type is the shared `NasMessageType`. |
| Draft used `wire_role: PLAIN` for PSI/PTI | Metadata error | Actual uses `wire_role: HEADER`; the four header octets are unchanged. |
| Draft entry imported only `nas_5gsm.proto` and rules | Import-closure difference | Actual entry also imports public `nas_5gmm.proto`; a missing shared type can fail compilation. |

The reader judged that the guide supplied enough to **write a usable conceptual draft and repair a wire-semantic error**, but not enough for a guaranteed compile-clean exact declaration: exact shared type names, header wire-role vocabulary and the full entry-import closure still need or should point to the source files.

## Changes made in response

After the trial, the guide was clarified in both languages:

1. Chapter 5 now says explicitly that the 198 implicit header/spare roles are fixed roles such as EPD, security header, message type and spare nibbles. Header is a location, not a presence setting. `PduSessionReleaseRequest.pdu_session_identity` and `procedure_transaction_identity` are caller-supplied header scalars and remain explicit.
2. Chapter 2 now states that 5GMM uses `Nas5gmmMessageType` and 5GSM uses `NasMessageType`; the type name must not be carried across files.
3. Exercise 1 notes the header/EXPLICIT boundary as well.

These changes had not been present in the cold-read copy. They are recorded as corrections prompted by the trial, not as evidence that the original trial was stronger.

## Limitations

- One AI reader, one pass, no external human participant.
- The protocol facts were supplied in the trial prompt; this is not an independent reading of TS 24.501.
- No production compiler, Load or Codec execution was used to judge the trial draft.
- The trial does not establish reader independence for the whole book and does not replace Owner review.
