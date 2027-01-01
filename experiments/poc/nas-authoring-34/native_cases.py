"""Independent value probes. This module is only loaded by the PR experiment."""
from collections import Counter
from itertools import product
import json
import sys


def limits(f,key='size'):
    x=f.get(key,[(0,'MAX')])[0]
    return x if isinstance(x,tuple) else (x,x)


def verify(codec,types,products,bindings,reports):
    sys.path.insert(0,str(bindings))
    import nas_values_pb2 as pb
    s=Counter()

    def sample(f):
        k=f['type']
        if 'actual-parameters' in f:
            return {'value':sample(f['actual-parameters'][0])}
        if k in types:
            return sample(dict(types[k],**{a:f[a] for a in ('size','restricted-to') if a in f}))
        n=limits(f)[0]
        if k=='NULL':
            return None
        if k=='INTEGER':
            return limits(f,'restricted-to')[0]
        if k=='BOOLEAN':
            return False
        if k=='OCTET STRING':
            return bytes(n)
        if k=='BIT STRING':
            return bytes((n+7)//8),n
        if k=='UTF8String':
            return 'a'*n
        if k=='SEQUENCE OF':
            return [sample(f['element']) for _ in range(n)]
        if k=='CHOICE':
            a=f['members'][0]
            return a['name'],sample(a)
        assert k=='SEQUENCE',f
        return {a['name']:sample(a) for a in f['members'] if not a.get('optional')}

    def trip(k,x):
        raw=codec.encode(k,x,check_constraints=True)
        assert codec.decode(k,raw,check_constraints=True)==x,k

    for k,t in products.items():
        try:
            x=sample(t)
            trip(k,x)
            s['asn_types']+=1
            for c in ([t] if t['type']=='CHOICE' else [m for m in t['members'] if m['type']=='CHOICE']):
                for a in c['members']:
                    pair=a['name'],sample(a)
                    trip(k,pair if c is t else {**x,c['name']:pair})
                    s['asn_arms']+=1
        except Exception:
            print('Native failure',k,flush=True)
            raise
        cls=getattr(pb,k)
        for f in cls.DESCRIPTOR.fields:
            obj=cls()
            n=f.name
            if f.is_repeated:
                seq=getattr(obj,n)
                if f.message_type:
                    seq.add()
                else:
                    seq.append(0)
            else:
                assert not obj.HasField(n)
                if f.message_type:
                    getattr(obj,n).SetInParent()
                else:
                    setattr(obj,n,f.default_value)
            copy=cls.FromString(obj.SerializeToString())
            assert len(getattr(copy,n))==1 if f.is_repeated else copy.HasField(n)
            if f.containing_oneof:
                assert copy.WhichOneof(f.containing_oneof.name)==n
                s['pb_arms']+=1
            s['pb_fields']+=1
    assert (s['asn_types'],s['asn_arms'],s['pb_fields'],s['pb_arms'])==(474,183,1970,183)
    for k,t in products.items():
        for i,f in enumerate(t['members']):
            if types.get(f['type'],{}).get('type')!='NULL':
                continue
            assert f['name'].replace('-','_') not in getattr(pb,k).DESCRIPTOR.fields_by_name
            c,=[v for v in t['members'][i+1:] if v['type']=='CHOICE']
            codes={a['tag']['number'] for a in c['members']}
            assert len(codes)==len(c['members']) and max(codes)<2**int(f['type'][8:])
            s['derived_keys']+=len(codes)
    assert s['derived_keys']==17
    print('Native values',dict(s),flush=True)
    fragments(types,s)
    print('Native probes',dict(s),flush=True)
    (reports/'probes.json').write_text(json.dumps(s,indent=2,sort_keys=True))


def fragments(types,s):
    def arms(t):
        return {a['tag']['number']:a for a in t['members'] if 'class' not in a.get('tag',{}) and 'tag' in a}

    def members(k):
        return types[k]['members']

    def width(f):
        if f['type']=='Boolean':
            return 1
        t=types[f['type']]
        if t['type']=='NULL':
            return int(f['type'][8:])
        while t['type'] in types:
            t=types[t['type']]
        return limits(t,'restricted-to')[1].bit_length()

    # TS 24.501 8.2.1 / 8.2.5. No optional IE in this fixture.
    for kind in ('AuthenticationReject','AuthenticationRequest'):
        request=kind=='AuthenticationRequest'
        for ksi in range(16 if request else 1):
            raw=bytes.fromhex('7e0056' if request else '7e0058')
            if request:
                raw+=bytes([ksi,2,0,0])
            bits=''.join(format(a,'08b') for a in raw)
            result=''
            def walk(k):
                nonlocal bits,result
                for f in members(k):
                    if f.get('optional'):
                        continue
                    if f['type']=='LV':
                        n=int(bits[:8],2)
                        lo,hi=limits(members(f['actual-parameters'][0]['type'])[0])
                        data=bits[8:8+n*8]
                        assert lo<=n<=hi and len(data)==8*n
                        result+=format(len(data)//8,'08b')+data
                        bits=bits[8+n*8:]
                    elif types[f['type']]['type']=='SEQUENCE':
                        walk(f['type'])
                    else:
                        w=width(f)
                        v=int(bits[:w],2)
                        bits=bits[w:]
                        if 'restricted-to' in f:
                            assert v==limits(f,'restricted-to')[0]
                        result+=format(v,'0%db'%w)
            walk(kind)
            assert not bits and int(result,2).to_bytes(len(raw),'big')==raw
            s['plain_messages']+=1

    # Same finite alphabet as factoring.differential, now interpreted
    # through the new alternatives, list bounds and nested tail types.
    root=members('QosRule')
    assert [width(a) for a in root[:-1]]==[8,16,3,1]
    ops=arms(root[-1])
    assert set(ops)==set(range(1,7))
    assert [width(a) for a in members('QosFlowBinding')]==[1,1,6]
    assert [width(a) for a in members('PacketFilter')[:-1]]==[2,2,4,8]
    assert [width(a) for a in members('PacketFilterIdentifier')]==[4,4]

    def lengths(seq):
        sizes={0}
        for f in seq:
            add=lengths(members(f['type'])) if f['type']=='QosModificationTail' else {1}
            sizes={i+j for i in sizes for j in add|({0} if f.get('optional') else set())}
        return sizes

    def decode(wire,ul):
        end=3+int.from_bytes(wire[1:3],'big')
        if end<4 or end>len(wire):
            return None
        data=wire[3:end]
        tag,dqr,n=data[0]>>5,data[0]>>4&1,data[0]&15
        if tag not in ops:
            return None
        first,*seq=members(ops[tag]['type'])
        assert width(first)==4
        ids=[]
        if seq and seq[0]['type']=='SEQUENCE OF':
            item=seq.pop(0)
            lo,hi=limits(item)
            if n<lo or (hi!='MAX' and n>hi):
                return None
            stride={'PacketFilter':3,'PacketFilterIdentifier':1}[item['element']['type']]
            for i in range(n):
                chunk=data[1+i*stride:1+(i+1)*stride]
                if len(chunk)!=stride:
                    return None
                if stride==3 and (chunk[0]>>4!=3 or chunk[1:]!=b'\1\1'):
                    return None
                ids.append(chunk[0]&15)
            data=data[1+n*stride:]
        else:
            if limits(first,'restricted-to')!=(n,n):
                return None
            data=data[1:]
        if len(data) not in lengths(seq):
            return None
        tail=tuple(data[:1])
        if len(data)==2:
            tail+=(data[1]>>6&1 if ul else None,data[1]&63)
        return (wire[0],ops[tag]['name'],dqr,ids,tail),wire[end:]

    def encode(value):
        ident,arm,dqr,ids,tail=value
        code,= [i for i,f in ops.items() if f['name']==arm]
        body=members(ops[code]['type'])
        full=any(f.get('element',{}).get('type')=='PacketFilter' for f in body)
        data=bytes([code*32+dqr*16+len(ids)])
        for i in ids:
            data+=bytes([48+i,1,1]) if full else bytes([i])
        if tail:
            data+=bytes([tail[0]])
        if len(tail)==3:
            data+=bytes([(tail[1] or 0)*64+tail[2]])
        return bytes([ident])+len(data).to_bytes(2,'big')+data

    next_rule=bytes.fromhex('01000140')
    for op,n,t,d,ul in product(range(1,7),range(16),range(4),range(2),[False,True]):
        ids=list(range(15,15-n,-1))
        items=bytes(ids) if op==5 else b''.join(bytes([48+i,1,1]) for i in ids)
        trailer=bytes([0 if d else 255,64*d if ul else 63,0])[:t]
        payload=bytes([op*32+d*16+n])+items+trailer
        raw=b'\x17'+len(payload).to_bytes(2,'big')+payload
        parsed=decode(raw+next_rule,ul)
        expected=(n==0 if op in (2,6) else n>0 if op in (3,5) else True)
        expected&=(t==2 if op==1 else t==0 if op==2 else t<=2)
        assert (parsed is not None)==expected
        if not expected:
            s['qos_reject']+=1
            continue
        val,rest=parsed
        assert val[3]==ids and rest==next_rule and encode(val)==raw
        s['qos_roundtrip']+=1
        if n:
            cut=len(items)
            assert decode(raw[:1]+cut.to_bytes(2,'big')+payload[:cut]+next_rule,ul) is None
            s['qos_cut']+=1
    assert [s['qos_'+k] for k in ('roundtrip','reject','cut')]==[632,904,600]

    # TS 24.008 table 10.5.154. Same identifier in the two directions.
    for owner,wire in [('UplinkAdditionalParameter',bytes.fromhex('002300')),
                       ('DownlinkAdditionalParameter',bytes.fromhex('0023000401000140'))]:
        f=arms(types[owner])[int.from_bytes(wire[:2],'big')]
        w={'WideTLV':1,'WideTLV-E':2}[f['type']]
        body=wire[2+w:]
        assert len(body)==int.from_bytes(wire[2:2+w],'big')
        child=f['actual-parameters'][0]['type']
        if body:
            assert child=='RequestedQosRules'
            v,r=decode(body,False)
            assert r==b''
            body=encode(v)
        else:
            assert not members(child)
        assert f['tag']['number'].to_bytes(2,'big')+len(body).to_bytes(w,'big')+body==wire
        s['epco_35']+=1

    # TS 23.032 table 2a. Compare the body extent after the first octet.
    shapes=arms(members('SorGeographicalAreaDescription')[1])
    fixed={0:6,1:7,3:10,8:8,9:13,10:12,11:12,12:17,13:12,14:17}
    for b in range(256):
        key,n=divmod(b,16)
        expected=6*n if key==5 and n>=3 else fixed.get(key)
        a=shapes.get(key)
        extent=None
        if a and a['type']=='OCTET STRING':
            extent=limits(a)[0]
        elif a:
            count,points=members(a['type'])
            lo,hi=limits(points)
            assert width(count)==4
            if lo<=n<=hi:
                extent=n*limits(members(points['element']['type'])[0])[0]
        assert expected==extent
        s['sor_no_shape' if extent is None else 'sor_extent']+=1

    # Figure reading only. Optional values occupy fixed slots and the
    # presence bitmap follows the spare prefix. Compare canonical output.
    spare,*fields=members('ExtendedVlanPcpDeiComponent')
    assert all(f.get('optional') for f in fields)
    views=set()
    for b in range(256):
        flag=pos=8-width(spare)
        pos-=len(fields)
        canonical=0
        for f in fields:
            flag-=1
            pos-=width(f)
            if b>>flag&1:
                canonical|=1<<flag|b&((1<<width(f))-1)<<pos
        assert pos==0 and canonical==((b&48)|(b&14 if b&32 else 0)|(b&1 if b&16 else 0))
        views.add(canonical)
        s['vlan_octets']+=1
    assert len(views)==27
    s['vlan_views']=len(views)

    # TS 24.501 9.11.2.10. Outer frames only. Protect a following A1.
    aa=arms(types['ServiceLevelAaParameter'])
    assert set(aa)=={16,32,48,64,80,112,10}
    assert [width(a) for a in members('ServiceLevelAaPendingIndication')]==[3,1]
    assert members('UnknownServiceLevelAaParameter')[-1]['type']=='LV'
    for key in aa:
        prefix={10:0,112:2}.get(key,1)
        assert aa[key]['type']=={0:'TV4',1:'TLV',2:'TLV-E'}[prefix]
        for n in ([0,1] if not prefix else [1,255,256,65535] if prefix==2 else [1,255]):
            frame=bytes([0xa0+n]) if not prefix else bytes([key])+n.to_bytes(prefix,'big')+bytes(n)
            wire=frame+b'\xa1'
            tag=wire[0]>>4 if wire[0]>=128 else wire[0]
            w={'TV4':0,'TLV':1,'TLV-E':2}[aa[tag]['type']]
            length=int.from_bytes(wire[1:1+w],'big')
            end=1+w+length
            assert wire[end:]==b'\xa1'
            payload=wire[1+w:end]
            rebuilt=(bytes([tag])+len(payload).to_bytes(w,'big')+payload if w
                     else bytes([tag*16+(wire[0]&1)]))
            assert rebuilt==frame
            s['aa_frames']+=1
    assert members('N3qaiEntry')[2]['type']=='Count8'
    assert limits(members('AlternativeNssai')[0])==(0,8)
    assert limits(members('SorCmci')[1])[0]==0
    for t in types.values():
        for f in t.get('members',[]):
            if f.get('name')=='alternative-nssai':
                assert f['type']=='TLV' and f['tag']['number']==76 and f['optional']
                s['empty_nssai_sites']+=1
    assert s['empty_nssai_sites']==2

    # Repeat the archived relation witnesses against the actual new AST.
    # Unknown items count physically but do not contribute retained values.
    entry=members('N3qaiEntry')
    ident,measure,choice=members('N3qaiParameter')
    assert [width(f) for f in (entry[0],entry[2],ident,measure)]==[8]*4
    assert [entry[i]['element']['type'] for i in (1,3)]==['N3qaiQosFlowIdentifier','N3qaiParameter']
    known=arms(choice)
    assert set(known)==set(range(1,16)) and known[1]['type']=='FiveQi'
    assert measure['type']=='Length8' and width(members('FiveQi')[0])==8

    def scan(wire,end):
        i=0
        def take(n):
            nonlocal i
            if n>end-i:
                raise ValueError
            i+=n
            return wire[i-n:i]
        q=take(take(1)[0])
        count=take(1)[0]
        retained=[]
        for _ in range(count):
            key,n=take(2)
            body=take(n)
            if key in known:
                assert known[key]['type']=='FiveQi' and n==1
                retained.append((key,body))
        return q,count,retained,i

    for key,n in product(range(16,256),(0,1,255)):
        raw=bytes([1,5,2,key,n])+bytes(n)+bytes([1,1,9])
        wire=raw+bytes([1,1,9])
        q,count,kept,end=scan(wire,len(raw))
        assert (q,count,kept,end)==(bytes([5]),2,[(1,bytes([9]))],len(raw))
        rebuilt=bytes([len(q)])+q+bytes([len(kept)])+b''.join(bytes([k,len(b)])+b for k,b in kept)
        assert rebuilt==bytes([1,5,1,1,1,9]) and rebuilt!=raw
        s['n3qai_retained']+=1
        for stop in {0,1,2,3,4,len(raw)-4,len(raw)-1}:
            try:
                scan(wire,stop)
            except ValueError:
                s['n3qai_cuts']+=1
            else:
                raise AssertionError('borrowed from next entry')
    assert (s['n3qai_retained'],s['n3qai_cuts'])==(720,4800)
