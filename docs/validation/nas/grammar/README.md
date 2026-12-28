# NAS Grammar Source Records

This directory preserves the extracted NAS Schema grammar and registry records. The files are source-analysis inputs, not a normative definition of the generic Codec language and not proof of runtime support.

- [Options and field/enumeration metadata](options.md)
- [Rule records](rules.md)
- [Layout step records](steps.md)
- [Reference records](refs.md)

The generic grammar and its semantic contract are owned by [Generic Codec Design](../../../design/generic-codec/grammar-coverage.md). NAS-specific interpretation and mapping are owned by [NAS Schema mapping](../nas-schema-mapping.md).

The extracted records retain the source snapshot and the original analysis. Do not edit them to silently change protocol semantics. Corrections must cite the source Schema snapshot and be reviewed with the owning NAS validation documents.
