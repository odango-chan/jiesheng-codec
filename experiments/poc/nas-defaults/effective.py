"""Bounded profile experiment. Do not import this in the compatibility projector."""
import sys,csv
from collections import Counter
from pathlib import Path
root=Path(sys.argv[1]).resolve()
out=root/'I/gen'
sys.path.insert(0,str(out))
import nas_5gsm_ies_pb2 as pb
B=bytes.fromhex
groups={r['choice'].split('.')[0] for r in csv.DictReader((out/'sources.csv').open())}
policy=Path(__file__).with_name('actions.csv')
actions={}
for row in csv.DictReader(policy.open()):
    k=(row['group'],row['domain'])
    assert k not in actions and k[0] in groups
    if row['receive']=='skip':
        assert row['bound'] in ('L8','L16','directional','shape','octet','parameter','rule')
        assert row['send']=='deny'
    if row['class']=='reserved':assert row['send']=='deny'
    actions[k]=row
print('I-ACTIONS',len(actions),policy.stat().st_size)
def require(x):
    if not x:raise ValueError
def reject(fn,*args):
    try:fn(*args)
    except ValueError:return
    raise AssertionError(args)
def bounded(buf,n):
    require(0<=n<=len(buf))
    return buf[:n],buf[n:]
def sized(buf,w):
    h,buf=bounded(buf,w)
    return bounded(buf,int.from_bytes(h,'big'))
def one(buf):return bounded(buf,1)[0][0]
def aa(data):
    # Inputs in this fixture language are A-, B-, 20 and 70.
    seen=set();kept=[];raw=[]
    while data:
        octet=one(data);data=data[1:]
        key=octet if octet<128 else octet>>4
        if octet>=128:v=b''
        else:v,data=sized(data,2 if octet==112 else 1)
        raw.append((octet,v))
        if key in seen:continue
        seen.add(key)
        if octet>>4==10:
            a=actions['ServiceLevelAaParameter','Ax-odd' if octet&1 else 'Ax-even']
            if a['receive']=='skip':continue
            require(a['receive']=='pending')
            p=pb.ServiceLevelAaParameter(parameter_type=10)
            p.service_level_aa_pending_indication.service_level_aa_procedure_to_be_performed=True
            assert p.WhichOneof('value')=='service_level_aa_pending_indication'
            kept.append(send_aa(p))
        elif octet==32:
            require(len(v)==5 and v[0]==1)
            kept.append(bytes([32,5])+v)
        elif octet>>4==11:
            require(actions['ServiceLevelAaParameter','unknown']['receive']=='skip')
        else:raise ValueError
    return raw,b''.join(kept)
def send_aa(p):
    require(p.parameter_type==10 and p.WhichOneof('value')=='service_level_aa_pending_indication')
    pending=p.service_level_aa_pending_indication.service_level_aa_procedure_to_be_performed
    row=actions['ServiceLevelAaParameter','Ax-odd' if pending else 'Ax-even']
    require(row['send']!='deny')
    return B(row['send'])
bad=pb.ServiceLevelAaParameter(parameter_type=10)
bad.service_level_aa_pending_indication.SetInParent()
reject(send_aa,bad)
# Operation 6 has no filter bytes. Delegate state checks to the procedure.
def tx(q,d):
    require(q.rule_operation_code==6 and q.WhichOneof('packet_filter_list') is None)
    require(q.number_of_packet_filters==0 and actions['QosRule','6']['send']=='count0')
    p=q.HasField('qos_rule_precedence');f=q.HasField('qos_flow_identifier')
    require(q.HasField('segregation')==f and (p or not f))
    require(not p or q.qos_rule_precedence in range(256) and q.qos_rule_precedence!=80)
    require(not f or q.qos_flow_identifier<=63 and (d=='U' or q.qos_flow_identifier>0 and not q.segregation))
    body=bytes([192+16*q.dqr])
    if p:body+=bytes([q.qos_rule_precedence])
    if f:body+=bytes([64*q.segregation+q.qos_flow_identifier])
    require(q.length_of_qos_rule==len(body))
    return bytes([q.qos_rule_identifier])+len(body).to_bytes(2,'big')+body
