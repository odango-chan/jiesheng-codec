"""Compile the illustrative X.680 module, compare PB excerpts to compiled sources."""
from pathlib import Path
import sys
import subprocess
import re
import asn1tools

dst=Path(sys.argv[1])
doc=Path('examples/NAS-Protobuf/syntax-examples.md').read_text()
snippet,=re.findall(r'^```python\n(.*?)\n```',doc,re.M|re.S)
subprocess.run([sys.argv[2],'-B','-c',snippet],cwd=dst/'bindings',check=True)
sources=[p.read_text() for p in (dst/'source').glob('*.proto')]
blocks=re.findall(r'^```protobuf\n(.*?)\n```',doc,re.M|re.S)
assert len(blocks)==5
messages=0
for block in blocks:
    for example in block.split('\n\n'):
        assert sum(example in source for source in sources)==1,example
        messages+=1
assert messages==12,messages
module,=re.findall(r'^```asn1\n(.*?)\n```',doc,re.M|re.S)
(dst/'review'/'NasReview.asn').write_text(module+'\n')
spec=asn1tools.compile_string(module,codec='ber')
# Compiler smoke test and value controls only. WITH COMPONENTS is tested
# independently by the PB field/arm matrix, never inferred from BER success.
probes=0
for name,lo,hi in [('FilterLimit',17,1024),('PayloadValue',1,65535),
                   ('AccessControlValue',2,3),('DelayBudgetValue',5,65535),
                   ('CipheringValue',31,2672)]:
    for n in (lo-1,lo,hi,hi+1):
        v=n if name=='FilterLimit' else bytes(n)
        try:
            encoded=spec.encode(name,v,check_constraints=True)
        except asn1tools.ConstraintsError:
            assert not lo<=n<=hi
        else:
            assert lo<=n<=hi and spec.decode(name,encoded)==v
        probes+=1
print('Review examples',messages,'PB declarations',len(spec.types),'ASN.1 types',probes,'boundary checks')
