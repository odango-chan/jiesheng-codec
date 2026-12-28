# NAS Delegated Parent-Boundary Audit — First Batch

**Status: PARTIAL / SOURCE-CONTRACT REVIEW ONLY**  
**Baseline:** Registry v8; Schema 2.4.0; `ca-schemas` source commit `73b5a7cba27c92217933cec87d414cf408812888`  
**Working branch:** `audit/nas-delegated-boundary-first-pass-20261228`

## 1. Purpose and audit method

This pass takes the first four 5GMM representatives from the 78 field references without a field-level `bit_width`. It traces the field definition, IE type definition, and actual occurrence in a NAS message. The objective is to identify the real byte-boundary source. Absence of `bit_width` alone does not prove dependence on the end of a parent region.

For each reference, inspect:

1. Local value-length contract;
2. NAS format, length indicator, and IEI at the occurrence;
3. Source of the exact consumption boundary;
4. Decode behavior for truncation and inconsistent lengths;
5. Encode length generation and value-length constraints;
6. Whether the delegate only preserves bytes or also parses inner semantics.

This report checks the pinned Schema/Options metadata and its references in the repository. It has not yet independently rechecked every ETSI/3GPP normative clause, and no Codec runtime was executed. It is not a proof of normative conformance or runtime correctness.

## 2. First-batch results

| Rule / field | Message occurrence | Boundary source | Preliminary conclusion |
|---|---|---|---|
| `R-DELEGATED-ABBA` / `Abba.value` | `AuthenticationRequest.abba`, mandatory LV | One-octet length prefix; IE value range 2..255 octets | LV length defines exact consumption; not parent remainder |
| `R-DELEGATED-AUTHENTICATION_FAILURE_PARAMETER` / `AuthenticationFailureParameter.value` | `AuthenticationFailure.authentication_failure_parameter`, optional TLV, IEI 48 | One-octet TLV length; IE definition requires exactly 14 octets | TLV length bounds the value; also require length = 14 |
| `R-DELEGATED-AUTHENTICATION_PARAMETER_AUTN` / `AuthenticationParameterAutn.value` | `AuthenticationRequest.authentication_parameter_autn`, optional TLV, IEI 32 | One-octet TLV length; IE definition requires exactly 16 octets | TLV length bounds the value; also require length = 16 |
| `R-DELEGATED-AUTHENTICATION_PARAMETER_RAND` / `AuthenticationParameterRand.value` | `AuthenticationRequest.authentication_parameter_rand`, optional TV, IEI 33 | No length field; IE definition requires exactly 16 octets | Fixed value width determines consumption; do not delegate the message remainder |

### 2.1 ABBA

- The ABBA `nas_ie` definition declares `value_min_octets=2` and `value_max_octets=255`.
- The occurrence `AuthenticationRequest.abba` uses `NAS_IE_FORMAT_LV` with a one-octet length indicator.
- Decode: read length L, require 2..255, then consume exactly L octets.
- Encode: emit the value length as the LV prefix; the value must be 2..255 octets.
- The delegate owns only the internal interpretation of the ABBA value. It does not own the LV prefix and must not read beyond L.

**Boundary conclusion:** Determinate. The occurrence's LV length field provides the boundary. It is not the end of the parent message and is not derived by the inner delegate.

### 2.2 Authentication Failure Parameter

- The IE definition declares both minimum and maximum value lengths as 14 octets.
- `AuthenticationFailure.authentication_failure_parameter` uses optional TLV, 8-bit IEI 48, and a one-octet length indicator.
- Decode: after recognizing IEI, read L; require L=14 and require all 14 octets to be available.
- Encode: emit IEI 48, length 14, and the 14-octet value.
- The delegate receives only those 14 octets.

**Boundary conclusion:** Determinate. The TLV length provides the consumption boundary; the fixed-length contract further restricts the permitted length to 14.

### 2.3 Authentication Parameter AUTN

