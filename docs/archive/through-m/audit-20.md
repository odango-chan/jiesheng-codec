[Study index](README.md) · [Original lines 969–1002](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L969-L1002) · Historical evidence only


<a id="placement-audit"></a>
### 4.1.20 CE-18, Placement and receive tails · PROPOSED

**CE-18 decision.** Apply TS 24.501 V19.6.2 §9.11.3.75 figure .4 and table .1 to the contiguous body after x. Its widths are 1, 3, 1, 3 in order. The possible cumulative ends are 1, 4, 5 and 8. At 5, SD occupies x+2 through x+4 and mapped SST occupies x+5. Note 2 requires a complete SD when started. The position of mapped SST and exact coverage require that start. The no-SD substitution requires both mapped fields and an unassociated serving SD. It does not supply missing input at 5. See [Profile decision](https://github.com/odango-chan/jiesheng-codec/pull/27).

Classify the [v8 SD predicate](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L4976-L5002) as Defective for this case. Preserve the original rule. Its [four message paths](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/schema-paths-v8.csv) start in Configuration Update Command, UE-terminated Deregistration Request, Registration Accept and Registration Reject. Require a reviewed binding with SD for {4,5,8} or explicitly exclude the affected path. At L=5, truncation after four body octets fails even if another byte exists outside the bound. An interior gap cannot use a tail exception.

**Placement.** Rejoined all [ten rules](registry-asn1-v8.csv) to [field numbers and masks](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/placement-vectors.json), reverse references and [layout steps](element-layout-v8.csv). Nine have an ordered suffix after the anchor or its alternatives (23 segments, 26 fields). P09 needs a new explicit sequence for the remaining segment and field. The following rows classify what can be generated once the listed facts are supplied. No rule is cleared for removal.

| ID | Derivable position | Required evidence or restriction |
|---|---|---|
| P01 | Counted filter end, then 0/1/2 octets | [Operation rows](audit-12.md#qos-cases), procedure and direction. Never admit QFI alone. |
| P02 | Successive lengths after c0 | Check 16-octet key before c0, paired nibbles, delegated widths and zero TAI case. |
| P03 | DNN end, then TAI LV | Check each LV locally and bind the nested TAI extent. |
| P04 | S-NSSAI end to block end | UE retention is separate from the physical end. |
| P05 | LCI selects first bound, CAILI selects second LV | Exclude 01. Without LCI, require independent evidence of the final ID before skipping. |
| P06 | One priority octet after S-NSSAI list | Remainder 0 or 1+L with L in 7..112. Verify the list prefix. |
| P07 | DNN, S-NSSAI, TAI in order | Use n+1. Retain the conflicting heading in the [audit](audit-21.md#placement-scope). |
| P08 | Complete S-NSSAI end | Only the declared 0/3 remainder selects absent/timer. |
| P09 | Selected variant end | Supply sequence, 16-octet width and independent uplink SI6LLA check. |
| P10 | Flags end plus 0 or 2 extension octets | Length 1 stops after the identifier. Otherwise HEIPI moves the cursor and PILPI selects the list independently. |

**Local excess.** The five explicit superfluous-octet clauses below were identified in the target chapter 9 text. Each row authorizes only the end of its named contents. Separate the [receive action](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/encoding-rules.md#tail-action) from the computation of that end.

| Length rule in nas_rules.proto | TS figure or table | Required completion before skip |
|---|---|---|
| [CMCI rule](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L7538-L7551) | 9.11.3.51.8 | Timer, type and selected criterion. A spare type discards the rule separately. |
| [SNPN-SI](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L7716-L7729) | 9.11.3.51.9 | CLSI/CLGI and every selected LV. |
| [SNPN-SI-LS](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L7960-L7973) | 9.11.3.51.9A | CLSLSI/CLGLSI and selected LVs. Review the sentence ending in SI despite the LS length and figure. |
| [Extended CAG entry](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L9167-L9180) | 9.11.3.86.1 | Both selected lists. No propagation into either list. |
| [Additional item](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L9418-L9431) | 9.11.3.86.4 | ID, flags and selected validity. SVII=1 discards the item separately. |

For example, with plain length 4 and additional list length 8, a single item of content length 6 with both validity flags clear has one excess octet after its five known octets. Entry content length 21 leaves one more after that list. Consuming both skips at item level crosses a boundary. See [PT-P1–P5](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#placement-proof).
