[Study index](README.md) · [Original lines 1022–1048](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L1022-L1048) · Historical evidence only


<a id="placement-matrix"></a>
### 4.1.22 All ten placements by branch · PROPOSED

The [49-row matrix](placement-admission-v8.csv) joins [the ten v8 rules](registry-asn1-v8.csv) to [24 segments and 27 fields](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/placement-vectors.json). Keys are (ID, branch), before specialization by carrier. Each slash separates successive segments. A dash denotes absence, including inactive targets on excluded rows. Width zero consumes nothing. Offsets are relative to the owner, excluding the P09 TLV header. Expressions document the arithmetic, not executable options. Unlisted keys have no normal schedule. Retain explicit reserved and receive actions.

- ORDER uses the selected sequence and checked child ends. BIND also needs the stated typed width, corrected predicate, count, cardinality or remainder relation. Both are candidate local schedules only.
- LIMIT requires a restricted domain or retention action. REVIEW lacks a resolved disposition. EXCLUDE provides no ordinary branch. None authorizes unconditional migration. Encode counts are ORDER 9, BIND 33, LIMIT 0, REVIEW 0, EXCLUDE 7. Decode counts are 8, 33, 2, 2, 4 respectively.

| ID | Rows | Derivation and condition for use |
|---|---:|---|
| P01 | 14 | [Operation and count](audit-12.md#qos-cases) give F physical filter octets. At 4+F select T=0/1/2. Only operations 3–6 have all three shapes. P8 denotes an eight-bit precedence. Eight shapes differ from v8. |
| P02 | 8 | Branch on nonzero E-UTRA, NR and TAI lengths e,n,t after c0 of length c. Both masks absent fails applicability. Presence alone does not prove an assigned bit. |
| P03 | 1 | After D DNN octets stop exactly at 2+D+t. The nested TAI contract is still required. |
| P04 | 3 | For block content L and S-NSSAI value size S, k=L−1−S. Exclude zero, keep 1..16, and on UE receipt skip excess to this block end. |
| P05 | 4 | [LCI/CAILI](audit-21.md#placement-scope) select plain length A and optional additional content B. Row 00 suppresses both targets even when the unrestricted ID split is blocked. |
| P06 | 3 | For list content J and NSAG content L, R=L−3−J after priority. Omit, consume one exact LV or reject. |
| P07 | 1 | [Figure interpretation](audit-21.md#placement-scope) gives DNN, S-NSSAI and TAI value lengths D,S,t in succession. |
| P08 | 3 | After the embedded LV, R=L−1−S selects absence, three timer octets or rejection. |
| P09 | 7 | [One uplink and six downlink shapes](audit-21.md#placement-scope). No source layout. Bind the carrier and independent flag law before replacing the anchor. |
| P10 | 5 | Delete, or four HEIPI/PILPI pairs H,P. For a present list, length B must cover exactly one physical record before any filtering. |

**Witnesses.** In P01 the UE's rule-change request, network command and establishment acceptance have different preconditions. [§6.3.2.4](https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf#page=652) narrows the command domain. In particular QC-02's empty replacement is a framing witness only. Preserve the [Profile decisions in PR #27](https://github.com/odango-chan/jiesheng-codec/pull/27).

P02's first positive vector has e=n=0. Keep its eight-segment span expectation, exclude it as send evidence. The key occupies 16 octets by both the 128-bit declaration and 18−2 adjacent positions. Its UTC delegate owns five octets. The local end is 29+c+e+n+t. The 33-octet short IE witness still fails the outer minimum.

For P06, J=2 and L=5 leave no TAI. L=13 requires t=7. A declared 8 cannot borrow the next entry. For P08, L=5 permits S=4 alone or S=1 followed by a timer. Totals 6 and 9 are also ambiguous without S. For P10, the v8 [payload loop](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto#L12363-L12422) can exhaust multiple records. Enforce §9.11.4.39 note 2 separately. Two complete records may fill the region and still fail.
