# Bilingual terminology

The two books use the same technical distinctions. This glossary fixes the terms used when a Chinese and English sentence must express the same decision.

| 中文 | English | Meaning in this book |
|---|---|---|
| Schema / 结绳 Schema | Schema | A set of prototype declarations plus typed options that describes protocol structure, constraints and wire rules. It is not a protocol conformance certificate. |
| 描述符 | descriptor | The compiled Protobuf description of files, messages, fields, enums, oneofs and options. |
| 字段号 | field number | The Protobuf member identity. It is an ABI namespace; it is not the NAS IEI. |
| IEI / 信息元素标识 | IEI | The NAS type/tag value on the wire for an information element occurrence. |
| 使用位置 / 出现位置 | use site / occurrence | A particular field occurrence in a carrier. The same reusable type can have different framing at different sites. |
| 标量 | scalar | A single numeric, Boolean, enum or string/bytes value. |
| 枚举 | enum | An integer code space with named constants and a stated unknown-value policy. |
| 位串 / BitN | bit string / BitN | A sequence of N bits in a declared layout. NAS examples commonly express the individual bit regions and their owning carrier. |
| SEQUENCE | SEQUENCE | An ordered product of fields. In the actual Schema this is a message plus layout/order rules. |
| CHOICE | CHOICE | A mutually exclusive selected alternative, represented with a real `oneof` plus a discriminator or wire selector. |
| SEQUENCE OF | SEQUENCE OF | A repeated, counted or bounded list. In Protobuf this is a `repeated` field plus repetition, count and termination rules. |
| 复用类型 | reusable type | A message or enum definition used by more than one occurrence; reuse never erases the use-site framing. |
| 使用位置绑定 | use-site binding | Binding format, presence, tag, length, count and selector at the occurrence where the wire fact is needed. |
| T / L / V | T / L / V | Type/tag, length and value. A prefix measures the value octets it declares, not its own octets and not a later sibling. |
| LV / TLV | LV / TLV | One-octet length + value, optionally preceded by a tag. |
| LV-E / TLV-E | LV-E / TLV-E | Two-octet length in network order + value, optionally preceded by a tag. |
| 必选、条件、可选 | mandatory, conditional, optional | NAS occurrence classes (`M`, `C`, `O`). They answer whether the protocol requires, conditionally permits or optionally permits the IE. They do not by themselves set Protobuf presence. |
| 存在性 / Presence | presence | Whether a field has a separately observable set/unset state at the generated-value boundary. |
| EXPLICIT | EXPLICIT | Presence is observable. Edition 2023 files inherit EXPLICIT unless an override says otherwise. |
| IMPLICIT | IMPLICIT | No separate presence; an assigned default and an unassigned field can collapse to the same observation. |
| 显式覆盖 | explicit override | A field-level `[features.field_presence = ...]` setting that overrides the file-level default. |
| 派生值 | derived value | A length, count or other value computed from another fact. Omitted input, caller-supplied zero and output-only echo are different cases. |
| 外部委托 | delegate | A named handoff of an independently framed value to a specified external value domain. Only the boundary and retained opaque bytes are in this Schema. |
| 错误归属 | error ownership | The stage or component responsible for detecting and classifying a failure: `protoc`, Load, Encode, Decode, budget or an external procedure. |
| Encode / Decode / Load | Encode / Decode / Load | The public lifecycle. Load admits and compiles a Schema; Encode and Decode are independent directional operations. |
| 首个错误 | first error | The earliest ordered failure. Recovery may not hide it or publish a partial value. |
| 回滚 / 原子性 | rollback / atomicity | A failed operation restores its call-local state and publishes no partial result. |
| 合同推演 | contract derivation | A result obtained by applying accepted rules to a value, without claiming that a production implementation ran it. |
| 隔离验证 | isolated verification | A bounded test of a carrier, descriptor or generated object in a specified environment. It is not production acceptance. |