- The IE definition declares both minimum and maximum value lengths as 16 octets.
- `AuthenticationRequest.authentication_parameter_autn` uses optional TLV, 8-bit IEI 32, and a one-octet length indicator.
- Decode: require TLV length L=16 and consume exactly 16 octets.
- Encode: emit IEI 32, length 16, and the 16-octet value.
- The delegate does not consume the IEI or length field.

**Boundary conclusion:** Determinate. TLV length provides the boundary, and the fixed-length contract requires L=16.

### 2.4 Authentication Parameter RAND

- The IE definition declares both minimum and maximum value lengths as 16 octets.
- `AuthenticationRequest.authentication_parameter_rand` uses optional TV, 8-bit IEI 33, and length indicator NONE.
- Decode: after recognizing IEI 33, consume the fixed 16-octet value defined by that IE type.
- Encode: emit IEI 33 followed by exactly 16 octets; no length prefix is emitted.
- The delegate receives only the fixed 16-octet value.

**Boundary conclusion:** Determinate. The boundary comes from the fixed value width of the referenced IE type, not a TLV/LV length field or the message remainder.

## 3. Correction to the “78 parent-boundary dependencies” interpretation

The original set of 78 was selected because the field-level NAS option has no explicit `bit_width`. This is a reproducible metadata filter. It does not prove that all 78 depend on the end of a parent region or an outer dynamic length.

The first batch already shows at least three distinct boundary sources:

1. **Occurrence length prefix:** LV/TLV/TLV-E length fields delimit the value region.
2. **Fixed width on the IE type:** for example, TV RAND. The field-level reference has no `bit_width`, but the IE definition declares a fixed 16-octet value.
3. **Length prefix plus fixed-value constraint:** the TLV length provides the boundary, while the IE type's fixed min/max requires the decoded length to match exactly.

Therefore, keep 78 as the set of “references without field-level bit_width” for now. Do not pre-label all of them as “78 parent-boundary dependencies.” After tracing each item, reclassify by its actual boundary source and separately count those that truly depend on a parent Layout, Count, or bounded-parent-end.

## 4. Current result and limitations

- First batch: 4/78 completed at the Schema source-contract level.
- All four have a determinate value boundary from the occurrence format or fixed width on the IE type.
- None of these four requires handing the remaining parent-message bytes to a delegate.
- This is not an independent review of the corresponding 3GPP clauses and not a Codec execution test.
- No NAS Schema, Registry, or Runtime changes were made. No production Rust implementation was started.

## 5. Next batch

Continue through the remaining 74 references in CSV order. First classify:

- Explicit LV/TLV/TLV-E length boundaries;
- Fixed-width TV/V boundaries;
- Boundaries derived from outer Length/Count/Discriminator;
- End-of-bounded-parent boundaries;
- Cases whose boundary cannot yet be determined uniquely and must fail closed.

For every item, record the Schema field definition, message occurrence path, boundary source, length constraints, delegate ownership, and independent Encode/Decode consumption contract. Upgrade an item to NORMATIVE-VERIFIED only after checking its normative clause.


## 2.5 Second-batch results (items 5–14)

