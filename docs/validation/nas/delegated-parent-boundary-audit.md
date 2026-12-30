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
- The Registration Accept occurrence uses TLV-E, IEI 122, and a two-octet length indicator.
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
- The Security Mode Command occurrence uses Type 1 TV, a 4-bit IEI width, and declares `value_bits=4`.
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


## 2.7 Third-batch results (items 15–25)

| Rule / field | Occurrence | Boundary source | Preliminary conclusion |
|---|---|---|---|
| `R-DELEGATED-MOBILE_STATION_CLASSMARK2` | `RegistrationRequest.mobile_station_classmark_2`, TLV, IEI 65 | One-octet length prefix; fixed 3 octets | TLV-bounded; require length 3 |
| `R-DELEGATED-NAS-MESSAGE-CONTAINER` | Registration Request, Deregistration Request, Service Request, Security Mode Complete, Control Plane Service Request | TLV-E, IEI 113, two-octet length | Every occurrence is bounded by its outer TLV-E length |
| `R-DELEGATED-NETWORK_NAME` | `ConfigurationUpdateCommand.full_name_for_network` / `short_name_for_network`, TLV, IEI 67 / 69 | One-octet length prefix; value length 1..255 | Both occurrences are explicitly bounded |
| `R-DELEGATED-NON3GPP_NW_PROVIDED_POLICIES` | `RegistrationAccept.non_3gpp_nw_policies`, Type 1 TV | 4-bit IEI and 4-bit value share one octet | 4-bit half-octet boundary, not an exclusive byte value |
| `R-5GMM-ODACD-OS-APP-ID-VALUE` | `OperatorDefinedOsAppId.os_app_id_value` | Same structure's `os_app_id_length`, one-octet length | Locally length-delimited; repeated element count is controlled by the outer count field |
| `R-5GMM-PAYLOAD-CONTAINER-DELEGATED-CONTENT` | `PayloadContainer.payload_content`; Registration Request / UL NAS Transport / DL NAS Transport / Control Plane Service Request | Outer Payload Container TLV-E or LV-E length | Entire container value region is bounded; container type selects inner semantics |
| `R-5GMM-PAYLOAD-CONTAINER-ENTRY-CONTENTS` | `PayloadContainerEntry.payload_container_entry_contents` | Two-octet `length_of_entry`; entry remainder after consumed header and optional IEs | True parent-bounded remainder; must not cross current entry end |
| `R-5GMM-PAYLOAD-CONTAINER-OPTIONAL-IE-VALUE` | `PayloadContainerOptionalIe.ie_value` | Same structure's `length_of_optional_ie`, one-octet length | Locally length-delimited |
| `R-DELEGATED-PLMN_LIST` | `RegistrationAccept.equivalent_plmns`, TLV, IEI 74 | One-octet length prefix; value length 3..45 | TLV-bounded |
| `R-DELEGATED-RELEASE_ASSISTANCE_INDICATION` | UL NAS Transport / Control Plane Service Request, Type 1 TV | 4-bit IEI and 4-bit value share one octet | 4-bit half-octet boundary |
| `R-DELEGATED-S1_UE_NETWORK_CAPABILITY` | `RegistrationRequest.s1_ue_network_capability`, TLV, IEI 23 | One-octet length prefix; value length 2..13 | TLV-bounded |

### 2.7.1 Mobile Station Classmark 2

- The IE type is fixed at 3 octets.
- The Registration Request occurrence uses TLV, IEI 65, and a one-octet length indicator.
- Decode requires L=3 and consumes exactly 3 octets. Encode emits length 3 and three value octets.

**Boundary conclusion:** TLV length explicitly delimits the value; the fixed-width contract requires L=3.

### 2.7.2 NAS Message Container

- The IE type allows 1..65535 value octets and carries a 5GS NAS message or related non-cleartext content.
- Current Schema occurrences are Registration Request, Deregistration Request UE Originating, Service Request, Security Mode Complete, and Control Plane Service Request. All use TLV-E, IEI 113, and a two-octet length indicator.
- Decode must slice the container payload strictly by each occurrence's two-octet length, then process the inner NAS content within that slice.
- Encode must generate the two-octet length from the actual container payload.
- The inner NAS decoder must not read beyond the outer IE or alter the outer consumption boundary.

**Boundary conclusion:** All five message occurrences have explicit TLV-E boundaries. They share one IE type, but each occurrence path must be covered.

### 2.7.3 Network Name

- The IE type allows 1..255 value octets.
- Configuration Update Command has two occurrences: Full name uses IEI 67 and Short name uses IEI 69. Both use TLV and a one-octet length indicator.
- Decode reads L independently at each occurrence, requires 1≤L≤255, and consumes exactly L octets.
- Encode generates the length prefix from each value's length.

**Boundary conclusion:** Both occurrences are bounded by TLV length. Testing only one name field would be incomplete.

### 2.7.4 Non-3GPP NW Provided Policies

- The IE type is fixed at 1 octet.
- The Registration Accept occurrence uses Type 1 TV, a 4-bit IEI width, and declares `value_bits=4`.
- IEI and value share one octet; the value occupies only 4 bits.
- Decode/Encode must follow the Type 1 half-octet layout. Do not treat it as ordinary 8-bit TV.

**Boundary conclusion:** Shared-octet 4-bit value. As with IMEISV Request in the prior batch, validate the half-octet rather than an exclusive byte.

### 2.7.5 Operator-defined OS App ID Value

- `OperatorDefinedOsAppId` is a repeated element of `OperatorDefinedOsAppCriteria.app_ids`; its repetition count is supplied by `number_of_app_ids`.
- Each element contains a 16-octet OS ID, then a one-octet `os_app_id_length`, then `os_app_id_value`.
- The exact byte length of `os_app_id_value` is determined by `os_app_id_length` in the same element.
- Decode must read that length within the current element and consume exactly L octets. Encode must derive the field from the value length.
- The enclosing Operator-defined Access Category Definitions also has definition and criteria length boundaries. Those outer boundaries are additional nested constraints and must not be replaced by the inner OS App ID length.

**Boundary conclusion:** Explicitly delimited by a local length field; no parent remainder is needed. The outer repetition count and length bounds are additional nested constraints.

### 2.7.6 Payload Container Delegated Content

- The `PayloadContainer` value region is the Payload Container contents. Depending on the container type, the Schema may parse the content or another protocol/specification may own it.
- `payload_content` is used only for types whose contents are owned externally. The Schema note explicitly states that the value-part length bounds this payload.
- Registration Request and Control Plane Service Request use TLV-E, IEI 123, and a two-octet length. UL NAS Transport and DL NAS Transport use LV-E and a two-octet length.
- Decode must use the complete outer IE value slice as the maximum extent of the container content. An inner application parser may operate only within that slice.
- Encode must generate the outer TLV-E/LV-E length from the exact delegated payload length.

**Boundary conclusion:** The outer IE length provides a bounded payload region. This is parent-bounded payload, but not an unbounded parent-message remainder; the actual limit is the outer IE end.

### 2.7.7 Payload Container Entry Contents

- `PayloadContainerEntry` begins with a two-octet `length_of_entry`. This length counts the entry octets after the length field.
- The entry contains a shared octet for the number of optional IEs and payload container type, then the specified number of optional IEs, and finally `payload_container_entry_contents`.
- The Schema explicitly states that the final field is bounded by “entry length minus the octets already consumed.”
- Decode must calculate the current entry end first; decode optional IEs according to the count; only the remaining octets still inside the entry end belong to the delegated contents.
- Encode must generate the entry fields first and then backfill `length_of_entry` from the total entry length.
- If optional IE parsing crosses the entry end, or the remaining length becomes negative, decoding must fail. It must not continue into the next entry's bytes.

**Boundary conclusion:** This is one of the true parent-bounded remainder consumers identified so far. It depends on the local parent boundary established by explicit `length_of_entry`, not on the end of the entire NAS message.

### 2.7.8 Payload Container Optional IE Value

- An optional IE contains a one-octet IEI, a one-octet `length_of_optional_ie`, and then `ie_value`.
- The exact length of `ie_value` is determined by `length_of_optional_ie`.
- For Request Type, Release Assistance Indication, MA PDU Session Information, and other 4-bit values, the Schema note requires the value to occupy bits 1..4 of one octet, with bits 5..8 zero.
- Decode must first slice the value by its length, then select value semantics by IEI. For 4-bit values it must also validate spare bits.
- Encode must emit the correct one-octet length and value representation.

**Boundary conclusion:** The byte boundary comes from a local length field; the IEI discriminator selects the value semantics. Unknown IEIs must not be passed to a known-IE-specific parser.

### 2.7.9 PLMN List

- The IE type allows 3..45 value octets.
- The Registration Accept occurrence uses TLV, IEI 74, and a one-octet length indicator.
- Decode requires 3≤L≤45 and consumes exactly L octets. Encode generates the prefix from the actual list length.

**Boundary conclusion:** TLV length explicitly delimits the list value. Parsing list elements must not cross that boundary.

### 2.7.10 Release Assistance Indication

