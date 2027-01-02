# NAS admission preflight · 2027-01-01 baseline

Status: **diagnostic preflight only**. This is authorized by Issue #65 §19 before
batch 05 is complete. It is not batch 06 formal engineering validation and does
not pass batch 05 or 06, the Owner review, A5–A8, or any language/design gate.
The current handover Presence wording remains **691 explicit additions / 406
retained implicit exceptions**; this preflight does not recompute that audit.

Candidate: `d3de5920` on `impl/rust-engine-overnight-20261231`, Draft PR #66.
Software used: Rust 1.101.0, pinned protoc 37.1, existing generated NAS RC1
snapshot under `examples/NAS`, and the frozen NAS field/dependency audits under
`docs/engineering/profiles/nas/`.

## Inputs and method

- All 58 real roots were taken from `examples/NAS/entry/*.proto`; the six
  standalone IE seeds are not included in the denominator.
- Each entry was compiled separately with
  `protoc -Iexamples/NAS -I<protoc include> --include_imports
  --descriptor_set_out=... entry/<Name>.proto`.
- The resulting real DescriptorSet bytes were passed to `PlanStore::load` with
  roomy resource limits and default descriptor limits by the non-public
  diagnostic example `rust/crates/jiesheng-core/examples/nas_preflight.rs`.
- The generated message closure was checked independently: 58 roots reach 435
  message types, matching the frozen NAS audit. The existing generated schema
  uses NAS native metadata (`MESSAGE`, `M`, `O`, `C`, `COMPONENT`, rules) and
  only the entry files carry `codec.PROFILE`.
- No owner-schema, generated-schema or source-snapshot file was modified.

## 03b padding/paging rerun (2027-01-01)

Candidate `ba64a82b` produces [load-58-padding-20270101.tsv](load-58-padding-20270101.tsv).
This is the current admission evidence:

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 28 |
| Load failure | 30 |
| Not attempted | 0 |

ServiceRequest is the new Load-success root and has a real round trip for two
PagingRestriction forms: one type octet with the high spare nibble checked as
zero, and a three-octet form carrying the 16-bit PagingRestrictionPduSessionMasks
bitmap (psi_1=true). This exercises PaddingBits and a conditional trailing
nested message guarded by remaining bits on receive and child presence on send.
Structures containing real oneof fields now reject instead of silently filtering
those branches; RelayKeyRequest is not counted as an accepted root. Terminal
optionless bytes fields are treated only as unmodeled optional trailing spare,
so padded forms are not claimed. 03c remains partial.

## 03b byte-component rerun (2027-01-01)

Candidate `bbf2fffa` produces [load-58-relay-20270101.tsv](load-58-relay-20270101.tsv).
This supersedes the corrected 26-root evidence:

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 27 |
| Load failure | 31 |
| Not attempted | 0 |

RelayKeyAccept is the new Load-success root and has a real round trip for a
RelayKeyResponseParameters LV_E body: fixed 32-octet key, 16-octet nonce and a
variable CP-PRUK ID tail bounded by the enclosing 49-octet minimum. Nested
byte components with full-octet widths now emit Octets; a final width-less
bytes component emits RestOctets. Scalar fields retain sub-octet widths, and
the prior 26 Load successes remain accepted. Earlier 27-root evidence containing
RemoteUeReport remains invalid and superseded. Repeated containers and padded
or non-contiguous layouts are still incomplete; 03c remains partial.

## 03b repeated-message correction rerun (2027-01-01)

Candidate `ffe9fb8a` produces [load-58-repeated-20270101.tsv](load-58-repeated-20270101.tsv).
This corrects the over-admission in the prior 27-root count:

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 26 |
| Load failure | 32 |
| Not attempted | 0 |

RemoteUeReport is no longer accepted. Its remote_ue_context_connected field is a
count-prefixed repeated list of variable-length RemoteUeContext records; the
earlier nested-structure fallback ignored that repeated field and therefore
false-admitted the root. The new repeated-message path supports only fixed-width
records (and adds a regression test requiring RemoteUeReport rejection).
ServiceAccept advances from the reactivation list to a later forbidden-TA field,
showing the fixed record list itself is represented, but no new root reaches
Load success. The prior 27-root claim is superseded by this 26-root evidence.

