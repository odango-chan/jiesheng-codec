"""Check the two counting units and layout assumptions for the v0.4 example."""
import itertools, json, csv
from pathlib import Path
from check_model import decode, encode, partitions
import os
os.chdir(Path(__file__).resolve().parent)
p=json.loads(Path('pages.json').read_text(encoding='utf8'))
assert len(p)==14
assert all(page['e'][0][4]==24 for page in p[1:])
assert sum(el[0]=='tb' for page in p for el in page['e'])==1
assert len([el for el in p[0]['e'] if el[0]=='ribbon'])==10
assert all(sum(int(z[0]) for z in slide['notes'])==6 for slide in p[2:])
assert len(list(csv.reader(open('contrast.csv',encoding='utf-8-sig'))))==401
for i,page in enumerate(p,1):
    for el in page['e']:
        if el[0]=='t':
            _,x,y,z,sz,*_=el
            assert 0<x<960 and 0<y<540 and sz>=8
        elif el[0]=='tb':
            _,x,y,ws,hs,rows,align,sz,_=el
            assert all(len(r)==len(ws) for r in rows) and len(rows)==len(hs)
            assert x+sum(ws)<=934 and y+sum(hs)<500 and sz>=8
rows=next(t[5] for t in p[12]['e'] if t[0]=='tb')
for n in range(8):
    acc=0
    for v in itertools.product(range(3),repeat=n):
        b=bytes(v)
        choices=list(partitions(b))
        assert len(choices)<=1
        for head,tail in [(b'',b''),(b'\x82',b'\xff'*3)]:
            s=len(head)
            a,q=decode(head+b+tail,s,s+n)
            if choices: assert a==choices[0] and q==s+n and encode(a)==b
            else: assert a is None and q==s
        acc+=int(bool(choices))
    assert rows[n+1]==[str(n),f'{3**n:,}',f'{acc:,}',f'{3**n-acc:,}',f'{acc/3**n:.1%}']
print('Verified 14 pages, 12 x 6 min, 400 color pairs, and all 6560 runs by length.')
try:
    import pdfplumber
except ImportError:
    print('Optional PDF inspection skipped. Install pdfplumber to enable.')
    raise SystemExit
with pdfplumber.open('Jiesheng-Guide-v0.4.pdf') as pdf:
    assert len(pdf.pages)==14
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