- The IE type is fixed at 1 octet.
- UL NAS Transport and Control Plane Service Request both use Type 1 TV, a 4-bit IEI width, and `value_bits=4`.
- IEI and value share one octet; the value occupies 4 bits.
- Decode/Encode must validate the half-octet layout at both message occurrences.

**Boundary conclusion:** Shared-octet 4-bit Type 1 value, not an exclusive 8-bit TV.

### 2.7.11 S1 UE Network Capability

- The IE type allows 2..13 value octets.
- The Registration Request occurrence uses TLV, IEI 23, and a one-octet length indicator.
- Decode requires 2≤L≤13 and consumes exactly L octets. Encode generates the TLV prefix from the value length.

**Boundary conclusion:** TLV length explicitly delimits the value. The delegate owns only that bounded value.

## 2.8 Third-batch summary

- Third batch: 11/78 completed at the Schema source-contract level; cumulative 25/78.
- Six items are directly bounded by outer or local explicit length fields; two are 4-bit Type 1 values in shared octets; one is a fixed 3-octet TLV; one is a remainder bounded by the parent entry length; and one is delegated payload bounded by an outer TLV-E/LV-E length.
- This batch identifies `PayloadContainerEntry.payload_container_entry_contents` as a genuine parent-bounded remainder consumer.
- `PayloadContainer.payload_content` is also bounded by its parent IE length, but its boundary is the complete outer IE value slice, not an unbounded message remainder.
- Runtime validation has not been executed, and normative clauses have not yet all been independently re-reviewed.


## 2.9 Fourth-batch results (items 26–36)

| Rule / field | Occurrence | Boundary source | Preliminary conclusion |
|---|---|---|---|
| `R-DELEGATED-S1_UE_SECURITY_CAPABILITY` | `SecurityModeCommand.replayed_s1_ue_security_capabilities`, TLV, IEI 25 | One-octet length; value length 2..5 | TLV-bounded |
| `R-5GMM-SOR-SECURED-PACKET` | `SorTransparentContainer.update_data.secured_packet`; Registration Accept / Registration Complete | Outer SOR TLV-E length; secured packet is the remainder of the selected payload branch | Parent remainder bounded by outer IE end |
| `R-5GMM-SOR-GAD-SHAPE-DESCRIPTION` | `SorGeographicalAreaDescription.shape_description` | `type_of_shape` selects TS 23.032 shape grammar; no independent NAS length/count | Type-directed external grammar; exact consumption contract must be established for every shape |
| `R-DELEGATED-SUPPORTED_CODEC_LIST` | `RegistrationRequest.supported_codecs`, TLV, IEI 66 | One-octet length; value length 3..255 | TLV-bounded |
| `R-DELEGATED-TIME_ZONE` | `ConfigurationUpdateCommand.local_time_zone`, TV, IEI 70 | Fixed 1 octet | Fixed-width TV |
| `R-DELEGATED-TIME_ZONE_AND_TIME` | `ConfigurationUpdateCommand.universal_time_and_local_time_zone`, TV, IEI 71 | Fixed 7 octets | Fixed-width TV |
| `R-5GMM-UPU-SECURED-PACKET` | `UeParametersUpdateDataSet.secured_packet` | Same data set's two-octet `length_of_data_set` | Locally length-delimited |
| `R-DELEGATED-UE-RADIO-CAPABILITY-ID` | Registration Request / Registration Accept / Configuration Update Command | TLV, IEI 103, one-octet length; value length 1..255 | All occurrences explicitly bounded |
| `R-DELEGATED-WUS_ASSISTANCE_INFORMATION` | Registration Request / Registration Accept, TLV, IEI 26 / 28 | One-octet length; fixed 1 octet | TLV length matches fixed value width |
| `R-DELEGATED-UE_REQUEST_TYPE` | Registration Request / Service Request / Control Plane Service Request, TLV, IEI 41 | One-octet length; fixed 1 octet | All occurrences explicitly bounded |
| `R-DELEGATED-NID` | Registration Request / Registration Accept, TLV, IEI 50 | One-octet length; fixed 6 octets | TLV-bounded; require length 6 |

### 2.9.1 S1 UE Security Capability

- The IE type allows 2..5 value octets.
- The Security Mode Command occurrence uses TLV, IEI 25, and a one-octet length indicator.
- Decode requires 2≤L≤5 and consumes exactly L octets. Encode generates the prefix from the actual value length.

**Boundary conclusion:** TLV length explicitly delimits the value.

### 2.9.2 SOR Secured Packet

- `SorTransparentContainer` occurs in Registration Accept and Registration Complete. Both use TLV-E, IEI 115, and a two-octet length indicator.
- `SorTransparentContainer` selects either the `SorUpdateData` or acknowledgement branch according to SOR data type.
- In `SorUpdateData`, SOR-MAC-IAUSF and CounterSOR occupy fixed fields first. For list type 0, `secured_packet` is the remaining octets of that container.
- Its boundary is therefore not the end of the NAS message. It is the value end of the outer SOR TLV-E.
- Decode must establish the outer IE end offset first, parse the fixed header fields, then pass only the remaining bounded slice within the current container to the secured-packet delegate.
- Encode must generate the secured packet first and calculate the complete container length for the outer TLV-E.

**Boundary conclusion:** Parent remainder bounded by the outer IE end. The delegate may not cross the SOR TLV-E boundary.

### 2.9.3 SOR Geographical Area Description Shape

- `SorGeographicalAreaDescriptions` first provides a one-octet description count, then reads that many `SorGeographicalAreaDescription` elements.
- Each description contains a one-octet `type_of_shape`, followed by `shape_description`.
- The Schema states that shape coding and width are defined by TS 23.032 Table 2a and clause 7.3. At least one shape has variable width. NAS does not add a separate length field for each shape description.
- Therefore, `shape_description` cannot be treated as fixed-width bytes, and the entire parent remainder cannot simply be assigned to the first description.
- Decode must select the corresponding TS 23.032 grammar using `type_of_shape`. That grammar must determine the exact consumption length of the current shape before the next counted description is parsed.
- If a shape type's grammar cannot determine a unique consumption length within the bounded SOR payload, decoding must fail closed. It must not guess a length or consume subsequent descriptions.
- The outer SOR TLV-E remains the final hard limit.

**Boundary conclusion:** Type-directed external grammar, bounded by the outer SOR IE end. The current Schema records the discriminator and outer limit, but this pass has not independently proved the per-shape length rules in TS 23.032. Keep this item OPEN; do not mark it proven.

### 2.9.4 Supported Codec List

- The IE type allows 3..255 value octets.
- The Registration Request occurrence uses TLV, IEI 66, and a one-octet length indicator.
- Decode requires 3≤L≤255 and consumes exactly L octets. Encode generates the prefix from the actual list length.

**Boundary conclusion:** TLV length explicitly delimits the list value.

### 2.9.5 Time Zone

- The IE type is fixed at 1 octet.
- The Configuration Update Command occurrence uses TV, IEI 70, with no length field.
- Decode consumes the fixed one-octet value after recognizing the IEI. Encode emits the IEI and one value octet.

**Boundary conclusion:** Fixed-width TV.

### 2.9.6 Time Zone and Time

- The IE type is fixed at 7 octets.
- The Configuration Update Command occurrence uses TV, IEI 71, with no length field.
- Decode consumes the fixed seven-octet value after recognizing the IEI. Encode emits the IEI and seven value octets.

**Boundary conclusion:** Fixed-width TV; no parent remainder dependency.

### 2.9.7 UPU Secured Packet

- `UeParametersUpdateDataSet` contains the data-set type followed by the two-octet `length_of_data_set`.
- `secured_packet` is a oneof branch selected by data-set type. The Schema explicitly states that the data-set length bounds it.
- Decode must constrain the secured packet to the data-set value range defined by `length_of_data_set`.
- Encode must generate the two-octet length from the selected branch's actual length.
- The outer UPU transparent container has its own value/layout boundary. Both nested boundaries must be respected.

**Boundary conclusion:** Explicitly delimited by a local two-octet length field. The data-set type selects semantics; it does not replace the length field.

### 2.9.8 UE Radio Capability ID

- The IE type allows 1..255 value octets. Its value structure is defined by TS 23.003 clause 29.2.
- Current occurrences include Registration Request, Registration Accept, and Configuration Update Command. All use TLV, IEI 103, and a one-octet length indicator.
- Decode requires 1≤L≤255 at each occurrence, consumes exactly L octets, and then interprets the bounded slice according to TS 23.003.
- Encode generates the one-octet length prefix from the actual ID value.

**Boundary conclusion:** All three message occurrences are TLV-bounded. External ID semantics must not change the NAS consumption boundary.

### 2.9.9 WUS Assistance Information

- The IE type is fixed at 1 octet.
- Registration Request and Registration Accept use TLV, IEI 26 / 28 respectively, and a one-octet length indicator.
- Decode requires L=1 at both occurrences. Encode emits length 1 at both occurrences.

**Boundary conclusion:** TLV length matches the fixed value width; both occurrences require coverage.

### 2.9.10 UE Request Type