## 03b Boolean wireset rerun (2027-01-01)

Candidate `4b29b36b` produces [load-58-bool-20270101.tsv](load-58-bool-20270101.tsv).
This is the current admission evidence:

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 27 |
| Load failure | 31 |
| Not attempted | 0 |

NotificationResponse and SecurityModeCommand are the new Load-success roots.
NotificationResponse has a real round-trip test for the PduSessionStatus TLV
`50 02 01 00`: all sixteen mandatory Boolean components decode with psi_0=true
and psi_1=false, then re-encode to the same two octets. The nested builder now
accepts width-one Boolean components and sorts entries by computed wire bit
position rather than declaration order. Optional zero padding after the modeled
fields remains unaccepted, and repeated containers remain the dominant gap.

## 03b bounded mandatory-LV rerun (2027-01-01)

Candidate `56a85db0` produces [load-58-lvmsg-20270101.tsv](load-58-lvmsg-20270101.tsv).
This is the current admission evidence:

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 25 |
| Load failure | 33 |
| Not attempted | 0 |

The new Load-success roots are NetworkSliceSpecificAuthenticationCommand,
NetworkSliceSpecificAuthenticationComplete and
NetworkSliceSpecificAuthenticationResult. The command has a real round-trip
test for mandatory LV S-NSSAI with sst and a TLV-E EAP leaf. A declared
four-octet S-NSSAI maximum still rejects a five-octet value as InvalidLength.
The same nested body now serves both optional tagged message arms and mandatory
LV/LV_E fields; PrefixedMessageCall gained optional unit bounds while existing
callers keep unbounded behavior. Remaining 33 failures are still dominated by
repeated containers (PCO 12, PDU session status 3) and non-contiguous or padded
structures; 03c remains partial.

## 03b nested-structure rerun (2027-01-01)

Candidate `401c1af5` produces [load-58-nested-20270101.tsv](load-58-nested-20270101.tsv).
This is the current admission evidence:

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 22 |
| Load failure | 36 |
| Not attempted | 0 |

RemoteUeReport and UlNasTransport are the new Load-success roots.
UlNasTransport has a real round-trip test for a tag+length nested S-NSSAI body
with mandatory SST and optional 24-bit SD; both the one-octet and four-octet
value forms encode and decode. The general arm uses REMAINING_BITS receive
guards and self-presence send guards. Optional prefix tables now skip unmatched
tags without consuming them, and encode selection ignores already-consumed
fields so alternative S-NSSAI does not duplicate the original. The latter is a
workaround for flattened same-type message instances, not general multi-instance
support. Complex repeated containers (PCO 12 roots, PDU session status 3 roots)
and non-contiguous/padded structures remain unadmitted; 03c is still partial.

## 03b ENVELOPE/RestOctets rerun (2027-01-01)

Candidate `e3a955eb` produces [load-58-envelope-20270101.tsv](load-58-envelope-20270101.tsv).
This is the current admission evidence:

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 20 |
| Load failure | 38 |
| Not attempted | 0 |

SecurityProtected5gsNasMessage is the new Load-success root and has a real
round-trip test for its ENVELOPE metadata: selector-restricted security header,
fixed MAC and sequence fields, and opaque payload extending to the envelope end
via the generic RestOctets node. A short opaque payload rejects InvalidLength and
plain security header value zero rejects the selector. The remaining 38 failures
are still dominated by variable repeated/multi-field structures; no opaque
fallback is used for those and 03c remains partial.

## 03b C/structured-carrier rerun (2027-01-01)

Candidate `8a2f7f4d` produces [load-58-03b2-20270101.tsv](load-58-03b2-20270101.tsv).
This is the current admission evidence:

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 19 |
| Load failure | 39 |
| Not attempted | 0 |

New Load-success roots are DlNasTransport and RegistrationComplete. DlNasTransport
has a real byte round-trip test for mandatory LV_E PayloadContainer and a present
C pdu_session_id TV. The projection also admits C fields and shared header words
in any declared octet, and uses fixed raw wrapper carriers for structured
messages lacking one complete byte/scalar leaf. The 39 failures are dominated by
truly variable structured/repeated objects: extended_protocol_configuration_options
12, s_nssai 4, pdu_session_status 3, plus variable lists and identity structures.
These are not yet represented and 03c remains partial; the raw wrapper fallback
does not claim child-field semantics for those fixed structures.

