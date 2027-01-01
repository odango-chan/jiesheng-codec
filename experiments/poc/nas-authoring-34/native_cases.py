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
    assert (s['asn_types'],s['asn_arms'],s['pb_fields'],s['pb_arms'])==(474,183,1973,183)
    bad=dict(sample(types['QosRule']))
    bad.update({'qos-rule-identifier':1,'length-of-qos-rule':1,'rule-operation-code':1,
                'operation':('delete-rule',{'count':0})})
    trip('QosRule',bad)
    s['selector_counterexample']=1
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
        while t['type'] in types:
            t=types[t['type']]
        return limits(t,'restricted-to')[1].bit_length()

    # TS 24.501 8.2.1 / 8.2.3. No optional IE in this fixture.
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
