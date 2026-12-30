"""Bounded design witnesses. Run in trial/reference on the pinned checkout."""
from pathlib import Path
import json,re
from collections import Counter

# TS 23.032 v19.0.0 section 7.3, complete first octet INCLUDED.
width={0:7,1:8,3:11,8:9,9:14,10:13,11:13,12:18,13:13,14:18}
def span(data,end):
    if not data or end<1: raise EOFError
    typ,n=divmod(data[0],16)
    if typ==5:
        if n<3: raise ValueError
        size=1+n*6
    elif typ in width:
        size=width[typ]
    else: raise LookupError
    if size>min(end,len(data)): raise EOFError
    return size

res=Counter()
for h in range(256):
    blob=bytes([h])+bytes(91)
    try: k=span(blob,len(blob))
    except LookupError: res['reserved']+=1;continue
    except ValueError: res['polygon-invalid']+=1;continue
    res['defined']+=1
    for end in range(k):
        try: span(blob,end)
        except EOFError: res['cuts']+=1
        else: raise AssertionError
    assert span(blob,k)==k==span(blob,k+1)
assert res['defined']==173 and res['reserved']==80 and res['polygon-invalid']==3
print('GAD-SPANS',res)
# Candidate framing only. Reserved low bits on non-polygons do not certify validity.
assert span(bytes.fromhex('53')+bytes(18),19)==19
assert span(bytes.fromhex('5f')+bytes(90),91)==91

# TS 24.501 table 9.11.4.13.1. Verify all assigned identifiers against source.
codes={1,16,17,33,35,48,64,65,80,81,96,112,128,*range(129,140),145}
src=Path('../../examples/NAS/schema/nas_5gsm_ies.proto').read_text()
msg=src.split('message PacketFilterComponent {',1)[1].split('\n}',1)[0]
seen=[int(x,16) for x in re.findall(r'discriminator: (0x[0-9A-Fa-f]+)',msg)]
assert len(seen)==len(codes)==25 and set(seen)==codes
print('PF-DOMAIN',len(codes),256-len(codes))

# Two structural parsings with the same enclosing length. Small subgrammar:
# PFPI only, one or more complete match-all or protocol filters per entry.
def parses(s):
    if not s: return [()]
    if len(s)<6 or s[2]!=1: return []
    pos=3
    out=[]
    while pos+2<=len(s):
        header,size=s[pos:pos+2]
        if header>>4 not in (1,2,3): break
        payload=s[pos+2:pos+2+size]
        if len(payload)!=size or not (payload==b'\1' or (size==2 and payload[0]==48)): break
        pos+=2+size
        out.extend((pos,)+rest for rest in parses(s[pos:]))
    return out
sample=bytes.fromhex('000a01 11023006 120101 13023011')
assert sorted(parses(sample))==[(7,7),(14,)]
print('DELAY-WITNESS',sample.hex(),parses(sample))

# Isolate a single cause. Keep the original files, readiness bits and all
# actual execution checks. Only named ancestors postpone their GAD preflight.
path=Path('message.go').resolve()
start='func (s *Schema) checkIEExecutable('
before,after=path.read_text().split(start)
needle='for _, r := range rules {'
assert after.split('\n}',1)[0].count(needle)==1
inject='''
        if r.ID == "R-5GMM-SOR-GAD-SHAPE-DESCRIPTION" &&
            (md.FullName() == "ca.protocol.nas.v1.SorUpdateData" ||
             md.FullName() == "ca.protocol.nas.v1.SorAdditionalParameters" ||
             md.FullName() == "ca.protocol.nas.v1.SorSnpnSiLs" ||
             md.FullName() == "ca.protocol.nas.v1.SorSnpnInfoList" ||
             md.FullName() == "ca.protocol.nas.v1.SorGinInfoList") {
            continue
        }
'''
patch=Path('../scoped.go').resolve()
patch.write_text(before+start+after.replace(needle,needle+inject,1))
Path('../overlay.json').write_text(json.dumps({'Replace':{str(path):str(patch)}}))
