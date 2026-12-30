"""Disjoint controls. Keep exact counts, reasons and wire observations."""
from collections import Counter
import csv
from pathlib import Path
def lines(path):return Counter(Path(path).read_text().splitlines())
common=lines('../q.sorted')
for arm in ('reference','lv','wide','aa','directed'):
    got=lines('../s-'+arm+'.log')
    delta=got-common
    if arm in ('reference','lv'):
        assert got==common
        continue
    if arm!='wide':
        assert got==lines('../s-wide.log'),arm
    def totals(log):
        result=Counter()
        for row in log.elements():
            if row.startswith('L-DIFF '):
                for col in row.split('map[')[1][:-1].split():
                    k,n=col.split(':')
                    result[row.split()[1],k]+=int(n)
        return result
    want=totals(common)
    for mode,n in [('samples',1),('prefix',34),('append',2)]:
        want[mode,'rejectSame']-=n
        want[mode,'diagDiff']+=n
        want[mode,'changedError']+=n
    assert totals(got)==want
    assert all(row.startswith('L-DIFF ') for row in common-got)
    assert all(row.startswith(('L-DIFF ','N-OBS ','L-CHANGE ')) for row in delta)
    changes=[]
    for row in sorted(delta.elements()):
        if not row.startswith('N-OBS '):continue
        _,op,wire,before,after=row.split()
        assert op=='D' and wire.startswith('7e00690100') and before.startswith('old=INVALID_LENGTH/-1///relay_key_request_parameters//')
        raw=bytes.fromhex(wire)
        declared=int.from_bytes(raw[4:6],'big') if len(raw)>=6 else None
        phase='short-li' if declared is None else 'short-body' if len(raw)<6+declared else 'inner'
        if phase=='inner':assert 'RelayKeySuciUeId' in after,after
        else:assert 'TRUNCATED' in after,after
        changes.append([wire,phase,declared,len(raw)-6 if declared is not None else None,before[4:],after[4:]])
    assert Counter(r[1] for r in changes)=={'short-li':1,'short-body':33,'inner':3}
    for _,phase,_,_,_,diag in changes:
        assert diag.startswith({'short-li':'TRUNCATED/4/','short-body':'TRUNCATED/6/','inner':'INVALID_LENGTH/13/'}[phase])
    with open('../s-'+arm+'-errors.csv','w',newline='') as file:
        out=csv.writer(file);out.writerow(['hex','phase','length','available','LV','LV-E']);out.writerows(changes)
    with open('../../docs/validation/nas/r-s-relay.csv') as fh:
        expected=list(csv.DictReader(fh))
    assert len(expected)==len(changes)
    for r,(wire,phase,declared,available,before,after) in zip(expected,changes):
        assert int(r['wire_bytes'])*2==len(wire) and wire.endswith(r['append_hex'])
        for fmt,diagnostic in (('LV',before),('LV_E',after)):
            assert diagnostic.split('/')[:2]==[r[fmt+'_error'],r[fmt+'_offset']]
        raw=bytes.fromhex(wire)
        if phase=='short-li':assert r['declared']=='' and int(r['available'])==len(raw)-4
        elif phase=='short-body':assert (int(r['declared']),int(r['available']))==(declared,available)
        else:
            ident=raw[26:6+declared]
            assert (int(r['declared']),int(r['available']))==(int.from_bytes(ident[:2],'big'),len(ident)-2)
    print('S-delta',arm,Counter(row[1] for row in changes),Counter(row[-1] for row in changes))
for arm in ('reference','lv','wide','aa','directed'):
    with open('../s-'+arm+'.csv') as fh:rows=list(csv.DictReader(fh))
    cases={(r['case'],int(r['length'])):(r['status'].split('/')[0],r['grown'].split('/')[0]) for r in rows}
    print('S-tests',arm,len(rows),Counter(x[0] for x in cases.values()))
    assert len(cases)==len(rows)
    wide=arm not in ('reference','lv')
    relay='relay2' if wide else 'relay1'
    for n in (21,22,254,255,256,257,65534,65535) if wide else (21,22,254,255):
        assert cases[relay,n][0]=='exact'
        assert cases[relay+'-cut',n][0]=='D-TRUNCATED'
    assert cases[relay,65535 if wide else 255][1]=='E-INVALID_LENGTH'
    assert cases['relay1' if wide else 'relay2',21][0].startswith('D-')
    for h in ('2e0100d8-','2e0100d9-'):
        for n in (255,256,65534,65535):
            assert cases[h+'data400101',n][0]=='exact'
            assert cases[h+'data',n][0]==('exact' if arm=='directed' else 'D-CONDITION_VIOLATION')
            for ext in ('','400101'):assert cases[h+'cut'+ext,n][0]=='D-TRUNCATED'
        assert cases[h+'data400101',65535][1]=='E-INVALID_LENGTH'
        if arm=='directed':assert cases[h+'data',65535][1]=='E-INVALID_LENGTH'
        assert cases[h+'400101',3][0]=='D-CONDITION_VIOLATION'
        assert cases[h+'400101a170000101',8][0]=='D-CONDITION_VIOLATION'
        assert cases[h+'a1',1][0]==('exact' if arm=='aa' else 'D-INVALID_LENGTH')
    for n in (4,255,256,65534,65535):
        assert cases['qos',n][0]=='exact',(n,cases['qos',n])
        assert cases['qos-cut',n][0]=='D-TRUNCATED'
    assert cases['qos',65535][1]=='E-INVALID_LENGTH'
    assert len(rows)==90
    suci='suci2' if wide else 'suci1'
    assert [cases[suci,k][0] for k in (12,13,14)]==['D-TRAILING_OCTETS','exact','D-INVALID_LENGTH']
    assert cases['suci1' if wide else 'suci2',13][0].startswith('D-')

# Run after the independent S controls with the directed AA overlay.
import subprocess, sys
subprocess.run([sys.executable, str(Path(__file__).with_name('result_t.py'))], check=True)
