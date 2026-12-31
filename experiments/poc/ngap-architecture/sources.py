"""Source fingerprints only. No protocol encoding, schema generation or parsing."""
from pathlib import Path
from hashlib import sha256
import re

text = Path("ngap.txt").read_text()
print("ASN markers", text.count("ASN1START"), text.count("ASN1STOP"))
for m in re.finditer(r"NGAP-[A-Za-z-]+\s*\{\s*itu-t",text):
    print("module",m.group().split()[0],text[:m.start()].count("\f")+378)
for r in (r"RAN-UE-NGAP-ID\s*::=\s*INTEGER\s*\([^)]*\)",
          r"NAS-PDU\s*::=\s*OCTET STRING",r"ProcedureCode\s*::=\s*INTEGER\s*\([^)]*\)",
          r"ProtocolIE-ID\s*::=\s*INTEGER\s*\([^)]*\)",
          r"maxProtocolIEs\s*INTEGER\s*::=\s*\d+",
          r"Criticality\s*::=\s*ENUMERATED\s*\{[^}]*\}",
          r"initialUEMessage\s+NGAP-ELEMENTARY-PROCEDURE\s*::=\s*\{[^}]+\}"):
    matched = re.search(r,text)
    print("definition", " ".join(matched.group().split())[:150] if matched else "missing")
for m in list(re.finditer(r"(?m)^\s*([A-Za-z0-9-]+)\s*::=\s*SEQUENCE\s*\{[^}]{0,400}?\.\.\.\s*,\s*([A-Za-z0-9-]+)",text))[:8]:
    print("addition",m.groups(),text[:m.start()].count("\f")+378)
print("headings", re.findall(r"(?m)^\s*(9\.4\.[3-8])\s+([A-Za-z ]+)\s*$", text)[:8])