## 03b expansion rerun (2027-01-01)

Candidate `f27d9816` produces [load-58-03b-20270101.tsv](load-58-03b-20270101.tsv).
This supersedes the 8-success run for current admission evidence:

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 17 |
| Load failure | 41 |
| Not attempted | 0 |

New Load-success roots are AuthenticationFailure, AuthenticationResult,
FiveGmmStatus, FiveGsmStatus, RelayAuthenticationRequest,
RelayAuthenticationResponse, RelayKeyReject and SecurityModeReject, in addition
to the prior eight. AuthenticationFailure has a separate real round-trip test
for mandatory V `FiveGmmCause`; AuthenticationReject and AuthenticationRequest
retain their byte tests. The other 14 Load-success roots are Load-only evidence.
The remaining 41 fail at specific fields, led by eap_message, five_gsm_cause,
extended_protocol_configuration_options and five_gsm_congestion_re_attempt_indicator.
General C formation, multi-field structures, repetitions, layouts and many IE
forms remain unadmitted, so 03c is still partial and 03d is not batch 06 acceptance.

## 03c/03d rerun (2027-01-01)

Candidate `6b2e5d4e` produces [load-58-03c-20270101.tsv](load-58-03c-20270101.tsv).
The root-projection blocker is removed for eight roots, so this run replaces the
earlier 0/58 result as the current admission evidence:

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 8 |
| Load failure | 50 |
| Not attempted | 0 |

The eight Load-success roots are AuthenticationReject, AuthenticationRequest,
AuthenticationResponse, ConfigurationUpdateComplete,
DeregistrationAcceptUeOriginating, DeregistrationAcceptUeTerminated,
IdentityRequest and Notification. AuthenticationReject and AuthenticationRequest
have separate real Load/Decode/Encode byte round-trip tests (minimal headers plus
EAP/TLV-E, Abba LV, RAND TV and AUTN TLV). The other six have Load evidence only
here; they are not counted as Decode/Encode success. The remaining 50 fail in
Lower/UnsupportedRequiredConstruct at a specific field path (for example
five_gmm_cause, pdu_session_id or payload_container), not at the root message.
Registry kind-driven expansion, general C formation, structures, repetitions and
remaining layouts remain incomplete, so 03c is partially met and 03d does not
pass batch 06. The 691 explicit additions / 406 retained implicit exceptions
wording is unchanged; this run does not recompute presence.

## Actual Load result

| Scope | Count |
|---|---:|
| Message roots attempted | 58 |
| Load success | 0 |
| Load failure | 58 |
| Not attempted | 0 |
| Decode attempted/succeeded | 0 / 0 |
| Encode attempted/succeeded | 0 / 0 |

All 58 first failures have the same classification:

- phase: `Lower`
- code: `UnsupportedRequiredConstruct`
- origin: `Source`
- path: `ca.protocol.nas.v1.<Entry>` (the root message itself)
- artifact: `<Entry>.pb`

The earlier metadata blockers were removed generically: the Profile
`RESTRICTED` boolean is now recorded, and non-`codec.*` descriptors are retained
but not interpreted as Codec language options. The next first failure is that
the generated NAS message has no Codec-language message projection (in
particular no root `codec.SEQUENCE` and no Codec field annotations). NAS wire
semantics remain in the native NAS options and Registry rather than in the
generic Codec language.

This is **not a C1–C11 execution failure**: the DescriptorSet was read and
source contracts were built, but no message plan could be built, so no decode or
encode could be attempted. The missing NAS→Codec profile projection is a
pre-construction prerequisite outside the protocol-neutral Rust core. Adding
NAS message-name branches or interpreting NAS metadata in the core would violate
the freeze and is not proposed.

Minimal reproduction:

```sh
export PROTOC=/path/to/protoc37.1
export PROTOC_INCLUDE=/path/to/protoc37.1/include
cargo run --locked -p jiesheng-core --example nas_preflight
```

