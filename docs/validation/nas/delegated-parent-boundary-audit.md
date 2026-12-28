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