- The IE type is fixed at 1 octet.
- Registration Request, Service Request, and Control Plane Service Request use TLV, IEI 41, and a one-octet length indicator.
- Decode requires L=1 at all three occurrences. Encode emits length 1 at all three occurrences.

**Boundary conclusion:** All three occurrences are TLV-bounded and constrained to exactly 1 octet.

### 2.9.11 NID

- The IE type is fixed at 6 octets.
- Registration Request and Registration Accept both use TLV, IEI 50, and a one-octet length indicator.
- Decode requires L=6 at both occurrences. Encode emits length 6 at both occurrences.

**Boundary conclusion:** Both occurrences are TLV-bounded and constrained to exactly 6 octets.

## 2.10 Fourth-batch summary

- Fourth batch: 11/78 completed at the Schema source-contract level; cumulative 36/78.
- Six items are bounded by TLV length; two by fixed TV width; one by a local two-octet length; one is a parent remainder bounded by the outer SOR TLV-E; and one depends on the type-directed TS 23.032 shape grammar.
- SOR secured packet is the second confirmed parent-bounded remainder example, with the outer TLV-E end as its hard boundary.
- SOR shape description cannot be bounded using a NAS-level bit_width or length field alone. It requires parsing the TS 23.032 grammar selected by type_of_shape. Normative per-shape review was not completed in this pass; status remains OPEN.
- Codec Runtime validation has not been executed.


## 2.11 Fifth-batch results (items 37–47)

| Rule / field | Structure | Boundary source | Preliminary conclusion |
|---|---|---|---|
| `R-5GMM-RELAYKEY-REQUEST-CP-PRUK-ID-DELEGATED` | `RelayKeyRequestParameters.cp_pruk_id` | Outer Relay Key Request LV value end; UIT selects CP-PRUK branch, which consumes the remaining value octets | Parent-bounded remainder; CP-PRUK semantics are defined by TS 33.503 |
| `R-5GMM-RELAYKEY-RESPONSE-CP-PRUK-ID-DELEGATED` | `RelayKeyResponseParameters.cp_pruk_id` | Outer Relay Key Response LV-E value end; remainder after fixed 32-octet Key + 16-octet Nonce | Parent-bounded remainder; cannot cross IE value end |
| `R-5GMM-N3IWF-FQDN-DELEGATED` | `N3iwfIdentifier.fqdn` | Outer N3IWF Identifier IE value end; identifier type=FQDN selects the branch | Type-selected trailing field; TS 23.003 defines FQDN semantics, outer IE length supplies the hard boundary |
| `R-5GMM-TNAN-SSID-DELEGATED` | `TnanInformation.ssid` | Same structure's one-octet `ssid_length`, range 0..32 | Locally length-delimited; IEEE 802.11 defines SSID semantics |
| `R-DELEGATED-UNKNOWN-TYPE-6-IE` | `UnknownType6Ie.contents` | Two-octet `length` of the Type 6 entry | Locally length-delimited; unknown IE value is ignored per protocol, but its boundary must still be consumed exactly |
| `R-DELEGATED-AUN3-DEVICE-SECURITY-KEY-CONTENT` | `Aun3DeviceSecurityKey.key_content` | Same IE's one-octet `length_of_key_content` | Locally length-delimited; TS 33.501 defines key-content semantics |
| `R-DELEGATED-SLICE-DEREGISTRATION-INACTIVITY-TIMER` | `OnDemandNssaiInformation.slice_deregistration_inactivity_timer` | Parent entry length; present when exactly 3 octets remain, with fixed 3-octet width | Parent-local boundary plus fixed width; external specification owns only the value domain |
| `R-DELEGATED-ACCESS_TECHNOLOGY_UTILIZATION_CONTROL` | `AccessTechnologyUtilizationControl.value` | Current IE value end; value length 0..3 octets | Outer-IE-bounded delegated value; TS 24.301 defines inner semantics |
| `R-DELEGATED-IPHC-CONTAINER` | `IpHeaderCompressionConfiguration.additional_context_parameters_container` | IPHC Configuration IE value end; field is the final optional field | Parent-IE-bounded remainder; ROHC profile defines inner structure |
| `R-DELEGATED-PORT-MGMT-CONTAINER` | `PortManagementInformationContainer.port_management_information_container` | Outer length field of the Type 6 IE | Outer-length-delimited; content is a TS 24.539 message and should not be interpreted by the NAS Codec |
| `R-DELEGATED-PCO-UNIT-CONTENTS` | `ProtocolConfigurationOption.contents` | Same protocol option's one-octet `length` | Locally length-delimited; protocol identifier selects PPP or other inner protocol semantics |

### 2.11.1 Relay Key Request CP-PRUK ID

- The `RelayKeyRequestParameters` value part contains Relay Service Code, Nonce_1, UIT, and UE ID.
- UIT is in the fixed header and selects SUCI or CP-PRUK ID.
- CP-PRUK ID starts after the UIT octet and occupies the remaining octets of the current Relay Key Request value.
- The current Schema declares the outer Relay Key Request occurrence as LV with a one-octet length indicator, so that declaration determines how the value end is currently modelled. However, the same occurrence declares value_max_octets=65536, which conflicts with the representable range of a one-octet length indicator. Preserve this as an unresolved Schema/normative inconsistency; this audit must not silently change it to LV-E or infer a corrected maximum.
- Decode must establish the LV value end according to the current Schema before selecting the branch by UIT; do not treat this as a freezeable contract until the length-width/maximum conflict is resolved. The CP-PRUK delegate may receive only the remaining slice within this IE.
- Encode must generate CP-PRUK ID first, then emit the outer length using the finally confirmed protocol format.

**Boundary conclusion:** Parent-bounded remainder. TS 33.503 defines CP-PRUK ID semantics, while the NAS LV-E determines its maximum consumable byte range. The current TS 24.501 reference does not identify a specific TS 33.503 subclause or version; reference completeness remains to be checked separately.

### 2.11.2 Relay Key Response CP-PRUK ID

- The Relay Key Response value part contains a 32-octet Key KNR_ProSe, a 16-octet Nonce_2, and CP-PRUK ID.
- The Schema places CP-PRUK ID at value octets 49 through the end.
- The outer Relay Key Response uses LV-E, with value length 49..65535.
- Decode must establish the outer value end, consume the 32 + 16 octets of fixed header, then pass only the remaining bounded slice to the CP-PRUK delegate.
- Encode must validate the fixed header length and generate the outer LV-E length from the actual CP-PRUK ID length.
- The Schema records a textual conflict between TS 24.501 table 9.11.3.90.1 and figure 9.11.3.90.1 over the starting octet of the Key. This audit does not re-adjudicate that conflict; it records its impact on the fixed-header boundary.

**Boundary conclusion:** Parent-bounded remainder. CP-PRUK ID is not the NAS message remainder; it owns only the remaining value octets of the current Relay Key Response IE.

### 2.11.3 N3IWF FQDN

- `N3iwfIdentifier` reads a one-octet identifier type, then selects IPv4, IPv6, IPv4v6, or FQDN.
- FQDN is the trailing branch of this structure. The Schema assigns its content semantics to TS 23.003 clauses 28.3.2.2.2, .3, .8, and .9.
- The entire N3IWF Identifier value is bounded by the outer NAS IE length. The FQDN branch may consume only the remaining octets after the type octet within that value.
- Decode must process FQDN semantics within the outer IE value slice and must not read the next NAS IE.
- Encode must generate the FQDN value first, then calculate the complete N3IWF Identifier length.

**Boundary conclusion:** Type-selected trailing field with an explicit outer IE end. The external specification defines content semantics; the NAS IE length defines the consumption limit.

### 2.11.4 TNAN SSID

- The TNAN Information flags octet determines whether TNGF ID and SSID are present.
- When the SSID indicator is 1, a one-octet `ssid_length` precedes the SSID octet string.
- The Schema constrains the length to 0..32.
- Decode must require the SSID byte count to equal `ssid_length`, while also respecting the outer TNAN IE end.
- Encode must derive the length field from the actual SSID byte count.
- IEEE 802.11 defines SSID semantics, but the NAS-local length already determines the byte boundary.

**Boundary conclusion:** Locally length-delimited, not a parent-remainder field. Delegating value semantics to IEEE 802.11 does not delegate length control.

### 2.11.5 Unknown Type 6 IE

- Each Type 6 IE Container entry contains an embedded IEI, a two-octet `length`, and the embedded IE value.
- An unknown embedded IEI selects the `UnknownType6Ie` branch.
- TS 24.501 clause 7.6.4.1 requires the receiver to ignore an unknown Type 6 IE. The Schema preserves its bounded octets.
- Decode must consume exactly the value specified by the entry length. Ignoring semantics does not mean ignoring length, nor may decoding skip into the next entry.
- If an unknown value is preserved for encoding, the entry length must be generated from its actual size.

**Boundary conclusion:** Locally delimited by a two-octet length. Unknown-type handling and byte-boundary handling are separate concerns.

### 2.11.6 AUN3 Device Security Key Content