Raw output: [load-58-20270101.tsv](load-58-20270101.tsv). It is the unedited
58-root diagnostic output. Because Load fails, every Decode and Encode row is
`UNEXECUTED_LOAD_FAILED`, not a passing or expected-recovery result.

A rerun on code candidate `6f627911` (after the generic `REMAINING_BITS`,
prefixed-octet, length-framed table-arm, fixed-message-arm, static C11 DISPATCH and initial 03a metadata-validation groups) produced byte-identical 58-root output: all
58 roots still fail with the same projection blocker. Those groups unlock no
real NAS entry yet; they are not counted as NAS admission progress.

## Static C1–C11 potential matrix

The wide matrix is [matrix-58x11-20270101.csv](matrix-58x11-20270101.csv):
58 roots expanded to **61 entry-direction rows** (29 `UE to network`, 32
`network to UE`; FiveGmmStatus, FiveGsmStatus and SecurityProtected5gsNasMessage
are both-direction roots). It records direct audited field counts and raw
`constructor_candidate` labels, plus conservative C1–C11 potential flags. The
long evidence file [evidence-20270101.csv](evidence-20270101.csv) has 561 rows,
one for each true flag, with the actual field or use-site example.

| Feature | Roots affected (deduplicated) | Entry-direction rows | Static basis |
|---|---:|---:|---|
| C1 scalar/bit access | 58 | 61 | every root has scalar/header fields |
| C2 sequence/order | 58 | 61 | every root is a generated message sequence |
| C3 frames/length/rest | 58 | 61 | every root has framed content |
| C4 choice/table | 32 | 32 | a real `oneof` occurs in the closure |
| C5 guards/complex conditions | 46 | 46 | condition metadata or optional `(O)/(C)` sites occur |
| C6 repeats | 29 | 29 | a `repeated` field occurs in the closure |
| C7 layout/bit regions | 57 | 60 | `bit_octet`/`bit_msb` layout occurs |
| C8 message calls | 53 | 55 | a message-typed field occurs |
| C9 byte spans | 48 | 49 | a `bytes` field occurs |
| C10 delegates | 46 | 46 | `delegation_rule_id` occurs |
| C11 entry binding/dispatch | 58 | 61 | every entry has a `codec.PROFILE` ROOT file |

These flags are **static potential only**:

- C1/C2/C3/C11 are conservatively true for every root; C4–C10 are inferred from
  actual generated source tokens in the reachable type closure.
- Structural flags are closure-wide and are repeated on both direction rows for
  a both-direction root. They are not per-occurrence or per-direction measured
  dependencies and must not be read as "failed capability counts".
- Direct audited message-field rows total 669; direction expansion yields 685
  because 16 `both` fields appear in both direction rows. `constructor_candidate`
  is retained verbatim; its compound labels (for example `C11`, `C81`) are audit
  shorthand, not silently normalized into this table's C1–C11 columns.
- The evidence path is an actual generated field/use-site path where available
  (`Type.field` or `Type.field->CalledType`) or the entry profile file. A row's
  `first_blocker` column is the actual root Load blocker, not the static feature.

## Priority adjustment from this baseline

1. **First unblock the profile projection.** All 58 roots are stopped before a
   C1–C11 plan exists because the generated NAS sources do not carry the Codec
   language projection. Reuse the existing NAS fields/rules/audit to create an
   external projection or adapter; do not add NAS branches to the core. Until
   this exists, no further scalar-variant work can claim NAS admission progress.
2. **Then re-run the same 58-root Load baseline after every complete functional
   group.** The static exposure indicates that the next generic work with the
   broadest potential reach is C8 calls/instances, C5 guards/conditions, C10
   delegates, C9 byte spans, C4 choice/table/VALUE and C6 repeats. Those are
   priorities for measurement, not claims about the first post-projection error.
3. AuthenticationReject and AuthenticationRequest remain the first two named
   entry checks. Their current real first failure is the same root projection
   gap as every other entry, not a completed end-to-end example.
4. Keep the batch 05a/05b/05c exit conditions and the formal batch 06 gates
   unchanged. Do not count this diagnostic as batch completion or Owner review.
