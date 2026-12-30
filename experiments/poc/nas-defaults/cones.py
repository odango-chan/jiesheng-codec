"""Profile-local cross-products. Only the listed structural gates are modeled."""
from itertools import product
from collections import Counter
from joint import tables,paths,ref,P,target,dp,n,data,write,sites
from joint_vectors import rows,reserved,byte,B,length,remote
def tag(name,*xs):
    dims,mapping,default=tables[name]
    assert len(dims)==len(xs)
    return mapping.get(xs,default)
def classify_id(i):
    typ=i&7;fmt=i>>3
    if typ in (0,5,6,7):return 'reserved'
    if typ==2 and fmt:return 'undefined'
    return {1:'bits' if fmt else 'nai',2:'nai',3:'imei',4:'imeisv'}[typ]
def rshape(i,p):
    ident=classify_id(i)
    proto=p&7
    if ident=='reserved' or proto in (3,6,7):return 'reserved'
    if ident=='undefined':return 'undefined'
    if p&24 and proto!=1:return 'flags-open'
    return 'ports' if p&24 else 'uncontested'
c=Counter();lens=Counter()
for i,p in product(range(16),range(32)):
    typ=i&7;proto=p&7
    it=tag('RemoteUeId.remote_ue_id',typ,i>>3)
    at=tag('RemoteUeProtocolAndAddressInformation.address_information',proto,p>>4,(p>>3)&1)
    assert it==dict(nai=1,bits=2,imei=3,imeisv=3).get(classify_id(i))
    assert at==({1:4,17:5,9:6,25:7}.get(p) if proto==1 else {2:8,5:9}.get(proto))
    c[rshape(i,p)]+=1
    if it is None or proto in (3,6,7):continue
    h=3 if i==9 else 0
    addr={None:0,4:4,5:8,6:8,7:12,8:8,9:6}[at]
    for n in range(256):
        if it==1: idok=n>0
        else:idok=n==(9 if typ==4 else 8)
        if not idok:continue
        body=3+n+addr+h
        lens['too-small' if body<11 else 'fits' if body<=255 else 'overflow']+=1
assert sum(c.values())==512
print('REMOTE-JOIN',c,lens)
# Two bounded entries. The IE lower limit alone does not entail a per-entry minimum.
small=byte(1)+length(b'a@b')+byte(0)
big=byte(1)+length(b'a@ex.net')+byte(0)
lst=byte(2)+length(small)+length(big)
assert len(lst)>=13 and len(small)<11 and len(big)==11
print('LIST-WITNESS',lst.hex())
# EPCO octet counts include one configuration byte and the container id.
# Exercise independent item end, surplus, wrong direction, truncation and next key.
def item(d,v):
    if len(v)<2:raise EOFError
    k=int.from_bytes(v[:2],'big')
    w=2 if k in (65,81,86) or (d=='D' and k in (35,36,48,49,50)) else 1
    if len(v)<2+w:raise EOFError
    size=int.from_bytes(v[2:2+w],'big')
    end=2+w+size
    if len(v)<end:raise EOFError
    if k in (35,36):
        kind=('ignore-contents' if size else 'indicator') if d=='U' else ('value' if size>=({35:4,36:3}[k]) else 'short-value')
    else:kind='other'
    return kind,k,end
ec=Counter()
for d,k,z in product('UD',[35,36],range(8)):
    v=byte(0,k)+length(bytes(z),1 if d=='U' else 2)
    after=B('00410001aa')
    form,code,end=item(d,v+after)
    assert code==k and end==len(v) and item(d,(v+after)[end:])==('other',65,5)
    ec[form]+=1
    for cut in range(len(v)):
        try:item(d,v[:cut])
        except EOFError:ec['cut']+=1
        else:raise AssertionError
print('EPCO-JOIN',ec)
# Three nested layers. Normalize only in the receive view, after identity dispatch.
s=Counter()
for raw,scheme in product(range(256),range(16)):
    if raw&7!=1 or raw&0x88:continue
    fmt=(raw>>4)&7
    v=0 if fmt>=4 else fmt
    assert tag('FiveGsMobileIdentity.identity',raw&7)==14
    assert tag('SuciIdentity.suci_content',v)==(1 if v==0 else 2)
    if v:s['nai-no-scheme']+=1;continue
    ok=tag('SuciImsiContent.scheme_output',scheme)
    assert (ok is None)==(3<=scheme<=11)
    s[('rx-' if fmt else 'both-')+('known' if ok else 'reserved')]+=1
print('IDENTITY-JOIN',s)
# Independent first octet controls common to several choices.
for owner,field,dests in [('SorTransparentContainer','sor_data_type',4),('UeParametersUpdateTransparentContainer','upu_data_type',2)]:
    choices=[k for k in tables if k.startswith(owner+'.')]
    assert len(choices)==dests
    for h in range(256):
        assert all(tag(g,h&1)==min(tables[g][1].values())+(h&1) for g in choices)
print('COMMON',2*256,6*256)
# TAI and service area. For count codes above 15 use the receive mapping only.
for k in ['PartialTrackingAreaIdentityList.content','ServiceAreaListPartialList.content']:
    a=Counter()
    for h in range(256):
        t=(h>>5)&3;count=min(16,(h&31)+1)
        if t==3 and k.startswith('Partial'):assert tag(k,t)==None;continue
        if h&128 and (t==3 or k.startswith('Partial')):continue
        size=(4+3*count,7,1+6*count,4)[t]
        assert tag(k,t) and size<=112
        a['ignored-count' if t==3 else 'normalize' if h&31>=16 else 'ordinary']+=1
    print('AREA',k,a)