- The AUN3 Device Security Key value part contains flags, a one-octet `length_of_key_content`, and key content.
- The Schema constrains key content to 32..253 octets and explicitly states that the length field counts the following key-content octets.
- Decode must consume exactly that length and also respect the outer IE maximum value length.
- Encode must generate the one-octet length from the actual key-content size.
- TS 33.501 defines Master Session Key / KWAGF Key semantics. The NAS length field determines the consumption range.

**Boundary conclusion:** Locally length-delimited. The external key specification does not own subsequent NAS fields or IEs.

### 2.11.7 Slice Deregistration Inactivity Timer

- An On-demand NSSAI Information entry uses a one-octet `length_of_information` to bound its contents.
- The entry contains an embedded S-NSSAI and may then contain a 3-octet timer.
- The Schema explicitly states that the timer is present only when the entry length minus the actual embedded S-NSSAI length leaves exactly 3 octets.
- The timer itself has a fixed width of 3 octets. TS 24.301 clause 9.9.3.68 defines its value-domain semantics.
- Decode must establish the entry end first, decode S-NSSAI, and calculate the remainder: 0 means no timer, 3 means timer present, any other value fails.
- Encode must apply the same presence rule and backfill the entry length.

**Boundary conclusion:** Parent-local length determines presence and maximum extent; the field itself is fixed at 3 octets. The external specification does not determine timer presence.

### 2.11.8 Access Technology Utilization Control

- The IE type declares a value length of 0..3 octets.
- The Schema explicitly says that TS 24.501 models only NAS framing and delegates the inner structure to TS 24.301 clause 9.9.3.3A.
- Decode must first slice a bounded 0..3-octet value using the outer NAS IE length, then pass that slice to the matching TS 24.301 semantic parser.
- The current reference is a non-specific Release 19 citation; the exact TS 24.301 version has not been established.
- Until the version and inner structure are verified, the delegate's full semantics cannot be claimed as validated. The NAS byte-consumption boundary is nevertheless explicit.

**Boundary conclusion:** Outer-IE-bounded delegated value. The missing version affects semantic validation, not the outer NAS length boundary.

### 2.11.9 IP Header Compression Additional Context Parameters Container

- The IPHC Configuration value may contain a profile-specific container after the additional context parameters type.
- The Schema explicitly makes this container the final field of the IE value. Its internal structure is defined by the ROHC profile.
- Decode must use the IPHC Configuration IE value end as a hard boundary and pass only the remaining slice to the parser selected by the profile type.
- Encode must generate the container using the profile parser, then calculate the complete IE value length.
- The ROHC profile parser must not read the next NAS IE or consume the entire PDU remainder.

**Boundary conclusion:** Parent-IE-bounded remainder. Profile-specific semantics remain separate from NAS IE framing.

### 2.11.10 Port Management Information Container

- The IE value is a Port Management Service message defined by TS 24.539 clause 8.
- The Schema explicitly states that this content is not a 5GSM IE structure; the NAS Schema stores it as typed octets only.
- The outer Port Management Information Container uses the Type 6 IE length to determine the value end.
- Decode must consume exactly that length. If inner interpretation is required, it belongs to an independent TS 24.539 Codec.
- Encode must generate the payload using the independent protocol encoder, then let NAS framing write the length.

**Boundary conclusion:** A complete nested-protocol container delimited by the outer length. The NAS Codec should not inline TS 24.539 structures as NAS field rules.

### 2.11.11 PCO Protocol Unit Contents

- Each Protocol Configuration Option contains a two-octet protocol identifier, a one-octet `length`, and protocol-specific contents.
- The exact length of `contents` is determined by the `length` field in the same option.
- The protocol identifier selects inner semantics such as PPP LCP, PAP, CHAP, or IPCP.
- Decode must first slice contents by the exact length, then dispatch by protocol identifier. Unknown protocol identifiers must also retain their bounded raw contents.
- Encode must generate protocol contents first, then write the one-octet length from the actual size; the length must fit its representable range.
- The outer PCO list is additionally bounded by the complete PCO IE value end.

**Boundary conclusion:** Locally delimited by a one-octet length. The protocol identifier selects content semantics, not byte-consumption extent.

## 2.12 Fifth-batch summary

- Fifth batch: 11/78 completed at the Schema source-contract level; cumulative 47/78.
- Four items are parent-bounded remainders / trailing fields: Relay Key Request CP-PRUK ID, Relay Key Response CP-PRUK ID, N3IWF FQDN, and IPHC additional context container.
- Four items are delimited by local explicit lengths: TNAN SSID, Unknown Type 6 IE, AUN3 key content, and PCO protocol contents.
- One item has presence determined by a parent entry length and a fixed 3-octet width: Slice Deregistration Inactivity Timer.
- One item is bounded by the outer IE length and delegates inner semantics to TS 24.539: Port Management Information Container.
- One item is bounded by the outer IE length and delegates inner semantics to TS 24.301: Access Technology Utilization Control.
- This batch again shows that an external protocol owns value semantics, not automatically the outer NAS byte boundary. The NAS outer length or local length field remains the consumption limit.
- Codec Runtime validation has not been executed. Version/clause completeness for TS 33.503, TS 23.003, IEEE 802.11, TS 24.301, TS 24.539, and ROHC profiles still requires risk-based review.


## 2.13 Sixth-batch results (items 48–58)

| Rule / field | Structure | Boundary source | Preliminary conclusion |
|---|---|---|---|
| `R-DELEGATED-UNKNOWN-EPCO-CONTAINER` | `UnknownAdditionalParameter.contents` | `AdditionalParameter.length`; width selected by container identifier and direction | Parent-local length boundary; unknown contents can be preserved within the bounded value |
| `R-DELEGATED-EPS-PARAMETER-CONTENTS` | `EpsParameter.contents` | Same EPS parameter's one-octet `length` | Locally length-delimited; identifier selects TS 24.301 / TS 24.008 semantics |
| `R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT` | `UnknownPacketFilterComponent.value` | Next-component boundary depends on component type; an unknown type may not determine its own length | **Boundary may be indeterminate**; generic continued parsing or lossless round-trip cannot be promised |
| `R-DELEGATED-UNKNOWN-QOS-FLOW-PARAM` | `UnknownQosFlowParameter.value` | Same `QosFlowParameter.length` | Locally length-delimited; unknown parameter can still be preserved within its length |
| `R-DELEGATED-FQDN` | `ServiceLevelAaServerAddress.fqdn` | `ServiceLevelAaParameter.length`, with width selected by parameter type | Locally parameter-length-delimited; TS 23.003 defines FQDN semantics |
| `R-DELEGATED-SERVICE-LEVEL-AA-PAYLOAD` | `ServiceLevelAaPayload.payload` | Two-octet length for parameter type 0x70 | Locally parameter-length-delimited; transparent upper-layer C2/UUAA payload |
| `R-DELEGATED-UNKNOWN-SERVICE-LEVEL-AA-PARAM` | `UnknownServiceLevelAaParameter.contents` | Outer `ServiceLevelAaParameter` type/length-width rules | Locally parameter-length-delimited; embedded parameter framing controls unknown values |
| `R-DELEGATED-URSP-CC-ID-VALUE` | `ConnectionCapabilityIdentifier.identifier` | Parent report count; each identifier is fixed at 1 octet | Count-delimited + fixed width; TS 24.526 defines the identifier value domain |
| `R-DELEGATED-NON-3GPP-DEVICE-ID` | `Non3gppDeviceInformation.non_3gpp_device_identifier` | Same structure's 6-bit `length_of_non_3gpp_device_identifier`, also bounded by entry / IE end | Locally length-delimited; TS 23.003 defines identifier semantics |
| `R-DELEGATED-SM-PDU-DN-REQUEST-CONTAINER` | `SmPduDnRequestContainer.value` | Outer Type 4 TLV one-octet length | Outer-IE-length-delimited; RFC 7542 defines NAI semantics |
| `R-DELEGATED-SERVING_PLMN_RATE_CONTROL` | `ServingPlmnRateControl.value` | Outer Type 4 TLV length; Schema fixes value at 2 octets | Outer-IE-length-delimited; inner semantics delegate to TS 24.301, but Schema's fixed width conflicts with the field's “variable-length” note |

### 2.13.1 Unknown ePCO Additional Parameter

- `AdditionalParameter` contains a 2-octet container identifier, a length field, and container contents.
- The length-field width is not fixed. The Schema selects it by container identifier and MS-to-network direction through `R-EPCO-CONTAINER-LENGTH-WIDTH`.
- An unmodelled container identifier selects `UnknownAdditionalParameter`; its contents are bounded by the parent `AdditionalParameter.length`.
- Decode must determine the length-field width from the identifier first, then establish the exact contents slice. The NAS Codec does not need to interpret an unknown container's inner semantics.
- To preserve an unknown container during encoding, the identifier, length-width semantics, and raw contents must be retained and used to generate the length.
- “Unknown container” does not mean “no length”. Unknown semantics do not remove the defined outer framing.

**Boundary conclusion:** Parent-local length boundary. Identifier- and direction-dependent length width is the framing rule that must be verified.

### 2.13.2 EPS Parameter Contents

