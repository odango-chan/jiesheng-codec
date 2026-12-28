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
