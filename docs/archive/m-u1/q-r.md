[Study index](README.md) · [Original lines 736–790](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/validation/nas/nas-schema-mapping.md#L736-L790) · Historical evidence only


<a id="q-r-audit"></a>

## Q→R · Receiver evidence and procedure decisions

**PROPOSED.** Start at Q `92335238`. Use the [pinned editions](p-q.md#p-q-audit), in particular TS 24.501 V19.6.2 and TS 24.007 V19.5.0. The [99 decisions](q-r-procedure.csv) cover 30 modification slots (including void b4 and separate b7A/B), 20 establishment slots and 49 cross-cutting or procedural rows. Each row identifies wire evidence, an application guard, a decision and its authority. Unprefixed a–d are §6.3.2.4. E denotes §6.4.1.3. The ledger specifies the boundary for these cases. It does not implement every NAS procedure.

### Which layer decides

| Owner | Inputs and outputs | Exclusion |
|---|---|---|
| Public Codec | Load resolves the use. Decode checks bounds, preserves sequence, presence, evidence and usage, and executes the selected bounded projection. Encode checks representability and explicit local send constraints | No session lookup, timer or protocol cause |
| NAS profile | Direction, M/C/O, local IEI table, repetition policy, conditional predicates over message content and recoverable scopes | A sender condition alone cannot require the receiver to reject |
| Procedure | Receiver role, protocol state, PTI history, capabilities, resource admission, existing and provisional rules, final flow associations and responses | A diagnostic alone cannot commit state |

Apply §§7.1–7.8 in precedence order. Distinguish the short message gate, transaction and session identity, type and state, mandatory errors, non-imperative handling, conditional errors and semantic fallback. A retransmission can repeat an earlier response. An inactive session can require status 43. Neither is observable from a bare identifier. Preserve network alternatives and SHOULD strength. §7.1 also qualifies network handling by error thresholds. The UE fallback in §7.8 is status 95 only when no specific semantic reaction applies.

Under 24.007 §11.2.5 a static sufficient condition may establish required presence or absence. An optional IE cannot violate presence just by appearing or being missing. §§7.7.2 and 7.7.3.2 escalate diagnosed conditional errors to the message even inside a container. UE ignores and returns status 100. The network may try processing or ignore with a recommended status. §§7.5.1–3 distinguish ordinary mandatory faults from message-specific release, completion or rejection. The Registration Request EPS NAS message container has presence and length checks only under §7.5.2.

### QoS order and counterexamples

Apply §6.3.2.3 separately within rules, flow descriptions and mapped EPS bearer contexts. Maintain original and tentative state. A filter deletion can refer to the original rule. A precedence collision in a5 refers to the pre-command rule. a7 uses the rule present when detected. GBR checks can require the resulting set, a 5QI lookup or the QFI fallback. No single sort by QRI, QFI or cause preserves these differences.

With an existing nondefault rule 1 outside NB-N1, the two commands below have identical operations in opposite orders. Assume all other gates pass. Both survive raw Go decoding and byte-exact encoding.

| Wire | Procedure witness |
|---|---|
| `2e0100cb7a000801000140010001c0` | Delete then modify. a8 rejects with 83. Discard the provisional deletion |
| `2e0100cb7a0008010001c001000140` | Modify then delete. Complete and commit deletion |

For an existing default rule the first delete invokes a4 and release 83. Repeated deletion of an absent rule can succeed under a11. A malformed count proves no particular list was observed. Keep b5 as a possible coding diagnosis. Do not infer b2 from count alone (note 5A), consume a guessed filter or send cause 84 unconditionally. The generic optional view and the retained diagnosis remain separate. Which surviving diagnosis is actionable after §7 is a procedure decision.

Apply c/d checks to the specified continuation paths in b3, b7 and b8. For b7 the alternative must be another valid rule. For b8 a valid flow can also qualify. The witness uses the residual rejection branch when the continuation guard fails. A command-internal duplicate filter and a collision with an old filter have different outcomes. §6.3.2.4 note 4 discards all command effects on a rejecting fault. §6.3.2.3 note 3 prevents a mapped bearer fault alone from discarding the authorized QoS lists. Defer corrections until the specified completion point. Note 6 permits combining eligible corrections. Cause choice is left to the UE. Implementation capacity and Codec budget exhaustion have independent meanings.

Establishment has its own checks for initial, initial emergency and MA requests and the specified existing-session transfer or handover cases. Under §§8.3.2.1 and 8.3.9.1 the same authorized rules body is mandatory LV-E on establishment and optional TLV-E on modification. An establishment duplicate filter on the default rule can require release 45. A duplicate in the modification command requires rejection 45. §6.4.2.2 uses unassigned identifiers for new requested rules and flows. The SMF decides a rejection under §6.4.2.4.1. Do not transpose UE responses onto this path.

### Container and length audit

Only Registration Accept binds Type6IeContainer. §§8.2.7.54.1 and 9.11.3.98 give 7D a local TLV-E namespace. IDs 01–04 select Extended LADN, location validity and the two Partial NSSAI uses. Zero length can be legal for 01, 03 and 04 under §§9.11.3.96 and 9.11.3.103. Key 02 requires at least 14 value octets under §9.11.3.100. Under 24.007 §11.2.5, 7E/7F are comprehension required. A network sending 7D must account for earlier receiver behavior. Do not use the outer tag table inside the container.

The 264 original-reader controls use a real following 4B IE. Of the 252 unknown keys, 250 skip their own bounded units and 2 escalate. The other 12 cases cover valid entries, a local outer-tag collision, repeated or reordered entries, concurrent faults, inner syntax and incomplete tails. Under §7.7.3.1 a complete invalid optional child is absent locally. An incomplete final child consumes the remaining parent bytes. A truncated parent cannot borrow the following IE. The witness uses physical first occurrence and table order under §§7.6.4.2–3 and 8.1. The trace retains both the malformed first entry and its ignored duplicate. A projected empty list emits no optional container in this trial. Raw evidence still records its presence. These choices need review for overlapping faults. The conditional inner rule is tested as a decision only. All four actual uses are optional.

Keep Q's reversed siblings as cursor stress tests. R follows MBS with 5A, ePCO with 74, CAG with 7D and QoS with 7B. The 74 payload checks the outer contract only. No TS 24.539 validation is implied. Do not extend the Type 6 IE container recovery rule to an arbitrary TLV-E, ePCO or opaque delegate.

Across 427 message IE sites, four upper bounds exceed their carrier. §8.1 makes column 6 informative. Under 24.007 §§11.2.1.1.1–4 the value ceiling for Type 6 is 65,535. Apply that ceiling to the LV-E authorized rules and the two Service-level-AA sites (§§8.3.2.1, 8.3.17.1, 8.3.18.1). Check 65,535 and 65,536 separately. Relay Key Request already records a conflict. §8.2.34.1 specifies LV, limiting the pinned occurrence to 255. §9.11.3.89 specifies Type 6 with two length octets. Keep this width unresolved for production. Do not infer LV-E by retry. The audit leaves upstream declarations untouched.

### Reproduction and limits

Use the NAS defaults workflow and joint-results. Inspect r-sites.csv, r-widths.csv, r-routing.csv, r-decisions.csv, r-establishment.csv, r-container.csv, r-cost.csv and r-replay.log. The two decision matrices take diagnosed predicates as inputs. The 2,880 modification combinations include irrelevant flags and the void slot. The 128 precedence subsets exercise a selected UE path. They do not enumerate reachable sessions.

The Q and R campaign uses 58 messages, 461 structures and 1,930 fields. Compare 14,017 decode observations and 1,957 same-input encode outcomes against the same P baseline. Preserve all 638 bounded changes. Compare their PB values, evidence, cursors, normalized output and costs directly. Of these, 300 route to UE review, 300 to SMF review and 38 to other projections. All 338 original traces match with ordered siblings. The 264 new container controls are a separate experiment. Python generation, Pyright and Buf checks remain enabled.

The declaration graph has 737 reference edges and maximum depth 12 counting the root. In each direction instantiate each edge once, including alternatives. These 922 synthetic schedules test [cost composition](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/design/schema/semantic-contracts.md#ordered-reception). Compare stack execution with composed effects, then compare inline and residual-limit execution in 6,454 trials. Enumerate 3,238 ordered trees with keep/omit choices through 6 nodes, 37,492 failure positions and a depth 4,096 chain. This exercises retained siblings and rollback. Synthetic units do not measure heap usage, legal message counts or all delegated codecs. See [NI-P16–19](https://github.com/odango-chan/jiesheng-codec/blob/b45817f317efe37b1951b05ab0c33b06f0a39e0e/docs/verification/formal/formal-verification.md#reception-r).

[CI #115](https://github.com/odango-chan/jiesheng-codec/actions/runs/52698801162)