- An EPS parameter in Mapped EPS Bearer Contexts consists of an identifier, a one-octet length, and contents.
- The identifier selects parameter-content structures defined by TS 24.301 or TS 24.008.
- The Schema lists normative references for 01H, 02H, 03H, 04H, and 05H. The exact TS 24.301 Release 19 version is not yet pinned.
- Decode must slice contents by the one-octet length before dispatching to the parameter parser selected by the identifier.
- An unknown identifier must also remain within that length. A parameter parser must not read into the next parameter.
- Encode must generate the contents using the parameter parser, then write the actual length. The outer Mapped EPS Bearer Contexts supplies an additional parent boundary.

**Boundary conclusion:** Locally length-delimited. EPS parameter semantics may be delegated, but parameter framing remains controlled by the NAS Schema.

### 2.13.3 Unknown Packet Filter Component

- A Packet Filter Component starts with a component-type octet.
- Known component types determine the structure and width of the following value. There is no single generic length field for all components.
- The Schema already states that an unknown type is safely round-trippable only when its value length is known; otherwise the decoder must stop interpreting packet-filter contents.
- Therefore, `UnknownPacketFilterComponent.value` must not be treated as an inherently bounded remainder.
- On an unknown type, Decode must first determine whether a trustworthy length definition exists. If the next component's start cannot be determined, the decoder must stop interpreting the packet-filter interior and preserve the remaining bytes as an opaque tail (provided the enclosing packet-filter / IE end is known).
- It must not guess the unknown type's value length or scan for a byte that merely looks like a valid next type.
- Encode can reconstruct the component sequence only when the original boundary is reliably retained or the type's length rule is known. An unknown type plus an unbounded value is insufficient evidence for byte-exact round-trip.

**Boundary conclusion:** This is the most important boundary risk in this batch. An unknown component type may make an inner boundary indeterminate. The generic Codec must support stopping interpretation of a child structure within a known parent boundary; it must not promise continued parsing for every unknown component.

### 2.13.4 Unknown QoS Flow Parameter

- A QoS Flow Parameter consists of a parameter identifier, a one-octet length, and a value.
- An unknown identifier selects `UnknownQosFlowParameter`.
- Unlike Packet Filter Component, every parameter here has an explicit length field.
- Decode can preserve the exact length-delimited bytes without understanding their semantics.
- Encode can regenerate the length from the retained value.
- The complete QoS Flow Description and its parent Requested QoS Flow Descriptions IE provide additional outer boundaries.

**Boundary conclusion:** Locally length-delimited. Unknown parameters can be safely retained because framing does not depend on deriving a length from the unknown identifier.

### 2.13.5 Service-level-AA Server Address FQDN

- `ServiceLevelAaServerAddress` selects IPv4, IPv6, IPv4v6, or FQDN by address type.
- FQDN is one branch of this address structure. Its content semantics are delegated to TS 23.003 V19.8.0 clause 19.4.2.1.
- The address structure is the value of a `ServiceLevelAaParameter`. Whether its length field exists and whether it is one or two octets are determined by the parameter-type framing rules.
- Server Address corresponds to parameter type 0x20, which the current Schema lists as a one-octet-length form.
- Decode must read the correct length width from the parameter type first, then select the branch by address type within that value slice. The FQDN parser must not read the next embedded parameter.
- Encode must generate the selected address branch, then derive the parameter length from the actual value.

**Boundary conclusion:** Locally parameter-length-delimited. Address type selects content structure; parameter length determines the consumable range. They must not be conflated.

### 2.13.6 Service-level-AA Payload

- Service-level-AA Payload transparently carries an upper-layer authentication/authorization payload.
- The Schema models it as `ServiceLevelAaPayload` selected by parameter type 0x70.
- The current `ServiceLevelAaParameter` framing rule assigns a two-octet length to type 0x70.
- Decode must slice the payload using that two-octet length and deliver it as opaque data to the upper layer. It must not absorb the next embedded parameter.
- Encode must obtain the complete upper-layer payload first, then generate the two-octet length.
- “Opaque by specification” means the NAS Codec does not interpret payload semantics. It does not mean the payload lacks a length boundary.

**Boundary conclusion:** Locally delimited by a two-octet length. The upper-layer protocol or application owns payload semantics; NAS parameter framing owns the byte range.

### 2.13.7 Unknown Service-level-AA Parameter

- A Service-level-AA Parameter consists of parameter type, a conditional length field, and a oneof value.
- Length-field presence and width are selected by parameter type. The current Schema records 0x0A with no length field, 10H/20H/30H/40H/50H with one octet, and 70H with two octets.
- An unknown parameter type selects `UnknownServiceLevelAaParameter`, but the unknown type does not automatically provide a length width.
- Decode must first determine length-field presence and width from a protocol-defined type/length framing rule. Only when framing is decidable can unknown contents be retained as a bounded value.
- If a type is not defined and its length format cannot be determined, the decoder must not guess a length and continue. It must stop inner interpretation at the enclosing Service-level-AA container end.
- A known no-length type such as 0x0A must follow its dedicated half-octet/shared-octet rule; it must not be sent through a generic unknown-length path.

**Boundary conclusion:** Conditionally locally length-delimited. Unknown contents can be retained only when outer type/length framing is decidable; unknown semantics are not a substitute for framing evidence.

### 2.13.8 URSP Connection Capability Identifier

- A URSP Rule Enforcement Report first carries `number_of_connection_capability_identifiers`.
- Each identifier in the following list occupies exactly 1 octet.
- TS 24.526 table 5.2.1 defines identifier values; the TS 24.501 count field determines the number of list elements.
- Decode must read exactly the count number of one-octet identifiers and verify that it does not cross the current report / IE end.
- Encode must derive the count from the number of list elements.
- The Schema note says the count should be at least 1 and that a zero value is ignored by the receiver. This is protocol/receiver behavior; it must not be misread as the absence of a list boundary.

**Boundary conclusion:** Count-delimited + fixed width. The external specification owns the identifier value domain, not the list length.

### 2.13.9 Non-3GPP Device Identifier

- Non-3GPP Device Information starts with an entry length, followed by a 6-bit `length_of_non_3gpp_device_identifier`.
- The identifier contents length is given by that 6-bit field; the spare bits must follow the Schema's fixed-bit rules.
- Identifier format is defined by TS 23.003 V19.8.0 clause 28.22.
- Decode must check both the inner identifier length and the complete entry / IE end, ensuring that the inner length neither exceeds the parent nor leaves structurally invalid bytes.
- Encode must derive the 6-bit length from the actual identifier and generate the outer entry length consistently.
- The external specification defines identifier semantics. It does not determine where NAS connection information starts; that position is determined by the local length field and parent layout together.

**Boundary conclusion:** Locally length-delimited and additionally bounded by the parent entry / IE end.

### 2.13.10 SM PDU DN Request Container

- SM PDU DN Request Container is a Type 4 TLV IE.
- The outer IE uses a one-octet length. The Schema constrains the value to 1..253 octets.
- Its contents are a DN-specific identity in the NAI format defined by IETF RFC 7542.
- Decode must first slice the value using the NAS TLV length, then perform NAI / UTF-8 semantic checks within that slice.
- Encode must generate the NAI contents first, then calculate the one-octet NAS IE length.
- RFC 7542 semantics must not read or consume the next NAS IE.

**Boundary conclusion:** Outer-IE-length-delimited. NAS framing and NAI content semantics remain separate layers.

### 2.13.11 Serving PLMN Rate Control

- Serving PLMN Rate Control content semantics are delegated to TS 24.301 clause 9.9.4.28.
- The current Schema IE definition explicitly sets value_min_octets=2 and value_max_octets=2. The message occurrence also uses a Type 4 TLV with a one-octet length.
- However, the `value` field note says “variable-length octet string value part”. This conflicts with the fixed 2-octet constraint in the IE metadata.
- Decode currently has the declared 2-octet value contract and outer TLV end as its boundary evidence. However, until the corresponding TS 24.301 version and clause are checked, the fixed-width conclusion must not be promoted to a confirmed normative ruling.
- Encode must follow the finally verified length contract; it must not generate arbitrary lengths based only on the “variable-length” note.
- The TS 24.301 reference is still a non-specific Release 19 citation; the exact version has not been pinned.

**Boundary conclusion:** Outer-IE-length-delimited. The current Schema contains an internal conflict between fixed-length metadata and the variable-length note, which must be checked.

## 2.14 Sixth-batch summary

- Sixth batch: 11/78 completed at the Schema source-contract level; cumulative 58/78, with 20 remaining.
- Seven items are locally length-delimited: Unknown ePCO container, EPS parameter contents, Unknown QoS Flow Parameter, FQDN, Service-level-AA Payload, Unknown Service-level-AA Parameter (length format must first be decidable), and Non-3GPP Device Identifier.
- One item is count-delimited with fixed width: URSP Connection Capability Identifier.
- One item is delimited by the outer Type 4 TLV length: SM PDU DN Request Container.
- One item is delimited by the outer Type 4 TLV but has a Schema conflict between fixed-length metadata and notes: Serving PLMN Rate Control.
- One item has a genuine child-structure boundary uncertainty: Unknown Packet Filter Component. An unknown type may not provide enough information to derive its value length; the Codec must support stopping child parsing rather than guessing.
- This batch distinguishes two different claims about preserving unknown values: **unknown semantics with known framing** can be retained within a bounded slice; **unknown framing itself** does not justify continued parsing or a byte-exact round-trip claim.
- Codec Runtime validation has not been executed. Version/clause completeness for external semantic references such as TS 24.301, TS 24.526, and RFC 7542 remains to be checked.


