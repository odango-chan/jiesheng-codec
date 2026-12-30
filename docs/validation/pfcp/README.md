# PFCP Validation

**RV-07 · Preliminary standards comparison.** No pinned PFCP Schema or conformance claim.

PFCP is the independent second-protocol validation target. Its inventory must be derived from the applicable PFCP standards and a pinned PFCP Schema/source baseline. Do not infer PFCP behavior from NAS metadata or assume that NAS-specific contracts transfer.

## Independent boundary tests

Use [TS 29.244 V18.10.0 §§7.2.2 and 7.2.3](https://www.etsi.org/deliver/etsi_ts/129200_129299/129244/18.10.00_60/ts_129244v181000p.pdf#page=152) as the comparison edition. Coordinates below are octets. Review only structural bounds.

- **PF-H.** Let s be the message start and L the header length-field value. C3 must end at s+4+L. C4 selects the SEID from S. With S=1 and L=12 the session header fits exactly. L=11 cannot contain it. With S=0 and L=4 the node header fits. Neither case certifies a complete message. Encode counts the header suffix as well as the IEs. A payload-only counter is wrong.
- **PF-G.** A known grouped type creates a child scope. C6/C4 iterate children inside C3. Two complete child IEs with body sizes 1 and 2 require a group value length of 11, including both four-octet child headers. With length 10, reject the overrun even if another outer byte exists. Preserve repeated types in encounter order under their group. Never infer grouping from a plausible payload.
- **Open.** Bundled messages need an outer framing decision. The single-message contract must not silently consume the next message. Vendor keys, occurrence conditions, version selection and rejection policies need separate source mappings. No NAS dispatch table or IE policy transfers.

## Planned deliverables

- Pinned PFCP source and Schema provenance.
- Independent message, IE, framing, length, grouping, repetition, and condition inventory.
- Mapping to existing CoreSyntax constructs with explicit assumptions.
- Generic capability gaps and unsupported boundaries.
- Cross-protocol comparison showing which generic contracts are genuinely reusable.
- Reviewable conformance evidence.

The generic design is owned by [Generic Codec Design](../../design/generic-codec/README.md). PFCP-specific findings belong here. No PFCP coverage result is currently claimed.
