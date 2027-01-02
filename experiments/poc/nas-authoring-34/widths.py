"""Differential test of the isolated prefix-width preview. No production loader."""
import csv
import json
import re
import sys
from collections import Counter
from copy import deepcopy
from pathlib import Path

out = Path(sys.argv[1])
M,C,O = ('[nas.study.'+x+']' for x in 'MCO')
SEQ, CH, FRAME = ('[codec.'+x+']' for x in ('SEQUENCE_OF','CHOICE','FRAME'))
P = 'PREFIX_BITS'
hits = Counter()
ledger = []


def dump(mode):
    here = out/mode
    sys.path.insert(0,str(here/'bindings'))
    import nas_pb2 as api
    import nas_ies_pb2 as ie
    import nas_options_pb2 as o
    from core import options_pb2 as c
    from google.protobuf import descriptor_pb2 as pb, message_factory, json_format
    fds = pb.FileDescriptorSet.FromString((here/'bindings/nas.pb').read_bytes())
    docs = {d.name:json_format.MessageToDict(d,preserving_proto_field_name=True) for d in fds.file}
    assert len(api.DESCRIPTOR.message_types_by_name)==58
    assert sum(t.GetOptions().HasExtension(o.IE) for t in ie.DESCRIPTOR.message_types_by_name.values())==178
    if mode=='widths':
        for cls in (o.Occurrence,c.SequenceOfOptions,c.Count,c.ChoiceOptions):
            x=cls()
            assert not x.HasField(P) and x.PREFIX_BITS==8
            x.PREFIX_BITS=0
            y=cls.FromString(x.SerializeToString())
            assert y.HasField(P) and y.PREFIX_BITS==0
        assert not c.SequenceOfOptions().HasField('COUNT')
        assert c.SequenceOfOptions(COUNT=c.Count()).HasField('COUNT')
    samples = Counter()
    for mod in (api,ie):
        for m in mod.DESCRIPTOR.message_types_by_name.values():
            if m is ie.Constraint.DESCRIPTOR:
                continue
            cls = message_factory.GetMessageClass(m)
            for f in m.fields:
                obj=cls()
                if f.is_repeated:
                    rows=getattr(obj,f.name)
                    if f.message_type:
                        rows.add()
                    else:
                        rows.append(b'')
                    samples['lists']+=1
                elif f.message_type:
                    getattr(obj,f.name).SetInParent()
                else:
                    setattr(obj,f.name,f.default_value)
                restored=cls.FromString(obj.SerializeToString(deterministic=True))
                assert restored==obj
                if f.has_presence:
                    assert restored.HasField(f.name)
                if f.containing_oneof:
                    assert restored.WhichOneof(f.containing_oneof.name)==f.name
                    samples['arms']+=1
                obj.ClearField(f.name)
                assert obj==cls()
                samples['fields']+=1
                # A C wrapper preserves absent vs explicitly empty.
                if (f.GetOptions().HasExtension(o.C) and f.message_type
                    and len(f.message_type.fields)==1 and f.message_type.fields[0].is_repeated
                    and f.message_type.fields[0].GetOptions().HasExtension(c.SEQUENCE_OF)
                    and f.message_type.fields[0].GetOptions().Extensions[c.SEQUENCE_OF].HasField('COUNT')):
                    assert not obj.HasField(f.name)
                    getattr(obj,f.name).SetInParent()
                    assert cls.FromString(obj.SerializeToString()).HasField(f.name)
                    samples['conditional counts']+=1
    print('Widths PB',mode,dict(samples),flush=True)
    (here/'pb.json').write_text(json.dumps(samples))
    (here/'snapshot.json').write_text(json.dumps(docs,sort_keys=True))


if len(sys.argv)>2:
    dump(sys.argv[2])
    sys.exit(0)


def load(mode):
    docs=json.loads((out/mode/'snapshot.json').read_text())
    messages={m['name']:m for file in ('nas.proto','nas_ies.proto') for m in docs[file]['message_type']}
    return docs,messages


src,A=load('converged')
dst,B=load('widths')
assert src['nas_numbers.proto']==dst['nas_numbers.proto']
assert src['google/protobuf/descriptor.proto']==dst['google/protobuf/descriptor.proto']
assert not A.keys()-B.keys()
new_types=set(B)-set(A)
assert len(new_types)==7
for file in ('nas.proto','nas_ies.proto'):
    assert [m['name'] for m in src[file]['message_type']]==[
        m['name'] for m in dst[file]['message_type'] if m['name'] not in new_types]


