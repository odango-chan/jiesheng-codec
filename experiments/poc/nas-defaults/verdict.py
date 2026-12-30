from pathlib import Path
from collections import Counter
import csv,sys
p=Path(sys.argv[1])
def observed(file):
    return {(x[1],x[2]):x[3].split('/')[0] for x in map(str.split,file.read_text().splitlines()) if x and x[0]=='OBS'}
# Independent masks and offsets in the complete frames, indexed from zero.
def bits(owner,v):
    if owner=='RemoteUeId':return 9,(v[9]&7,(v[9]>>3)&1)
    if owner.startswith('RemoteUeProtocol'):
        i=11+v[10];return i,(v[i]&7,(v[i]>>4)&1,(v[i]>>3)&1)
    i,shift,mask={
      'SuciImsiContent':(11,0,15),'PartialTrackingAreaIdentityList':(7,5,3),
      'OperatorDefinedAccessCategoryCriteriaComponent':(12,0,255),
      'UeParametersUpdateDataSet':(25,0,15),'PeipsAssistanceInformationTypeParameter':(7,5,7),
      'LpWuspsAssistanceInformationType':(7,5,7),'N3iwfIdentifier':(6,0,255),
      'PduAddress':(8,0,7),'QosRule':(10,5,7),'MulticastMbsSessionInformation':(7,0,3),
      'Non3gppDevice':(7,0,7),'Ipv4v6ConnectionInformation':(11,3,3)
    }[owner]
    return i,((v[i]>>shift)&mask,)
def classified(role):
    return {'O':'7.7.1','T6':'7.7.3.1','M':'7.5.1','IE':'handoff',
            'Q-O':'QoS/7.7.1','Q-M':'QoS/7.5.3'}[role]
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
    w.writerow('clause owner key routes outcome probe_wire byte_index raw_octet review'.split())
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
        i,actual=bits(owner,bytes.fromhex(wire))
        assert actual==tuple(map(int,key.split("|"))),(owner,key,i,actual)
        refs=sorted({classified(k[2:]) for k in route})
        w.writerow([clause,owner,key,'|'.join(k+'='+str(v) for k,v in sorted(route.items())),verdict,wire,i,wire[2*i:2*i+2],'|'.join(refs)])
        tally[verdict]+=1
    assert sum(tally.values())==571 and tally['exact']==15
    print('VERDICTS',tally)
for line in (p/'disposition.csv').read_text().splitlines():print('DATA-verdict',line)

# Confirm controls against the original comparison, including the precise stage.
assert all(base['control',str(i)]=='exact' for i in range(11))
assert all(base['original',f'{f}-{s}']=='D-TRAILING_OCTETS' and
           base['normalized',f'{f}-{s}']==('D-ONEOF_SELECTION' if 3<=s<=11 else 'exact')
           for f in range(4,8) for s in range(16))
assert all((base['remote',f'{i}-{p}']=='exact')==(i in {1,2,3,4,9,11,12})
           for i in range(16) for p in range(32))
for k in [35,36]:
    assert base['epco',f'U-{k}-1-0']==base['epco',f'D-{k}-2-0']=='exact'
    assert base['content',f'D-{k}']=='D-INVALID_LENGTH'
assert sum(1 for (family,k),r in base.items() if family=='pf-reserved' and r=='D-UNSUPPORTED_RULE')==231
print('RECHECK',len(base),'unique family keys')