def rx(data,d):
    qri=one(data);body,rest=sized(data[1:],2)
    h=one(body)
    require(h>>5==6 and actions['QosRule','6']['receive']=='modify')
    require(not (h&15) and len(body)<=3)
    q=pb.QosRule(qos_rule_identifier=qri,length_of_qos_rule=len(body),rule_operation_code=6,dqr=bool(h&16))
    if len(body)>=2:
        require(body[1]!=80)
        q.qos_rule_precedence=body[1]
    if len(body)==3:
        q.segregation=bool(body[2]&64) and d=='U'
        q.qos_flow_identifier=body[2]&63
        require(d=='U' or q.qos_flow_identifier!=0)
    return q,rest
for d in 'UD':
    for p in [False,True]:
        for f in [False,True]:
            q=pb.QosRule(qos_rule_identifier=1,rule_operation_code=6,length_of_qos_rule=1+p+f)
            if p:q.qos_rule_precedence=0
            if f:q.qos_flow_identifier=1;q.segregation=False
            if f and not p:reject(tx,q,d)
            else:
                assert rx(tx(q,d),d)==(q,b'')
                q.packet_filters.SetInParent();reject(tx,q,d)
    q,rest=rx(B('010003c0010102000140'),d)
    assert rest==B('02000140') and tx(q,d)==B('010003c00101')
    for n in range(6):reject(rx,B('010003c00101')[:n],d)
    reject(rx,B('010000'),d)
    reject(rx,B('010004c0010102000140'),d)
    for v in range(256):
        wire=B('010002c0')+bytes([v])
        if v==80:reject(rx,wire,d)
        else:assert tx(rx(wire,d)[0],d)==wire
        wire=B('010003c001')+bytes([v])
        if d=='D' and v&63==0:reject(rx,wire,d)
        else:assert tx(rx(wire,d)[0],d)==wire[:-1]+bytes([v&(127 if d=='U' else 63)])
print('I-LOCAL tail-presence=8 precedence=512 last-octet=512 prefixes=12')
obs={}
for line in (root/'i.log').read_text().splitlines():
    if line.startswith('OBS '):
        _,kind,k,v=line.split()
        obs[kind,k]=v.split('/')[0]
counts=Counter()
rows=[['kind','case','wire','legacy','profile','effective_body_or_rule']]
for k,key,wire in list(csv.reader((out/'i.csv').open()))[1:]:
    d=key[0];data=B(wire)[4:]
    v,rest=sized(data[1:],2);assert not rest
    if k=='ep':
        assert v[:3]==B('800041')
        v,rest=sized(v[3:],2);assert not rest
    val=b''
    if k in ('inline','ep','aa-edge'):
        try:
            raw,val=aa(v)
            state='keep' if val==v else 'normalize' if val else 'no-effective-parameter'
        except ValueError:state='boundary'
        if k!='aa-edge':
            assert val==(B('a1') if v[0]&1 else b'')
            assert raw==[(v[0],b'')]
        else:
            expected={'a0a1':'','a1a0':'a1','a0200501c0000201':'200501c0000201','200501c0000201a0':'200501c0000201','b0a1':'a1','a1b0':'a1','a0700001':None}[key[2:]]
            assert (None if state=='boundary' else val.hex())==expected
    elif k=='tail':
        try:q,rest=rx(v,d)
        except ValueError:state='syntax'
        else:
            val=tx(q,d)
            assert not rest
            state='keep' if v==val else 'normalize'
        _,_,count,tail=key.split('-')
        assert (state!='syntax')==(count=='0' and tail not in ('50','503f','010100') and (d=='U' or tail!='0000'))
    else:
        if v.startswith(B('01000140')):continue
        try:q,rest=rx(v,d)
        except ValueError:state='syntax'
        else:
            assert rest==B('02000140')
            val=tx(q,d);state='next-rule'
    before=obs[k,key]
    counts[k,state]+=1
    rows.append([k,key,wire,before,state,val.hex()])
print('I-EFFECT',counts)
with (out/'tails.csv').open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(rows)
for r in rows:
    if r[0]!='tail' or r[1].split('-')[2]=='0':print('I-TAIL',','.join(r))
