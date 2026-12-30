# Formal Verification Traceability Ledger

**Status:** initial audit baseline; not an acceptance record  
**Historical reconciliation:** 2026-12-28  
**Authority:** this is the single cross-artifact requirement/theorem ledger required by docs/verification/formal/AGENTS.md. Extend this file; do not create parallel T0–T8/F01–F08 trackers.

## Assurance layer classification (2026-12-30)

Apply [A1–A4](../formal-verification.md#assurance-layers) to the existing rows without changing proof status. T1–T7 abstract claims primarily support A1; per-Profile protocol obligations are A2; T0 and static/optimization preservation subclaims are A3; T8 and concrete code realization of the preceding claims are A4. End-to-end correctness composes these under compatible assumptions. Existing feature-level IDs remain intact. Assign each row a primary layer plus dependent layers, governing version, declared scope, exclusions, observation, and evidence kind. See the assignments immediately below. No authoring-only change blocks Language freeze.

<a id="v1-claims"></a>
### V1 assignments · proposed · 2026-12-30

The table is part of this ledger. Join on **revision + section + original ID**. The two OC series in §§12.14 and 12.42 have five colliding labels. An unqualified OC-P1…OC-P5 is ambiguous. Keep both, including their old references. PT refinements in §§12.13.1–2 and other dependent examples use their parent claims. RV rows also key the original feature table. No row here changes a claim, evidence status or review decision.

* H resolves to this ledger at [#28](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/traceability/TRACEABILITY.md). Read its full row, provenance, limitations and §6.2 crosswalk. The F assignment is a proposed reuse destination only. For T0/T8 see also the [#32 wording](https://github.com/odango-chan/jiesheng-codec/blob/7571f84ce755e4ef913ff89332dc7cd06dcecf6a/docs/verification/formal/traceability/TRACEABILITY.md). Historical unresolved findings retain their severity and disposition.
* J resolves to [#28 §§12.1–45](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md) including §12.3.1. Each row inherits its entire statement, dependencies, observables, scope and falsifier by section and ID. Source evidence is [the pinned examples](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/README.md). Use the corresponding semantics and runtime at that same revision. Proposed obligations only. Any finite witness stays limited to its cited input. No release symbols or implementation proof.
* N resolves to [U1 NI-P1–31](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.md) and its [NAS evidence](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#u1-domain). Scope is the respective pinned experiment, including its direction, delegates, unknowns and intentional revisions. [Run 136](https://github.com/odango-chan/jiesheng-codec/actions/runs/52711541592) is a test of that audit revision. It cannot certify this design or all predicates in a row. No implementation proof. The [separate Profile proposal](https://github.com/odango-chan/jiesheng-codec/blob/8059060a5732399e3f1622b4e6b11f01f21f73c5/docs/design/schema/nas-profile.md) is A2 input only. Neither its options nor a Go outcome define A1.
* Governing review delta is the containing revision with [#33](https://github.com/odango-chan/jiesheng-codec/commit/2fce0fe8cf43a95c0b4556a420582ea41cdea1f8) and [#32](https://github.com/odango-chan/jiesheng-codec/commit/7571f84ce755e4ef913ff89332dc7cd06dcecf6a) alignment. A source pin identifies a proof target, not evidence that its later edits preserve semantics. Revalidate affected rows on adoption. No pending phase is accepted by this table.

**Dependency convention.** The prerequisite column gives the minimum cross-layer dependency. Within A1 require the independent domain and applicable constructor lemmas. A2 checks a specific Profile against independent protocol evidence. A3 needs A1 to preserve a fixed source. Add A2 before claiming preservation of a corrected protocol contract. For a mixed row split off the Profile delta as A2, static specialization as A3, and any concrete implementation claim as A4 even when the row has a different primary home. A4 also needs A2 to claim protocol conformance. T1 static checks belong to A3. All concrete realizations of T0–T7 flow into T8. Propagate changes from each premise to all dependent claims and invalidate only affected scopes. No claim of unchanged coverage follows from unchanged IDs.

| Pin | Section | Existing ID | Primary | Prerequisites | Focus |
|---|---|---|---|---|---|
| H | §2 | T0 | A3 | A1 | S → I → D |
| H | §2 | T1 | A1 | independent domain | abstract WF and rejection |
| H | §2 | T2 | A1 | independent domain | span and mask |
| H | §2 | T3 | A1 | independent domain | composition |
| H | §2 | T4 | A1 | independent domain | rule semantics |
| H | §2 | T5 | A1 | independent domain | Decode |
| H | §2 | T6 | A1 | independent domain | Encode |
| H | §2 | T7 | A1 | independent domain | compatible inverse |
| H | §2 | T8 | A4 | A1 + A3 | source and ABI simulation |
| H | §6.1 | F01 | A1 | independent domain | wire |
| H | §6.1 | F02 | A1 | independent domain | bounds |
| H | §6.1 | F03 | A1 | independent domain | placement |
| H | §6.1 | F04 | A1 | independent domain | conditions |
| H | §6.1 | F05 | A1 | independent domain | repeat |
| H | §6.1 | F06 | A3 | A1 | registry mapping |
| H | §6.1 | F07 | A1 | independent domain | inverse |
| H | §6.1 | F08 | A1 | independent domain | errors and charges |
| H | §3 | FV-AUD-001 | A1 | independent domain | audit finding |
| H | §3 | FV-AUD-002 | A3 | A1 | audit finding |
| H | §3 | FV-AUD-003 | A4 | A1 + A3 | audit finding |
| H | §3 | FV-AUD-004 | A1 | independent domain | audit finding |
| H | §3 | FV-AUD-005 | A1 | independent domain | audit finding |
| H | §3 | FV-AUD-006 | A1 | independent domain | audit finding |
| H | §3 | FV-AUD-007 | A1 | independent domain | audit finding |
| H | §3 | FV-AUD-008 | A3 | A1 | audit finding |
| H | §3 | FV-AUD-009 | A1 | independent domain | audit finding |
| H | §3 | FV-AUD-010 | A4 | A1 + A3 | audit finding |
| J | 12.1 | RV-01 | A1 | independent domain | primitive+layout |
| J | 12.1 | RV-02 | A1 | independent domain | primitive+layout |
| J | 12.1 | RV-03 | A1 | independent domain | primitive+layout |
| J | 12.1 | RV-04 | A1 | independent domain | primitive+layout |
| J | 12.1 | RV-05 | A1 | independent domain | primitive+layout |
| J | 12.1 | RV-06 | A1 | independent domain | primitive+layout |
| J | 12.1 | RV-07 | A3 | A1 | primitive+layout |
| J | 12.2 | RX-P1 | A3 | A1 | recovery |
| J | 12.2 | RX-P2 | A1 | independent domain | recovery |
| J | 12.2 | RX-P3 | A1 | independent domain | recovery |
| J | 12.2 | RX-P4 | A1 | independent domain | recovery |
| J | 12.2 | RX-P5 | A1 | independent domain | recovery |
| J | 12.2 | RX-P6 | A4 | A1 + A3 | recovery |
| J | 12.3 | SP-01 | A3 | A1 | selector |
| J | 12.3 | SP-02 | A1 | independent domain | selector |
| J | 12.3 | SP-03 | A1 | independent domain | selector |
| J | 12.3 | SP-04 | A1 | independent domain | selector |
| J | 12.3 | SP-05 | A1 | independent domain | selector |
| J | 12.3 | SP-06 | A4 | A1 + A3 | selector |
| J | 12.3.1 | REL-P1 | A3 | A1 | row-index |
| J | 12.3.1 | REL-P2 | A3 | A1 | row-index |
| J | 12.3.1 | REL-P3 | A1 | independent domain | row-index |
| J | 12.3.1 | REL-P4 | A1 | independent domain | row-index |
| J | 12.3.1 | REL-P5 | A1 | independent domain | row-index |
| J | 12.3.1 | REL-P6 | A4 | A1 + A3 | row-index |
| J | 12.4 | QC-P1 | A3 | A1 | count |
| J | 12.4 | QC-P2 | A1 | independent domain | count |
| J | 12.4 | QC-P3 | A1 | independent domain | count |
| J | 12.4 | QC-P4 | A1 | independent domain | count |
| J | 12.4 | QC-P5 | A1 | independent domain | count |
| J | 12.4 | QC-P6 | A4 | A1 + A3 | count |
| J | 12.5 | FM-P1 | A3 | A1 | matching |
| J | 12.5 | FM-P2 | A1 | independent domain | matching |
| J | 12.5 | FM-P3 | A1 | independent domain | matching |
| J | 12.5 | FM-P4 | A2 | A1 | matching |
| J | 12.5 | FM-P5 | A2 | A1 | matching |
| J | 12.5 | FM-P6 | A4 | A1 + A3 | matching |
| J | 12.5 | FM-P7 | A2 | A1 | matching |
| J | 12.5 | FM-P8 | A3 | A1 | matching |
| J | 12.6 | SU-P1 | A3 | A1 | support |
| J | 12.6 | SU-P2 | A1 | independent domain | support |
| J | 12.6 | SU-P3 | A1 | independent domain | support |
| J | 12.6 | SU-P4 | A1 | independent domain | support |
| J | 12.6 | SU-P5 | A4 | A1 + A3 | support |
| J | 12.6 | SU-P6 | A2 | A1 | support |
| J | 12.7 | VB-P1 | A3 | A1 | values |
| J | 12.7 | VB-P2 | A1 | independent domain | values |
| J | 12.7 | VB-P3 | A1 | independent domain | values |
| J | 12.7 | VB-P4 | A1 | independent domain | values |
| J | 12.7 | VB-P5 | A1 | independent domain | values |
| J | 12.7 | VB-P6 | A4 | A1 + A3 | values |
| J | 12.8 | ER-P1 | A3 | A1 | failure |
| J | 12.8 | ER-P2 | A1 | independent domain | failure |
| J | 12.8 | ER-P3 | A1 | independent domain | failure |
| J | 12.8 | ER-P4 | A1 | independent domain | failure |
| J | 12.8 | ER-P5 | A1 | independent domain | failure |
| J | 12.8 | ER-P6 | A4 | A1 + A3 | failure |
| J | 12.9 | RA-P1 | A3 | A1 | registry |
| J | 12.9 | RA-P2 | A3 | A1 | registry |
| J | 12.9 | RA-P3 | A3 | A1 | registry |
| J | 12.9 | RA-P4 | A3 | A1 | registry |
| J | 12.9 | RA-P5 | A3 | A1 | registry |
| J | 12.9 | RA-P6 | A2 | A1 | registry |
| J | 12.10 | LC-P1 | A3 | A1 | normalization |
| J | 12.10 | LC-P2 | A3 | A1 | normalization |
| J | 12.10 | LC-P3 | A3 | A1 | normalization |
| J | 12.10 | LC-P4 | A1 | independent domain | normalization |
| J | 12.10 | LC-P5 | A3 | A1 | normalization |
| J | 12.11 | CS-P1 | A3 | A1 | child |
| J | 12.11 | CS-P2 | A1 | independent domain | child |
| J | 12.11 | CS-P3 | A1 | independent domain | child |
| J | 12.11 | CS-P4 | A2 | A1 | child |
| J | 12.11 | CS-P5 | A1 | independent domain | child |
| J | 12.12 | LB-P1 | A3 | A1 | extent |
| J | 12.12 | LB-P2 | A1 | independent domain | extent |
| J | 12.12 | LB-P3 | A1 | independent domain | extent |
| J | 12.12 | LB-P4 | A3 | A1 | extent |
| J | 12.12 | LB-P5 | A1 | independent domain | extent |
| J | 12.13 | PT-P1 | A3 | A1 | placement |
| J | 12.13 | PT-P2 | A1 | independent domain | placement |
| J | 12.13 | PT-P3 | A1 | independent domain | placement |
| J | 12.13 | PT-P4 | A2 | A1 | placement |
| J | 12.13 | PT-P5 | A1 | independent domain | placement |
| J | 12.14 | OC-P1 | A3 | A1 | ordered-composition |
| J | 12.14 | OC-P2 | A3 | A1 | ordered-composition |
| J | 12.14 | OC-P3 | A3 | A1 | ordered-composition |
| J | 12.14 | OC-P4 | A3 | A1 | ordered-composition |
| J | 12.14 | OC-P5 | A3 | A1 | ordered-composition |
| J | 12.15 | MC-P1 | A3 | A1 | form-reduction |
| J | 12.15 | MC-P2 | A3 | A1 | form-reduction |
| J | 12.15 | MC-P3 | A3 | A1 | form-reduction |
| J | 12.15 | MC-P4 | A3 | A1 | form-reduction |
| J | 12.15 | MC-P5 | A3 | A1 | form-reduction |
| J | 12.16 | IR-P1 | A3 | A1 | irreducibility |
| J | 12.16 | IR-P2 | A1 | independent domain | irreducibility |
| J | 12.16 | IR-P3 | A1 | independent domain | irreducibility |
| J | 12.16 | IR-P4 | A1 | independent domain | irreducibility |
| J | 12.16 | IR-P5 | A3 | A1 | irreducibility |
| J | 12.16 | IR-P6 | A1 | independent domain | irreducibility |
| J | 12.17 | CL-P1 | A3 | A1 | parameter-closure |
| J | 12.17 | CL-P2 | A1 | independent domain | parameter-closure |
| J | 12.17 | CL-P3 | A1 | independent domain | parameter-closure |
| J | 12.17 | CL-P4 | A1 | independent domain | parameter-closure |
| J | 12.17 | CL-P5 | A1 | independent domain | parameter-closure |
| J | 12.17 | CL-P6 | A3 | A1 | parameter-closure |
| J | 12.18 | QM-P1 | A3 | A1 | charge-equivalence |
| J | 12.18 | QM-P2 | A3 | A1 | charge-equivalence |
| J | 12.18 | QM-P3 | A3 | A1 | charge-equivalence |
| J | 12.18 | QM-P4 | A3 | A1 | charge-equivalence |
| J | 12.18 | QM-P5 | A1 | independent domain | charge-equivalence |
| J | 12.19 | BR-P1 | A3 | A1 | budget-refinement |
| J | 12.19 | BR-P2 | A3 | A1 | budget-refinement |
| J | 12.19 | BR-P3 | A3 | A1 | budget-refinement |
| J | 12.19 | BR-P4 | A3 | A1 | budget-refinement |
| J | 12.19 | BR-P5 | A3 | A1 | budget-refinement |
| J | 12.20 | PS-P1 | A3 | A1 | scheduling |
| J | 12.20 | PS-P2 | A3 | A1 | scheduling |
| J | 12.20 | PS-P3 | A3 | A1 | scheduling |
| J | 12.20 | PS-P4 | A3 | A1 | scheduling |
| J | 12.20 | PS-P5 | A3 | A1 | scheduling |
| J | 12.20 | PS-P6 | A3 | A1 | scheduling |
| J | 12.21 | ST-P1 | A3 | A1 | plan-sharing |
| J | 12.21 | ST-P2 | A3 | A1 | plan-sharing |
| J | 12.21 | ST-P3 | A3 | A1 | plan-sharing |
| J | 12.21 | ST-P4 | A3 | A1 | plan-sharing |
| J | 12.21 | ST-P5 | A4 | A1 + A3 | plan-sharing |
| J | 12.21 | ST-P6 | A4 | A1 + A3 | plan-sharing |
| J | 12.22 | RP-P1 | A3 | A1 | rule-payload |
| J | 12.22 | RP-P2 | A3 | A1 | rule-payload |
| J | 12.22 | RP-P3 | A3 | A1 | rule-payload |
| J | 12.22 | RP-P4 | A3 | A1 | rule-payload |
| J | 12.22 | RP-P5 | A3 | A1 | rule-payload |
| J | 12.22 | RP-P6 | A3 | A1 | rule-payload |
| J | 12.23 | AV-P1 | A3 | A1 | availability |
| J | 12.23 | AV-P2 | A1 | independent domain | availability |
| J | 12.23 | AV-P3 | A1 | independent domain | availability |
| J | 12.23 | AV-P4 | A1 | independent domain | availability |
| J | 12.23 | AV-P5 | A1 | independent domain | availability |
| J | 12.23 | AV-P6 | A3 | A1 | availability |
| J | 12.24 | DC-P1 | A3 | A1 | dependencies |
| J | 12.24 | DC-P2 | A3 | A1 | dependencies |
| J | 12.24 | DC-P3 | A1 | independent domain | dependencies |
| J | 12.24 | DC-P4 | A1 | independent domain | dependencies |
| J | 12.24 | DC-P5 | A1 | independent domain | dependencies |
| J | 12.24 | DC-P6 | A2 | A1 | dependencies |
| J | 12.25 | PRS-P1 | A3 | A1 | presence |
| J | 12.25 | PRS-P2 | A2 | A1 | presence |
| J | 12.25 | PRS-P3 | A1 | independent domain | presence |
| J | 12.25 | PRS-P4 | A2 | A1 | presence |
| J | 12.25 | PRS-P5 | A2 | A1 | presence |
| J | 12.25 | PRS-P6 | A4 | A1 + A3 | presence |
| J | 12.26 | JS-P1 | A3 | A1 | joint-domain |
| J | 12.26 | JS-P2 | A3 | A1 | joint-domain |
| J | 12.26 | JS-P3 | A1 | independent domain | joint-domain |
| J | 12.26 | JS-P4 | A1 | independent domain | joint-domain |
| J | 12.26 | JS-P5 | A2 | A1 | joint-domain |
| J | 12.26 | JS-P6 | A3 | A1 | joint-domain |
| J | 12.27 | EX-P1 | A3 | A1 | bound-return |
| J | 12.27 | EX-P2 | A1 | independent domain | bound-return |
| J | 12.27 | EX-P3 | A1 | independent domain | bound-return |
| J | 12.27 | EX-P4 | A1 | independent domain | bound-return |
| J | 12.27 | EX-P5 | A1 | independent domain | bound-return |
| J | 12.27 | EX-P6 | A3 | A1 | bound-return |
| J | 12.28 | RB-P1 | A3 | A1 | reconstruction |
| J | 12.28 | RB-P2 | A3 | A1 | reconstruction |
| J | 12.28 | RB-P3 | A3 | A1 | reconstruction |
| J | 12.28 | RB-P4 | A3 | A1 | reconstruction |
| J | 12.28 | RB-P5 | A3 | A1 | reconstruction |
| J | 12.28 | RB-P6 | A4 | A1 + A3 | reconstruction |
| J | 12.29 | SY-P1 | A3 | A1 | object-relations |
| J | 12.29 | SY-P2 | A3 | A1 | object-relations |
| J | 12.29 | SY-P3 | A3 | A1 | object-relations |
| J | 12.29 | SY-P4 | A3 | A1 | object-relations |
| J | 12.29 | SY-P5 | A3 | A1 | object-relations |
| J | 12.29 | SY-P6 | A3 | A1 | object-relations |
| J | 12.30 | IH-P1 | A3 | A1 | inheritance |
| J | 12.30 | IH-P2 | A3 | A1 | inheritance |
| J | 12.30 | IH-P3 | A3 | A1 | inheritance |
| J | 12.30 | IH-P4 | A3 | A1 | inheritance |
| J | 12.30 | IH-P5 | A3 | A1 | inheritance |
| J | 12.30 | IH-P6 | A3 | A1 | inheritance |
| J | 12.31 | PB-P1 | A3 | A1 | descriptor-tooling |
| J | 12.31 | PB-P2 | A3 | A1 | descriptor-tooling |
| J | 12.31 | PB-P3 | A3 | A1 | descriptor-tooling |
| J | 12.31 | PB-P4 | A3 | A1 | descriptor-tooling |
| J | 12.31 | PB-P5 | A3 | A1 | descriptor-tooling |
| J | 12.31 | PB-P6 | A3 | A1 | descriptor-tooling |
| J | 12.32 | BT-P1 | A3 | A1 | masks |
| J | 12.32 | BT-P2 | A3 | A1 | masks |
| J | 12.32 | BT-P3 | A1 | independent domain | masks |
| J | 12.32 | BT-P4 | A1 | independent domain | masks |
| J | 12.32 | BT-P5 | A1 | independent domain | masks |
| J | 12.32 | BT-P6 | A3 | A1 | masks |
| J | 12.33 | SC-P1 | A3 | A1 | scalar-roles |
| J | 12.33 | SC-P2 | A3 | A1 | scalar-roles |
| J | 12.33 | SC-P3 | A3 | A1 | scalar-roles |
| J | 12.33 | SC-P4 | A3 | A1 | scalar-roles |
| J | 12.33 | SC-P5 | A3 | A1 | scalar-roles |
| J | 12.33 | SC-P6 | A3 | A1 | scalar-roles |
| J | 12.34 | RL-P1 | A3 | A1 | rule-keys |
| J | 12.34 | RL-P2 | A3 | A1 | rule-keys |
| J | 12.34 | RL-P3 | A3 | A1 | rule-keys |
| J | 12.34 | RL-P4 | A3 | A1 | rule-keys |
| J | 12.34 | RL-P5 | A3 | A1 | rule-keys |
| J | 12.34 | RL-P6 | A3 | A1 | rule-keys |
| J | 12.35 | FD-P1 | A3 | A1 | field-option |
| J | 12.35 | FD-P2 | A3 | A1 | field-option |
| J | 12.35 | FD-P3 | A3 | A1 | field-option |
| J | 12.35 | FD-P4 | A3 | A1 | field-option |
| J | 12.35 | FD-P5 | A3 | A1 | field-option |
| J | 12.35 | FD-P6 | A3 | A1 | field-option |
| J | 12.36 | BK-P1 | A3 | A1 | count-binding |
| J | 12.36 | BK-P2 | A3 | A1 | count-binding |
| J | 12.36 | BK-P3 | A3 | A1 | count-binding |
| J | 12.36 | BK-P4 | A3 | A1 | count-binding |
| J | 12.36 | BK-P5 | A3 | A1 | count-binding |
| J | 12.36 | BK-P6 | A3 | A1 | count-binding |
| J | 12.37 | RG-P1 | A3 | A1 | source-inversion |
| J | 12.37 | RG-P2 | A3 | A1 | source-inversion |
| J | 12.37 | RG-P3 | A3 | A1 | source-inversion |
| J | 12.37 | RG-P4 | A3 | A1 | source-inversion |
| J | 12.37 | RG-P5 | A3 | A1 | source-inversion |
| J | 12.37 | RG-P6 | A2 | A1 | source-inversion |
| J | 12.38 | LS-P1 | A3 | A1 | list-support |
| J | 12.38 | LS-P2 | A1 | independent domain | list-support |
| J | 12.38 | LS-P3 | A1 | independent domain | list-support |
| J | 12.38 | LS-P4 | A1 | independent domain | list-support |
| J | 12.38 | LS-P5 | A2 | A1 | list-support |
| J | 12.38 | LS-P6 | A3 | A1 | list-support |
| J | 12.39 | CU-P1 | A3 | A1 | selection |
| J | 12.39 | CU-P2 | A3 | A1 | selection |
| J | 12.39 | CU-P3 | A1 | independent domain | selection |
| J | 12.39 | CU-P4 | A1 | independent domain | selection |
| J | 12.39 | CU-P5 | A1 | independent domain | selection |
| J | 12.39 | CU-P6 | A1 | independent domain | selection |
| J | 12.40 | JR-P1 | A3 | A1 | decision-keys |
| J | 12.40 | JR-P2 | A3 | A1 | decision-keys |
| J | 12.40 | JR-P3 | A1 | independent domain | decision-keys |
| J | 12.40 | JR-P4 | A1 | independent domain | decision-keys |
| J | 12.40 | JR-P5 | A2 | A1 | decision-keys |
| J | 12.40 | JR-P6 | A3 | A1 | decision-keys |
| J | 12.41 | OT-P1 | A3 | A1 | open-types |
| J | 12.41 | OT-P2 | A3 | A1 | open-types |
| J | 12.41 | OT-P3 | A1 | independent domain | open-types |
| J | 12.41 | OT-P4 | A1 | independent domain | open-types |
| J | 12.41 | OT-P5 | A2 | A1 | open-types |
| J | 12.41 | OT-P6 | A3 | A1 | open-types |
| J | 12.42 | OC-P1 | A3 | A1 | object-rows |
| J | 12.42 | OC-P2 | A3 | A1 | object-rows |
| J | 12.42 | OC-P3 | A1 | independent domain | object-rows |
| J | 12.42 | OC-P4 | A1 | independent domain | object-rows |
| J | 12.42 | OC-P5 | A1 | independent domain | object-rows |
| J | 12.42 | OC-P6 | A3 | A1 | object-rows |
| J | 12.43 | UB-P1 | A3 | A1 | migration |
| J | 12.43 | UB-P2 | A3 | A1 | migration |
| J | 12.43 | UB-P3 | A3 | A1 | migration |
| J | 12.43 | UB-P4 | A1 | independent domain | migration |
| J | 12.43 | UB-P5 | A1 | independent domain | migration |
| J | 12.43 | UB-P6 | A3 | A1 | migration |
| J | 12.44 | PE-P1 | A3 | A1 | placement-lowering |
| J | 12.44 | PE-P2 | A3 | A1 | placement-lowering |
| J | 12.44 | PE-P3 | A3 | A1 | placement-lowering |
| J | 12.44 | PE-P4 | A1 | independent domain | placement-lowering |
| J | 12.44 | PE-P5 | A3 | A1 | placement-lowering |
| J | 12.44 | PE-P6 | A2 | A1 | placement-lowering |
| J | 12.45 | ES-P1 | A3 | A1 | implicit-layout |
| J | 12.45 | ES-P2 | A3 | A1 | implicit-layout |
| J | 12.45 | ES-P3 | A3 | A1 | implicit-layout |
| J | 12.45 | ES-P4 | A1 | independent domain | implicit-layout |
| J | 12.45 | ES-P5 | A3 | A1 | implicit-layout |
| J | 12.45 | ES-P6 | A2 | A1 | implicit-layout |
| N | NI | NI-P1 | A3 | A1 | entry closure |
| N | NI | NI-P2 | A3 | A1 | call equivalence |
| N | NI | NI-P3 | A1 | independent domain | zero and framing |
| N | NI | NI-P4 | A2 | A1 | directional domain |
| N | NI | NI-P5 | A1 | independent domain | atomicity and rank |
| N | NI | NI-P6 | A4 | A1 + A3 | Python adapter |
| N | NI | NI-P7 | A3 | A1 | extent inference |
| N | NI | NI-P8 | A2 | A1 | sender and receiver revisions |
| N | NI | NI-P9 | A2 | A1 | difference domain |
| N | NI | NI-P10 | A1 | independent domain | occurrence recovery |
| N | NI | NI-P11 | A3 | A1 | typed ownership |
| N | NI | NI-P12 | A1 | independent domain | phase termination |
| N | NI | NI-P13 | A1 | independent domain | bounded recovery |
| N | NI | NI-P14 | A3 | A1 | lowering correspondence |
| N | NI | NI-P15 | A1 | independent domain | single publication |
| N | NI | NI-P16 | A2 | A1 | procedure independence |
| N | NI | NI-P17 | A1 | independent domain | ordered list projection |
| N | NI | NI-P18 | A1 | independent domain | nested rollback |
| N | NI | NI-P19 | A1 | independent domain | logical usage |
| N | NI | NI-P20 | A1 | independent domain | type coverage |
| N | NI | NI-P21 | A1 | independent domain | sender measure |
| N | NI | NI-P22 | A1 | independent domain | receiver bounds |
| N | NI | NI-P23 | A3 | A1 | erasure vs substitution |
| N | NI | NI-P24 | A1 | independent domain | extent feasibility |
| N | NI | NI-P25 | A1 | independent domain | count and remainder |
| N | NI | NI-P26 | A2 | A1 | role-specific recovery |
| N | NI | NI-P27 | A3 | A1 | fixed Profile equivalence |
| N | NI | NI-P28 | A1 | independent domain | unique object row |
| N | NI | NI-P29 | A3 | A1 | constraint elimination |
| N | NI | NI-P30 | A1 | independent domain | retained count |
| N | NI | NI-P31 | A3 | A1 | Profile substitution |

See [the A4 binding requirements](../../../design/generic-codec/rust-runtime.md#v1-source) and [composition audit](../../../design/generic-codec/grammar-coverage.md#v1-checks). The source pin, section and ID are mandatory for a review or test claiming one of these obligations.

<a id="codec-review"></a>

## Feature review · 2026-12-29 · PROPOSED

[Review brief](../../../design/schema/language-implementation-proof.md) · [中文评审入口](../../../design/schema/language-implementation-proof.zh-CN.md) · [Source baseline](../../../../examples/README.md)

Scope for every row is the design delta against [dev 9b825fa](https://github.com/odango-chan/jiesheng-codec/commit/9b825fa3c61c2a7cc7b39a11663bb8852c2178a5). The exact review revision is the containing Git commit. These are proposed obligations. Every row has Lean status NOT_MODELED for the new contract, Rust status NOT_IMPLEMENTED, runtime CI NOT_RUN and independent review PENDING. Existing historical evidence below retains its original scope. No historical theorem or finding changes status.

**Reading key** · [L](../../../design/schema/language-design.md), [V](../../../design/schema/type-system.md), [E](../../../design/schema/encoding-rules.md), [K](../../../design/schema/compilation-design.md), [M](../../../design/schema/semantic-contracts.md). The middle column indexes M by section. Bind the same RV identifier to the [matrix §6.4](../../../design/generic-codec/grammar-coverage.md), [Rust §10](../../../design/generic-codec/rust-runtime.md) and [proof task §12.1](../formal-verification.md). Each matrix row is a positive/negative test specification. T0/T1 apply to all bindings, T5/T6 to each direction and T8 to each Rust responsibility. Apply T7 only after proving domain compatibility.

| ID | Source | IR → bound semantics | Proposed Rust responsibility | Local dependency | Additional witnesses |
|---|---|---|---|---|---|
| RV-01 | V §§1–2 · BOOLEAN, INTEGER, ENUMERATED, BIT STRING, OCTET STRING | C1 typed width/order → checked field §4.2 | `wire::take`, `wire::put` | T2 | NAS-R07, WIRE-001–020, AR-D/E |
| RV-02 | E §6 · LENGTH, BOUNDARY | C3, message edges → checked origin and return §4.4, §4.9, §§6–7 | `Cursor`, `BitWriter`, `BudgetState` | T2/T3/T4/T5/T6/T8 | NAS-R07, NAS-R08, AR-X, LD-B, PF-H |
| RV-03 | V §1, E §7 · CONDITION | C4 → indexed facts §1.6, §4.6 | `rules::resolve`, `FactEnv` | T4 | NAS-R05, LD-F, AR-D |
| RV-04 | V §3, E §7 · SEQUENCE, R8 | C2 → exit checks §§4.3–4.3.2 | `layout::finish` | T3/T4 | NAS-R05, NAS §4.1.9, LD-F |
| RV-05 | E §6 · SEQUENCE OF, COUNT | C6 → occurrence and count §§4.7–4.7.2 | `layout::repeat` | T3/T4 | NAS-R01, NAS-R04, NAS-R05, NAS-R07, NAS-R08, PM-X, NN-P/X, PF-G |
| RV-06 | E §5 · CHOICE, oneof | C4 → typed key and span §4.5 | `layout::select` | T3/T4 | NAS-R02/R03, NN-P/X, LD-B |
| RV-07 | L §2, K §§9.1, 9.6–9.7 · profile bindings | C1–C4 and C6 composition, C1 bytes, message edges, C10, entry C4 → ownership and dispatch §§4.8–4.12 | `descriptor::read`, `load::lower`, `plan::bind`, `plan::dispatch`, `adapter::handoff` | T0–T8 | NAS-R06, NAS-R07, NAS-R08, LD-U, LD-V, LD-P/X/D, AR-T, P01–P10 |

[WIRE](../../../design/generic-codec/wire-primitives-design.md) · [AR, PM and R8](../../../validation/nas/nas-schema-mapping.md#nas-review) · [P01–P10](../../../validation/nas/placement-vectors.json) · [NN](../../../validation/newnas/README.md) · [PF](../../../validation/pfcp/README.md). Use the full ID as the join key. A suffix sequence such as NN-P/X refers to NN-P and NN-X. Record future review and execution evidence under §4 below.

**ST-P1–P6 · PROPOSED / 提案** · [Storage](../../../design/schema/semantic-contracts.md#storage-contract) / [存储](../../../design/schema/semantic-contracts.zh-CN.md#storage-contract) · [Load](../../../design/schema/compilation-design.md#ld-storage) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-storage) · [Counting](../../../design/generic-codec/grammar-coverage.md#storage-count) / [计数](../../../design/generic-codec/grammar-coverage.zh-CN.md#storage-count) · [Records](../../../design/generic-codec/rust-runtime.md#storage-runtime) / [记录](../../../design/generic-codec/rust-runtime.zh-CN.md#storage-runtime) · [NAS](../../../validation/nas/nas-schema-mapping.md#storage-nas) / [清单](../../../validation/nas/nas-schema-mapping.zh-CN.md#storage-nas) · [Proof](../formal-verification.md#storage-proof) / [证明](../formal-verification.zh-CN.md#storage-proof)

**RP-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#residual-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#residual-contract) · [Load](../../../design/schema/compilation-design.md#ld-residual) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-residual) · [Accounting](../../../design/generic-codec/grammar-coverage.md#residual-count) / [计量](../../../design/generic-codec/grammar-coverage.zh-CN.md#residual-count) · [Records](../../../design/generic-codec/rust-runtime.md#residual-runtime) / [记录](../../../design/generic-codec/rust-runtime.zh-CN.md#residual-runtime) · [Proof](../formal-verification.md#residual-proof) / [证明](../formal-verification.zh-CN.md#residual-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#residual-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#residual-nas)

**AV-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#availability-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#availability-contract) · [Load](../../../design/schema/compilation-design.md#ld-availability) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-availability) · [Accounting](../../../design/generic-codec/grammar-coverage.md#availability-count) / [计量](../../../design/generic-codec/grammar-coverage.zh-CN.md#availability-count) · [Records](../../../design/generic-codec/rust-runtime.md#availability-runtime) / [记录](../../../design/generic-codec/rust-runtime.zh-CN.md#availability-runtime) · [Proof](../formal-verification.md#availability-proof) / [证明](../formal-verification.zh-CN.md#availability-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#availability-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#availability-nas)

**ES-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#es-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#es-contract) · [Load](../../../design/schema/compilation-design.md#es-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#es-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#es-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#es-runtime) · [Proof](../formal-verification.md#es-proof) / [证明](../formal-verification.zh-CN.md#es-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#es-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#es-nas) · [905](../../../validation/nas/sequence-steps-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52672773656)

**PE-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#pe-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#pe-contract) · [Load](../../../design/schema/compilation-design.md#pe-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#pe-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#pe-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#pe-runtime) · [Proof](../formal-verification.md#pe-proof) / [证明](../formal-verification.zh-CN.md#pe-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#pe-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#pe-nas) · [24](../../../validation/nas/choice-recovery-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52670184563)

**UB-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#ub-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#ub-contract) · [Load](../../../design/schema/compilation-design.md#ub-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#ub-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#ub-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#ub-runtime) · [Proof](../formal-verification.md#ub-proof) / [证明](../formal-verification.zh-CN.md#ub-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#ub-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#ub-nas) · [59](../../../validation/nas/choice-bindings-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52666976690)

**OC-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#oc-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#oc-contract) · [Load](../../../design/schema/compilation-design.md#oc-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#oc-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#oc-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#oc-runtime) · [Proof](../formal-verification.md#oc-proof) / [证明](../formal-verification.zh-CN.md#oc-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#oc-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#oc-nas) · [57](../../../validation/nas/choice-cases-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52664308788)

**OT-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#ot-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#ot-contract) · [Load](../../../design/schema/compilation-design.md#ot-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#ot-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#ot-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#ot-runtime) · [Proof](../formal-verification.md#ot-proof) / [证明](../formal-verification.zh-CN.md#ot-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#ot-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#ot-nas) · [35](../../../validation/nas/choice-sources-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52661623232)

**JR-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#jr-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#jr-contract) · [Load](../../../design/schema/compilation-design.md#jr-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#jr-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#jr-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#jr-runtime) · [Proof](../formal-verification.md#jr-proof) / [证明](../formal-verification.zh-CN.md#jr-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#jr-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#jr-nas) · [35](../../../validation/nas/choice-joint-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52658875276)

**CU-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#cu-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#cu-contract) · [Load](../../../design/schema/compilation-design.md#cu-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#cu-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#cu-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#cu-runtime) · [Proof](../formal-verification.md#cu-proof) / [证明](../formal-verification.zh-CN.md#cu-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#cu-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#cu-nas) · [154](../../../validation/nas/choices-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52655922525)

**LS-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#rp-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#rp-contract) · [Load](../../../design/schema/compilation-design.md#rp-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#rp-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#rp-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#rp-runtime) · [Proof](../formal-verification.md#rp-proof) / [证明](../formal-verification.zh-CN.md#rp-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#rp-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#rp-nas) · [94](../../../validation/nas/repeated-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52653533018)

**RG-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#rg-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#rg-contract) · [Load](../../../design/schema/compilation-design.md#rg-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#rg-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#rg-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#rg-runtime) · [Proof](../formal-verification.md#rg-proof) / [证明](../formal-verification.zh-CN.md#rg-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#rg-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#rg-nas) · [833](../../../validation/nas/registry-targets-v8.csv) · [34](../../../validation/nas/list-size-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52645471913)

**BK-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#keys-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#keys-contract) · [Load](../../../design/schema/compilation-design.md#keys-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#keys-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#keys-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#keys-runtime) · [Proof](../formal-verification.md#keys-proof) / [证明](../formal-verification.zh-CN.md#keys-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#keys-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#keys-nas) · [250 + 4](../../../validation/nas/binding-options-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52641929959)

**FD-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#field-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#field-contract) · [Load](../../../design/schema/compilation-design.md#field-load) / [加载](../../../design/schema/compilation-design.zh-CN.md#field-load) · [Runtime](../../../design/generic-codec/rust-runtime.md#field-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#field-runtime) · [Proof](../formal-verification.md#field-proof) / [证明](../formal-verification.zh-CN.md#field-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#field-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#field-nas) · [230](../../../validation/nas/field-options-v8.csv) · [CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52637980546)

**RL-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#rel-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#rel-contract) · [Load](../../../design/schema/compilation-design.md#ld-rel) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-rel) · [Runtime](../../../design/generic-codec/rust-runtime.md#rel-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#rel-runtime) · [Proof](../formal-verification.md#rel-proof) / [证明](../formal-verification.zh-CN.md#rel-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#rel-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#rel-nas)

**SC-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#scalar-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#scalar-contract) · [Load](../../../design/schema/compilation-design.md#ld-scalar) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-scalar) · [Runtime](../../../design/generic-codec/rust-runtime.md#scalar-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#scalar-runtime) · [Proof](../formal-verification.md#scalar-proof) / [证明](../formal-verification.zh-CN.md#scalar-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#scalar-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#scalar-nas)

**BT-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#bit-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#bit-contract) · [Load](../../../design/schema/compilation-design.md#ld-bit) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-bit) · [Runtime](../../../design/generic-codec/rust-runtime.md#bit-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#bit-runtime) · [Proof](../formal-verification.md#bit-proof) / [证明](../formal-verification.zh-CN.md#bit-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#bit-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#bit-nas)

**PB-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#surface-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#surface-contract) · [Load](../../../design/schema/compilation-design.md#ld-surface) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-surface) · [Runtime](../../../design/generic-codec/rust-runtime.md#surface-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#surface-runtime) · [Proof](../formal-verification.md#surface-proof) / [证明](../formal-verification.zh-CN.md#surface-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#surface-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#surface-nas)

**IH-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#inherit-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#inherit-contract) · [Load](../../../design/schema/compilation-design.md#ld-inherit) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-inherit) · [Runtime](../../../design/generic-codec/rust-runtime.md#inherit-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#inherit-runtime) · [Proof](../formal-verification.md#inherit-proof) / [证明](../formal-verification.zh-CN.md#inherit-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#inherit-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#inherit-nas)

**SY-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#syntax-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#syntax-contract) · [Load](../../../design/schema/compilation-design.md#ld-syntax) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-syntax) · [Runtime](../../../design/generic-codec/rust-runtime.md#syntax-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#syntax-runtime) · [Proof](../formal-verification.md#syntax-proof) / [证明](../formal-verification.zh-CN.md#syntax-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#syntax-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#syntax-nas)

**RB-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#rebuild-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#rebuild-contract) · [Load](../../../design/schema/compilation-design.md#ld-rebuild) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-rebuild) · [Runtime](../../../design/generic-codec/rust-runtime.md#rebuild-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#rebuild-runtime) · [Proof](../formal-verification.md#rebuild-proof) / [证明](../formal-verification.zh-CN.md#rebuild-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#rebuild-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#rebuild-nas)

**EX-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#extent-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#extent-contract) · [Load](../../../design/schema/compilation-design.md#ld-extent) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-extent) · [Runtime](../../../design/generic-codec/rust-runtime.md#extent-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#extent-runtime) · [Proof](../formal-verification.md#extent-proof) / [证明](../formal-verification.zh-CN.md#extent-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#extent-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#extent-nas)

**JS-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#joint-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#joint-contract) · [Load](../../../design/schema/compilation-design.md#ld-joint) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-joint) · [Runtime](../../../design/generic-codec/rust-runtime.md#joint-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#joint-runtime) · [Proof](../formal-verification.md#joint-proof) / [证明](../formal-verification.zh-CN.md#joint-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#joint-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#joint-nas)

**PRS-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#presence-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#presence-contract) · [Load](../../../design/schema/compilation-design.md#ld-presence) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-presence) · [Runtime](../../../design/generic-codec/rust-runtime.md#presence-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#presence-runtime) · [Proof](../formal-verification.md#presence-proof) / [证明](../formal-verification.zh-CN.md#presence-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#presence-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#presence-nas)

**DC-P1–P6 · PROPOSED / 提案** · [Semantics](../../../design/schema/semantic-contracts.md#cycles-contract) / [语义](../../../design/schema/semantic-contracts.zh-CN.md#cycles-contract) · [Load](../../../design/schema/compilation-design.md#ld-cycles) / [加载](../../../design/schema/compilation-design.zh-CN.md#ld-cycles) · [Accounting](../../../design/generic-codec/grammar-coverage.md#cycles-count) / [计量](../../../design/generic-codec/grammar-coverage.zh-CN.md#cycles-count) · [Records](../../../design/generic-codec/rust-runtime.md#cycles-runtime) / [记录](../../../design/generic-codec/rust-runtime.zh-CN.md#cycles-runtime) · [Proof](../formal-verification.md#cycles-proof) / [证明](../formal-verification.zh-CN.md#cycles-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#cycles-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#cycles-nas)

**PS-P1–P6 · PROPOSED / 提案** · [Selection](../../../design/schema/compilation-design.md#ld-schedule) / [选型](../../../design/schema/compilation-design.zh-CN.md#ld-schedule) · [Simulation](../../../design/schema/semantic-contracts.md#schedule-contract) / [模拟](../../../design/schema/semantic-contracts.zh-CN.md#schedule-contract) · [Storage](../../../design/generic-codec/grammar-coverage.md#schedule-size) / [空间](../../../design/generic-codec/grammar-coverage.zh-CN.md#schedule-size) · [Runtime](../../../design/generic-codec/rust-runtime.md#schedule-runtime) / [执行](../../../design/generic-codec/rust-runtime.zh-CN.md#schedule-runtime) · [NAS](../../../validation/nas/nas-schema-mapping.md#schedule-nas) / [对照](../../../validation/nas/nas-schema-mapping.zh-CN.md#schedule-nas) · [Proof](../formal-verification.md#schedule-proof) / [证明](../formal-verification.zh-CN.md#schedule-proof)

**BR-P1–P5 · PROPOSED / 提案** · [Cost version](../../../design/schema/semantic-contracts.md#budget-contract) / [成本版本](../../../design/schema/semantic-contracts.zh-CN.md#budget-contract) · [Decision](../../../design/generic-codec/grammar-coverage.md#budget-choice) / [裁决](../../../design/generic-codec/grammar-coverage.zh-CN.md#budget-choice) · [Load](../../../design/schema/compilation-design.md#ld-budget) / [准入](../../../design/schema/compilation-design.zh-CN.md#ld-budget) · [Runtime](../../../design/generic-codec/rust-runtime.md#budget-runtime) / [运行合同](../../../design/generic-codec/rust-runtime.zh-CN.md#budget-runtime) · [Reconstruction](../../../validation/nas/nas-schema-mapping.md#budget-audit) / [重建](../../../validation/nas/nas-schema-mapping.zh-CN.md#budget-audit) · [Proof](../formal-verification.md#budget-proof) / [证明](../formal-verification.zh-CN.md#budget-proof)

**QM-P1–P5 · PROPOSED / 提案** · [Metrics](../../../design/generic-codec/grammar-coverage.md#measurement) / [指标](../../../design/generic-codec/grammar-coverage.zh-CN.md#measurement) · [Derivation](../../../design/schema/compilation-design.md#ld-quant) / [推导](../../../design/schema/compilation-design.zh-CN.md#ld-quant) · [NAS](../../../validation/nas/nas-schema-mapping.md#quant-nas) / [计量](../../../validation/nas/nas-schema-mapping.zh-CN.md#quant-nas) · [Proof](../formal-verification.md#quant-proof) / [证明](../formal-verification.zh-CN.md#quant-proof)

**CL-P1–P6 · PROPOSED / 提案** · [Domains](../../../design/schema/semantic-contracts.md#closure) / [参数域](../../../design/schema/semantic-contracts.zh-CN.md#closure) · [Load](../../../design/schema/compilation-design.md#ld-param) / [准入](../../../design/schema/compilation-design.zh-CN.md#ld-param) · [Proof](../formal-verification.md#closure-proof) / [证明](../formal-verification.zh-CN.md#closure-proof) · [Cost](../../../design/generic-codec/grammar-coverage.md#complexity-audit) / [成本](../../../design/generic-codec/grammar-coverage.zh-CN.md#complexity-audit)

**IR-P1–P6 · PROPOSED / 提案** · [Reduction](../../../design/schema/semantic-contracts.md#basis) / [构造精简](../../../design/schema/semantic-contracts.zh-CN.md#basis) · [Admission](../../../design/schema/compilation-design.md#ld-basis) / [准入](../../../design/schema/compilation-design.zh-CN.md#ld-basis) · [Proof](../formal-verification.md#basis-proof) / [证明](../formal-verification.zh-CN.md#basis-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#basis-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#basis-nas)

**MC-P1–P5 · PROPOSED / 提案** · [Six forms](../../../design/schema/semantic-contracts.md#minimal-core) / [六类构造](../../../design/schema/semantic-contracts.zh-CN.md#minimal-core) · [Runtime](../../../design/generic-codec/rust-runtime.md#minimal-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#minimal-runtime) · [Proof plan](../formal-verification.md#minimal-proof) / [证明方案](../formal-verification.zh-CN.md#minimal-proof) · [NAS](../../../validation/nas/nas-schema-mapping.md#minimal-nas) / [实例](../../../validation/nas/nas-schema-mapping.zh-CN.md#minimal-nas)

**OC-P1–P5 · PROPOSED / 提案** · [Composition](../../../design/schema/semantic-contracts.md#six-layout) / [组合](../../../design/schema/semantic-contracts.zh-CN.md#six-layout) · [Runtime](../../../design/generic-codec/rust-runtime.md#ordered-runtime) / [运行时](../../../design/generic-codec/rust-runtime.zh-CN.md#ordered-runtime) · [Proof plan](../formal-verification.md#six-proof) / [证明方案](../formal-verification.zh-CN.md#six-proof)

**P01–P10 · PT-P1–P5 · PROPOSED / 提案** · [49 branches](../../../validation/nas/placement-admission-v8.csv) · [Audit](../../../validation/nas/nas-schema-mapping.md#placement-matrix) / [审计](../../../validation/nas/nas-schema-mapping.zh-CN.md#placement-matrix) · [Retirement](../../../design/schema/compilation-design.md#placement-retirement) / [退役条件](../../../design/schema/compilation-design.zh-CN.md#placement-retirement) · [Proof plan](../formal-verification.md#matrix-proof) / [证明方案](../formal-verification.zh-CN.md#matrix-proof)

**P07 / P09 / P05 · PT-P1–P5 · PROPOSED / 提案** · [Scope](../../../validation/nas/nas-schema-mapping.md#placement-scope) / [范围](../../../validation/nas/nas-schema-mapping.zh-CN.md#placement-scope) · [Split](../../../design/schema/semantic-contracts.md#residual-split) / [分界](../../../design/schema/semantic-contracts.zh-CN.md#residual-split) · [Witnesses](../formal-verification.md#placement-scope-proof) / [见证](../formal-verification.zh-CN.md#placement-scope-proof)

**PT-P1–P5 · PROPOSED / 提案** · [Audit](../../../validation/nas/nas-schema-mapping.md#placement-audit) / [审计](../../../validation/nas/nas-schema-mapping.zh-CN.md#placement-audit) · [LD-PT](../../../design/schema/compilation-design.md#ld-placement) / [准入](../../../design/schema/compilation-design.zh-CN.md#ld-placement) · [Proof plan](../formal-verification.md#placement-proof) / [证明方案](../formal-verification.zh-CN.md#placement-proof)

**LENGTH / COUNT / BOUNDARY · LB-P1–P5 · PROPOSED.** [Audit](../../../validation/nas/nas-schema-mapping.md#extent-audit) · [Binding](../../../design/schema/language-design.md#extent-binding) · [Invariant](../../../design/schema/semantic-contracts.md#extent-invariant) · [LD-LB](../../../design/schema/compilation-design.md#ld-extent) · [Proof plan](../formal-verification.md#extent-proof). Track CE-18 and release review separately.

**LENGTH / COUNT / BOUNDARY · LB-P1–P5 · 提案。** [审计](../../../validation/nas/nas-schema-mapping.zh-CN.md#extent-audit) · [绑定](../../../design/schema/language-design.zh-CN.md#extent-binding) · [不变量](../../../design/schema/semantic-contracts.zh-CN.md#extent-invariant) · [LD-LB](../../../design/schema/compilation-design.zh-CN.md#ld-extent) · [证明方案](../formal-verification.zh-CN.md#extent-proof)。单独跟踪 CE-18 及版本复核。

**CHILD_SCOPE · CS-P1–P5 · PROPOSED.** [28 sites](../../../validation/nas/child-scope-v8.csv) · [Audit](../../../validation/nas/nas-schema-mapping.md#child-scope-audit) · [Return](../../../design/schema/semantic-contracts.md#child-return) · [LD-CS](../../../design/schema/compilation-design.md#ld-child-scope) · [Proof plan](../formal-verification.md#child-scope-proof). TAI, SOR and delegated boundaries remain open.

**CHILD_SCOPE · CS-P1–P5 · 提案。** [28 个位置](../../../validation/nas/child-scope-v8.csv) · [审计](../../../validation/nas/nas-schema-mapping.zh-CN.md#child-scope-audit) · [返回](../../../design/schema/semantic-contracts.zh-CN.md#child-return) · [LD-CS](../../../design/schema/compilation-design.zh-CN.md#ld-child-scope) · [证明方案](../formal-verification.zh-CN.md#child-scope-proof)。TAI、SOR 及委托边界仍待裁决。

**R2/R6 · LC-P1–P5 · PROPOSED.** [205 layouts](../../../validation/nas/element-layout-v8.csv) · [28 counts](../../../validation/nas/count-v8.csv) · [Audit](../../../validation/nas/nas-schema-mapping.md#layout-count-audit) · [Projection](../../../design/schema/encoding-rules.md#layout-recovery) · [LD-LC](../../../design/schema/compilation-design.md#ld-layout-recovery) · [Proof plan](../formal-verification.md#layout-count-proof). URSP zero and N3QAI width need review.

**R2/R6 · LC-P1–P5 · 提案。** [205 条布局](../../../validation/nas/element-layout-v8.csv) · [28 条计数](../../../validation/nas/count-v8.csv) · [审计](../../../validation/nas/nas-schema-mapping.zh-CN.md#layout-count-audit) · [投影](../../../design/schema/encoding-rules.zh-CN.md#layout-recovery) · [LD-LC](../../../design/schema/compilation-design.zh-CN.md#ld-layout-recovery) · [证明方案](../formal-verification.zh-CN.md#layout-count-proof)。URSP 零值和 N3QAI 位宽待复核。

**Registry v8 · RA-P1–P6 · PROPOSED.** [833 IDs](../../../validation/nas/registry-asn1-v8.csv) · [Classification](../../../validation/nas/nas-schema-mapping.md#registry-asn1) · [Language](../../../design/schema/language-design.md#registry-derivation) · [Load](../../../design/schema/compilation-design.md#ld-registry) · [Proof plan](../formal-verification.md#registry-proof). Finite comparisons only. Independent review pending.

**Registry v8 · RA-P1–P6 · 提案。** [833 个 ID](../../../validation/nas/registry-asn1-v8.csv) · [分类](../../../validation/nas/nas-schema-mapping.zh-CN.md#registry-asn1) · [语言](../../../design/schema/language-design.zh-CN.md#registry-derivation) · [加载](../../../design/schema/compilation-design.zh-CN.md#ld-registry) · [证明方案](../formal-verification.zh-CN.md#registry-proof)。仅有有限对照。待独立评审。

**NAS-R01 · RV-02/03/05/07 · PROPOSED · independent re-review pending.** [Finding #29](https://github.com/odango-chan/jiesheng-codec/pull/29) · [NAS binding #27](https://github.com/odango-chan/jiesheng-codec/pull/27) · E §6.1 → [LD-R](../../../design/schema/compilation-design.md#ld-r) → [C3/C4/C6](../../../design/schema/semantic-contracts.md#receive-policy) → [Rust §10.2.1](../../../design/generic-codec/rust-runtime.md#rx-frame) → [RX-P1–RX-P6](../formal-verification.md#rx-proof) → [RX-01–RX-10](../../../validation/nas/nas-schema-mapping.md#rx-cases). Track physical ranks, effective facts, diagnostics and charged intervals. Lean NOT_MODELED · Rust NOT_IMPLEMENTED · runtime NOT_RUN.

**NAS-R01 · RV-02/03/05/07 · 提案 · 待独立复审。** 同一条记录的中文入口为[接收语义](../../../design/schema/semantic-contracts.zh-CN.md#receive-policy)、[Rust 检查点](../../../design/generic-codec/rust-runtime.zh-CN.md#rx-frame)、[证明任务](../formal-verification.zh-CN.md#rx-proof)和[验证判据](../../../validation/nas/nas-schema-mapping.zh-CN.md#rx-cases)。核对物理名次、有效事实、诊断及计费区间。未建模、未实现、未运行生产验证。

**NAS-R02 · RV-01/03/04/06 · NAS-R03 · RV-02/03/05/06/07 · PROPOSED** · [#29](https://github.com/odango-chan/jiesheng-codec/pull/29) · [Profile #27](https://github.com/odango-chan/jiesheng-codec/pull/27) · v8 @ 9b825fa3c61c2a7cc7b39a11663bb8852c2178a5

- [Key](../../../design/schema/semantic-contracts.md#choice-key) → [LD-S](../../../design/schema/compilation-design.md#ld-s) → [Rust](../../../design/generic-codec/rust-runtime.md#selector-frame) → [SP-01–06 · T0–T8](../formal-verification.md#selector-proof) → [SC cases](../../../validation/nas/nas-schema-mapping.md#selector-cases). Static checks only. Source correction, proof and re-review pending.
- [选择键](../../../design/schema/semantic-contracts.zh-CN.md#choice-key) → [LD-S](../../../design/schema/compilation-design.zh-CN.md#ld-s) → [Rust](../../../design/generic-codec/rust-runtime.zh-CN.md#selector-frame) → [SP-01–06 · T0–T8](../formal-verification.zh-CN.md#selector-proof) → [SC 案例](../../../validation/nas/nas-schema-mapping.zh-CN.md#selector-cases)。仅有静态检查。源修订、证明和复审待完成。
- RV-06/07 · [Object sets](../../../design/schema/language-design.md#object-sets) → [C4](../../../design/schema/semantic-contracts.md#row-semantics) → [LD-TABLE](../../../design/schema/compilation-design.md#ld-table) → [Rust](../../../design/generic-codec/rust-runtime.md#row-index) → [REL-P1–P6](../formal-verification.md#relation-proof) → [REL-01–08](../../../validation/nas/nas-schema-mapping.md#relation-cases). Proposed. Typed DL coverage remains open.
- RV-06/07 · [对象集](../../../design/schema/language-design.zh-CN.md#object-sets) → [C4](../../../design/schema/semantic-contracts.zh-CN.md#row-semantics) → [LD-TABLE](../../../design/schema/compilation-design.zh-CN.md#ld-table) → [Rust](../../../design/generic-codec/rust-runtime.zh-CN.md#row-index) → [REL-P1–P6](../formal-verification.zh-CN.md#relation-proof) → [REL-01–08](../../../validation/nas/nas-schema-mapping.zh-CN.md#relation-cases)。提案。类型化 DL 覆盖仍待完成。

**NAS-R04 · RV-03/05/07 · PROPOSED** · [#29](https://github.com/odango-chan/jiesheng-codec/pull/29) · [Profile #27 §8](https://github.com/odango-chan/jiesheng-codec/pull/27) · v8 @ 9b825fa3c61c2a7cc7b39a11663bb8852c2178a5

- [COUNT](../../../design/schema/semantic-contracts.md#count-domain) → [LD-C](../../../design/schema/compilation-design.md#ld-c) → [Rust](../../../design/generic-codec/rust-runtime.md#count-frame) → [QC-P1–P6 · T0–T8](../formal-verification.md#count-proof) → [QC cases](../../../validation/nas/nas-schema-mapping.md#qos-cases). Static evidence only. Source correction, P01 equivalence, proof and independent re-review pending.
- [计数](../../../design/schema/semantic-contracts.zh-CN.md#count-domain) → [LD-C](../../../design/schema/compilation-design.zh-CN.md#ld-c) → [Rust](../../../design/generic-codec/rust-runtime.zh-CN.md#count-frame) → [QC-P1–P6 · T0–T8](../formal-verification.zh-CN.md#count-proof) → [QC 案例](../../../validation/nas/nas-schema-mapping.zh-CN.md#qos-cases)。仅有静态证据。源修订、P01 等价性、证明与独立复审待完成。

**NAS-R05 · RV-03/04/05 · PROPOSED** · [#29](https://github.com/odango-chan/jiesheng-codec/pull/29) · [Profile #27 §8.5](https://github.com/odango-chan/jiesheng-codec/pull/27) · v8 @ 9b825fa3c61c2a7cc7b39a11663bb8852c2178a5

- [Declaration](../../../design/schema/language-design.md#declarative-constraints) → [ASN.1 examples](../../../design/schema/encoding-rules.md#match-authoring) → [Internal match count](../../../design/schema/semantic-contracts.md#match-count) → [LD-M](../../../design/schema/compilation-design.md#ld-m) → [Rust](../../../design/generic-codec/rust-runtime.md#match-frame) → [FM-P1–P6, FM-P8 · T0–T8 and external FM-P7](../formal-verification.md#match-proof) → [FM-01–13](../../../validation/nas/nas-schema-mapping.md#flow-cases). Static comparisons only. Source changes, procedure scope, proofs and independent review pending.
- [声明](../../../design/schema/language-design.zh-CN.md#declarative-constraints) → [ASN.1 示例](../../../design/schema/encoding-rules.zh-CN.md#match-authoring) → [内部匹配计数](../../../design/schema/semantic-contracts.zh-CN.md#match-count) → [LD-M](../../../design/schema/compilation-design.zh-CN.md#ld-m) → [Rust](../../../design/generic-codec/rust-runtime.zh-CN.md#match-frame) → [FM-P1–P6、FM-P8 · T0–T8 及外部义务 FM-P7](../formal-verification.zh-CN.md#match-proof) → [FM-01–13](../../../validation/nas/nas-schema-mapping.zh-CN.md#flow-cases)。仅有静态比较。源修订、流程范围、证明及独立评审待完成。

**NAS-R06 · RV-07 · PROPOSED** · [#29](https://github.com/odango-chan/jiesheng-codec/pull/29) · [Profile #27 §4.1.1](https://github.com/odango-chan/jiesheng-codec/pull/27) · v8 @ 9b825fa3c61c2a7cc7b39a11663bb8852c2178a5

- [Scope](../../../design/schema/language-design.md#support-authoring) → [required closure](../../../design/schema/semantic-contracts.md#support-domain) → [LD-U](../../../design/schema/compilation-design.md#ld-u) → [Rust](../../../design/generic-codec/rust-runtime.md#support-plan) → [SU-P1–P6 · T0–T8](../formal-verification.md#support-proof) → [SU-01–12](../../../validation/nas/incomplete-rule-impact-audit.md#support-cases). Static projections only. Source binding, minimum length, execution, proofs and re-review open.
- [声明](../../../design/schema/language-design.zh-CN.md#support-authoring) → [必需闭包](../../../design/schema/semantic-contracts.zh-CN.md#support-domain) → [LD-U](../../../design/schema/compilation-design.zh-CN.md#ld-u) → [Rust](../../../design/generic-codec/rust-runtime.zh-CN.md#support-plan) → [SU-P1–P6 · T0–T8](../formal-verification.zh-CN.md#support-proof) → [SU-01–12](../../../validation/nas/incomplete-rule-impact-audit.zh-CN.md#support-cases)。仅有静态投影。源绑定、最小长度、执行、证明及复审待完成。

**NAS-R07 · RV-01/02/05/07 · PROPOSED** · [#29](https://github.com/odango-chan/jiesheng-codec/pull/29) · [Profile #27 §8.6](https://github.com/odango-chan/jiesheng-codec/pull/27) · v8 @ 9b825fa3c61c2a7cc7b39a11663bb8852c2178a5

- [Roles](../../../design/schema/language-design.md#value-authoring) → [observation](../../../design/schema/semantic-contracts.md#value-bridge) → [LD-V](../../../design/schema/compilation-design.md#ld-v) → [Rust](../../../design/generic-codec/rust-runtime.md#value-adapter) → [VB-P1–P6 · T0–T8](../formal-verification.md#value-proof) → [VB-01–13](../../../validation/nas/nas-schema-mapping.md#value-cases). Static comparison only. Adapter bindings, device identifier ownership, runtime checks, proofs and review pending.
- [角色](../../../design/schema/language-design.zh-CN.md#value-authoring) → [观察](../../../design/schema/semantic-contracts.zh-CN.md#value-bridge) → [LD-V](../../../design/schema/compilation-design.zh-CN.md#ld-v) → [Rust](../../../design/generic-codec/rust-runtime.zh-CN.md#value-adapter) → [VB-P1–P6 · T0–T8](../formal-verification.zh-CN.md#value-proof) → [VB-01–13](../../../validation/nas/nas-schema-mapping.zh-CN.md#value-cases)。仅静态比较。适配器绑定、设备标识符归属、运行时检查、证明及评审待完成。

**NAS-R08 · RV-02/05/07 · PROPOSED** · [#29](https://github.com/odango-chan/jiesheng-codec/pull/29) · [Profile #27 §12.1](https://github.com/odango-chan/jiesheng-codec/pull/27) · v8 @ 9b825fa3c61c2a7cc7b39a11663bb8852c2178a5

- [Failure](../../../design/schema/semantic-contracts.md#fault-contract) → [charge](../../../design/schema/semantic-contracts.md#charge-contract) → [input completeness](../../../design/schema/semantic-contracts.md#execution-adequacy) → [Rust unwind](../../../design/generic-codec/rust-runtime.md#failure-state) → [ER-P1–P6 · T0–T6/T8](../formal-verification.md#failure-proof) → [AR-X and ER-01–10](../../../validation/nas/nas-schema-mapping.md#fault-cases). Static checks only. Accounting calibration, runtime fault injection, proofs and independent review pending.
- [失败](../../../design/schema/semantic-contracts.zh-CN.md#fault-contract) → [预扣](../../../design/schema/semantic-contracts.zh-CN.md#charge-contract) → [逐输入完备性](../../../design/schema/semantic-contracts.zh-CN.md#execution-adequacy) → [Rust 回退](../../../design/generic-codec/rust-runtime.zh-CN.md#failure-state) → [ER-P1–P6 · T0–T6/T8](../formal-verification.zh-CN.md#failure-proof) → [AR-X 与 ER-01–10](../../../validation/nas/nas-schema-mapping.zh-CN.md#fault-cases)。仅静态检查。计费校准、运行时故障注入、证明及独立复审待完成。

## 1. Evidence baseline

- Jiesheng design PR: [#1](https://github.com/odango-chan/jiesheng-codec/pull/1), Draft/Open, unmerged.
- NAS proof consolidation: [nas-codec PR #152](https://github.com/odango-chan/nas-codec/pull/152), Draft/Open, unmerged.
- Consolidated proof branch: `integration/formal-codec-proof-consolidated-20261226`.
- Exact-head evidence recorded in PR #152 discussion: head `e87ce8adf53550152b2f3858e69aecd599a373fd`; Lean [run 51928956242](https://github.com/odango-chan/nas-codec/actions/runs/51928956242) SUCCESS; Go [run 51928956250](https://github.com/odango-chan/nas-codec/actions/runs/51928956250) SUCCESS.
- The CI result proves the listed Lean modules build and the registered theorem audit passes. It does not discharge the placeholder semantic predicates or establish Rust refinement.
- Jiesheng has no production Rust Codec implementation at this baseline. Every Rust mapping is therefore NOT_IMPLEMENTED unless a later exact source path is recorded.

## 2. Obligation ledger

| ID | Obligation / intended claim | Design source | Legacy mapping (provisional) | Existing Lean evidence | Rust target | Current status |
|---|---|---|---|---|---|---|
| T0 | Load fidelity and completeness. SourceContract(S) → CoreSyntax IR I preserves meaning and metadata and establishes well-formedness. I → immutable ProfilePlan D preserves both directions under valid bindings and a valid static plan. | docs/design/schema/compilation-design.md §9, docs/design/schema/semantic-contracts.md §5, docs/verification/formal/formal-verification.md §§2, 3, 7 | F06 candidate; confirm against theorem inventory | No source DescriptorSet model, Load relation, or source-to-plan preservation theorem identified in audited CodecModel | descriptor / contract / load — NOT_IMPLEMENTED | BLOCKED — semantic bridge absent |
| T1 | Well-formedness, support classification, and fail-closed rejection | docs/design/generic-codec/schema-contract.md §§2–8; docs/verification/formal/formal-verification.md §§3–5 | F06 candidate; confirm exact mapping | CodecModel WF/support predicates are placeholders; existing registry/validation lemmas are abstract and not yet cross-mapped | load / error — NOT_IMPLEMENTED | BLOCKED — no non-vacuous unified contract |
| T2 | Primitive reads/writes, bit/byte order, bounds, cursor and neighboring-bit preservation | docs/verification/formal/formal-verification.md §5; docs/design/generic-codec/rust-runtime.md §§2–4 | F01 candidate | Abstract bit/byte, field, ByteArray, and Go-like byte-loop theorems exist in NAS Lean chain; exact theorem inventory and assumptions still need crosswalk | wire — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only; no Rust refinement |
| T3 | Layout composition, regions, sequence, choice, repeated/nested layout and Placement | docs/design/generic-codec/schema-contract.md §§2, 4–6; docs/verification/formal/formal-verification.md §§3, 5 | F03/F05/F06 candidates | Abstract append, field-list, Placement, scope, and selected CIoT lemmas exist; complete constructor composition not established | layout / placement — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only |
| T4 | Conditions, presence, references, lengths/counts and scope interpretation | docs/design/generic-codec/schema-contract.md §§3–4; docs/verification/formal/formal-verification.md §§3, 5 | F02/F04/F05 candidates | Abstract condition/presence, length/count, readiness and scope lemmas exist; unified semantics and all assumptions not reconciled | rules / value — NOT_IMPLEMENTED | PARTIAL — abstract proof assets only |
| T5 | Decode soundness/completeness and required rejection behavior | docs/verification/formal/formal-verification.md §§2–4 | F02/F04/F06/F07/F08 candidates | CodecModel DecSpec is True; ModelDecode is an always-rejecting stub; no non-vacuous top-level Decode contract | decode — NOT_IMPLEMENTED | BLOCKED — no semantic model theorem |
| T6 | Encode soundness/completeness and prohibited-value rejection | docs/verification/formal/formal-verification.md §§2–4 | F02/F04/F06/F07/F08 candidates | CodecModel EncSpec is True; ModelEncode is an always-rejecting stub; no non-vacuous top-level Encode contract | encode — NOT_IMPLEMENTED | BLOCKED — no semantic model theorem |
| T7 | Conditional round-trip and canonicalization only on justified compatible domains | docs/verification/formal/formal-verification.md §§3–4 | F07 candidate | Selected abstract round-trip lemmas exist; no whole-plan theorem tied to independent EncSpec/DecSpec and normalization | encode / decode — NOT_IMPLEMENTED | BLOCKED — top-level domain and normalization absent |
| T8 | Rust refinement, safety, error mapping, resource bounds and termination | docs/design/generic-codec/rust-runtime.md §§1–6; docs/verification/formal/formal-verification.md §§4, 7–8, 12, 16 | F01/F02/F08 candidates | CodecModel refinement/error/resource predicates are placeholders; NAS proof assets model Go-oriented paths, not Rust | all runtime modules — NOT_IMPLEMENTED | NOT_STARTED / BLOCKED — Rust runtime and refinement absent |

**Important:** the F01–F08 mapping above is provisional. It is a navigation hypothesis, not a reconciled mapping or proof-completion status. Do not use it to claim any F-unit is closed.

## 3. Audit findings mapped to obligations

| Finding | Severity | Main affected obligations | Closure condition |
|---|---|---|---|
| FV-AUD-001 — placeholder semantics | BLOCKER | T0, T1, T5, T6, T8 | Non-vacuous independent specifications and successful/invalid vertical-slice theorems |
| FV-AUD-002 — missing source-to-plan preservation | BLOCKER | T0, T1 | DescriptorSet model, Load relation, preservation theorem, negative descriptors |
| FV-AUD-003 — empty Rust refinement | BLOCKER | T8 | Exact Rust representation relation and refinement theorems |
| FV-AUD-004 — weak value/wire domains | HIGH | T2–T5, T7 | Typed bounded bytes/values/presence/identity and well-formed contexts |
| FV-AUD-005 — rejection behavior unspecified | HIGH | T1, T5, T6, T8 | Must-accept/must-reject domains, stage/error contract and rejection proofs |
| FV-AUD-006 — resource/termination placeholders | HIGH | T3, T4, T8 | Constructor cost/progress semantics, composition and runtime refinement |
| FV-AUD-007 — constructor semantics incomplete | HIGH | T1–T7 | Closed grammar, evaluator relations, per-constructor Encode/Decode/failure/cost rules |
| FV-AUD-008 — missing T/F crosswalk | HIGH | T0–T8 | Exact theorem/module/assumption/commit inventory and reconciled F-unit mapping |
| FV-AUD-009 — Go/Rust migration boundary | MEDIUM | T0, T5, T6, T8 | Exact baseline and API/behavior compatibility matrix |
| FV-AUD-010 — trust boundary incomplete | MEDIUM | T0, T8 | Reviewed TCB and axiom/toolchain policy |

## 4. Mandatory row update rules

For every status change, include:
- exact repository, branch, commit SHA, and PR;
- exact design document section and Schema/standard version;
- exact Lean theorem/module and all assumptions, or an explicit NOT_MODELED;
- exact Rust module/type/function and commit, or NOT_IMPLEMENTED;
- exact positive, negative, boundary, malformed, and resource test IDs as applicable;
- exact CI run IDs and conclusions;
- reviewer and review date;
- counterexample or linked finding if blocked.

A CI run on a different SHA does not update the current row. A proof in an abstract model does not change the Rust status. A new message using existing constructors updates protocol-conformance evidence only; it does not create a new generic-engine proof obligation unless it introduces a new construct or changes semantics.

## 5. Immediate next actions

1. Reconcile the exact F01–F08 theorem inventory against the PR #152 consolidated head and its source PR ancestry.
2. Close the design of typed source/value/wire domains and the CoreSyntax constructor inventory.
3. Replace placeholder Load/WF/support semantics and define the DescriptorSet-to-plan relation.
4. Define independent non-vacuous EncSpec, DecSpec, RejectSpec, and ResourceSpec.
5. Only after the design gate is reviewed, implement a small Rust vertical slice and prove its refinement.

No action in this ledger authorizes merging, releasing, modifying NAS Go/Schema, or starting a production Rust implementation.


## 6. Reconciled F01–F08 ↔ T0–T8 crosswalk (2026-12-28)

This section supersedes the provisional mapping in §2. It was reconciled against NAS Overnight Master Issue #50's F01–F08 table, Issues #40–#47, the 2026-12-25 coverage matrix, the consolidated proof manifest, and the 2026-12-26 PR #152 exact-head checkpoint. The crosswalk identifies reusable proof assets; it does **not** imply that any T obligation is fully discharged.

### 6.1 Legacy unit inventory

All eight legacy Issues remain OPEN in the retrieved GitHub state. Their recorded evidence/status is:

| Legacy unit | Existing proof assets in consolidated chain | Evidence status | Explicit remaining gap |
|---|---|---|---|
| F01 — bit reads/writes, widths, offsets, cross-octet | PlacementProof; SharedBufferProof; GoBitLoopProof; GoByteMaskProof; GoByteIndexProof; GoUInt8BridgeProof; GoByteUpdateProof; GoByteLoopProof (PRs #30–#37, #51) | PARTIAL — abstract kernel-checked models | No Go source refinement for slice/memory/integer/error behavior; no complete caller bounds/error contract |
| F02 — fixed/variable fields, lengths and consumption boundaries | LengthBoundary/Measure/Width proofs; count/remainder and exact-length characterizations; length read success/failure characterizations (PRs #52–#54, #69, #76, #93–#94, #117–#118) | PARTIAL — abstract arithmetic/selection models | No complete runtime derivation/count parser, dynamic field lookup, conditional overlap model or Go source refinement |
| F03 — shared octets, Placement and non-overlap | Shared-buffer proof; contiguous validator; sequential composition; shift algebra/structure/membership/bounds/disjointness characterizations (PRs #30, #32, #64, #70, #102–#105, #113, #115) | PARTIAL — abstract fixed-layout/composition models | No proof of the production R1 Element Layout interpreter; variable/conditional/repeated/nested segment combinations remain open; 24/24 is test inventory only |
| F04 — conditions, presence, branches and unknown branches | Three-valued condition AST, unknown short-circuit, first-true branch selection, readiness and rule-list aggregation/characterization (PRs #55, #68, #72, #80, #95–#96, #101, #112, #116) | PARTIAL — abstract condition/readiness models | No complete Descriptor rule-list walk, whole-message readiness or Decode/Encode evaluator equivalence |
| F05 — nesting, repetition, scope and references | Lexical lookup, nearest-scope/ambiguity/shadowing, instance stack/tree paths and resolution characterizations (PRs #56, #65, #74, #90, #97–#100, #106–#108, #110) | PARTIAL — abstract scope/instance models | No actual Protobuf graph construction, complete child ordering/sibling semantics, concrete reference evaluator or Decode/Encode equivalence |
| F06 — layout composition, dispatch and Descriptor execution coverage | Dispatch lookup, selector offsets/header extraction, registry well-formedness/checker/constructor, end-to-end registry/dispatch/wire consistency (PRs #57, #61–#62, #67, #73, #78, #82, #89, #111) | PARTIAL — abstract registry/dispatch models plus runtime tests | No full DescriptorSet-to-execution-path coverage or source Load preservation; formal pattern 71/71 and Placement 24/24 are test evidence |
| F07 — Decode/Encode round-trip and valid input domain | Message round trips, canonical reverse round trip, fixed/variable field-list round trips, optional presence, CIoT container model/descriptor instance and decoder acceptance characterizations (PRs #58–#59, #71, #77, #79, #83–#84, #88, #114, #123, #125–#126, #128–#132) | PARTIAL — abstract and selected model-level protocol-instance proofs | No full Descriptor-driven NAS message proof across variable/conditional/repeated/nested/Placement constructs; corpus replay remains empirical |
| F08 — invalid input, truncation, bounds, overflow and resources | Checked overflow/slices, micro-message rejection, first-error propagation, fuel-bounded traversal and exact success/failure/length characterizations (PRs #60, #63, #66, #75, #81, #85–#87, #91–#92, #119–#121) | PARTIAL — abstract error/resource models | No Go int/runtime error-code refinement or whole-Codec termination/resource-bound proof |

### 6.2 Canonical crosswalk

| Jiesheng obligation | Primary legacy unit(s) | Supporting legacy unit(s) | Reuse boundary |
|---|---|---|---|
| T0 — Source DescriptorSet → normalized plan fidelity/completeness | **No complete F-unit equivalent** | F06 registry/descriptor inventory | Reuse registry well-formedness/dispatch lemmas only after a source-descriptor mapping is defined. The source parser, option preservation, normalization and semantic-preservation bridge are new obligations. |
| T1 — CoreSyntax well-formedness, support and fail-closed Load rejection | F06 | F08, F04 | Reuse executable registry constructor/checker and rejection/error lemmas. They do not prove the complete Jiesheng Load contract or all unsupported descriptor rejection. |
| T2 — Primitive bit/byte operations and cursor bounds | F01 | F08 | Reuse abstract bit/byte/checked-slice theorems. Concrete runtime refinement remains a separate obligation; Go-targeted models do not prove Rust. |
| T3 — Layout composition, region ownership, sequence/nesting/repetition/Placement | F03 | F01, F02, F05, F06 | Reuse fixed-layout ownership, shift and composition mathematics. Add generic constructor composition for dynamic regions, variable lengths, repeated/nested layouts and compiler-produced plans. |
| T4 — Conditions, presence, lengths/counts and scope/reference interpretation | F04, F02, F05 | F06, F08 | Reuse abstract three-valued readiness, length selection and scope-resolution theorems. Add semantics for the complete CoreSyntax evaluator and source-to-plan mapping. |
| T5 — Decode soundness/completeness and rejection | F07 | F01, F02, F04, F05, F06, F08 | Reuse micro-message/field-list/selected CIoT decoder results only within their stated models. Whole-plan Decode semantics and completeness over an explicit accepted domain remain new. |
| T6 — Encode soundness/completeness and rejection | F07 | F01, F02, F03, F04, F05, F06, F08 | Reuse abstract field-list and selected message encoder results only within their stated models. Whole-plan Encode semantics and completeness over an explicit admissible-value domain remain new. |
| T7 — Conditional round-trip and canonicalization | F07 | F02, F03, F04, F05 | Reuse existing round-trip lemmas as local theorems. Define compatible domains, normalization, and byte-canonicality independently before composing them into whole-plan theorems. |
| T8 — Rust refinement, error mapping, resource/safety/termination | **No Rust-equivalent F-unit** | F01–F08 as mathematical/reference assets | All Go-oriented source correspondences must be treated as reference evidence only. A new Rust representation relation and per-entry-point refinement proof are required. |

### 6.3 Status interpretation and provenance

- F01–F08 Issues #40–#47 are all OPEN; the master tracking Issue #50 is OPEN. Their body status is a dated 2026-12-25 snapshot, not proof that every listed source PR is accepted or merged.
- Consolidation PR #152 is Draft/Open/unmerged. Its manifest records the stacked source proof PR chain through #150 and the unique `CodecModel.lean` contribution from independent PR #151.
- PR #152's 2026-12-26 comment records exact head `e87ce8adf53550152b2f3858e69aecd599a373fd`, Lean run 51928956242 SUCCESS and Go run 51928956250 SUCCESS. This is build/registered axiom-audit evidence, not semantic completion.
- `CodecModel.lean` at the consolidated branch is v0.43 and explicitly says it is a type/contract skeleton. `WF`, `CapabilitySet`, `Acquirable`, `SelectionWellDefined`, `TerminationAdmissible`, `ContextSchemaWellTyped`, `EncSpec`, `DecSpec`, `TraceSafe`, `M_proto`, `M_cap`, `W_proto`, `W_cap`, and all `Refine*`/error/resource predicates are placeholders returning `True`; `CostEnc`/`CostDec` are all-zero vectors; `ModelEncode`/`ModelDecode` always reject with `unsupportedProfile`.
- The README documents 76 proof-phase headings through Phase 8-M, but phase count/theorem count is not a correctness metric. The exact semantic boundary is determined by the theorem statements, assumptions, model definitions and implementation correspondence.

### 6.4 Updated audit disposition

FV-AUD-008 is **PARTIALLY RESOLVED as a documentation/traceability gap**: the canonical crosswalk is now explicit and linked to the existing theorem assets. It remains **OPEN as a proof-reconciliation task** until every theorem in the consolidated source is inventoried with fully qualified name, module, exact source commit, assumptions, axiom audit, and the exact legacy F-unit mapping. No T0–T8 obligation is marked complete by this update.


## 7. Exact Lean source inventory and review status (2026-12-28)

The source theorem inventory at NAS consolidated commit `e87ce8adf53550152b2f3858e69aecd599a373fd` is recorded in [LEAN-THEOREM-INVENTORY.md](../inventories/LEAN-THEOREM-INVENTORY.md). It enumerates 375 declarations in 88 modules; the explicit workflow axiom allowlist covers 357 and omits 18 declarations. Full theorem signatures/assumption normalization is still open.

The second-pass findings are recorded in [REVIEW-2026-12-28.md](../reviews/REVIEW-2026-12-28.md). In particular, existing generic-core and CIoT proofs use unbounded `List Nat` wire elements, generic-core imports the CIoT-specific module, and the CIoT descriptor snapshots are not connected to actual DescriptorSet loading. These results remain local mathematical/model evidence; they do not discharge generic Load, byte-domain Decode soundness, or Rust refinement.

The no-per-message-proof requirement is explicit: generic Load/Plan/Runtime theorems must quantify over all well-formed descriptors and plans within the supported CoreSyntax profile. Adding a message using existing constructors requires Schema plus automated profile/conformance validation, not a bespoke Lean theorem.


### 7.1 Signature-level inventory update

The exact full Lean declaration types for all 375 theorem declarations are now recorded in [LEAN-THEOREM-INVENTORY.md §7](../inventories/LEAN-THEOREM-INVENTORY.md), including module blob SHA, namespace, imports and explicit axiom-allowlist status. This closes signature extraction as a retrieval task; it does not yet close assumption normalization or per-theorem F/T mapping. The 18 declarations outside the explicit allowlist remain individually unaudited.


## 8. Theorem premise matrix and manual family reconciliation (2026-12-28)

The exact theorem signature extraction is complete for all 375 declarations. The follow-on [THEOREM-ASSUMPTION-MATRIX.md](../inventories/THEOREM-ASSUMPTION-MATRIX.md) records the syntactically extracted explicit `h*` premises, lexical premise tags, candidate legacy F-unit relevance, candidate T-obligation relevance, evidence-family classification, and axiom-allowlist status.

- 375 declarations classified across 88 theorem-bearing modules.
- 247 declarations contain at least one extracted explicit binder whose name begins with `h`.
- 128 declarations have no extracted explicit `h*` binder. This does not mean assumption-free: implicit instances, definition dependencies, imports and transitive axioms still require review.
- 357 declarations are in the current explicit axiom allowlist; 18 are not individually listed.
- Three `CodecModel.lean` declarations are contract-skeleton placeholders and are not legacy F-unit proof assets.

The machine-assisted F/T mapping is only a candidate worklist. It does not close any F-unit or T-obligation.

The manual source-level boundary analysis is recorded in [THEOREM-FAMILY-RECONCILIATION.md](../inventories/THEOREM-FAMILY-RECONCILIATION.md). It distinguishes bit/byte arithmetic, length/boundary arithmetic, conditions/readiness, abstract scopes, registry/dispatch, generic core/variant, selected CIoT instance, local message round trips, bounded error/fuel helpers and the placeholder CodecModel.

**Current semantic conclusion:** the legacy chain contains reusable local mathematical assets, but no current theorem establishes the complete SourceContract → actual Load → NormalizedPlan → independent Encode/Decode specification → Rust refinement chain. No T0–T8 or F01–F08 unit is closed by this inventory.


### 8.1 Exact CI axiom-output limitation

Inspection of the exact NAS workflow source, its run log, and the six affected Lean source modules confirms the 18 omissions are not individually printed by the current `#print axioms` path. The Lean action's built-in axiom audit is disabled; the custom Python allowlist checks 357 explicitly printed theorem names. All modules build and the logs contain no `sorryAx`, but the 18 omitted declarations' axiom dependencies remain UNKNOWN. See [THEOREM-ASSUMPTION-MATRIX.md §6](../inventories/THEOREM-ASSUMPTION-MATRIX.md).


## 9. Quantified theorem contracts and no-per-message proof rule

[CORE-MODEL-DESIGN.md §14](../history/core-model-design-2026-12-28.md) now states the universal theorem contracts for T0–T8: generic Load soundness/completeness/rejection; constructor-local T2–T4 semantics and composition; independent whole-plan Decode and Encode soundness/completeness; conditional round-trip/canonicalization; and exact-source Rust refinement/safety/resource obligations.

The no-per-message rule is explicit: the main generic theorem quantifies over every SourceContract and Plan satisfying the frozen profile and Load preconditions. Adding a message that uses existing constructors requires a Schema instance, generated/profile conformance evidence, and independent vectors—not a new hand-authored Lean theorem. A new proof is needed only for a genuinely new semantic constructor/rule or a protocol-specific claim not reducible to the generic contract.

These are theorem contracts for review, not accepted/frozen Lean declarations. No T0–T8 status is upgraded by writing them.


For T5/T6 mandatory rejection excludes success for all budgets. Require the specified class, stage and site when the deciding prefix is funded. Otherwise require the first denied charge. T8 compares retained charges and rollback on both exits. See [NAS-R08](../formal-verification.md#failure-proof).


## 7. Detailed semantic-contract design baseline — 2026-12-28

- Jiesheng design PR #1 remains Draft/Open and unmerged.
- Current detailed semantic proposal: [docs/design/generic-codec/semantic-contracts.md](../../../design/generic-codec/semantic-contracts.md).
- Exact branch: `design/rust-generic-codec-20261228`.
- Exact PR head at this ledger update: `8ae5f45892c4a1ae763004071f05a52d393a20e3`.
- The proposal defines bounded wire/value domains, typed identities and presence, coordinate frames, SourceContract/Load relations, candidate CoreSyntax, constructor-level Encode/Decode semantics, independent protocol denotations, operational execution relations, rejection, resource/progress, composition, no-per-message theorem, and counterexample classifications.
- This is design evidence only. No Lean semantic implementation, Rust implementation, or refinement proof is claimed.
- Remaining design gate: independently review the quantified relations and constructor rules; close the profile-specific open decisions; bind actual DescriptorSet extraction and Load output; select the Rust verification method/TCB. See §§14, 17–19 of the semantic-contract proposal.


## 8. First engineering implementation slice — 2026-12-28

- Added docs/design/generic-codec/wire-primitives-design.md as the concrete contract for NAS source bit-coordinate conversion, internal BitPos, bounded read/write, numeric width, shared-octet ownership, Sequence cursor semantics, Rust API, and WIRE-001..WIRE-020.
- Added explicit root output coverage policies, field-vs-plan responsibility, failure atomicity, error stage/state guarantees, and a DescriptorSet-to-plan mapping checkpoint.
- This is design-only. Rust implementation has not been started by this update; the slice requires review before implementation.


## 9. Rust primitive POC correction — 2026-12-28

- Updated src/lib.rs in commit 9d1aceb1db25adfb5f3258831d6369e67e92a357.
- Added BitRegion and bounded read_bits_in_region/write_bits_in_region helpers.
- Rejects width 0 and widths >64.
- Rejects unsigned values that do not fit the requested width before mutation.
- Uses checked byte-length-to-bit-capacity multiplication and checked offset addition.
- Added tests for shared-octet 0xB2 decode/encode, reverse disjoint write order, neighbor preservation (0xFF -> 0xBF), region bounds, zero/oversized width, value overflow with unchanged output, offset overflow, and capacity overflow.
- The exact-head Actions lookup for this commit returned no workflow run. The latest successful run visible in the repository was for an earlier commit and had only the original four tests; it must not be counted as validation of this update.
- Status: source change committed; exact-head CI pending; no claim of tested/pass until the new test suite runs.


## 10. Engineering-first review correction — 2026-12-28

The user's acceptance target is initial logical correctness and implementation guidance, not Lean readiness. Accordingly:
- Lean theorem inventory, T0–T8, and T8/TCB are future assurance work, not blockers for a bounded Rust slice.
- The mandatory current crosswalk is protocol clause/source Schema option → CoreSyntax/design contract → Rust module/API → executable acceptance tests.
- The detailed open engineering findings are in docs/design/generic-codec/reviews/generic-design-review-2026-12-28.md.
- The first Wire/Primitive/Sequence slice remains limited scope. It does not imply that Choice, Presence, Repeat, BoundedRegion, Placement, Delegate, Dispatch, or the complete NAS adapter are closed.


## 11. Generic engineering design review — 2026-12-28

- Added [GENERIC-DESIGN-REVIEW-2026-12-28.md](../../../design/generic-codec/reviews/generic-design-review-2026-12-28.md).
- Overall decision: architecture direction accepted as a working baseline; CoreSyntax and complete generic semantics remain CHANGES REQUIRED / NOT FROZEN.
- Findings GDR-001..GDR-012 cover Primitive/Sequence addressing, BoundedRegion parent cursor, Choice selector ownership, Presence fact availability, Repeat malformed remainder/terminator ownership, Placement activation/gaps, WriteMap ownership, resource accounting, plan cycles, unknown DescriptorSet option retention, output coverage/API mismatch, and Primitive/Rust-slice reconciliation.
- Updated SEMANTIC-CONTRACTS.md to remove Primitive's independent wire address, make the parent supply Sequence cursor or Placement region, define BoundedRegion's parent cursor result, specify selector source modes, identify Presence fact sources, tighten Repeat remainder rules, split Limits/Usage/HighWater, and require a finite acyclic Plan DAG in v1.
- Updated the Schema Contract, Rust Runtime, Formal Verification overview, and Agent gate so Lean is optional future assurance rather than a prerequisite for engineering review or a bounded Rust slice.
- The existing Rust POC source still contains the bounded bit primitive correction and 10 unit tests. No exact-head Actions run was found for the source correction; no CI pass is claimed.
- Current PR #1 remains Draft/Open/unmerged. Current design is not frozen and no production NAS/PFCP implementation is claimed.


## 12. Sequence contract detail — 2026-12-28

- Added docs/design/generic-codec/wire-primitives-design.md §18 with worked cursor transitions, absent child behavior, atomic failure, terminal policies, Rust interface sketch, and SEQ-001..SEQ-010.
- Updated SEMANTIC-CONTRACTS.md CoreSyntax grammar to Sequence(NonEmptyList PlanNode, SequenceTailPolicy) and defined ExactEnd / ReturnRemainder / ExplicitRemainder.
- This closes a documentation ambiguity for the first slice; it does not mean a Sequence runtime exists or has passed CI.


## 13. Overall design objective and existing NAS Schema baseline — 2026-12-28

- The overall objective and whole-design implementation gate are defined in docs/design/generic-codec/architecture.md §§12–14.
- NAS is an existing source model, not a new Schema authoring task. The design baseline is odango-chan/ca-schemas commit 73b5a7cba27c92217933cec87d414cf408812888, Schema 2.4.0, registry v8 / 833 rules, DescriptorSet SHA-256 858133e3424b15f7c960ac5d61537eb7a8ef481bc780382d722b6cc6ed532cca.
- Existing NAS inventory: 58 messages, 177 structurally complete IE definitions, 669 message-content rows, 427 IE occurrences. Structural validation: PASS=10017, FAIL=0, SKIP=73, PARTIAL=0. This is Schema evidence only.
- Known source limitations remain explicit: 3 INCOMPLETE rules, 258 external-context conditions marked SEMANTIC_ONLY, no full NAS binary Decode/Encode runtime, and rights_status=review-required.
- Added docs/validation/nas/nas-schema-mapping.md and its complete Chinese counterpart. This is a mapping plan and source inventory, not a claim that all 833 rules have already been semantically mapped.
- Updated Architecture, Schema Contract, Protocol Roadmap, root Agent, and formal-design Agent to require Schema-first mapping and minimal changes. No source change was made to ca-schemas or nas-codec.
- Whole generic design acceptance is required before Rust implementation. A locally complete constructor or vertical slice is not an implementation gate. Lean remains optional future assurance.
- Chinese counterparts are complete for Architecture, Schema Contract, NAS Schema Mapping, and Protocol Roadmap. Other listed design translations remain pending, as recorded in the design index.

## 2026-12-28 — NAS framing inventory

[Workbook v1.11](../../../validation/nas/inventory/README.zh-CN.md) preserves 54 historical tabs. [Field evidence](../../../validation/nas/inventory/framing.md) covers 669 declarations at ca-schemas 73b5a7c. [Proposed conversion](../../../validation/nas/nas-framing.md) identifies one wrapper boundary and four disputed maxima. Cite sheet 30 for current proof numbering. Sheet 15 uses different IDs. This is source evidence only. No proof, implementation or conformance status is promoted.

## 2026-12-28 — Grammar audit

[Contract](../../../validation/nas/grammar/options.md) · [833 rules](../../../validation/nas/grammar/rules.md) · [905 steps](../../../validation/nas/grammar/steps.md) · [1,323 references](../../../validation/nas/grammar/refs.md) · [Design](../../../design/generic-codec/grammar-coverage.md)

Correction to the preceding snapshot. The wrapper already carries TO_ENVELOPE_END. The four disputed maxima remain separate. The rule-reference graph closes over 833 IDs. This does not close field dependencies or establish the proposed C2 and C6 extension contracts.