q=Counter()
for op,count,tail in product(range(8),range(16),range(4)):
    tagid=tag('QosRule.packet_filter_list',op)
    if op in (0,7):q['reserved']+=1;continue
    if op in (2,6) and count: q['bad-count']+=1;continue
    if (op==1 and tail!=3) or (op==2 and tail):q['bad-tail']+=1;continue
    if not count and op in (3,5):q['bad-zero']+=1;continue
    assert tagid==({5:6,1:7,3:7,4:7}.get(op))
    # Witness lengths for one-octet IDs or a three-octet filter per item.
    size=1+count*(1 if op==5 else 3)+tail.bit_count()
    assert size<=65535
    q['structural']+=1
assert q['bad-zero']==8 and q['structural']==205
print('RULES',q)
a=Counter()
for op,e,count in product(range(8),range(2),range(64)):
    if op==2 and not e and count==0:a['absent']+=1
    elif (op==1 and e or op==3) and count:a['active']+=1
    else:a['excluded']+=1
print('FLOWS',a)
# Compare the table and figure orders for ECS. No implicit correction.
print('ECS',sum(tag('EcsAddress.ecs_address',h&15)!=tag('EcsAddress.ecs_address',h>>4) for h in range(256)))

# Interventions affect one binding and are not part of joint.pb equality.
from joint import n
for scope,label in [(n.NAS_CONDITION_SCOPE_BOTH,'necessary'),(n.NAS_CONDITION_SCOPE_ENCODE,'tx')]:
    new=dp.FileDescriptorSet.FromString(data)
    nr=next(fd for fd in new.file if fd.name=='nas_rules.proto')
    rule=next(r for r in nr.options.Extensions[n.nas_file].rules if r.id=='R-QFD-EPS-BEARER-IDENTITY-MO')
    b,=rule.condition.bindings
    assert b.presence_relation==n.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
    b.presence_relation=n.NAS_CONDITION_PRESENCE_RELATION_NECESSARY_ONLY;b.scope=scope
    (target/(label+'.pb')).write_bytes(new.SerializeToString(deterministic=True))
# Group-specific boundary witnesses. Count only these enumerated models.
for d in ('U','D'):
    t=Counter()
    for key,si,extent in product(range(8),range(2),range(30)):
        if key not in (1,2,3):continue
        size={1:5,2:9,3:13}[key]+16*si
        if d=='U' and (key!=2 or si or extent!=9):continue
        if extent==size:t['fits']+=1
    print('PDU',d,t)
assert all(tag('QosFlowParameter.value',k) for k in range(1,8))
# Shared headers require independent mask extraction before ordinary lookup.
assert sum((h>>4==10) for h in range(256))==16
assert all(tag('ServiceLevelAaParameter.value',h>>4)==8 for h in range(160,176))
for t in [0,1]:
    assert tag('PeipsAssistanceInformationTypeParameter.information_value',t)
    assert tag('LpWuspsAssistanceInformationType.value',t)
for p in [0,1,2,3,5]:
    assert (tag('Non3gppDevice.connection_information',p)!=None)==(p!=0)
for key in [1,2,3]:
    assert tag('MulticastMbsSessionInformation.multicast_mbs_session_id',key)
# 6-bit IPv4v6 control. For each active port-range count use 1 and 255.
ip=Counter()
for h in range(64):
    v4=h&3;v6=(h>>3)&3
    if 3 in (v4,v6):ip['reserved']+=1;continue
    assert bool(tag('Ipv4v6ConnectionInformation.ipv6_address_or_prefix',v6))==bool(v6)
    for c4,c6 in product((1,255) if h&4 else (0,),(1,255) if h&32 else (0,)):
        # One identifier octet plus its length plus control. Entry length omits itself.
        size=3+4*(v4==1)+(0,16,17)[v6]+int(c4>0)+int(c6>0)+4*(c4+c6)
        ip['fits' if size<=255 else 'overflow']+=1
print('IP46',ip)
# Direction, declared length and type must agree for transport handoffs.
for d,ack in product('UD',range(2)):
    for name in ['SorTransparentContainer','UeParametersUpdateTransparentContainer']:
        assert all(tag(k,ack) for k in tables if k.startswith(name+'.'))
        offered=[size for size in (16,17,18,19,20) if ack==int(d=='U') and (size==17 if ack else size>=19)]
        assert offered==([17] if ack else [19,20]) if ack==int(d=='U') else not offered
# A single N3QAI entry with 1 QFI, n parameters of common width w.
cases=Counter()
for count,w in product(range(256),range(256)):
    size=3+count*(2+w)
    cases['under' if size<6 else 'over' if size>65535 else 'fits']+=1
print('N3QAI',cases)
# ODACD: single DNN component. Entry body includes precedence, PSAC/category,
# criteria length, type, pair count, and pairs. Nonempty DNN octets only.
od=Counter()
for count,w in product(range(1,256),range(1,256)):
    criteria=2+count*(1+w)
    od['criteria-over' if criteria>255 else 'entry-over' if 3+criteria>255 else 'fits']+=1
print('ODACD',od)
# Reconcile 571 logical keys with the final Go observations in a separate step.
