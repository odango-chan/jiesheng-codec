# NAS SEMANTIC_ONLY Condition Audit — Registry v8

**Disposition:** metadata-boundary audit PASS; protocol-clause revalidation is not claimed.  
**Purpose:** establish whether the 258 `SEMANTIC_ONLY` conditions are dependencies of the stateless wire Codec or metadata for a higher-level protocol-conformance layer.

## 1. Pinned source

This audit uses the exact NAS Schema snapshot already vendored under `tests/fixtures/upstream/NAS/`.

- Source repository: `odango-chan/ca-schemas`
- Source commit: `73b5a7cba27c92217933cec87d414cf408812888`
- Schema: `2.4.0`
- Registry: `v8`
- Registry size: **833 rules**
- Conditional rules: **380**
- Authoritative source: `packages/ca/protocol/nas/v1/nas_rules.proto`
- Generated, byte-checked projection: `packages/ca/protocol/nas/v1/conditional-rules.json`
- `nas_rules.proto` blob SHA: `a5bd9f532c380109c4ee103d351c47d130a0027d`
- `nas_options.proto` blob SHA: `4feb308f9fea661eb532fc5c085753b0aa0dd947`
- `conditional-rules.json` blob SHA: `cfd5d563ea6fe067255de527a08e389dd0cb2f2a`

The vendored `tests/fixtures/upstream/NAS/schema/nas_rules.proto` and `tests/fixtures/upstream/NAS/nascodec/v1/nas_options.proto` have the same blob SHAs. This is a pinned-source audit, not an audit against a floating branch.

## 2. Reproduced classification

| Conditional readiness | Rules | Meaning for the base structural Codec |
|---|---:|---|
| `EXECUTABLE` | 122 | Condition expressions are wire/message-derived and do not require external context flags. |
| `SEMANTIC_ONLY` | **258** | Preserve the typed condition metadata; do not evaluate it in the base structural Codec. |
| Total | **380** | |

The 258 `SEMANTIC_ONLY` rules have exactly one binding each.

### 2.1 Scope

| Declared scope | Bindings |
|---|---:|
| `encode` | 172 |
| `both` | 86 |
| `decode` only | 0 |
| Total | 258 |

The scope field describes the direction in which a higher-level semantic applicability rule is relevant. It does **not** turn the rule into a wire-layout prerequisite or a public Decode/Encode context parameter.

### 2.2 Presence relation

| Relation | Bindings |
|---|---:|
| `SUFFICIENT_ONLY` | 197 |
| `NECESSARY_ONLY` | 58 |
| `BICONDITIONAL` | 2 |
| `ADVISORY` | 1 |
| Total | 258 |

The `presence_relation` is protocol-semantic metadata. The NAS options contract explicitly states that the base structural Codec preserves this relationship but does not evaluate it.

### 2.3 Expression facts

Across the 258 expressions:

- 372 `context-flag` operands;
- 20 `field-value` operands;
- 18 `field-presence` operands;
- 256 distinct context keys.

Every one of the 258 rules contains at least one `context-flag`. Some expressions also combine those external applicability facts with values or presence facts from the message. The flags cover a mixture of UE/network intent, capabilities, procedure outcomes, and protocol state. They must not all be described as cross-message/session state; their lifecycle belongs to the higher-level protocol model.

## 3. Critical wire-layout cross-check

The NAS layout registry contains **64** `CONDITIONAL_BLOCK` references.

A direct reference check against all 258 `SEMANTIC_ONLY` rule IDs found:

- semantic-only rule IDs referenced by a `CONDITIONAL_BLOCK`: **0**;
- all 64 conditional-block references point to `EXECUTABLE` rules.

The 122 `EXECUTABLE` condition rules contain no `context-flag` operands. Their expression operands are message-derived `field-value`, `field-presence`, and `message-direction` facts.

This is the decisive boundary: **none of the 258 SEMANTIC_ONLY rules is used as a wire Conditional Block condition in this pinned Registry v8.** They do not determine byte consumption, field boundaries, repetition termination, or wire branch selection for the base structural Codec.

## 4. Correct interpretation for Jiesheng Codec

The earlier phrase “258 external-context conditions” can be misread as “the public Codec caller must supply 258 facts.” That is not the source contract's meaning.

The NAS options contract states that:

- `CONTEXT_FLAG` is not inferable from the wire;
- it is retained for semantic applicability checks;
- the base structural Codec does not require or evaluate it;
- `NasConditionRule.context_description` documents the keys for a higher-level procedure validator;
- a wire `CONDITIONAL_BLOCK` must use a wire-executable rule, never a `SEMANTIC_ONLY` rule.

Therefore V1 public API remains stateless:

```python
decoded = codec.decode(message_bytes)
encoded = codec.encode(message_value)
```

The base Codec behavior is:

1. **Decode:** parse an optional IE when its actual wire identifier and framing identify it. Preserve the decoded field. Do not reject it merely because external applicability facts are unavailable.
2. **Encode:** encode the fields present in the supplied structured value. Do not infer the caller's protocol intent or decide whether an optional field should be included from external state.
3. **Load:** validate the typed metadata and rule references. Preserve `SEMANTIC_ONLY` conditions as non-executable semantic metadata. Never lower them into wire-layout execution nodes.
4. **Higher-level validation:** a separate protocol-conformance component may evaluate these retained rules against its own procedure/state model. That component is outside the generic Codec API and must not be smuggled into `decode()` or `encode()`.

This boundary does not claim full NAS protocol semantic validation. It claims only that the base structural Codec can parse/emit the declared wire structure without caller-supplied protocol Context.

## 5. Required design corrections

- Remove any wording that implies all 258 rules are unresolved wire dependencies or that they block stateless Decode/Encode.
- Keep the rule IDs, typed expressions, scope, and presence relation in the source metadata and preserve them losslessly.
- Make Load distinguish wire-executable conditions from semantic-only conditions.
- Reject a `SEMANTIC_ONLY` rule if a wire-layout construct attempts to execute it.
- Do not expose `context=`, `DecodeContext`, `EncodeContext`, or `CallerInput` in the V1 public Codec API.
- Keep full protocol-conformance validation as a separately scoped future layer.

## 6. Evidence limits

This audit mechanically classifies the pinned Registry v8 metadata and verifies its use by the wire-layout references. It does **not** independently re-read all 258 normative 3GPP clauses, prove that each source condition is semantically correct, or establish runtime implementation correctness. The existing source-side Phase 2-F.3 report records its separate 380-rule presence-relation review and its remaining review caveats. NAS rights status remains `review-required`.

## 7. Machine-readable inventory

[semantic-only-conditions-registry-v8.csv](semantic-only-conditions-registry-v8.csv) contains one row for each of the 258 rules: stable rule ID, message/field, normative reference, scope, presence relation, context keys, and expression operand kinds. It is a pinned audit extract, not a second source of truth; the authoritative definitions remain in the source DescriptorSet/Registry.
