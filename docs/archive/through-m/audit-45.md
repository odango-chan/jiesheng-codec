[Study index](README.md) · [Original lines 2843–2891](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#L2843-L2891) · Historical evidence only


<a id="keys-nas"></a>
### 4.1.45 Consolidating W extensions · PROPOSED / finite tests

Pin [ca-schemas 73b5a7c](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/README.md), Schema 2.4.0 and Registry v8. R is the original snapshot. [W](audit-44.md#field-nas) removed 1 F extension from V and introduced 8 field and 3 message extensions for a net increase of 10. Audit all 11 additions. Compile all 461 message types and 1,930 fields per variant. Keep all 833 rules and application field tags.

#### Alternatives and cost

* X groups owner defaults and retains string IDs. BIND also accepts a singular layout. Use common SIZE, WIRE properties and adjacent counter order.
* Y generates 101 typed rule keys on top of X. Keep SOURCE independent.
* Z combines Y's key and origin into a Binding. 17 sites can share a declaration. Another 3 specify only origin. Key-only sites gain a property path.
* [K](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/language-design.md#keys-author) extends Y to the 17 delegations and 1 conditional list layout in M/C/O. Preserve presence and trailer rules. Use 117 symbols covering 115 delegations and 2 layouts.

| Variant | Extensions | Field option uses | Bare fields | Comparable characters | Top-level proto bytes | Descriptor bytes with imports |
|---|---:|---:|---:|---:|---:|---:|
| W | 20 | 1,335 | 649 | 130,731 | 1,763,357 | 1,007,131 |
| X | 13 | 1,332 | 651 | 130,537 | 1,763,171 | 1,007,146 |
| Y | 13 | 1,332 | 651 | 129,585 | 1,765,805 | 1,007,060 |
| Z | 12 | 1,315 | 651 | 129,945 | 1,766,209 | 1,007,266 |
| K | 13 | 1,333 | 651 | 129,357 | 1,766,120 | 1,007,004 |

Count extensions in the experimental common and NAS option libraries only. A field can use multiple extensions. Comparable characters include fields, PACK, SELECT and 4 owner declarations as in W. Complete source bytes include generated enums. K costs 126,497 + 2,674 + 186 = 129,357. Against W this saves 1,374 characters (1.05%). Extension definitions fall by 7 (35%). Field option uses fall by just 2. Including generated code, top-level proto files grow by 2,763 bytes and descriptors shrink by 127 bytes. Field P95 falls from 123 to 121. Fields over 120 characters fall from 112 to 106.

Review K first. It has the shortest application declarations and navigable enum members for all explicit delegation references. Prefer X if minimizing complete source size. Z has the fewest extensions but costs 360 more declaration characters than Y. Separate origin is easier to express without a key. Extension count alone cannot establish semantic simplicity.

The [comparison](binding-options-v8.csv) covers W's original 230 sites, 18 sites in presence options, 2 inherited members of RemoteUeContext and 4 message defaults. K rewrites 159 fields across 137 owners. 153 fields shrink, 6 grow and 1,771 stay unchanged. Registry line numbers refer to the [pinned registry](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/examples/NAS/schema/nas_rules.proto). Check each site by original ID.

#### What can be omitted

1. W uses 3 extensions in 4 message declarations. Independent DEFAULTS properties preserve explicit UNSET and ABSENT. Owner declarations shrink from 198 to 186 characters.
2. K has 119 symbol references across 99 standalone bindings, 18 inside presence options and 2 owner defaults. Expansion yields 123 delegations and 2 explicit layouts. Among 48 FIELD child layout steps, ReceivedMbsInformation.tmgi needs the explicit singular layout. Copying every parent step would add 47 singular associations. Child type alone cannot require an explicit field link.
3. The 123 domain sites reference 115 IDs. Only 4 IDs occur repeatedly and their sources agree across those occurrences in this snapshot. This does not establish a functional dependency of origin on rule. Of 20 standalone SOURCE options, 17 override carrier defaults. The 2 IPv6 prefixes and the Non3gppDevice identifier length lack delegation keys. Removing each of the 20 individually changes effective origin.
4. Across 94 repeated fields, express 33 MIN_ITEMS and 1 conditional REQUIRED_LIST as `(SIZE).min = 1`. Keep the [count versus repetition counterexamples](audit-44.md#field-nas). Leave 13 bytes bounds with unresolved unit obligations outside SIZE. Enforce size and COUNT separately.
5. Of 28 counter pairs, 27 share an owner and 26 are adjacent declarations. Only 2 preceding conditional counters specify order. Recover IPv6 and dual-stack port list orders as 5 + 1 and 10 + 1 respectively. The 5 suppressed aliases are also adjacent but lack this order evidence. Removing any suppression restores a sibling alias. Retain 1 decode-only list and 1 Boolean with a 4-bit outer span and 1-bit member.

#### Number stability

[Initial subset sorting](https://github.com/odango-chan/jiesheng-codec/actions/runs/52641632516) passed within each module. Across sets, 98 of 101 shared keys changed number. D_ABBA moved from 26 to 32. Assign experimental numbers from the [complete catalogue](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/design/schema/compilation-design.md#keys-load) of 115 domains and 205 layouts. All 101 shared keys now agree. D_ABBA is 32 in both sets. A new version still requires migration. Never use the number as a protocol code.

<a id="keys-tests"></a>
#### Reproduction and evidence limits

[CI](https://github.com/odango-chan/jiesheng-codec/actions/runs/52641929959) · [proto / pyi / CSV / keymap](https://github.com/odango-chan/jiesheng-codec/actions/runs/52641929959/artifacts/18196106920) · [YAML](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/.github/workflows/nas-defaults.yml) · [X/Y/Z/K](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/bindings.py) · [LSP](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/relation_lsp.py) · [Projection](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/project.py) · [Replay](https://github.com/odango-chan/jiesheng-codec/blob/acdfb7f17e79ea5b8d90f454ed649ac623239962/experiments/poc/nas-defaults/replay.go)

* Compile X/Y/Z/K separately with protoc 3.21.12, Python 3.12.3 and protobuf 4.21.12. Application classes, field API, shape, raw operational projections and 427 IE sites agree with W. Normalized metadata and 501 application stub class ASTs agree with R. Use W's provenance exclusions and default MSB rules. The option library ABI changes.
* Pyright 1.1.405 resolved 461 classes, 1,929 fields and 1 helper for `for` in each variant. Buf 1.76.0 resolved 101 rule key uses each in Y and Z and 119 in K. Check definition file, line and symbol. K also resolved 918 NAS extensions, 1,387 properties, 542 public options, 1,327 public properties, 4 defaults, 27 selection properties, 427 IE types, 310 other types, 436 frames and 55 PACK values. Navigation ends at generated enum members. Use the ledger for registry bodies. GUI behavior remains untested.
* Inject wrong numbers for 101, 101 and 117 keys in Y, Z and K respectively. All were rejected. K controls include 6 broken count links, 3 broken layout links, collisions, invalid keys, kind and SIZE errors. Check 1,190 local capacity cases over 34 lists. Of 400 finite interval pairs, 290 intersect and 110 are disjoint. Rerun 66,834 selector checks, 278,072 reverse compatibility checks, 1,719 extent scenarios per direction, 34,380 budget cuts and 1,039 QoS parameter wire cases per direction for K.
* Following the [W Go reference method](audit-44.md#field-tests), project each candidate independently to v8 input. Compare each against R on 408 samples and identical structured Encode inputs. Messages, outputs and compared error properties match. Each has 47 Decode rejections, 19 Encode rejections, 339 byte-identical reproductions and 3 re-encodings that differ from input. No differential mismatch on 8,442 proper prefixes, 598 appended inputs, 58 empty constructions and 670 single-field constructions.
* Successful decodes populate 589 distinct fields including 29/159 K rewrites. The remaining 130 were unobserved. All 34 SIZE lists were unobserved in successful samples. Implicit zeros can be invisible. Neither unreachability nor full semantic equivalence follows. The 2 incomplete delegated boundaries remain restricted. See [BK-P1–P6](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/verification/formal/formal-verification.md#keys-proof).
