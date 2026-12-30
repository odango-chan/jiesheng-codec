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
assert Counter(r['other_fault'] for r in o)=={'RESERVED_80':120,'DL_TX_ZERO':30,'-':266}
assert all(r['basis'] and r['procedure'] for r in o)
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
# Observe each execution independently. A missing delta alone gives no outcome.
def results(filename):
    states={}
    for line in Path(filename).read_text().splitlines():
        if not line.startswith("OBS "):continue
        _,family,ident,result=line.split(" ",3)
        key=family+'~'+ident
        assert key not in states,key
        states[key]=result
    return states
states=results('../o-i.log')
expected_o=dict(a)
cnt=Counter()
for r in o:
    key=(r['probe_id'],r['kind'],r['wire_hex'])
    wire=bytes.fromhex(key[2])
    family=r['family']
    if family not in ('tail','q-edge','qos','qos6'):continue
    assert wire[:4] in (bytes.fromhex('2e0101c9'),bytes.fromhex('2e0100cb'))
    assert wire[4]==122 and int.from_bytes(wire[5:7],'big')==len(wire)-7
    end=10+int.from_bytes(wire[8:10],'big')
    assert wire[10]>>5==6 and 11<=end<=len(wire)
    count=wire[10]&15
    suffix=wire[11:end]
    assert len(suffix)<=2 and wire[end:] in (b'',bytes.fromhex('02000140'))
    if count:
        assert r['disposition']=='COUNT_CONTRADICTION' and key[1]=='D'
        diagnostic='INVALID_LENGTH/'+str(end-7)+'/R-COUNT-QOSRULE-PACKET-FILTERS//number_of_packet_filters//ca.protocol.nas.v1.QosRule'
        assert states[key[0]]=='D-'+diagnostic,(key,states[key[0]])
        if diagnostic==r['old_result']:
            del expected_o[key]
            cnt['count_equal_reject']+=1
        else:
            expected_o[key]='old='+r['old_result']+' new='+diagnostic
            cnt['count_different_reject']+=1
    elif suffix[:1]==b'P':
        assert states[key[0]]=='E-INVALID_LENGTH/-1///qos_rule_precedence//'
        if key[1]=='D':
            if not r['old_result']:del expected_o[key]
            else:expected_o[key]='old='+r['old_result']+' new='
            cnt['reserved_rx_preserved']+=1
        else:
            assert key[1]=='E'
            cnt['reserved_tx_rejected']+=1
assert expected_o==b,[(k,expected_o.get(k),b.get(k)) for k in expected_o.keys()|b.keys() if expected_o.get(k)!=b.get(k)][:5]
assert len(b)==352 and cnt==dict(count_equal_reject=60,count_different_reject=300,reserved_rx_preserved=8,reserved_tx_rejected=4),cnt
print('O-LEDGER',len(o),'row identities; explicit facts',len(expected),'remaining differences',len(b),cnt)
print('O-DELTA',sum(a.get(k)!=b.get(k) for k in a.keys()|b.keys()))
