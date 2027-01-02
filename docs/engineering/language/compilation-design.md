# RC1 · Admission and deterministic compilation

> **Language V1 · FROZEN** · [#10 A](https://github.com/odango-chan/jiesheng-codec/issues/10) · [32435381](https://github.com/odango-chan/jiesheng-codec/blob/324353811ead75630206fa61f230cd9049f1f6ea/docs/design/schema/compilation-design.md)  
> The abstract mapping from validated source to CoreSyntax. Parser choice, physical scheduling, executable plan layout and compiler conformance remain subject to engineering review.

[Source boundary](../architecture/schema-contract.md) · [Types](type-system.md) · [Grammar](../architecture/grammar-coverage.md). Generation of the descriptor bytes precedes Load. Load admits the artifact and constructs the plan. CallState belongs to a subsequent invocation. Failure publishes nothing.

```mermaid
flowchart TD
  A[.proto + imports] -->|Generate| B[FileDescriptorSet]
  B -->|Load| C[SourceContract]
  C --> D[CoreSyntax IR]
  D --> E[ProfilePlan]
  C --> F[LoadError]
  D --> F
  E -->|Decode or Encode| G[CallState]
```

<a id="ld-v"></a>
## 1. From declaration to S

Pin the root file, ordered include roots, exact import bytes, option descriptors, generator version and flags. Check source-only conflicts before generation. Compile with imports. Check matching package, type, extendee, extension number, wire type, cardinality and version before decoding option values. Retain raw slices, source paths, omitted versus explicit values, synthetic oneofs and repeated order. Reject duplicate logical keys, unresolved imports or symbols, option collisions, unknown codec fields at any depth and lost required evidence. Only classified unrelated metadata may pass through. See [A5 artifact boundary](semantic-contracts.md#artifact-bridge).

For §2.1 take the exact artifact identity and import closure as sourceId, the nonempty PROFILE file package as protocolId, the pinned codec option family as encodingRuleId, VERSION as semantic version and the ordered SET records in that closure as the registry revision under sourceId. Key provenance by file path, qualified owner, field number or group name and nested option path with occurrence. Keep matching clause references if supplied, otherwise leave clauseMap empty and protocol conformance pending. Do not infer a Profile from traffic.

<a id="source-rejection"></a>

**A-F3 · Option rejection stage.** The frontend retains field number, wire type, raw span, nested path and artifact identity. Observable loss of required bytes fails there. Source validation covers the entire closure including excluded paths before restricted pruning or lowering. Unknown codec subfields inside known options, unknown required options and unclassified extensions give InvalidSource here, without producing a validated S. Only metadata proven irrelevant to semantics can pass through unchanged. Follow [§6.3](semantic-contracts.md#fault-contract) for stage, dependency and source order. Unknowns have no global priority. Required known but unsupported constructs fail support closure. Failure to lower a well-formed supported source losslessly is a compilation preservation defect, never an unknown option. Publish no plan on failure.

## 2. Normalize without executing

Resolve a closed symbol graph. Reject value recursion, duplicate IDs and noncontiguous real arms. Type-check all declarations, then specialize by use site. Treat a pure CHOICE as one slot. Expand constraints and intersect at that slot. Keep references to shared definitions plus typed bindings. Apply the [matrix](../architecture/grammar-coverage.md#support) from inside out. Start with the element, wrap repetition, then its field FRAME and finally WHEN. Put row framing outside the chosen member. The C2 fold may be empty. A called sequence returns its actual cursor. Its enclosing C3 checks the exact extent after child checks. For an exhausted root the root C2 checks Exact before its exit tests. An explicit final remainder field is a real last child. Use a normal bytes slot for preservation. Only the stated IGNORE_SUFFIX flag generates discard. A DERIVE carrier stays a C1 slot. Grouped slots share one acquisition. Append ordered checks to C2. Fail on conflicting owners.

Build separate graphs for receive and send (activation, measurement, emission, verification). Edges mean requires before use. Carry path guards, occurrence identity, units, ownership and fact availability through joins. Distinguish a limit from an exact end. A received prefix is an independent fact, its later verification is a sink. Send may count a supplied list before writing its carrier. A cycle through an unchosen branch is harmless only with an infeasibility witness. Missing producers fail even in an acyclic graph.

<a id="ld-u"></a>
## 3. Prove the static premises or reject

Apply [Full or Restricted](semantic-contracts.md#support-domain). Validate all required caller paths, including failures and recoveries. Check effective partitions, inverse keys, selector access before dependent framing, and joint satisfiability of presence, case, size, count, units, sibling reserves and ownership. Demand a feasible witness per promised case or a checked unreachable classification. A deliberate denial is a disposition. It cannot substitute for promised success. Require nonempty supported budgets, bounded arithmetic, progress, interface limits and rollback storage.

For a reference decision procedure, split finite guards and numeric domains, intersect interval and mask constraints, then check residual combinations over the fixed bounded Profile using finite enumeration if needed. Summarize repetitions with checked invariants or unroll to the certified bound. Treat external results by their finite contract. Never test only sampled packets. Unknown required proof fails admission. Exhausted Load resources report denial separately. Validity of an actual incoming length, data-dependent fit and live budget checks remain scheduled operations.

## 4. Instantiate once

Produce a finite immutable DAG. Use dependency order, then bytewise UTF-8 file and owner name, numeric source index and phase index to break ties, never reorder wire slots, checks or operand visits. Traverse definitions before uses, assign stable indices and keep source back-pointers. Bind entry edges into DispatchTable and MessageEntry, precompute masks, effective row domains, inverses and exact or checked dynamic bounds. Share a template only for identical static parameters. Preserve caller bindings, transaction points and costs per use. The support manifest is the projection of the verified cases. Publish once after all checks.

For the packet, resolve #9 before #2 by source position. Save their joint mask. The flag feeds both guards, the bounded body owns its count, the selected item row owns L, the completed body returns to echo, and CHECK consumes no bits. On send measure active descendants in dependency order, left to right for siblings. Record the selected row, spans and any external measurement token. Emit in wire order, checking every measured return. Charge actual work in each phase. Run exit assertions once after the tail and before commit. No measured output or temporary child result escapes failure.

Preserve the EMPTY CaseId, retained key binding and childless result under the [singleton relation](semantic-contracts.md#unit-send). Reject entry EMPTY, unrecoverable keys and loss of required presence. Freeze original rows and charge sites under the [canonical schedule](semantic-contracts.md#probe-order) before domain subtraction or indexing. Store hit depth and retain all ordinary row costs on miss. Compare inverse and forward checks at every budget cut. For [marker windows](semantic-contracts.md#marker-window) retain physical item starts, probe limits and the unique marker owner. Reserve bounded storage for starts and staged bits. Reject missing cross-item or parent handoff evidence before publication.

**#10 · Compilation preservation.** The inverse index caches only [structural candidates](semantic-contracts.md#candidate-keys) and forward probe depth. Keep payload failures on their child edges. Bind [directional spans](semantic-contracts.md#measure-span) per occurrence. Preserve the assertion edge after return and before the successor, with carrier path and position. Fusion and sharing may not advance failures, substitute projected lengths or remove denial points.

<a id="choice-preservation"></a>
## 5. Preserving choices during Load

Check each step under [Semantic Contracts §16.4](semantic-contracts.md#compilation-equivalence). A5 verifies that actual extraction distinguishes absence, defaults and explicit choices. A6 traces each legal outcome from source to IR, IR to plan and across optimization. Check for extra results in reverse. A precomputed preferred encoding needs independent evidence for representation of the original relation and agreement of the precomputation with the specified policy. Keeping only the preference with no way to recover full meaning loses declaration information.

Check error precedence, recovery and commit boundaries under identical bindings and budgets. Changing the observable first denied action breaks equivalence even if ample budgets yield equal bytes. See [§16.3](semantic-contracts.md#execution-adequacy) for execution obligations.

<a id="protocol-expand"></a>
## Library expansion before admission

For a [library](encoding-rules.md#library) include its extension family and complete ordered MODULE rules in encodingRuleId and registry identity. Read options with the exact family, validate hosts and real groups, then index definitions and bindings before applying defaults. No import-order priority. A duplicate binding from a different rule is ambiguous. Preserve each input occurrence even when an index shares a row. Keep explicit overrides and their sources.

For the NAS author edition resolve (absolute owner, member) to its v8 condition binding. Zero matches adds no condition. With one match any supplied ID must agree. Derive a sibling's owner from that declaration. Order starts at one in descriptor order, counting a real group once. Keep an explicit position for exceptions. Type 1 follows four value bits on V or TV, V may infer them from bit_width. Other V/TV use Type 3. T uses Type 2, short and extended length forms Types 4 and 6. Derive tag and prefix widths as specified. Reject disagreement, multiple classifications, late dependencies and unresolved references. Require one IEI for tagged rows and none for untagged. Intersect the IE bounds, each supplied local bound and capacity separately. A broader local citation never widens a type.

For each normalized fact retain its source path, supplying module, expansion rule and resolved type or row. Preserve the original descriptor separately. Construct SourceContract only after interpretation. Translate wire work to IR under §2, prove §3 before planning, and bind versions before each use. A syntactically complete edition can still fail admission. The authoring checker verifies finite projections and selected errors. It makes no ProfilePlan size or execution claim.

The NAS adapter expands implicit carriers during object projection (§4.4.1), then binds each checked constant or measured equation at its C1 slot. Bind explicit UTF-8 to the bounded C1 octet projection. Lower SEND to ComponentsTest on the specific child exit. Preserve order and source identities per attempted row and predicate in both IR and the bound plan. Never place the check on every use of a shared IE or implement it by a late wire REF. A non-IMEISV PEI accepts a different set of completed arms from IMEISV.

Check condition ownership per absolute target and direction. BOTH occupies both directions and overlaps either individual direction. Split bindings still identify one rule. Both SUCI interpretations read the raw SUPI format from the same ancestor. Reject this specialization on missing direction, overlap or ambiguous ancestor. For a QoS rule, check the use-site count source against the selected list owner. Only that call's outer stop changes. Reject specialization if the rule limit, item region or trailer shape cannot be established in order. See the [NAS delta](../profiles/nas/nas-schema-mapping.md#a4-repair).

For the generated NAS profile, join SHAPE_TABLE to the existing BOUNDARY by rule ID in every closure. Reject missing, ambiguous or inconsistent source, rows, widths and count bounds before admitting this specialization. Only the selected path consumes a value. See [source versus generated readiness](../profiles/nas/incomplete-rule-impact-audit.md#a4-restricted).

<a id="authoring-expansion"></a>
## Proposed V1 structural expansion

**PROPOSED · [scope](../architecture/schema-contract.md#authoring-revision).** Use the original descriptor graph as input to the [source relation](semantic-contracts.md#authoring-relation). Never discard the original option slices. No rewritten descriptor serves as a second source.

1. Resolve edition, scope and field identity. Reject a missing required source or a conflicting explicit statement before considering defaults. Treat a synthetic oneof only as presence.
2. Form the ordered product, taking a real group once at its declared position. Lower it to the existing C2 and the group to C4. Preserve a pure choice's existing direct C4 versus explicit C2 frame distinction. A product containing a check, another member or a separately observable frame cannot lose that frame. Do not silently infer an empty product or synthesize a selected arm.
3. For repeated members form C6 only after resolving its stop and projection. Demand a unique typed key for C4 and one owner for each consumed bit. Apply [type defaults](type-system.md#authoring-types) and [encoding defaults](encoding-rules.md#authoring-text) from prior independent evidence only. No circular width inference or matching by field names. Compare candidates across all use sites, including alternate paths.
4. Record each inferred fact with its original declaration, unit, source of evidence and default rule. Preserve supplied facts as supplied. Reject conflicting interpretations, unresolved necessary facts or unsupported combinations through existing admission categories. Perform the normal static checks before any plan is published.

For example a preceding derived integer and a repeated child are insufficient to choose an element count over a byte extent. Require the missing relationship. Keep direction, boundary and call-specific obligations distinct even when a child type is shared. Generation loss must not be repaired by guessing a default.

### Direct PB candidate under #68 · proposed admission

Resolve the [public role](encoding-rules.md#direct-pb-transfer) and [subtype target](type-system.md#direct-pb-domain) in separate descriptor scopes. Check role uniqueness, parameter shape, representability and domain inclusion before laying out bits. A missing or ambiguous target, conflicting declaration or unowned position blocks admission. Preserve field identity and declaration order separately. Never substitute a local limit for a shared width, recover a missing endpoint from a comment, or discard a constraint when normalizing a descriptor. A normalized comparison needs a separate comparison of every removed fact. This proposal makes no change to the frozen RC1 reader.
