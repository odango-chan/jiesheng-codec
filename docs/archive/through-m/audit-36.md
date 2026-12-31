[Study index](README.md) · [Original lines 1625–1720](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1625-L1720) · Historical evidence only


<a id="extent-nas"></a>
### 4.1.36 Which lengths fit and where does a child end? · PROPOSED

This review asks whether a value fits its parent and whether the decoder can determine its end from observations already authorized. Those questions are independent. A length may have several structural decompositions. A later selector may distinguish them. Preserve the raw snapshot, field numbers and §4.1.35 candidates. Keep send validation, typed shape and receive recovery separate.

**Coverage.** Join Registry v8 by rule ID and source line to the 905 layout steps. The following 432 records overlap by construction. The path column counts structural occurrences before dynamic filtering. Expand the 58 messages and 6 standalone roots. All 1,839 type occurrences agree with the previous type inventory.

| Ledger | Records | Occurrences |
|---|---:|---:|
| [E · ELEMENT_LAYOUT](extent-spectra-v8.csv) | 205 | 888 |
| [L · LENGTH_DERIVATION](extent-binds-v8.csv) | 82 | 254 |
| [C · COUNT](extent-counts-v8.csv) | 28 | 83 |
| [CE · CONTAINER_END](extent-loops-v8.csv) | 53 | 226 |
| [B · CONDITIONAL_BLOCK](extent-blocks-v8.csv) | 64 | 155 |

The [path ledger](extent-paths-v8.csv) distinguishes 118 direct LV or TLV sites, 768 nested or other sites and 2 standalone layout roots. 462 paths traverse CHOICE and 705 traverse repeated fields. Only a direct value bound is intersected with a complete local layout here. The ancestor columns record necessary joins. A structural path alone cannot prove activation. The [126 carrier pairs](extent-sites-v8.csv) record immediate edges. Repeated root expansion gives a different count.

#### Reproduction and limits

The two expression ledgers describe a finite projection in octets, with horizon 256 inclusive. Use their numeric IDs within this audit. E measures an entire local layout. L measures the selected value or suffix, excluding its own prefix. For shared octets count the complete storage unit once. The small postfix expressions are audit notation only.

* A literal is a singleton. `a..b` includes both endpoints. E and L references substitute the named set. `+` adds every pair of sizes. `|` takes union. `*a:b` repeats the top set between a and b times. Zero repetitions give length zero. `~CAP` filters by an inclusive maximum and `>MIN` by an inclusive minimum. Intersect with `scope` last. `sizes` lists disjoint runs. A missing maximum is clipped to the horizon.
* S = {1,2,4,5,8} per [§9.11.2.8](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.8). T uses the normal TAI cases of [the count map](partial-count-map-v8.csv). Start at zero. For each partial list of k identities add 4 + 3k, 7 or 1 + 6k. Keep positive totals through 16 identities. This yields 100 distinct byte lengths. Parent-specific alias and ignore actions still apply. X ranges over the entire horizon for an unconstrained payload. Preserve correlated facts in separate cases when two operands share a selector.
* SHAPE records a structural size calculation within the stated shape assumptions. SLICE includes a widened, bounded, delegated or scenario-dependent choice. HOLD marks a projection that touches an explicitly blocked boundary or one of its dependencies. The labels are conservative review decisions. `depends` lists flagged inputs. Exact widths for relayed or shared subfields are hypotheses until admitted. The strict calculations omit ignored suffixes. The receive policy may still consume them.

| Projection | SHAPE | SLICE | HOLD |
|---|---:|---:|---:|
| E | 98 | 95 | 12 |
| L | 31 | 47 | 4 |

Recompute by sorted finite sets and by bit shifts with Boolean union. All 287 expressions agree on 73,759 membership tests. Restricting the horizon to 128 reproduces each corresponding prefix. These computations share formulas. An omitted constraint can affect both. Among the 31 L rows marked SHAPE, 24 have gaps. Of 3,601 in-scope lengths, 1,383 have no strict shape in those projections. Empty cells in sampled domains cannot justify protocol rejection.

#### Carrier contradictions

