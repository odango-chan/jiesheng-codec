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
