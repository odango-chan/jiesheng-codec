# Independent technical review

Date: 2026-12-31

Reviewer: fresh-context AI subagent; no repository files modified.

Scope: the current working tree at HEAD `08f4542` plus uncommitted edits, measured against Language V1 at `324353811ead75630206fa61f230cd9049f1f6ea`, the #7/#39 accepted scope, the current `examples/NAS/` Schema at `7a735abf5101b7697dfbc9a0894f085fdfcf49d1`, and the #54 final candidate `d81f0d287369b4aff1db3630acdd64aa3c27ec20`. It also checked live GitHub state while #44 was merging.

This is an **independent AI review, not an external human review** and not a production-runtime test.

## Findings and dispositions

### Critical / high

None remained after correction. The high-impact issue discovered during review was that #44 had merged into `dev` during the session while the draft still called it an Open Draft. The sources were corrected:

- #44 is now described as merged at `23363551` as a PROPOSED design proposal.
- Actual Python/Rust execution, renderer behaviour and formal discharge remain open; production reader/runtime acceptance is still separate.
- `baseline.md` now records the branch base `7a735ab` and current `dev` at final inspection `eb844ac...`, noting that `examples/NAS/` and the governance files are unchanged across that range.

### Medium / minor

1. **PFCP wording overclaimed #47 acceptance.** The English said full PFCP integration is “deferred to and accepted by #47”; #47 is still open. **Fixed** in both languages to “deferred to #47; acceptance remains pending/open”.
2. **Blanket justification for all 406 implicit overrides.** “The 406 can remain implicit because the relevant contract permits…” was stronger than the evidence. **Fixed:** the carrier retains the 406 overrides, but each site still needs its own contract permitting the observations to merge; the total is not a blanket permission. The chapter already explains the four role groups separately.
3. **“It is not a message field” was factually wrong for `pdu_session_identity`.** The field is a member of a message; it is a scalar field, not a message-typed field. **Fixed** in both exercise answers to “scalar field / not a message-typed field” while retaining the point that the message-member presence exception does not apply.
4. **Four #54 checks attributed to one run.** `baseline.md` now lists the four workflows separately at head `d81f0d28`: Editions carrier study `52944723762`, Layered schema fixture `52944723841`, Documentation integrity `52944723773`, and Jiesheng Rust vs Go POC `52944723886`.
5. **Wrong nibble comment in the educational helper.** `derive_wire.py` said security header was in the high nibble and spare in the low nibble; the Schema and chapters put security header in the low nibble and spare in the high nibble. **Fixed**; the transcript output is unchanged because the example value is 0.
6. **README missing.** The publication README and review records have now been added. Appendix C's reference to the README is valid.
7. **Packet-filter content-length wording.** “Do not add it to the rule length” was ambiguous because the content-length field is part of the list counted by the rule length. **Fixed:** do not add the value a second time; the field and its value are already part of the selected list counted by the rule length.
8. **Exercise line reference.** The PDU session identity line is `examples/NAS/nas_5gsm.proto:437`, not 438. **Fixed** in both languages.
9. **QoS example line ranges.** `examples.md` now uses the actual ranges for RequestedQosRules, QosRule, PacketFilterIdentifiers, PacketFilterList and PacketFilter.
10. **Git IDs and TeX Live wording.** The appendix now says Git commit IDs (SHA-1), not SHA-256, and records TeX Live 2023/Debian with XeTeX `3.141592653-2.6-0.999995` rather than “TeX Live 2024 or newer”.

## Verified as correct

- Authentication Request: ten fields, message type 86/0x56, EPD 126/0x7E; 7-octet no-RAND and 24-octet RAND-present byte strings; security-header/spare and ngKSI/spare nibble ownership; ABBA M LV; RAND O TV 0x21; AUTN O TLV 0x20 with fixed 16 octets; EAP O TLV-E 0x78 with site cap 1500 and type minimum 4; PB field numbers are not IEIs; ABBA's three sites and 0x38 IEI are correct.
- QoS Rules: three message sites and formats; six-operation table; count bounds; create/delete/modification trailer rules; delete rule length 1; rule length counts operation + selected list + trailers; zero-filter create/replace allowed and zero-item add/delete rejected; 25 known component codes and 231 codes without independent width fail closed in the restricted scope; 65536 vs 65535 remains recorded rather than silently resolved.
- Presence: 691 = 638+53; 53 = 5 fixed + 1 measured + 17 selectors + 30 indicators; 406 = 198+98+7+103; 11 Checked-derived remain explicit; 691 observable pairs do not mean 691 mandatory caller assignments; current class values and the 23-line generated-class transcript match.
- Generated-class boundaries: PB bytes are never presented as NAS wire; the 36-byte PB serialization is distinct from 24 NAS octets; scripts do not call Load/Encode/Decode; production runtime remains explicitly outside.
- Error ownership: Load/Decode/Encode inputs, no caller procedure Context, first-error order, failure atomicity, Unsupported vs optional absence, and SEMANTIC_ONLY separation match the frozen Language V1 contract.
- Evidence: 69 proto files, 58 entries and 11 shared files; #54 run `52944723762` and the other three head checks are successful at `d81f0d28`; post-merge run `52968453280` is successful at `7a735ab`; #7 is closed, #39 merged; #8/#46 accepted only within their stated scope; #47/#48 open. The 36-snippet manifest check passes.

## Residual risks

The reviewer did not rerun the generated-class transcript locally because a matching CPython 3.14.7/protobuf 7.37.1 environment was unavailable; it relied on the committed outputs and the successful publication CI run. It checked the 691/406/11 counts against the `nas.py` assertions and #54, not by recomputing all 1,930 descriptors. #54 remains isolation evidence for a carrier, descriptors and generated classes; it does not establish a production loader or runtime.
