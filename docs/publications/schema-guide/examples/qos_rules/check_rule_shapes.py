#!/usr/bin/env python3
"""Teaching helper for six QoS-rule operation shells.

This is NOT the Jiesheng Codec. It models only the operation/count/trailer
constraints stated by the accepted #39 scope and the current rule registry.
It does not encode packet filters and does not establish protocol conformance.
"""

from __future__ import annotations

import argparse
from dataclasses import dataclass
from pathlib import Path


class ContractError(ValueError):
    pass


@dataclass(frozen=True)
class RuleShape:
    operation: int
    list_kind: str       # "full", "ids" or "none"
    count: int
    trailer: str         # "none", "p" or "pq"
    precedence: int = 1
    qfi: int = 1
    segregation: bool = False


def check_shape(shape: RuleShape) -> tuple[int, int]:
    """Validate the shell and return (operation_octet, value_length)."""
    if shape.operation not in {1, 2, 3, 4, 5, 6}:
        raise ContractError(f"operation {shape.operation} has no accepted shell")
    if not 0 <= shape.count <= 15:
        raise ContractError("packet-filter count is 4 bits: expected 0..15")
    if shape.operation == 2:
        if shape.list_kind != "none" or shape.count != 0 or shape.trailer != "none":
            raise ContractError("delete: no list, count 0, no trailer")
    elif shape.operation == 6:
        if shape.list_kind != "none" or shape.count != 0:
            raise ContractError("modify-without-modifying: no list and count 0")
        if shape.trailer not in {"none", "p", "pq"}:
            raise ContractError("modify-without-modifying: trailer is empty, P or PQ")
    elif shape.operation in {1, 3, 4}:
        if shape.list_kind != "full":
            raise ContractError("create/add/replace: selected list is full packet filters")
        if shape.operation in {1, 4} and not 0 <= shape.count <= 15:
            raise ContractError("create/replace: count is 0..15")
        if shape.operation == 3 and not 1 <= shape.count <= 15:
            raise ContractError("add: count is 1..15")
        if shape.operation == 1 and shape.trailer != "pq":
            raise ContractError("create: trailer must contain precedence and QFI")
        if shape.operation in {3, 4} and shape.trailer not in {"none", "p", "pq"}:
            raise ContractError("add/replace: trailer is empty, P or PQ")
    elif shape.operation == 5:
        if shape.list_kind != "ids":
            raise ContractError("delete-filters: selected list is packet-filter identifiers")
        if not 1 <= shape.count <= 15:
            raise ContractError("delete-filters: count is 1..15")
        if shape.trailer not in {"none", "p", "pq"}:
            raise ContractError("delete-filters: trailer is empty, P or PQ")

    if 1 <= shape.count <= 15 and shape.list_kind == "none":
        raise ContractError("a non-zero count cannot select an empty list")
    if shape.trailer in {"p", "pq"} and not 0 <= shape.precedence <= 255:
        raise ContractError("precedence is one octet: expected 0..255")
    if shape.trailer == "pq":
        if not 1 <= shape.qfi <= 63:
            raise ContractError("QFI is 6 bits and excludes zero: expected 1..63")

    trailer_octets = {"none": 0, "p": 1, "pq": 2}[shape.trailer]
    if shape.count != 0:
        raise ContractError("this teaching helper only builds zero-element lists")
    # This helper derives the shell for a zero-element list only. The length
    # counts the operation octet, list bytes and trailer octets after the
    # two-octet length field. Non-zero lists need the unmodelled element bytes.
    value_length = 1 + 0 + trailer_octets
    operation_octet = (shape.operation << 5) | shape.count  # DQR = 0
    return operation_octet, value_length


def build_candidate(shape: RuleShape, rule_id: int = 1) -> bytes:
    if not 0 <= rule_id <= 255:
        raise ContractError("rule identifier is one octet: expected 0..255")
    operation_octet, value_length = check_shape(shape)
    out = bytearray([rule_id]) + value_length.to_bytes(2, "big")
    out.append(operation_octet)
    if shape.trailer in {"p", "pq"}:
        out.append(shape.precedence)
    if shape.trailer == "pq":
        out.append((int(shape.segregation) << 7) | shape.qfi)
    return bytes(out)


def run() -> str:
    cases = [
        ("op1 create, zero full filters", RuleShape(1, "full", 0, "pq")),
        ("op2 delete", RuleShape(2, "none", 0, "none")),
        ("op3 add, zero full filters", RuleShape(3, "full", 0, "pq")),
        ("op4 replace-all, zero full filters", RuleShape(4, "full", 0, "pq")),
        ("op5 delete-filters, zero ids", RuleShape(5, "ids", 0, "pq")),
        ("op6 modify-without-modifying, no trailer", RuleShape(6, "none", 0, "none")),
    ]
    lines = ["[QoS rule shell check; teaching helper, not a Codec run]"]
    for label, shape in cases:
        try:
            value = build_candidate(shape)
        except ContractError as error:
            lines.append(f"{label}: REJECT ({error})")
        else:
            lines.append(
                f"{label}: value={value.hex(' ')} "
                f"(length={len(value) - 3})"
            )

    lines.append("---"
                 " candidate rule value bytes; outer LV-E/TLV-E still applies ---")
    lines.append(
        "op4 example: 01 00 03 80 01 01  (replace-all, zero filters, P+Q)"
    )
    lines.append(
        "op6 example: 01 00 01 c0        (modify-without-modifying, no trailer)"
    )
    lines.append(
        "create positive: 01 00 03 20 01 01  (zero filters, precedence 1, QFI 1)"
    )
    lines.append(
        "delete positive: 01 00 01 40        (length counts the operation octet only)"
    )
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true")
    args = parser.parse_args()
    output = run()
    print(output, end="")
    if args.write:
        (Path(__file__).resolve().parent / "observed-output.txt").write_text(
            output, encoding="utf-8"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
