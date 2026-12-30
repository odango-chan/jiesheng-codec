"""Lock the 416 individual observations and check the isolated O intervention.
Do not use implementation agreement as the protocol oracle.
"""
import csv,sys
from collections import Counter
from pathlib import Path
folder,facts,oldlog,newlog=map(Path,sys.argv[1:])
def read(name):
    with (folder/name).open(newline='') as fp:return list(csv.DictReader(fp))
n=read('m-n-policy-differences.csv')
o=read('n-o-policy-adjudication.csv')
assert len(n)==len(o)==416
keys=['probe_id','kind','wire_hex','old_result','new_result','family','observation','clause']
assert [[r[k] for k in keys] for r in n]==[[r[k] for k in keys] for r in o]
assert len({(r['probe_id'],r['kind'],r['wire_hex']) for r in o})==416
assert Counter(r['disposition'] for r in o)=={'COUNT_CONTRADICTION':360,'MODIFICATION_TAIL':19,'RESERVED_RX':8,'RESERVED_TX':4,'QFI_ZERO':4,'DL_SPARE':4,'MBS_BOUNDARY':8,'MBS_TRUNCATION':4,'CAG_EMPTY_BOTH':2,'CAG_EMPTY_ORDINARY_NONEMPTY_ADDITIONAL':2,'LADN_EMPTY_LIST':1}
f=read('n-o-facts.csv')
assert len(f)==24 and len({(r['source_path'],r['fact_kind']) for r in f})==24
assert Counter(r['decision'] for r in f)=={'DERIVE_EXISTING':1,'RELOCATE_NOT_INFERRED':19,'RELOCATE_TABLE_OPEN':1,'RELOCATE_CONFLICT_OPEN':1,'RETAIN_SUPPORT':2}
expected={' '.join(filter(None,[r['source_path'],r['fact_kind'],r['old_value']])) for r in f if r['decision']!='DERIVE_EXISTING'}
assert set(facts.read_text().splitlines())==expected
def obs(path):
    out={}
    for line in path.read_text().splitlines():
        p=line.split(' ',4)
        assert p[0]=='N-PROBE' and tuple(p[1:4]) not in out
        out[tuple(p[1:4])]=p[4]
    return out
a,b=obs(oldlog),obs(newlog)
for key in a.keys()|b.keys():
    if a.get(key)==b.get(key):continue
    ident,kind,wire=key
    assert ident.startswith('tail~') and ident.rsplit('-',1)[-1] in ('50','503f'),(key,a.get(key),b.get(key))
    raw=bytes.fromhex(wire);count=raw[10]&15
    if count and kind=='D':
        assert key in b and b[key].split(' new=',1)[1],(key,b.get(key))
for r in o:
    if r['disposition']!='RESERVED_RX':continue
    key=(r['probe_id'],r['kind'],r['wire_hex'])
    if r['observation']=='DECODE_LOSS':assert key not in b,(key,b[key])
    else:assert b[key].endswith(' new='),(key,b[key])
print('O-LEDGER',len(o),'row identities;','explicit facts',len(expected),'remaining differences',len(b))
print('O-DELTA',sum(a.get(k)!=b.get(k) for k in a.keys()|b.keys()))
