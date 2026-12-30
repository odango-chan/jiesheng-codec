"""Recompute displayed case splits from the project audit snapshot, without invoking the Go runtime."""
import os, json
from collections import Counter
from pathlib import Path
os.chdir(Path(__file__).parent)
p=json.loads(Path('pages.json').read_text('utf8'))
ev=json.loads(Path('evidence.json').read_text('utf8'))
assert len(p)==6
assert all(page['e'][0][4]==24 for page in p)
assert all(sum(int(z[0]) for z in slide['notes'])==8 for slide in p)
assert min(e[4] for page in p for e in page['e'] if e[0]=='t')>=8
def hexline(idx, y):
    return ''.join(e[3] for e in p[idx]['e'] if e[0]=='t' and e[2]==y and len(e[3])==2 and all(c in '0123456789ABCDEF' for c in e[3])).lower()
for i,z in enumerate(ev['qos']):
    b=bytes.fromhex(z)
    assert int.from_bytes(b[5:7],'big')==len(b)-7==8 and b[7:10]==b[11:14]==bytes([1,0,1])
    assert [b[10],b[14]]==[[64,192],[192,64]][i]
    assert hexline(0,144+i*32)==z
rows={r[0]:r for r in ev['records']}
tail=[r for r in rows.values() if r[0].startswith('tail')]
assert len(tail)==300 and Counter(r[7] for r in tail)=={'-':210,'RESERVED_80':60,'DL_TX_ZERO':30}
z=rows['tail~U-0-1-50']
assert hexline(1,152.5)==z[1] and z[4:7]==['84','11','12'] and int(z[1][20:22],16)==193
e=[r for r in rows.values() if r not in tail]
assert len(e)==32 and Counter(r[2] for r in e)=={'OMIT':17,'KEEP':4,'DROP_CONTENT':4,'DROP_ECS':1,'DROP_UNKNOWN':2,'DROP_POLICY':4}
assert sum(r[-1]=='PRESENT' for r in e)==11
assert sum(r[2]!='OMIT' and r[-1]=='ABSENT' for r in e)==4
for i,dir in enumerate(['up','down']):
    assert rows[dir+'-0032-1'][1]==hexline(2,129.5+i*35)
    for l in range(2):
        cells=[q[3] for q in p[2]['e'] if q[0]=='t' and q[2]==260+61*i+26*l and q[1]>=113 and q[1]<500]
        assert cells==[dict(OMIT='省',DROP_CONTENT='去值',KEEP='留',DROP_POLICY='策略',DROP_UNKNOWN='未知',DROP_ECS='ECS')[rows[f'{dir}-{k}-{l}'][2]] for k in ['0023','0024','0030','0031','0032','0041','0051','0056']]
r=ev['relay']
assert len(r)==37 and Counter(i[7] for i in r)=={'indicator':1,'body':33,'RelayKeySuciUeId':3}
assert all(i[8:10]==['258','11'] for i in r[-3:])
assert 33-20-2==11 and 258-11==247
assert [2,2+4,2+1,2+1+4,2+1+1]==[2,6,3,7,4]
t=ev['endpoints']
assert (len(t),len({v[0] for v in t}))==(54,48)
assert Counter(v[5] for v in t)=={'min':20,'max':34}
assert [sum(r[8]==k for r in t) for k in ['inherit','role','direction','hold','widen']]==next(e[5] for e in p[5]['e'] if e[0]=='plot')
assert 2*427-407-390-3==54
print('6 pages, 2 QoS wires, 300 first errors, 32 ePCO cells, 37 Relay diagnostics and 54 endpoints checked.')
try:
    import pdfplumber
except ImportError:
    print('Optional PDF inspection skipped. Install pdfplumber to enable.')
    raise SystemExit
with pdfplumber.open('Jiesheng-NAS-Review-v0.6.pdf') as pdf:
    assert len(pdf.pages)==6
    for i,page in enumerate(pdf.pages,1):
        assert abs(page.width-960)<0.1 and abs(page.height-540)<0.1
        chars=[c for c in page.chars if c['text'].strip()]
        assert min(c['size'] for c in chars)>7.95
        assert min(c['x0'] for c in chars)>=0 and max(c['x1'] for c in chars)<=960
        print(i, len(chars), round(min(c['size'] for c in chars),2),round(max(c['x1'] for c in chars),1))
        for line in page.extract_text_lines():
            chars=sorted(line['chars'], key=lambda c:c['x0'])
            for a,b in zip(chars,chars[1:]):
                if b['x0'] < a['x1']-1.2 and abs(a['top']-b['top'])<1.2:
                    print('Check glyphs',i,a['text'],b['text'],round(b['x0']),round(a['top']))
                    break