Compare the [335 length-bearing uses](extent-frames-v8.csv) against [TS 24.007 V19.5.0 §11.2](https://www.etsi.org/deliver/etsi_ts/124000_124099/124007/19.05.00_60/ts_124007v190500p.pdf#page=103). Ordinary LI occupies one byte. Extended LI occupies two. An LV has no tag. The field ledger reports value octets. The message tables report the full IE. Four maxima overflow their current prefix.

| TS 24.501 V19.6.2 | Format | Table | Value max | Capacity |
|---|---|---:|---:|---:|
| [§8.3.2.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.2.1) · Authorized QoS rules | LV-E | 6–65538 | 65536 | 65535 |
| [§8.3.17.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.17.1) · Service-level-AA Command | LV-E | 5–65538 | 65536 | 65535 |
| [§8.3.18.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.3.18.1) · Service-level-AA Complete | LV-E | 5–65538 | 65536 | 65535 |
| [§8.2.34.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.34.1) · Relay Key Request | LV | 22–65537 | 65536 | 255 |

For the three LV-E sites retain the quoted table bounds as provenance. Intersect the executable value domain with 65535. Its full LV-E extent is at most 65537. Compare [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13) and [§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10). For [Relay Key Request](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm.proto#L8287), [§9.11.3.89](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.89) specifies Type 6 with the LI at octets 2 and 3. LV-E fits the figure. Its fixed value prefix is 3 + 16 + 1 before the ID. The table minimum of 22 leaves no ID under LV-E. Do not infer an empty ID or repair only the maximum. Require explicit version adjudication before admitting the affected framing. An input starting `01 00` requests different extents under the two interpretations. Never retry by guessing.

Three further comparisons matter.

* [Requested mapped NSSAI](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gmm.proto#L1359) in [§8.2.6.1](https://itecspec.com/3gpp/rel-19/24.501/s/8.2.6.1) has TLV size 3–42. In [§9.11.3.31B](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.31b) it has size 4–42 and one or more entries. The smallest entry is one length and one SST. Propose value minimum 2. A one-byte value containing `01` cannot borrow its SST from the next IE.
* [§9.11.3.18C](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.18c) bounds Ciphering key data at 2675 total, hence 2672 value octets and at most 16 sets. The open message upper range alone admits 65535. Bind the tighter IE maximum independently of the raw length fields inside a set.
* [§9.11.3.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.38) allows up to 32 definitions. Each definition has a one-byte LI and at most 255 following bytes. Under exact concatenation the value cannot exceed 8192 even though both carriers allow 8320. Preserve the advertised bound and derive the tighter structural ceiling. No receive tail permission follows from the difference.

#### Can the outer size identify a cut?

For each CE site forget the item selector and prefix. Enumerate a residual r from 0 to 256. For every positive pair a,b in the projected item set with a + b = r, retain the first return a. Count once per loop and r whenever two distinct returns exist. The [probe ledger](extent-tests-v8.csv) keeps the test-specific meaning of `accept`. It is a count of matches to the stated rule.

* For 16 stride loops, 1,603 of 4,112 residuals are divisible. Apply cardinality and tail policy separately. An even residual of zero does not establish a mandatory item.
* All 37 other loops admit multiple first returns in their local size projections. This gives 6,126 loop/residual pairs. In 28 loops one item and two items can also have the same total. These collisions discard evidence deliberately. They do not establish ambiguity of the same bytes. CE-39 admits 35 = 17 + 18 = 18 + 17. The first window LI distinguishes the cuts. CE-03 and CE-52 instead need the operation-selected count before the suffix. CE-29 and CE-30 must retain the unresolved shape delegate.
* A known local length may describe just one field. At CE-12 read the DNN and then the TAI LV. At CE-20 stop before the optional category. At CE-32 with LCI clear require independent evidence before treating trailing bytes as padding. A bound does not by itself identify the last ID under an ignore policy.

[Binding order](extent-blocks-v8.csv) gives 48 single-target, 9 shared and 7 split blocks. B4 and B55 change masks for IPHC and ECS. Keep the leaf tests. [CHOICE](extent-choice-v8.csv) spans 35 groups and 154 arms. 86 use predicates alone, 52 use numeric keys alone, 11 carry both and 5 need residual recovery. No explicit key repeats within a group. Derive 10 repeated comparisons under the earlier equivalence checks. Keep the EBI restriction separate. A positive residual still requires a valid selected body.

#### COUNT and width

The 28 count domains contain 6,291 rule/value pairs. Compare n times a conservative minimum item width to the available budget. The selected parent cases in 9 domains screen out 1,324 pairs. For the other 19 this particular check adds no reduction. Enforce operation, presence and designated list separately. [Edge probes](extent-edges-v8.csv) record individual cases.

| COUNT | Upper bound | Assumptions |
|---|---:|---|
| C4 | 84 | [§9.11.4.13](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.13). In the 255-byte component region subtract the component tag and count. Each selected media entry takes at least 3 including LI, flags and a required value. |
| C6 / C7 / C8 / C9 | 62 / 58 / 62 / 62 | Use a 1-byte device ID as the minimum in this slice. Include the selected connection header, required address and range count. A port range occupies 4. The last two maxima cannot be combined. |
| C10 | 254 | [§9.11.4.38](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.38). Count plus identifiers must fit 255. Keep the receive ignore for zero. |
| C11 / C12 / C13 | 250 / 14 / 125 | From 255 subtract 3 definition bytes and 2 component bytes. Minimum item sizes 1/17/2. Allow zero content for the first two only as a capacity relaxation. With PSAC subtract one more byte. |

**New joint guard.** In E20 under [§9.11.4.41](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.41), let L be the device length and d the identifier length. Check L ≥ 1 + d before subtraction. Residual zero requests suspension. Skip the entire connection CHOICE. With positive residual dispatch on the session type, then validate the region. A mandatory four-way dispatch would reject suspension. At d = 1 and L = 2 the value terminates after the ID. The four-byte outer minimum is reachable in this projection. The ID content is outside the experiment.

**Width and offset.** [C25](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_5gsm_ies.proto#L6437) lacks a typed bit width. [§9.11.4.36](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.4.36) fixes it at 8 bits. At zero-based offset 1 + q after the QFI count and q entries, read exactly one byte for the parameter count p. Minimum extent is 2 + q + 2p before typed parameter payloads. Preserve the aggregate minimum of 6 separately. For C24 and C25 keep both reverse links. Compare [typed length cases](extent-width-v8.csv) for known parameters. The exact-body rows constrain content width. Other rows give framing ceilings.

**Direction.** [TS 24.008 V19.5.0 §10.5.6.3](https://www.etsi.org/deliver/etsi_ts/124000_124099/124008/19.05.00_60/ts_124008v190500p.pdf#page=659) gives different LI widths by ID and direction. Scan 131,072 pairs. There are 3 wide uplink IDs and 8 wide downlink IDs. Across 7 uplink and 8 downlink uses, 85 site/ID pairs disagree with an unconditional one-byte reading. Keep the selector authoritative over the default. L7 is constant. In L13 under [§9.11.2.10](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.2.10) classify A− by high nibble before the logical 0A lookup. Of 256 initial bytes, literal dispatch differs on 17, covering A0–AF and 0A. Keep the original low nibble. Unknown tags require a separate receive policy.

#### Nested capacities and interpretation

Use the [packing ledger](extent-packing-v8.csv). Each row fixes an item count and computes reachable lengths by repeated set addition before the indicated cap.

* At [§9.11.3.100](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.100) let s be the S-NSSAI LV size in {2,3,5,6,9}. A location entry occupies 4 + s + 8n with n in 1–300. The five residues modulo 8 differ. All 1,500 pairs give distinct sizes from 14 to 2413. The 16 largest entries fit exactly in 38608. This equality checks arithmetic. Validate both transmitted fields.
* At [§9.11.3.101](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.101) a time entry occupies 2 + s plus windows of 17, 18 or 26. With 255 value octets, at most 12 minimum entries of 21 fit, even with a stated limit of 16. For one entry at minimum s the window budget is 251. It fits at most 14 minimum windows. Enumerating 4,080 triples with at most 15 windows across the five LV sizes gives 5 empty cases, 2,261 fitting and 1,814 overflowing. The entry has 230 distinct fitting lengths.
* At [§9.11.3.108](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.108) L68 is s plus 0 or 3. The only totals are 2/3/5/6/8/9/12. At 5/6/9 read the inner LI before deciding on the timer. At 5, both 2 + 3 and 5 + 0 fit. Never infer timer presence from total size alone.
* Under [§9.11.3.87](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.87), E129 can reach 197 octets including LI. A 3140-byte value fits 15 such entries. Adding a sixteenth requires 3152. The 32-entry limit still applies independently. For L51 the projected list of at most 16 unmapped LV items of width 2 or 5 in 2–80 allows 74 lengths.
* Under [§9.11.3.86](https://itecspec.com/3gpp/rel-19/24.501/s/9.11.3.86), assume the pinned nonempty plain list when LCI is set. A 65533-byte entry value reserves 4 fixed bytes and 2 LI bytes. Round the remaining 65527 down to a multiple of 4, giving 65524. With CAILI reserve another 2 + 7 first, giving 65516. With the smallest plain list the extra list can use at most 65521. The case of only enhanced IDs needs separate adjudication. Never relax a typed minimum solely from this inequality.

#### Migration decision

Of the 69 earlier locally reconstructible layouts, 60 have closed explicit descendants. Intersecting that set with SHAPE gives 48 first review candidates, comprising 31 PLAIN and 17 COMPOSE. The other 12 include 10 scenario cases and 2 on the geographical-description path. Closure of references does not prove a safe extent. Keep the original decisions. Check all incoming contracts before sharing code or removing redundant annotations.

**First derivation review.** Intersect existing local decisions with the size evidence. For lengths, require TAIL or NAMED and SHAPE on both the length and its owner. For counts require INFER with both owner and element marked SHAPE. For loops require fixed stride, local or carrier remainder and SHAPE on the owner. For blocks require a shared mask and SHAPE on the owner. This yields 20 length computations, 11 list counts, 6 divisibility checks and 5 shared presence evaluations. Keep the determining region, operation and recovery bindings. These are overlapping opportunities. None authorizes deletion of a source rule. In particular C6–C9 still require the joint parent budget.

Retain the delegated body E4, incomplete delay budget E18 and geographical extent E114 as explicit obligations. HOLD propagates conservatively even for branches a given occurrence may bypass. The [joint proof plan](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#extent-proof) requires concrete extension, independent Decode and Encode tests, malformed prefixes and recovery comparisons. The bounded size sets neither validate all packets nor authorize implementation.
