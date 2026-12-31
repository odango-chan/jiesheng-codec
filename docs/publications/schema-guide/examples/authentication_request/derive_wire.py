#!/usr/bin/env python3
"""Teaching helper: derive the Authentication Request wire layout.

This is NOT the Jiesheng Codec and NOT a production encoder. It applies only
the occurrence layout of TS 24.501 table 8.2.1.1.1 for the worked values:
EPD, plain security header, message type, ngKSI, mandatory ABBA and optional RAND.
All offsets are octet offsets from the first EPD octet.
"""

from __future__ import annotations

import argparse
from pathlib import Path


class ContractError(ValueError):
    pass


def build_authentication_request(
    *,
    ngksi_identifier: int = 3,
    tsc: bool = False,
    abba: bytes = bytes(2),
    rand: bytes | None = None,
) -> bytes:
    """Return the contract-derived wire bytes for the cut-down worked case."""
    if not 0 <= ngksi_identifier <= 7:
        raise ContractError("ngKSI identifier is 3 bits: expected 0..7")
    if not 2 <= len(abba) <= 255:
        raise ContractError(
            f"ABBA value length {len(abba)} outside 2..255 (M, LV)"
        )
    if rand is not None and len(rand) != 16:
        raise ContractError(
            f"RAND value length {len(rand)} outside fixed 16 octets (O, TV 0x21)"
        )

    epd = 0x7E
    security_header_octet = 0x00  # plain (0) in high nibble, spare 0 in low nibble
    message_type = 0x56          # Authentication Request
    ngksi_octet = (int(tsc) << 3) | ngksi_identifier

    out = bytearray([epd, security_header_octet, message_type, ngksi_octet])
    out += bytes([len(abba)]) + abba        # mandatory LV, no IEI
    if rand is not None:
        out += bytes([0x21]) + rand         # optional TV, IEI 0x21, no length
    return bytes(out)


def derive() -> str:
    base = build_authentication_request()
    with_rand = build_authentication_request(
        rand=bytes.fromhex("00112233445566778899aabbccddeeff")
    )
    assert base.hex() == "7e005603020000"
    assert with_rand.hex() == (
        "7e00560302000021"
        "00112233445566778899aabbccddeeff"
    )

    lines = [
        "[Authentication Request contract derivation; opinionated teaching helper]",
        f"base:       {base.hex(' ')}",
        f"base len:   {len(base)}",
        f"with RAND:  {with_rand[:8].hex(' ')} | {with_rand[8:].hex(' ')}",
        f"with len:   {len(with_rand)}",
    ]
    for label, call in (
        ("ABBA length 1", lambda: build_authentication_request(abba=b"\x00")),
        ("RAND length 15", lambda: build_authentication_request(rand=bytes(15))),
        ("ngKSI identifier 8", lambda: build_authentication_request(ngksi_identifier=8)),
    ):
        try:
            call()
        except ContractError as error:
            lines.append(f"rejected {label}: {error}")
        else:
            raise AssertionError(f"{label} was not rejected")
    return "\n".join(lines) + "\n"


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--write",
        action="store_true",
        help="write the derived transcript next to this script",
    )
    args = parser.parse_args()
    output = derive()
    print(output, end="")
    if args.write:
        (Path(__file__).resolve().parent / "observed-output.txt").write_text(
            output, encoding="utf-8"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
