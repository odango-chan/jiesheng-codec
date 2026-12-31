"""Check source identities and selected textual anchors. No ASN.1 compiler or PER codec."""
from hashlib import sha256
from pathlib import Path
import json
import re
import subprocess

pins = {
    "ngap.pdf": "13d58022663ae9bdd380ec7b649cd77a052d77502a611f77118d2f0dcf59b491",
    "per.pdf": "5ebdb533c83cbeb8162fb39d401882123cc52da1de711f2bcbc5559ce68d4a49",
}
for file, expected in pins.items():
    if sha256(Path(file).read_bytes()).hexdigest() != expected:
        raise ValueError(f"source changed: {file}")

text = Path("ngap.txt").read_text()
blocks = list(re.finditer(r"ASN1START(.*?)ASN1STOP", text, re.S))
names = ["PDU-Descriptions", "PDU-Contents", "IEs", "CommonDataTypes", "Constants", "Containers"]
if len(blocks) != len(names) or text.count("ASN1START") != 6 or text.count("ASN1STOP") != 6:
    raise ValueError("expected six source blocks")
modules = {}
for i, (suffix, block) in enumerate(zip(names, blocks), 3):
    name = "NGAP-" + suffix
    body = " ".join(block[1].split())
    if not re.search(re.escape(name) + r" *\{ *itu-t", body):
        raise ValueError(name)
    modules[name] = dict(clause=f"9.4.{i}", page=378 + text.count("\f", 0, block.start()),
                         sha256=sha256(body.encode()).hexdigest())
    print(name, modules[name])

# Deliberately narrow textual probes. Whitespace extraction is not ASN.1 resolution.
anchors = [
    [r"NGAP-PDU ::= CHOICE", r"initialUEMessage NGAP-ELEMENTARY-PROCEDURE ::= \{[^}]+id-InitialUEMessage CRITICALITY ignore"],
    [r"InitialUEMessage ::= SEQUENCE", r"InitialUEMessage-IEs +NGAP-PROTOCOL-IES",
     r"id-NAS-PDU CRITICALITY reject TYPE NAS-PDU PRESENCE mandatory",
     r"id-RAN-UE-NGAP-ID CRITICALITY reject TYPE RAN-UE-NGAP-ID PRESENCE mandatory"],
    [r"RAN-UE-NGAP-ID ::= INTEGER *\(0\.\.4294967295\)", r"NAS-PDU ::= OCTET STRING",
     r"NRCellIdentity ::= BIT STRING *\( *SIZE *\(36\)", r"nr-unlicensed"],
    [r"ProcedureCode ::= INTEGER *\(0\.\.255\)", r"ProtocolIE-ID ::= INTEGER *\(0\.\.65535\)",
     r"Criticality ::= ENUMERATED *\{ *reject, *ignore, *notify *\}"],
    [r"id-InitialUEMessage ProcedureCode ::= 15\b", r"id-NAS-PDU ProtocolIE-ID ::= 38\b",
     r"id-RAN-UE-NGAP-ID ProtocolIE-ID ::= 85\b", r"maxProtocolIEs INTEGER ::= 65535\b"],
    [r"NGAP-PROTOCOL-IES ::= CLASS", r"WITH SYNTAX", r"ProtocolIE-Field", r"\{ *@id *\}"],
]
for name, block, probes in zip(modules, blocks, anchors, strict=True):
    body = " ".join(block[1].split())
    for pattern in probes:
        if not re.search(pattern, body):
            raise ValueError(f"{name} missing anchor {pattern}")
    modules[name]["anchors"] = probes
version = subprocess.run(["pdftotext", "-v"], capture_output=True, text=True, check=True).stderr.splitlines()[0]
Path("ngap-manifest.json").write_text(json.dumps(dict(pdf=pins, extractor=version, modules=modules), indent=2) + "\n")
print("Verified", sum(map(len, anchors)), "anchors across", len(modules), "blocks")