| Rule / field | Message occurrence | Boundary source | Preliminary conclusion |
|---|---|---|---|
| `R-DELEGATED-AUTHENTICATION_RESPONSE_PARAMETER` | `AuthenticationResponse.authentication_response_parameter`, TLV, IEI 45 | One-octet length prefix; fixed 16 octets | Length prefix bounds the value; require exactly 16 |
| `R-5GMM-CIPHERING-DATA-SET-VALIDITY-START-TIME` | `CipheringDataSet.validity_start_time` | Dynamic position from parent Ciphering Data Set Layout; field is fixed at 5 octets | Position depends on parent Layout, but length does not depend on parent remainder |
| `R-DELEGATED-DAYLIGHT_SAVING_TIME` | `ConfigurationUpdateCommand.network_daylight_saving_time`, TLV, IEI 73 | One-octet length prefix; fixed 1 octet | Length prefix bounds the value; require exactly 1 |
| `R-DELEGATED-EMERGENCY_NUMBER_LIST` | `RegistrationAccept.emergency_number_list`, TLV, IEI 52 | One-octet length prefix; value length 3..48 octets | TLV length provides the exact boundary |
| `R-DELEGATED-EPS_BEARER_CONTEXT_STATUS` | Registration Request / Registration Accept, TLV, IEI 96 | One-octet length prefix; fixed 2 octets | Both occurrences are length-bounded and require exactly 2 |
| `R-DELEGATED-EPS-NAS-MESSAGE-CONTAINER` | `RegistrationRequest.eps_nas_message_container`, TLV-E, IEI 112 | Two-octet length prefix; value length 1..65535 octets | TLV-E length bounds the value; inner NAS parsing must not change outer consumption |
| `R-DELEGATED-EPS_NAS_SECURITY_ALGORITHMS` | `SecurityModeCommand.selected_eps_nas_security_algorithms`, TV, IEI 87 | Fixed 1-octet TV value | Fixed width determines consumption |
| `R-DELEGATED-EXTENDED_EMERGENCY_NUMBER_LIST` | `RegistrationAccept.extended_emergency_number_list`, TLV-E, IEI 122 | Two-octet length prefix; value length 4..65535 octets | TLV-E length bounds the value |
| `R-DELEGATED-EXTENDED_DRX_PARAMETERS` | Registration Request / Registration Accept, TLV, IEI 110 | One-octet length prefix; value length 1..2 octets | Both occurrences are length-bounded |
| `R-DELEGATED-IMEISV_REQUEST` | `SecurityModeCommand.imeisv_request`, Type 1 TV, 4-bit IEI | IEI and value share one octet; value width is 4 bits | Do not mistake the bytes field's 1-octet container for an exclusive 1-octet value; half-octet layout is required |

### 2.5.1 Authentication Response Parameter

- The IE type declares `value_min_octets=16` and `value_max_octets=16`.
- The occurrence `AuthenticationResponse.authentication_response_parameter` uses IEI 45, TLV, and a one-octet length indicator.
- Decode: read L, require L=16, then consume exactly 16 octets.
- Encode: emit IEI 45, length 16, and the 16-octet value.

**Boundary conclusion:** Determinate. TLV length supplies the boundary; the fixed-value contract requires exactly 16.

### 2.5.2 Ciphering Data Set Validity Start Time

- The field is `CipheringDataSet.validity_start_time`. It is not a standalone NAS IE occurrence.
- It has `variable_position=true` and `placement_rule_id=R-5GMM-CIPHERING-DATA-SET-TRAILER`.
- The Schema note maps it to octets 2..6 of the TS 24.008 10.5.3.9 Time zone and time IE. The field therefore occupies 5 octets.
- Its **start position** is determined by the parent Ciphering Data Set Layout. Its **length** is fixed at 5 octets by the referenced time-field structure.
- Decode must locate the segment through the parent Layout and read exactly 5 octets. It must not pass the parent's remaining bytes to this field.
- Encode must write exactly 5 octets at the position specified by the parent Layout.

**Boundary conclusion:** This is “parent determines position; field contract determines length,” not “parent remainder determines length.” Classify it as parent-layout-positioned / fixed-width, not parent-end-delimited.

### 2.5.3 Daylight Saving Time

- The IE type is fixed at 1 octet.
- The message occurrence uses TLV, IEI 73, and a one-octet length indicator.
- Decode requires L=1. Encode emits the IEI, length 1, and one value octet.

**Boundary conclusion:** TLV length and fixed value width jointly determine a unique boundary.

### 2.5.4 Emergency Number List

- The IE type allows 3..48 value octets.
- The message occurrence uses TLV, IEI 52, and a one-octet length indicator.
- Decode reads L, requires 3≤L≤48, and consumes exactly L octets.
- Encode generates the one-octet length prefix from the value length.

**Boundary conclusion:** TLV length determines the value boundary. The delegate only handles the number-list structure inside that bounded value.