## 2.15 Seventh-batch results (items 59–69)

| Rule / field | Structure | Boundary source | Preliminary conclusion |
|---|---|---|---|
| `R-DELEGATED-ATSSS-CONTAINER` | `AtsssContainer.value` | Outer Type 6 TLV-E two-octet length | Outer-IE-length-delimited; TS 24.193 defines inner container semantics |
| `R-DELEGATED-REMOTE-UE-HPLMN-ID` | `RemoteUeContext.hplmn_id` | Remote UE Context entry length; field fixed at 3 octets | Parent-entry boundary + fixed width; PLMN ID content starts at its second octet |
| `R-DELEGATED-REMOTE-UE-ID-NAI` | `RemoteUeIdNai.nai` | Same context's `length_of_remote_ue_id` | Locally length-delimited; TS 23.003 defines NAI semantics |
| `R-DELEGATED-REMOTE-UE-ID-MOBILE-IDENTITY` | `RemoteUeIdMobileIdentity.mobile_identity` | Same `length_of_remote_ue_id` | Locally length-delimited; reuses TS 24.501 5GS Mobile Identity value-part structure |
| `R-DELEGATED-MBS-START-TIME` | `ReceivedMbsInformation.mbs_start_time` | Presence flag controls occurrence; fixed 6 octets | Conditional presence + fixed width; TS 24.008 defines time-value semantics |
| `R-DELEGATED-MBS-BACK-OFF-TIMER` | `ReceivedMbsInformation.mbs_backoff_timer` | Presence flag controls occurrence; fixed 1 octet | Conditional presence + fixed width; TS 24.008 defines timer-value semantics |
| `R-DELEGATED-MBS-TAI-LIST` | `MbsTaiList.tai_list_contents` | Same structure's one-octet `length_of_mbs_tai_list_contents` | Locally length-delimited; inner TAI-list semantics are defined by TS 24.501 9.11.3.9 |
| `R-DELEGATED-ECS-FQDN` | `EcsFqdnAddress.fqdn_value` | Same structure's one-octet `length_of_fqdn_value` | Locally length-delimited; TS 23.003 defines FQDN encoding |
| `R-DELEGATED-ECS-UPPER-LAYER-INFORMATION` | `EcsUnspecifiedAddressInformation.upper_layer_information` | Outer ECS IE end; this branch consumes the remaining value octets | Parent-remainder-delimited; must be a terminal branch with no later sibling parsed from the same value |
| `R-DELEGATED-ECS-GEOGRAPHICAL-SERVICE-AREA` | `EcsGeographicalValidityContents.geographical_service_area` | Same structure's two-octet `length_of_spatial_validity_condition_contents` | Locally length-delimited; TS 23.032 defines geographical-description semantics |
| `R-DELEGATED-N3QAI-TS24502-PARAMETER-CONTENTS` | `N3qaiDelegatedParameterContents.parameter_contents` | Same `N3qaiParameter` one-octet length | Locally length-delimited; identifier selects TS 24.502 content format |

### 2.15.1 ATSSS Container

- ATSSS Container is a Type 6 IE in TS 24.501.
- Message occurrences explicitly use a two-octet length field, with a value range of 0..65535 octets.
- Container contents are defined by TS 24.193, but TS 24.501 does not cite a specific TS 24.193 clause; the exact Release 19 version is also not pinned.
- Decode must first establish the value slice using the outer TLV-E length, then pass that slice to the ATSSS upper-layer parser.
- The upper-layer parser must not read the next NAS IE. If the upper-layer syntax is not recognized, the raw value can still be preserved within the outer boundary.
- Encode must generate the complete ATSSS value first, then write the two-octet NAS length.

**Boundary conclusion:** Outer-IE-length-delimited. TS 24.193 owns inner semantics, not the NAS IE consumption range.

### 2.15.2 Remote UE HPLMN ID

- Remote UE Context is contained in a Remote UE Context List.
- The list first carries a context count. Each context is then bounded by its own one-octet entry length.
- HPLMN ID is present only when the Remote UE ID type is PRUK ID and the format is a 64-bit string.
- The Schema fixes this field at 3 octets and encodes it as the value part of a PLMN ID information element, starting from the second octet.
- Decode must enforce conditional presence, the fixed 3-octet width, and the current Remote UE Context entry end.
- Encode must emit exactly 3 octets when the condition holds. It must not treat this as an independent NAS IE or cross the current context boundary.

**Boundary conclusion:** Parent-entry boundary + fixed width. TS 24.554 owns PLMN ID representation semantics; the outer context length bounds consumption. The TS 24.554 edition remains to be pinned.

### 2.15.3 Remote UE ID NAI

- The Remote UE ID in Remote UE Context is preceded by `length_of_remote_ue_id`.
- Remote UE ID type selects the NAI, 64-bit string, or 5GS Mobile Identity branch.
- The NAI branch follows TS 23.003 format; the TS 23.003 edition is not pinned by the TS 24.501 reference.
- Decode must first slice exactly `length_of_remote_ue_id` octets, then perform NAI / UTF-8 semantic parsing.
- Encode must generate NAI contents first, then derive the Remote UE ID length.
- The NAI parser must not read subsequent protocol/address information or optional HPLMN ID.

**Boundary conclusion:** Locally length-delimited. The external specification defines NAI semantics, not offsets of later Remote UE Context fields.

### 2.15.4 Remote UE ID Mobile Identity

- The Mobile Identity branch is also contained within `length_of_remote_ue_id`.
- The Schema defines it as the 5GS Mobile Identity value part from TS 24.501 clause 9.11.3.4, starting at the fourth octet for IMEI / IMEISV.
- This delegates to another NAS value-part structure already defined in the NAS Schema; it is not arbitrary opaque bytes.
- Decode should reuse the 5GS Mobile Identity parsing semantics, but its input must be restricted to the Remote UE ID length slice.
- Encode should reuse the corresponding value-part encoder and verify that the generated length matches `length_of_remote_ue_id`.
- Internal IMEI / IMEISV structure validation and the outer Remote UE Context entry length are contracts at different levels.

**Boundary conclusion:** Locally length-delimited + structure reuse. Prefer Schema type reuse rather than degrading a known NAS structure to opaque bytes.

### 2.15.5 MBS Start Time

- Received MBS Information uses MTI to indicate whether MBS start time is included.
- When the flag indicates inclusion, the field is fixed at 6 octets.
- The Schema delegates its value semantics to octets 2..7 of TS 24.008 clause 10.5.3.9.
- The field has no independent length. Its boundary comes from the presence condition and fixed width.
- Decode must evaluate MTI first, consume exactly 6 octets, and ensure the read remains within the parent IE end.
- Encode must generate 6 octets according to TS 24.008. It must not absorb subsequent timer or security-container bytes into the start time.

**Boundary conclusion:** Conditional presence + fixed width. The external specification owns time-value semantics; NAS Schema conditions and fixed width determine framing.

### 2.15.6 MBS Back-off Timer

- Received MBS Information uses MTI to indicate whether the MBS back-off timer is included.
- When present, it is fixed at 1 octet and uses the octet 3 coding described by TS 24.008 clause 10.5.7.4a.
- It shares the timer-presence rule with MBS Start Time, but the two fields have different widths.
- Decode must consume exactly 1 octet when the corresponding presence flag is set, bounded by the parent IE end.
- Encode must generate 1 octet according to TS 24.008 timer coding.
- The existence of multiple timer types in the external specification does not make this field arbitrarily long.

**Boundary conclusion:** Conditional presence + fixed width. No independent length field is needed.

### 2.15.7 MBS TAI List

- MBS TAI List uses the 5GS Tracking Area Identity List value-part encoding from TS 24.501 clause 9.11.3.9.
- Its internal structure starts with a one-octet contents length, followed by that number of contents octets.
- Contents may contain one or more partial tracking area identity lists.
- Decode must read the one-octet length first, then parse the TAI list within that slice. The parser must not cross the slice boundary.
- Encode must generate the TAI list contents first, then derive the one-octet length.
- The structure is nested in Received MBS Information; the outer IE end remains the final limit.

**Boundary conclusion:** Locally length-delimited. Reuse the already-defined NAS TAI-list semantics; do not reduce it to an external opaque payload.

### 2.15.8 ECS FQDN

- ECS FQDN address contains a one-octet FQDN length followed by the FQDN value.
- FQDN encoding semantics are delegated to TS 23.003 clause 19.4.2.
- Decode must slice exactly `length_of_fqdn_value` octets, then parse FQDN label encoding.
- Encode must generate the FQDN value according to TS 23.003, then derive the one-octet length.
- The outer ECS IE end must also be checked to prevent an inner-length overrun.

**Boundary conclusion:** Locally length-delimited. TS 23.003 owns only FQDN value semantics.