def valid(test):
    if not test:
        raise ValueError('boundary')


def reject(fn,*args):
    try:
        fn(*args)
    except (ValueError,OverflowError):
        return
    raise AssertionError('admitted invalid input')


def width(opt):
    fmt=opt.get('format')
    if fmt not in ('LV','TLV'):
        valid(P not in opt)
        return 0
    n=opt.get(P,8)
    valid(n in (4,8,16,24))
    valid((fmt=='TLV')==('iei' in opt))
    valid(n!=4 or fmt=='LV')
    return n


def put(n,body):
    valid(n in (8,16,24))
    return len(body).to_bytes(n//8,'big')+body


def take(n,raw,end,at=0):
    w=n//8
    valid(n in (8,16,24) and 0<=at<=end<=len(raw) and w<=end-at)
    k=int.from_bytes(raw[at:at+w],'big')
    at+=w
    valid(k<=end-at)
    return raw[at:at+k],at+k


def envelope(n,legacy,tag=b''):
    # Octet framing only. Samples need not satisfy inner ASN.1 domains.
    assert n==legacy*8
    for k in sorted({0,1,7,254,255,256,65535,65536,(1<<n)-1}):
        if k>=1<<n:
            reject(put,n,bytes(k))
            continue
        body=b'\xab'*k
        expected=tag+bytes.fromhex(f'{k:0{2*legacy}x}')+body
        raw=tag+put(n,body)
        assert raw==expected
        padded=raw+b'NEXT'
        assert take(n,padded,len(padded),len(tag))==(body,len(raw))
        for stop in set(range(min(9,len(raw)))) | {len(raw)-1}:
            reject(take,n,padded,stop,len(tag))
            hits['envelope cuts']+=1
        hits['envelopes']+=1
    reject(int.to_bytes,1<<n,legacy,'big')


def fields(m):
    return m.get('field',[])


def typ(f):
    return f.get('type_name',f['type']).split('.')[-1]


def opts(f):
    return f.get('options',{})


def info(owner,f,kind,n):
    ledger.append((owner,f['name'],kind,n))
    hits[kind]+=1


def normalize():
    # Convert only the baseline long-format names. The other pass
    # still checks the complete field including roles, labels and IEI.
    for name,m in A.items():
        for f in fields(m):
            for e in (M,C,O,SEQ):
                p=opts(f).get(e,{})
                fmt=p.get('format')
                if fmt in ('LV','TLV','LV_E','TLV_E'):
                    n=16 if fmt.endswith('_E') else 8
                    if n==16:
                        p['format']=fmt[:-2]
                        p[P]=n
                    tag=bytes([p['iei']]) if 'iei' in p else b''
                    width(p)
                    info(name,f,'old '+fmt,n)
                    envelope(n,n//8,tag)
    assert hits['old LV_E']+hits['old TLV_E']==152


def same(x,y):
    for k in ('name','number','json_name'):
        x.pop(k,None)
        y.pop(k,None)
    assert x==y,(x,y)


def reserved(m,n):
    return any(r['start']<=n<r['end'] for r in m.get('reserved_range',[]))


def packed(m,f,n):
    key=fields(B[typ(f)])[0]
    assert key['type']=='TYPE_ENUM' and '.Code4.' in key['type_name']
    assert n==4
    for length in range(16):
        for cause in range(16):
            body=bytes(range(length))
            raw=bytes([(length<<4)|cause])+body
            actual=(len(body)*(1<<n)+cause).to_bytes(1,'big')+body
            assert raw==actual
            def read(buf,end):
                valid(1<=end<=len(buf))
                k,code=divmod(buf[0],1<<n)
                valid(k<=end-1)
                return code,buf[1:1+k],1+k
            assert read(raw+b'!',len(raw)+1)==(cause,body,len(raw))
            for cut in range(len(raw)):
                reject(read,raw+b'!',cut)
                hits['packed cuts']+=1
            hits['packed headers']+=1
            hits['wrong swapped']+=int(length!=cause)
            hits['wrong inclusive']+=int(length>0)


def counts(n,refbits):
    assert n==refbits and n in (4,6,8,16)
    for k in range(1<<n):
        old=int('101'+format(k,'0%db'%refbits)+'10011',2)
        raw=(5<<(n+5))+(k<<5)+19
        assert raw==old and ((raw>>5)&((1<<n)-1))==k
        hits['count codes']+=1
    hits['count positions']+=1


def flat(m,x,y):
    af,bf=opts(x),opts(y)
    if FRAME in af:
        assert af=={FRAME:{P:24}}
        assert bf=={M:{'format':'LV',P:24},SEQ:{'format':'LV',P:24}}
        assert typ(fields(A[typ(x)])[0])=='Length24'
        info(m,x,'double length',24)
        outer,inner=width(bf[SEQ]),width(bf[M])
        # First and last complete PLMN. ECSP contents remain opaque.
        last=fields(B[typ(x)])[-1]
        z=width(opts(last)[M])
        assert z==16
        for k in (0,1,248,249,250,255,256,65520):
            v=b'\x01\x02\x03'+put(z,bytes(k))
            payload=put(inner,v)+put(inner,b'abc')
            cur=put(outer,payload)
            legacy=(len(v)+9).to_bytes(3,'big')+len(v).to_bytes(3,'big')+v+b'\0\0\3abc'
            assert cur==legacy
            region,stop=take(outer,cur+b'!',len(cur)+1)
            first,at=take(inner,region,len(region))
            second,end=take(inner,region,len(region),at)
            assert (first,second,stop,end)==(v,b'abc',len(cur),len(region))
            assert take(z,first,len(first),3)==(bytes(k),len(first))
            for cut in set(range(10))|{len(cur)-1}:
                reject(take,outer,cur,cut)
            reject(take,inner,region,at-1)
            hits['ECS pairs']+=1
        for k in (0,255,256,65535,65536,16777215):
            raw=k.to_bytes(outer//8,'big')
            assert raw==bytes([k>>16,(k>>8)&255,k&255])
        reject(int.to_bytes,16777216,outer//8,'big')
        y.pop('options')
        x.pop('options')
    elif x['label']=='LABEL_REPEATED' and typ(x) in A and fields(A[typ(x)]) and typ(fields(A[typ(x)])[0])=='Length4':
        assert not af and bf=={M:{'format':'LV',P:4}}
        packed(m,x,width(bf[M]))
        info(m,x,'shared length',4)
        y.pop('options')
    elif 'COUNT' in af.get(SEQ,{}):
        counts(bf[SEQ]['COUNT'].get(P,8),af[SEQ]['COUNT'].get(P,8))
        info(m,x,'list count',bf[SEQ]['COUNT'].get(P,8))
    assert x==y,(m,x,y)


def project():
    used=set()
    for owner,orig in A.items():
        v=deepcopy(orig)
        dest=deepcopy(B[owner])
        x,y=fields(v),fields(dest)
        i=j=0
        while i<len(x):
            f=x[i]
            t=typ(f)
            if j<len(y) and f['number']==y[j]['number']:
                flat(owner,f,y[j])
                if t in ('Length8','Selector3','Count4'):
                    info(owner,f,'retained '+t,'position')
                i+=1
                j+=1
                continue
            assert reserved(dest,f['number']), (owner,f)
            if t in ('Length4','Length24'):
                assert i==0
                inbound=[q for p in A.values() for q in fields(p) if typ(q)==owner]
                assert len(inbound)==1 and inbound[0]['label']=='LABEL_REPEATED'
                i+=1
                continue
            if t=='Selector4' or (t in ('Length8','Length16') and 'oneof_index' in x[i+1]):
                group=dest['oneof_decl'][x[i+1]['oneof_index']]
                spec=group.pop('options')[CH]
                assert all(g.get('oneof_index')==x[i+1]['oneof_index'] for g in x[i+1:])
                if t=='Selector4':
                    assert spec=={'BIT_WIDTH':4}
                    info(owner,f,'selector at choice',4)
                    keys={v['number'] for v in dest['enum_type'][0]['value']}
                    for a in range(16):
                        for b in range(16):
                            raw=(a<<4)|b
                            assert (raw>>4 in keys)==(raw//(1<<spec['BIT_WIDTH']) in keys)
                            assert raw%16==b
                            hits['shape octets']+=1
                else:
                    old=int(t[6:])
                    n=width(spec)
                    assert n==old and spec['format']=='LV'
                    info(owner,f,'choice length',n)
                    for arm in x[i+1:]:
                        envelope(n,old//8)
                        hits['choice arms']+=1
                i+=1
                continue
            # New submessage supplies a scope. Strip only the wrapper,
            # not the inner alternatives, flags, constraints or list owner.
            g=y[j]
            assert typ(g) in new_types and g['label']=='LABEL_OPTIONAL'
            used.add(typ(g))
            child=deepcopy(B[typ(g)])
            sub=fields(child)
            assert reserved(dest,x[i+1]['number'])
            if t in ('Size16','Count8'):
                assert opts(f)=={C:{}} and C in opts(g)
                assert len(sub)==1 and sub[0]['label']=='LABEL_REPEATED'
                old,new=x[i+1],sub[0]
                assert old['name']==g['name']
                if t=='Count8':
                    assert opts(g)=={C:{}} and opts(new)=={SEQ:{'COUNT':{}}}
                    n=opts(new)[SEQ]['COUNT'].get(P,8)
                    counts(n,8)
                    info(owner,g,'optional count',n)
                    new.pop('options')
                else:
                    n=width(opts(g)[C])
                    assert n==16
                    info(owner,g,'optional length',n)
                    envelope(n,2)
                    if C in opts(old):
                        assert opts(old)[C]==opts(new)[M]=={'format':'LV',P:16}
                        old.pop('options')
                        new.pop('options')
                same(old,new)
                i+=2
            elif t=='Length8':
                assert opts(g)=={M:{'format':'LV'}} and len(sub)==1 and opts(sub[0])=={C:{}}
                assert put(width(opts(g)[M]),b'')==b'\0'
                same(x[i+1],sub[0])
                info(owner,g,'mandatory L conditional V',8)
                i+=2
            else:
                assert t=='Length16' and opts(g)=={M:{'format':'LV',P:16}}
                assert len(sub)==len(x)-i-1
                for old,new in zip(x[i+1:],sub,strict=True):
                    assert reserved(dest,old['number'])
                    flat(owner,old,new)
                    if typ(old)=='Selector3':
                        info(owner,old,'retained Selector3','before DQR')
                for attr in ('oneof_decl','enum_type'):
                    assert v.pop(attr,[])==child.get(attr,[])
                info(owner,g,'composite length',16)
                envelope(width(opts(g)[M]),2)
                i=len(x)
            j+=1
        assert j==len(y),owner
        for m in (v,dest):
            m.pop('field',None)
            m.pop('reserved_range',None)
        assert v==dest,(owner,v,dest)
    assert used==new_types


def shared():
    # Test all bit patterns, including structurally expressible but
    # reserved codes. These are header checks, not semantic permissions.
    for k in range(256):
        count,tag=k>>4,k&15
        assert ((count<<4)|tag)==k
        hits['separated swaps']+=int(((tag<<4)|count)!=k)
        op,dqr=k>>5,(k>>4)&1
        assert ((op<<5)|(dqr<<4)|tag)==k
        hits['selector swaps']+=int(((dqr<<7)|(op<<4)|tag)!=k)
        assert ((k>>6)<<6)+(k&63)==k
        hits['shared cases']+=1
    for flags in range(4):
        for n in (0,1,255):
            # A supplied condition is independent of the numerical count.
            a=(bytes([n]) if flags&1 else b'')+b'\x7e'+(bytes([n]) if flags&2 else b'')
            assert len(a)==1+flags.bit_count()
            hits['optional gates']+=1
    for n in (0,1,2,7,12,32,64):
        reject(width,{'format':'LV',P:n})
    for p in ({P:4},{'format':'V',P:8},{'format':'TV',P:16},
              {'format':'LV','iei':0},{'format':'TLV'},{'format':'TLV','iei':1,P:4}):
        reject(width,p)


def costs():
    costs={}
    for mode in ('converged','widths'):
        parts=[]
        for name in ('nas.proto','nas_ies.proto'):
            raw=(out/mode/name).read_text().split('\nmessage Constraint {')[0]
            parts.append(len(re.sub(r'\s+','',re.sub(r'//[^\n]*','',raw))))
        costs[mode]=parts
    return costs


sample_a,sample_b=[json.loads((out/d/'pb.json').read_text()) for d in ('converged','widths')]
assert sample_b['conditional counts']-sample_a['conditional counts']==5
normalize()
project()
shared()
print('Widths comparison',dict(hits),flush=True)
print('Widths costs',costs(),flush=True)
for name,want in {'shared length':2,'choice length':4,'choice arms':34,'double length':1,
                  'count positions':31,'count codes':71584,'optional count':5,
                  'optional length':2,'composite length':2,'selector at choice':1,
                  'retained Selector3':1,'retained Count4':1,'retained Length8':1,
                  'wrong swapped':480,'separated swaps':240,'packed headers':512}.items():
    assert hits[name]==want,(name,hits[name],want)
with (out/'positions.csv').open('w') as fp:
    w=csv.writer(fp)
    w.writerow(['owner','field','binding','bits or reason'])
    w.writerows(sorted(ledger))
(out/'comparison.json').write_text(json.dumps({'stats':hits,'costs':costs()},indent=2))
