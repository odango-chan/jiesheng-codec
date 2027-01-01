"""Standalone authoring study. No integration with Load or the runtime."""
from pathlib import Path
import sys
import asn1tools

src = Path("examples/NAS-ASN1/NAS.asn")
if len(sys.argv)==2:
    mod = asn1tools.parse_files(str(src))['JieshengNAS']
    print('Native types',len(mod['types']),flush=True)
    print('Native format',mod['types']['QosRule'],mod['types']['SorPolygon'],flush=True)
    codec = asn1tools.compile_files(str(src),codec='uper')
    print('Native compiled',len(codec.types),flush=True)
