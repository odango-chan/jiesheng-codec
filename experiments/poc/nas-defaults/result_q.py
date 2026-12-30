"""Independent checks on the campaign, projections and the declared logical cost model."""
from collections import Counter
from pathlib import Path
from check_q import read, rows

def verify(log, active):
    lines = Path(log).read_text().splitlines()
    totals = Counter()
    seen, changes = Counter(), Counter()
    for line in lines:
        if line.startswith('L-DIFF '):
            for x in line.split('map[')[1].strip(']').split():
                key, n = x.split(':')
                totals[key] += int(n)
        if line.startswith('Q-active '):
            seen[line.split()[1]] += 1
        if line.startswith('N-OBS '):
            _, name, op, wire, old, new = line.split()
            assert op=='D' and old!='old=' and new=='new=', line
            changes[wire] += 1
    print('Q-totals',active,totals)
    assert totals['encSame']==1957 and totals['valueSame']==1957
    assert totals['rejectSame']+totals['valueSame']+totals['gain']==14017
    assert not any(totals[key] for key in ('encDiff','lost','changedError','valueDiff'))
    assert seen==changes
    if active:
        expected=Counter(r['wire'] for r in rows)
        # Ten suffixes span the full count grid. Five were absent from L/P deltas.
        for header in ('2e0101c9','2e0100cb'):
            for op in (0xc0,0xd0):
                for count in range(1,16):
                    for tail in ('503f','0101','0141','0181','ff3f'):
                        expected[header+'7a0006010003'+format(op+count,'02x')+tail]+=1
        assert sum(expected.values())==638 and seen==expected, (list((seen-expected).items())[:2],list((expected-seen).items())[:2])
    else:
        assert not seen

verify('../q-0.log', False)
verify('../q-1.log', True)
logs=read('../q-trace.csv')
assert len(logs)==len(rows)
def vector(t):
    return list(map(int,t.strip('[]').split()))

for r,z in zip(rows,logs):
    assert (z['id'],z['code'],z['bit'],z['frontier'],z['resume'])==tuple(r[x] for x in ('id','code','bit','evidence_end','resume'))
    w=bytes.fromhex(r['wire'])
    h=5 if w[0]==126 else 4
    size=len(w)-h
    assert int(z['resume'])==int(z['cursor'])==len(w)
    retained=b''
    if r['family']=='epco':
        assert z['unit_end']==r['unit_end']
        key=w[8:10]
        if r['view']=='PRESENT':
            indicator=key+b'\0' if r['action'] in ('KEEP','DROP_CONTENT') else b''
            value=b'\x80'+indicator+w[-3:]
            retained=b'\x7b'+len(value).to_bytes(2,'big')+value
        steps=9+int(r['id'][-1])+bool(retained)
        cost=[size,steps,3,48+len(retained),32+len(retained),3]
        if r['direction']=='DL':
            assert r['secondary']=='DL_0001_L0@'+str((len(w)-1)*8)
    else:
        cost=[size,3+int(len(w)!=16 or h!=5),1,16,16,2]
    assert vector(z['decode_usage'])==cost,(r['id'],z,cost)
    sent=w[:h]+retained
    assert z['projection']==sent.hex()
    n=len(sent)
    parts=1+bool(retained)
    assert vector(z['encode_usage'])==[n,1+parts+n,parts,n,n,2]
print('Q-cost',len(rows),'decode and encode vectors, projections and positions matched')
