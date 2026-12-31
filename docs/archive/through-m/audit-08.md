[Study index](README.md) · [Original lines 463–479](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L463-L479) · Historical evidence only


<a id="nas-review"></a>

### 4.1.8 RV-01–07 · A message traced in both directions

**Design witness · not a runtime result.** Compare [TS 24.501 V19.6.2, pp. 779–780](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=781), figure 9.11.3.32.1, [AuthenticationRequest](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm.proto) and [NasKeySetIdentifier / Abba](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm_ies.proto). Table 8.2.1.1.1 gives the occurrence layout. The first half-octet in a pair occupies the low nibble. Bit positions below start at zero from the most significant bit. The selected structural case excludes optional IEs. §§8.2.1.2–5 still govern actual procedure applicability.

| Source | Proposed IR → plan | AR-D · decode `7E 00 56 0D 02 00 00` |
|---|---|---|
| #1–4 · `nas_message`, `nas` | C4 bounded peek → one MessageEntry. C2/C1 consume the header once. | [0,24) → EPD 126, spare 0, security header type 0, message type 86. |
| #5 `ng_ksi`, #6 `spare_half_octet_2` | Bind source positions to disjoint masks. Preserve source identities despite physical order. | [24,28) spare 0, [28,29) `tsc=true`, [29,32) `nas_key_set_identifier=5`. |
| #7 `abba`, `R-DELEGATED-ABBA` | C3 one-octet L counts V only. A message edge enters Abba. C1 preserves raw content. | L [32,40) = 2, V [40,56) = 00 00. End 56. No claim about external security semantics. |
| #8–10 · 21 TV, 20 TLV, 78 TLV-E (hex) | C6/C4. Preserve three applicability bindings without execution. | RAND, AUTN and EAP absent. No optional bytes consumed. |

- **AR-E.** Start from message identity 86, EPD 126, plain header, zero spare bits, false TSC, identifier 3, two zero ABBA octets and absent options. The fourth octet is `(0 << 3) + 3`. The size of V gives L=2. Require `7E 00 56 03 02 00 00`. An identifier of 8 fails before truncating it to three bits.
- **AR-X.** Compare [the same malformed value at adjacent budgets](audit-15.md#fault-cases). Record both the detection position and charged prefix. No failure commits a partial message.
- **AR-T.** Append `20 10` and sixteen opaque octets. Require T [56,64), L [64,72), V [72,200). For `21` followed by sixteen octets, the corresponding TV ends at 192 without L. The latter is a boundary comparison only. The RAND delegation conflict stays open.
