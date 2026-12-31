#!/usr/bin/env python3
"""Regenerate the publication's generated-class presence observations.

This script deliberately uses a temporary output directory. It does not import
anything from a developer's existing protoc output and it never sends PB bytes
on a NAS wire.
"""

from __future__ import annotations

import argparse
import subprocess
import sys
import tempfile
from pathlib import Path

from grpc_tools import protoc


GUIDE = Path(__file__).resolve().parents[2]
REPO = GUIDE.parents[2]
NAS = REPO / "examples" / "NAS"
FIXTURES = Path(__file__).resolve().parent


def protoc_build(input_root: Path, output: Path) -> None:
    output.mkdir(parents=True, exist_ok=True)
    files = sorted(
        p.relative_to(input_root).as_posix()
        for p in input_root.rglob("*.proto")
    )
    args = [
        "grpc_tools.protoc",
        f"-I{input_root}",
        f"-I{Path(protoc.__file__).resolve().parent / '_proto'}",
        f"--python_out={output}",
        f"--pyi_out={output}",
        *files,
    ]
    code = protoc.main(args)
    if code:
        raise SystemExit(f"protoc failed with exit code {code}")


def has_field(obj, name: str) -> str:
    try:
        return "true" if obj.HasField(name) else "false"
    except ValueError:
        return "ValueError(no presence)"


def pb(obj) -> str:
    raw = obj.SerializeToString().hex()
    return raw if raw else "<empty>"


def emit(label: str, *parts: str) -> None:
    print(f"{label}: " + "; ".join(parts))


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--write",
        action="store_true",
        help="write the observations to observed-output.txt in this directory",
    )
    args = parser.parse_args()

    with tempfile.TemporaryDirectory(prefix="schema-guide-presence-") as tmp:
        out = Path(tmp)
        protoc_build(NAS, out / "nas")
        protoc_build(FIXTURES, out / "fixtures")
        sys.path[:0] = [str(out / "nas"), str(out / "fixtures")]

        from nas_5gmm_pb2 import AuthenticationRequest, RegistrationRequest
        from nas_5gmm_ies_pb2 import (
            FiveGsMobileIdentity,
            Nssai,
        )
        from nas_5gsm_ies_pb2 import ExtendedVlanPcpDeiComponent
        from explicit_default_pb2 import ExplicitDefault
        from implicit_file_pb2 import ExplicitOverride, ImplicitFlag
        from proto3_presence_pb2 import Proto3Bare, Proto3Optional

        print("[generated-class observations; PB bytes only]")
        print("protobuf 7.37.1; grpcio-tools 1.86.1")

        r = RegistrationRequest()
        emit(
            "E1 RegistrationRequest field 13 unset",
            f"HasField={has_field(r, 'non_current_native_nas_key_set_identifier')}",
            f"PB={pb(r)}",
        )
        r = RegistrationRequest()
        r.non_current_native_nas_key_set_identifier.SetInParent()
        emit(
            "E1 RegistrationRequest field 13 empty child",
            f"HasField={has_field(r, 'non_current_native_nas_key_set_identifier')}",
            f"PB={pb(r)}",
        )
        r = RegistrationRequest()
        r.non_current_native_nas_key_set_identifier.tsc = True
        r.non_current_native_nas_key_set_identifier.nas_key_set_identifier = 5
        emit(
            "E1 RegistrationRequest field 13 set",
            f"HasField={has_field(r, 'non_current_native_nas_key_set_identifier')}",
            f"PB={pb(r)}",
        )

        v = ExtendedVlanPcpDeiComponent()
        emit(
            "E2 pcp_present unset",
            f"HasField={has_field(v, 'pcp_present')}",
            f"value={str(v.pcp_present).lower()}",
            f"PB={pb(v)}",
        )
        v.pcp_present = False
        emit(
            "E2 pcp_present false",
            f"HasField={has_field(v, 'pcp_present')}",
            f"value={str(v.pcp_present).lower()}",
            f"PB={pb(v)}",
        )
        copy = ExtendedVlanPcpDeiComponent.FromString(v.SerializeToString())
        emit(
            "E2 pcp_present false round-trip",
            f"HasField={has_field(copy, 'pcp_present')}",
            f"value={str(copy.pcp_present).lower()}",
            f"PB={pb(copy)}",
        )
        copy.ClearField("pcp_present")
        emit(
            "E2 pcp_present cleared",
            f"HasField={has_field(copy, 'pcp_present')}",
            f"value={str(copy.pcp_present).lower()}",
            f"PB={pb(copy)}",
        )
        v = ExtendedVlanPcpDeiComponent(pcp=0)
        emit(
            "E2 pcp zero only",
            f"HasField(pcp)={has_field(v, 'pcp')}",
            f"pcp={v.pcp}",
            f"HasField(pcp_present)={has_field(v, 'pcp_present')}",
            f"PB={pb(v)}",
        )
        v.pcp_present = False
        emit(
            "E2 pcp zero and false flag",
            f"HasField(pcp)={has_field(v, 'pcp')}",
            f"pcp={v.pcp}",
            f"HasField(pcp_present)={has_field(v, 'pcp_present')}",
            f"PB={pb(v)}",
        )

        for value in (30, 0):
            m = FiveGsMobileIdentity()
            m.type_of_identity = 2
            m.guti_or_stmsi_fixed_bits = value
            emit(
                f"E3 guti_or_stmsi_fixed_bits={value}",
                f"HasField={has_field(m, 'guti_or_stmsi_fixed_bits')}",
                f"PB={pb(m)}",
            )

        m = FiveGsMobileIdentity()
        m.type_of_identity = 0
        m.no_identity.SetInParent()
        emit(
            "E4 selected empty oneof",
            f"WhichOneof={m.WhichOneof('identity')}",
            f"HasField(no_identity)={has_field(m, 'no_identity')}",
            f"PB={pb(m)}",
        )
        m = FiveGsMobileIdentity()
        m.type_of_identity = 0
        emit(
            "E4 unselected oneof",
            f"WhichOneof={m.WhichOneof('identity')}",
            f"HasField(no_identity)={has_field(m, 'no_identity')}",
            f"PB={pb(m)}",
        )

        n = Nssai()
        emit(
            "E5 empty Nssai list",
            f"HasField={has_field(n, 'snssai_values')}",
            f"PB={pb(n)}",
        )
        n = Nssai()
        n.snssai_values.add()
        emit(
            "E5 one empty list element",
            f"HasField={has_field(n, 'snssai_values')}",
            f"PB={pb(n)}",
        )

        a = AuthenticationRequest()
        a.authentication_parameter_rand.SetInParent()
        emit(
            "E6 empty RAND child",
            f"HasField={has_field(a, 'authentication_parameter_rand')}",
            f"value_len={len(a.authentication_parameter_rand.value)}",
            f"PB={pb(a)}",
        )

        for obj, label in (
            (ExplicitDefault(flag=False), "F1 Edition 2023 default EXPLICIT"),
            (ImplicitFlag(flag=False), "F1 Edition 2023 file IMPLICIT"),
            (
                ExplicitOverride(flag=False),
                "F1 Edition 2023 field EXPLICIT override",
            ),
            (Proto3Bare(flag=False), "F1 proto3 bare scalar"),
            (Proto3Optional(flag=False), "F1 proto3 optional scalar"),
        ):
            emit(
                label,
                f"HasField={has_field(obj, 'flag')}",
                f"value={str(obj.flag).lower()}",
                f"PB={pb(obj)}",
            )

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