### 2.5.5 EPS Bearer Context Status

- The IE type is fixed at 2 octets.
- Both Registration Request and Registration Accept occurrences use TLV, IEI 96, and a one-octet length indicator.
- Decode must require L=2 at both occurrences. Encode must generate length 2 at both occurrences.

**Boundary conclusion:** Both message occurrences are TLV-bounded and constrained to exactly 2 octets. Auditing only one occurrence would be insufficient.

### 2.5.6 EPS NAS Message Container

- The IE type allows 1..65535 value octets.
- The Registration Request occurrence uses TLV-E, IEI 112, and a two-octet length indicator.
- Decode reads the two-octet length L, requires 1≤L≤65535, and consumes exactly L octets.
- Parsing the encapsulated NAS message must remain within those L octets. Inner parse success or failure must not change the outer IE consumption boundary.
- Encode creates the container payload first, then emits its exact length in the two-octet length field.

**Boundary conclusion:** The outer TLV-E provides an explicit boundary. Inner protocol parsing is nested semantics and does not own following outer bytes.

### 2.5.7 EPS NAS Security Algorithms

- The IE type is fixed at 1 octet.
- The Security Mode Command occurrence uses TV, IEI 87, with no length indicator.
- Decode consumes the fixed one-octet value after recognizing the IEI. Encode emits the IEI followed by one value octet.

**Boundary conclusion:** Fixed-width TV; no dependence on parent remainder.

### 2.5.8 Extended Emergency Number List

- The IE type allows 4..65535 value octets.
- The Configuration Update Command occurrence uses TLV-E, IEI 122, and a two-octet length indicator.
- Decode reads L, requires 4≤L≤65535, and consumes exactly L octets.
- Encode generates the two-octet length prefix from the exact payload length.

**Boundary conclusion:** TLV-E length provides the unique boundary. The delegate handles only the structure inside that bounded value.

### 2.5.9 Extended DRX Parameters

- The IE type allows 1..2 value octets.
- Both Registration Request and Registration Accept use TLV, IEI 110, and a one-octet length indicator.
- Decode must require 1≤L≤2 at both occurrences and consume exactly L octets.
- Encode generates the TLV length from the 1- or 2-octet value.

**Boundary conclusion:** Both occurrences have explicit TLV boundaries. Both legal value lengths must remain supported.

### 2.5.10 IMEISV Request

- The IE type's Schema value field is `bytes value`, and the IE type declares a value length of 1 octet.
- The Security Mode Complete occurrence uses Type 1 TV, a 4-bit IEI width, and declares `value_bits=4`.
- Therefore, the on-wire structure shares one octet between the IEI and the value. The value occupies only 4 bits.
- Decode must extract the value according to the Type 1 half-octet rule. Encode must write only the corresponding 4-bit value and preserve or validate the other half according to its prescribed coding.
- Do not interpret the Schema `bytes` container length of 1 as an exclusive full-octet value, and do not treat it as ordinary 8-bit TV.

**Boundary conclusion:** The byte boundary is the shared octet; the semantic boundary is the 4-bit Type 1 layout. This is a high-risk item requiring separate verification of bit order, half-octet position, and spare/IEI combination rules. Do not mark it runtime-verified before execution tests.

## 2.6 Second-batch summary

- Second batch: 10/78 completed at the Schema source-contract level; cumulative 14/78.
- Seven items are bounded by TLV/TLV-E length fields; one by a fixed 8-bit TV width; one (IMEISV Request) is a shared-octet 4-bit Type 1 TV; and one (Ciphering Data Set validity start time) is positioned by the parent Layout but has a fixed 5-octet length.
- IMEISV Request is a shared-octet 4-bit Type 1 TV and must not be treated as an ordinary bytes/8-bit value.
- No item in this batch was found to require handing the unbounded parent-message remainder to a delegate.
- These are still Schema source-contract findings. They do not establish that Codec Runtime correctly implements the consumption contracts.