### 2.15.9 ECS Unspecified Address Information

- When ECS address type is unspecified, TS 24.501 table 9.11.4.34.1 passes the remaining fields of that address IE to upper layers.
- The Schema stores the remaining octets in `upper_layer_information` and defines no additional inner length.
- Its boundary is therefore not a field-local length; it is the end of the current ECS address / outer IE.
- Decode must pass all remaining value octets after this branch begins as one opaque slice to the upper layer.
- This branch must be terminal within the current ECS address value. If the same parent layout still needs to parse sibling fields, consume-rest cannot be used directly; an additional protocol-defined boundary must first be established.
- Encode must write the opaque slice back unchanged, without inventing an inner length or attempting to split it.

**Boundary conclusion:** Parent-remainder-delimited (consume-rest). This is a valid delegation pattern, but it must be explicitly marked terminal in the Schema / Runtime so that it cannot cross siblings or absorb unrelated data.

### 2.15.10 ECS Geographical Service Area

- Geographical validity contents consist of a two-octet length followed by the geographical service area.
- Geographical-description format is delegated to TS 23.032; the referenced edition is not pinned.
- Decode must slice by the two-octet length, then parse the geographical description within that slice.
- Encode must generate the geographical description first, then derive the two-octet length.
- The TS 23.032 parser must not cross the slice; the outer ECS IE end remains the final limit.

**Boundary conclusion:** Locally length-delimited. The external specification defines geographical-description semantics; the NAS-local length controls consumption.

### 2.15.11 N3QAI Delegated Parameter Contents

- An N3QAI Parameter consists of an identifier, a one-octet length, and contents.
- For known parameters such as 07H..0DH, the identifier selects the corresponding content format in TS 24.502 table 9.3.1.1-2.
- Unknown identifiers remain bounded by the same one-octet length; the Schema also has an UnknownN3qaiParameterContents branch.
- Decode must first slice by the one-octet length, then select the TS 24.502 parser by identifier. Unknown parameters can be retained within that slice.
- Encode must derive the length from the actual parameter contents.
- The exact TS 24.502 edition is not pinned. Specific identifier semantics and value constraints still require clause-level review, but this does not change ownership of NAS parameter framing.

**Boundary conclusion:** Locally length-delimited. TS 24.502 owns specific parameter-content semantics; the NAS parameter length owns the byte range.

## 2.16 Seventh-batch summary

- Seventh batch: 11/78 completed at the Schema source-contract level; cumulative 69/78, with 9 remaining.
- Six items are explicitly locally length-delimited: Remote UE ID NAI, Remote UE ID Mobile Identity, MBS TAI List, ECS FQDN, ECS Geographical Service Area, and N3QAI parameter contents.
- One item is delimited by the outer Type 6 TLV-E length: ATSSS Container.
- One item is delimited by the parent Remote UE Context entry length plus a fixed 3-octet width: HPLMN ID.
- Two items are delimited by conditional presence plus fixed width: MBS Start Time (6 octets) and MBS Back-off Timer (1 octet).
- One item is delimited by the remaining range of its parent ECS IE: ECS Unspecified Address Information. It must be a terminal branch and uses consume-rest semantics; no later sibling may be parsed from the same value.
- This batch adds an important generic semantic: **ConsumeRest / ParentRemainder**. Unlike explicit Length, Count, or FixedWidth, it explicitly means that the current branch consumes the remaining parent range. Static layout validation must ensure that no later sibling requires parsing after this branch.
- For structure reuse, Remote UE ID Mobile Identity and MBS TAI List both refer to NAS structures already defined. They should not be degraded to opaque bytes merely because the registry labels them delegated.
- GPRS Timer 1/2/3 field notes all say “variable-length”, while each IE metadata definition fixes the value at 1 octet. Together with the Serving PLMN Rate Control mismatch, these are Schema text-consistency issues. Time Duration currently lacks value bounds; all its use sites must be checked to confirm that parent IE framing always supplies a boundary.
- External specification editions still require verification: TS 24.193, TS 24.554, TS 23.003, TS 24.008, TS 23.032, TS 24.502, and the non-specific Release 19 reference to TS 24.301.
- Codec Runtime validation has not been executed in this batch.



## 2.17 Eighth-batch results (items 70–78, final batch)

| Rule / field | Structure | NAS boundary source | Preliminary conclusion |
|---|---|---|---|
| `R-DELEGATED-ADDITIONAL-INFORMATION` | `AdditionalInformation.value` | Type 4 IE one-octet length | Outer-length-delimited; content depends on the LCS application, with no specific external coding specification cited by TS 24.501 |
| `R-DELEGATED-DNN` | `Dnn.value` | Type 4 IE one-octet length | Outer-length-delimited; inner APN label encoding is defined by TS 23.003 §9.1 |
| `R-DELEGATED-EAP-MESSAGE` | `EapMessage.value` | Type 6 IE two-octet length | Outer-length-delimited; EAP also has its own two-octet Packet Length, which must be checked independently |
| `R-DELEGATED-GPRS_TIMER` | `GprsTimer.value` | IE value fixed at 1 octet; Type 3 has no length field, while Type 4 occurrences have a one-octet IE length | Fixed-width; TS 24.008 defines the single-octet timer encoding |
| `R-DELEGATED-GPRS_TIMER2` | `GprsTimer2.value` | IE value fixed at 1 octet | Fixed-width; TS 24.008 defines the single-octet timer encoding |
| `R-DELEGATED-GPRS_TIMER3` | `GprsTimer3.value` | IE value fixed at 1 octet | Fixed-width; TS 24.008 defines the single-octet timer encoding |
| `R-DELEGATED-TIME_DURATION` | `TimeDuration.value` | No actual occurrence found in the current NAS 5GMM / 5GSM message files; the IE definition has no value bounds | Boundary is not closed by current occurrence evidence; do not infer arbitrary consume-rest behavior from the delegated marker |
| `R-DELEGATED-UNAVAILABILITY_INFORMATION` | `UnavailabilityInformation.value` | Type 4 IE one-octet length; value 1..7 octets | Outer-length-delimited; inner semantics delegated to TS 24.301 §9.9.3.69 |
| `R-DELEGATED-UNAVAILABILITY_CONFIGURATION` | `UnavailabilityConfiguration.value` | Type 4 IE one-octet length; value 1..4 octets | Outer-length-delimited; inner semantics delegated to TS 24.301 §9.9.3.70 |

### 2.17.1 Additional Information

- TS 24.501 §9.11.2.1 defines Additional Information as a Type 4 IE.
- The Schema IE metadata sets the value length to 1..255 octets.
- Its coding depends on the LCS application. TS 24.501 does not cite a specific external coding specification or subclause here.
- Decode must first establish a value slice using the Type 4 length, then pass that slice to the LCS application consumer.
- The generic Codec owns IE framing and byte preservation. It must not invent an application-internal structure.
- Encode must generate the application value first, derive the one-octet length, and enforce the 1..255 range.

**Boundary conclusion:** Outer Type 4 length-delimited. The LCS application owns inner semantics; the current specification reference does not establish a generic inner parsing contract.

### 2.17.2 DNN

- TS 24.501 §9.11.2.1B defines DNN as a Type 4 IE with a value length of 1..100 octets.
- The APN structure of DNN is defined by TS 23.003 V19.8.0 §9.1.
- The NAS Type 4 length determines the consumption range of the complete DNN value. Length octets inside APN labels belong to APN encoding and do not replace the NAS IE length.
- Decode must first slice the NAS DNN value, then interpret APN label encoding within that slice.
- Encode must generate the APN value first, then derive the one-octet NAS IE length.
- The APN parser must not cross the DNN slice.

**Boundary conclusion:** Outer Type 4 length-delimited + inner APN structure parsing. DNN is not arbitrary opaque bytes, but NAS framing and APN label semantics must remain separate.

### 2.17.3 EAP Message

- TS 24.501 §9.11.2.2 defines EAP Message as a Type 6 IE with a two-octet NAS length.
- RFC 3748 §4 specifies that an EAP packet itself contains Code, Identifier, a two-octet Length, and Data. The EAP Length counts all octets of the EAP packet itself.
- There are therefore two distinct length contracts:
  1. NAS TLV-E length: bounds the EAP value within the NAS message.
  2. EAP packet Length: bounds the EAP packet itself.
- Decode must first slice by the NAS length. The EAP consumer may read only within that slice and must independently check that the EAP internal Length does not exceed the available octets. The EAP Length cannot replace the NAS IE length.
- RFC 3748 allows link-layer padding outside the EAP Length to be ignored, but NAS IE trailing octets cannot be equated with link-layer padding without protocol evidence. The NAS value slice and its carrying rules remain authoritative.
- The Schema retains the current occurrence-length difference: ordinary TLV-E occurrences use 4..1500; the Relay Authentication Request LV-E table row implies 5..1501. Shared `EapMessage` metadata records the occurrence union 4..1501 and retains the conflict for owner review. This boundary audit does not re-adjudicate that conflict and does not treat 1501 as a universal maximum for every EAP occurrence.

