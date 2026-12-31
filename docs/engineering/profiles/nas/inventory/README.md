# NAS Source Inventory

This directory preserves the historical NAS Codec workbook extraction and its supporting field/framing records.

## Provenance and scope

- Source workbook: `NAS_Codec_形式化验证中间盘点表_v1.11.xlsx`, dated 2026-12-28.
- The extraction contains 54 numbered worksheets, retained as `00.md` through `53.md`.
- It preserves 6,508 non-empty cells and the original evidence links. Empty rows, formatting, and merged-cell styling were omitted during extraction. Worksheets 14 and 15 were split by their original sections. Original tab names and titles are retained.
- Source workbook SHA-256: `4830bf4c2c082f7424fcc50f1b8046f43fd2958b6672d5b7631e3e66f368a6c2`.
- Supporting records: [field/framing inventory](framing.md) and [format and field working notes](docs.md).

## Reading order

1. Start with the [NAS framing facts](../nas-framing.md) for the seven wire-format families and conversion boundaries.
2. Use [worksheet 08](../../../../archive/nas-workbook/08.md) to locate messages.
3. Use [framing.md](framing.md) to inspect the 669 field/framing declarations.
4. Use [docs.md](docs.md) for the source workbook's format analysis, message distribution, and historical registration-request working notes.
5. Use the worksheet index in [README.zh-CN.md](../../../../archive/zh-CN/validation/nas/inventory/README.zh-CN.md) to locate individual topics and their original evidence.

## Evidence limitations

The worksheet contents preserve the state and conclusions at the source workbook's recording time. Historical CI and Lean runs were not rerun as part of this migration. Empty templates, candidate counterexamples, and source-code reachability are not proof results. Do not treat this inventory as a current conformance report or as evidence that the generic Codec runtime implements the recorded behavior.

The detailed NAS-to-generic-model mapping remains owned by [NAS Schema mapping](../nas-schema-mapping.md). Generic semantics remain owned by [Generic Codec Design](../../../architecture/README.md).
