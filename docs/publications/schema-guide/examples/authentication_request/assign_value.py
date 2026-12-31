#!/usr/bin/env python3
"""Assign the worked AuthenticationRequest with generated Python classes.

The printed PB bytes are Protobuf serialization only. They are not NAS wire
bytes; see derive_wire.py and chapter 1 for the NAS layout.
"""
from nas_5gmm_pb2 import AuthenticationRequest


def main() -> None:
    req = AuthenticationRequest()
    req.extended_protocol_discriminator = 0x7E
    req.security_header_type = 0
    req.spare_half_octet = 0
    req.message_type = 0x56
    req.ng_ksi.nas_key_set_identifier = 3
    req.ng_ksi.tsc = False
    req.spare_half_octet_2 = 0
    req.abba.value = bytes.fromhex("0000")
    req.authentication_parameter_rand.value = bytes.fromhex(
        "00112233445566778899aabbccddeeff"
    )

    assert req.HasField("ng_ksi")
    assert req.HasField("abba")
    assert req.HasField("authentication_parameter_rand")
    assert not req.HasField("authentication_parameter_autn")
    assert not req.HasField("eap_message")
    assert req.ng_ksi.nas_key_set_identifier == 3
    assert req.abba.value == b"\x00\x00"
    assert len(req.authentication_parameter_rand.value) == 16

    pb = req.SerializeToString()
    print("[generated-class assignment; PB bytes only]")
    print(f"ngKSI present: {req.HasField('ng_ksi')}")
    print(f"ABBA present: {req.HasField('abba')}")
    print(f"RAND present: {req.HasField('authentication_parameter_rand')}")
    print(f"PB bytes ({len(pb)}): {pb.hex()}")


if __name__ == "__main__":
    main()