**Boundary conclusion:** NAS outer length-delimited + EAP internal-length consistency check. The two length layers must not be merged or substituted for one another.

### 2.17.4 GPRS Timer / GPRS Timer 2 / GPRS Timer 3

- TS 24.501 §§9.11.2.3, 9.11.2.4, and 9.11.2.5 respectively reference the GPRS Timer, GPRS Timer 2, and GPRS Timer 3 encodings in TS 24.008.
- Each timer value is exactly one octet. NAS Schema IE metadata explicitly sets `value_min_octets=1` and `value_max_octets=1` for all three.
- Actual occurrences are consistent:
  - Type 3 TV occurrences carry no separate length field; the IE value is fixed at one octet.
  - Type 4 TLV occurrences carry a one-octet IE length; the value remains fixed at one octet.
- The field notes in all three common structures say “variable-length octet string value part”, which contradicts the fixed one-octet contract.
- This is a Schema text-consistency defect, not an uncertain wire boundary. Runtime must not use the misleading “variable-length” field notes as a length source.
- The generic Codec should obtain one octet according to NAS occurrence framing. Timer bit-field and timer-unit semantics belong to the corresponding TS 24.008 definitions.

**Boundary conclusion:** Fixed 1 octet. The three misleading notes should be corrected in a later Schema change; this audit does not modify the Schema.

### 2.17.5 Time Duration

- TS 24.501 §9.11.2.19 references TS 24.301 §9.9.3.68.
- The current `TimeDuration` IE definition has neither `value_min_octets` nor `value_max_octets`.
- A search of the current repository files `nas_5gmm.proto` and `nas_5gsm.proto` found no actual message occurrence of `TimeDuration`.
- The available evidence therefore establishes only the IE type definition and external semantic reference. It does not establish an actual NAS use site, IE format, length source, or value-length range.
- Do not infer that Runtime may consume arbitrary parent remainder solely from the external reference or delegated marker.
- Until an actual occurrence is found and its IE format / length source is checked, this item remains **use-site contract not established (NOT ESTABLISHED)** rather than being declared boundary-complete.
- Any future occurrence must obtain its length from explicit NAS framing. A fixed width also requires traceable evidence in the NAS occurrence or referenced specification.

**Boundary conclusion:** Current Schema occurrence evidence is insufficient. This is the only item among the 78 for which the boundary cannot be closed from the message occurrences inspected so far. Use-site evidence is required before upgrading the conclusion.

### 2.17.6 Unavailability Information

- TS 24.501 §9.11.2.20 defines this as a Type 4 IE.
- Schema IE metadata sets the value length to 1..7 octets.
- Inner value semantics reference TS 24.301 §9.9.3.69. The TS 24.501 reference uses a non-specific Release 19 reference, so the exact TS 24.301 edition remains unpinned.
- Decode must establish a bounded slice using the NAS Type 4 length, then pass it to the corresponding semantic consumer.
- The external semantic parser must not cross the current IE value slice.
- Encode must generate the value first, enforce 1..7 octets, and write the NAS IE length.

**Boundary conclusion:** Outer Type 4 length-delimited. NAS framing is explicit; TS 24.301 edition and inner semantics require separate verification.

### 2.17.7 Unavailability Configuration

- TS 24.501 §9.11.2.21 defines this as a Type 4 IE.
- Schema IE metadata sets the value length to 1..4 octets.
- Inner value semantics reference TS 24.301 §9.9.3.70; the exact TS 24.301 edition remains unpinned.
- Decode must establish a bounded slice using the NAS Type 4 length, then pass it to the corresponding semantic consumer.
- The external semantic parser must not cross the current IE value slice.
- Encode must generate the value first, enforce 1..4 octets, and write the NAS IE length.

**Boundary conclusion:** Outer Type 4 length-delimited. NAS framing is explicit; TS 24.301 edition and inner semantics require separate verification.

## 2.18 Overall audit summary for all 78 entries

The eighth batch completes source-contract tracing for the final 9 entries. A total of 78/78 entries have now been inspected against Schema field definitions, containing message structures, and visible parent-boundary sources. However, “78/78 complete” means only that this Schema source-contract inventory has been performed. It does not mean that all external protocol semantics for all 78 entries have been verified, nor that Codec Runtime has been validated.

### 2.18.1 Boundary categories

The 78 entries do not represent 78 different Codec features. Grouped by boundary ownership, they reduce to the following generic categories:

1. **FixedWidth**: field width is explicitly fixed by the protocol or Schema. Examples include one-octet GPRS timers, fixed-width MBS time fields, and fixed-width HPLMN ID.
2. **LengthDelimited**: consumption is bounded by a local or parent length field. Examples include NAS TLV/TLV-E, nested lengths, EAP, and DNN.
3. **CountDelimited**: consumption is bounded by an element count together with the element layout. A count alone does not establish boundaries for variable-length elements.
4. **ParentRemainder / ConsumeRest**: consume the remaining range of the current parent. The field must be proven terminal; no later sibling may be parsed.
5. **ConditionalFixedWidth**: a condition determines whether the field exists, then a fixed width determines its consumption.
6. **DiscriminatorSelected**: a discriminator selects a child structure. Each branch still requires its own provable length or termination condition.
7. **UnknownButBounded**: semantics are unknown, but a parent or local length is known. Raw bytes may be preserved within the bounded slice; protocol semantics determine whether the upper layer discards them.
8. **UnknownBoundary / NotEstablished**: the consumption range cannot be established from current Schema or specification evidence. Child interpretation must stop; the parser must not guess a length or absorb later fields.

These categories can be composed. For example, a discriminator-selected branch can also be length-delimited, and a conditional field can also be fixed-width. They are not mutually exclusive IE-format enums.

### 2.18.2 Contracts required of the generic Codec

- Every parser may consume only the bounded slice granted by its caller.
- On success, a child parser must report its actual consumed length. The parent decides whether complete consumption is required.
- Internal lengths and counts must be checked against boundaries, integer overflow, and configured maxima before reading or allocating.
- Count and Element Layout must be used together; count alone cannot infer boundaries for variable-length elements.
- A discriminator selects a structure but does not provide its length.
- ConsumeRest must be a terminal layout operation. Static checks must reject later siblings that still require parsing.
- Unknown semantics with a known boundary may be preserved as raw bytes within the bounded slice.
- Unknown boundaries must fail closed. The parser must not guess, scan for a byte that resembles a later IEI, or claim byte-exact round-trip.
- Decode and Encode require separate checks. Successful Decode does not prove Encode correctness; round-trip equality does not replace protocol field-semantic review.
- External protocol parsers must not receive access beyond the slice established by NAS.

### 2.18.3 Contracts required from NAS Schema

- IE occurrence format, IEI, length indicator, and value bounds.
- Explicit association between local length/count fields and the content they bound.
- Fixed widths, conditional presence, discriminators, and layout order.
- Parent boundaries and child consumption ranges.
- Separation of unknown / reserved / spare / ignore / discard semantics from wire framing.
- External specification name, edition, clause, and any unpinned-reference status.
- Explicit NOT ESTABLISHED marking where a boundary cannot be determined, rather than hiding a missing contract behind `bytes`.

### 2.18.4 Remaining open items

1. **Time Duration occurrence missing**: no use site was found in the current 5GMM / 5GSM message files, and the IE definition has no value bounds. Confirm whether this is an unused definition, a missing occurrence, or a use in another Schema file.
2. **External specification edition/clause verification**: non-specific Release 19 references to TS 24.301, plus references to TS 24.193, TS 24.554, TS 23.003, TS 24.008, TS 23.032, and TS 24.502, still require edition pinning and verification within their respective semantic scopes.
3. **Schema text consistency**: GPRS Timer 1/2/3 variable-length notes conflict with the fixed one-octet metadata; Serving PLMN Rate Control has a similar issue.
4. **Reuse of known NAS structures**: verify whether known structures such as Remote UE ID Mobile Identity and MBS TAI List can directly reuse existing NAS types, avoiding unnecessary opaque bytes.
5. **EAP dual lengths**: NAS IE length and RFC 3748 EAP packet length must be handled at separate layers; the existing 4..1500 / 5..1501 EAP occurrence difference still requires owner adjudication.
6. **Unknown Packet Filter Component**: an unknown component type does not necessarily have an inferable length. Do not confuse “parent is bounded” with “child component can continue to be parsed”; retain the current fail-closed conclusion.
7. **Runtime capability remains unverified**: this audit did not execute Rust Codec Decode/Encode, boundary-overrun tests, ConsumeRest static-layout checks, or raw-corpus regression.

### 2.18.5 Final audit disposition

**Schema source-contract inventory: 78/78 reviewed.**

**Generic Codec boundary design: ready for a separate design-convergence phase, but this does not establish that the current implementation satisfies all contracts.**

**Implementation gate: NOT PASSED.** Do not claim delegated handling is fully implemented in the generic Codec until the Time Duration use-site question, external specification references, Schema inconsistencies, and positive/negative Runtime tests for each boundary category have been resolved.

This batch changes audit documentation only. NAS Schema, Registry, Rust Runtime, and Lean models were not modified. Codec Runtime validation was not executed. Nothing was merged to `main`.

