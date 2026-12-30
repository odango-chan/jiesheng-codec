from pathlib import Path
from collections import Counter
import csv,sys
p=Path(sys.argv[1])
def observed(file):
    return {(x[1],x[2]):x[3].split('/')[0] for x in map(str.split,file.read_text().splitlines()) if x and x[0]=='OBS'}
base=observed(p/'probes.log')
for label in ['necessary','tx']:
    new=observed(p/(label+'.log'))
    assert new.keys()==base.keys()
    changed=[(k,base[k],v) for k,v in new.items() if base[k]!=v]
    print('CHANGE',label,len(changed),changed[:12])
    assert new['flow','D-1']=='exact' and new['flow','D-7']=='exact'
    if label=='necessary':assert new['flow','U-7']=='D-CONDITION_VIOLATION'
gen=p/'G'/'gen'
with (gen/'reserved.csv').open() as file: cases=list(csv.reader(file))[1:]
with (gen/'paths.csv').open() as file: sites=list(csv.reader(file))[1:]
with (p/'disposition.csv').open('w',newline='') as file:
    w=csv.writer(file,lineterminator='\n')
    w.writerow('clause owner key routes outcome probe_wire'.split())
    tally=Counter()
    for clause,owner,key,scope,wire in cases:
        group=clause.removeprefix('9.11.')
        verdict=base['upu-wrapper' if scope=='IE' else 'res-'+group+'-'+owner,key]
        if scope=='IE':
            wire='7e006806'+(len(wire)//2).to_bytes(2,'big').hex()+wire
            verdict='outer-'+verdict
        route=Counter()
        for g,d,path,role,*_,reach in sites:
            if g.split('.')[0]!=owner or reach.startswith('blocked'):continue
            if '.registration_accept_type_6_ie_container.' in path:role='T6'
            if owner=='QosRule':role='Q-'+role
            route[d+'-'+role]+=1
        assert route
        w.writerow([clause,owner,key,'|'.join(k+'='+str(v) for k,v in sorted(route.items())),verdict,wire])
        tally[verdict]+=1
    assert sum(tally.values())==571 and tally['exact']==15
    print('VERDICTS',tally)
for line in (p/'disposition.csv').read_text().splitlines():print('DATA-verdict',line)
