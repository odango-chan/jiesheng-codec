"""Isolated projection tests. No production imports or user-authored mapping files."""
import csv
import json
from collections import Counter, defaultdict
from functools import reduce
from operator import or_


def index(docs):
    return {m['name']: m for file in ('nas.proto', 'nas_ies.proto')
            for m in docs[file]['message_type'] if m['name'] != 'Constraint'}


def typ(f):
    return f.get('type_name', f['type']).split('.')[-1]


def symbol(m, g, f):
    k = ''.join(w.capitalize() for w in g.split('_'))+'Key'
    labels = {v['name']: v['number'] for e in m.get('enum_type', [])
              if e['name'] == k for v in e['value']}
    return labels[(g+'_'+f['name']).upper()]


def fixed(f):
    return int(f['options']['[nas.study.CONSTRAINT]']['size']['single_value'][0])


def shape(f):
    return (f['name'], f['label'], f.get('type_name', f['type']),
            {k:v for k,v in f.get('options',{}).items() if k!='[nas.study.CONSTRAINT]'})


def bounds(f, unit):
    a, = f['options']['[nas.study.CONSTRAINT]'][unit]['range']
    return int(a['min']), int(a['max'])



def retained(p, ledger):
    # Same type and default payload are not enough to identify an arm.
    from itertools import combinations
    buckets = defaultdict(list)
    for owner,group,name,t,_,_,how,_ in ledger:
        if how=='retain':
            buckets[owner,group,t].append(name)
    collisions = []
    for (owner,group,t),names in buckets.items():
        if len(names)==1:
            p.stat['unique type in group'] += 1
            continue
        cls = getattr(p.ie,owner)
        results = {}
        for name in names:
            obj = cls()
            f = obj.DESCRIPTOR.fields_by_name[name]
            if f.message_type:
                getattr(obj,name).SetInParent()
            else:
                setattr(obj,name,f.default_value)
            x = p.pb(obj)
            assert x.WhichOneof(group)==name
            payload = getattr(x,name)
            results[name] = (payload.SerializeToString() if f.message_type else payload,
                             x.SerializeToString())
        for left,right in combinations(names,2):
            x,y = results[left],results[right]
            assert x[0]==y[0] and x[1]!=y[1]
            collisions.append([owner,group,t,left,right])
        p.stat['shared type arms'] += len(names)
        p.stat['shared type buckets'] += 1
    assert p.stat['shared type arms']==52 and p.stat['shared type buckets']==20
    p.stat['collisions without arm'] = len(collisions)
    with (p.out/'same-type.csv').open('w') as fh:
        w = csv.writer(fh)
        w.writerow(['owner','group','type','left','right'])
        w.writerows(collisions)
    for r in ledger:
        r.append(len(buckets[r[0],r[1],r[3]]) if r[6]=='retain' else '')

def compile_evidence(p):
    # Read the expanded *reference*, not a new grammar. Prove that all
    # members fit the same projection before removing any branches.
    old = json.loads((p.out/'structures/docs.json').read_text())
    for n in old:
        if n not in ('nas.proto','nas_ies.proto'):
            assert old[n] == p.docs[n]
    a, b = index(old), index(p.docs)
    assert len(a)==574
    prior, now = [doc['RegistrationComplete']['field'][4]['options']
                  for doc in (a,b)]
    wc = '[nas.study.CONSTRAINT]'
    assert {k:v for k,v in prior.items() if k!=wc} == {k:v for k,v in now.items() if k!=wc}
    assert now[wc]['with_components']==[{'present':{'sor':{'acknowledgement':{}}}}]
    permitted = {next(iter(w['present']['sor'])) for w in prior[wc]['with_components']}
    ledger, plans, masks = [], {}, {}
    eliminated, touched, created = set(), {'RegistrationComplete'}, set()
    for name,m in a.items():
        for j,g in enumerate(m.get('oneof_decl',[])):
            group = g['name']
            arms = [f for f in m['field'] if f.get('oneof_index')==j]
            assert arms
            def row(f, how, dest, code=''):
                ledger.append([name,group,f['name'],typ(f),f['number'],code,how,dest])
            if name=='SorTransparentContainer':
                # Equal old target types are candidates, never sufficient on their own.
                # Each set must be exactly the full cube of its varying bit positions.
                touched.add(name)
                by_type = defaultdict(list)
                w = g['options']['[codec.CHOICE]']['BIT_WIDTH']
                for f in arms:
                    by_type[typ(f)].append(symbol(m,group,f))
                assert w==5 and len(by_type)==6
                for nf in b[name]['field']:
                    t = typ(nf)
                    target = b[t]['field']
                    flags = [v for v in target if typ(v)=='Boolean']
                    tail = target[len(flags):]
                    assert target[:len(flags)]==flags
                    if t in by_type:
                        old_type = t
                        assert tail==a[t]['field']
                        touched.add(t)
                    else:
                        created.add(t)
                        v, = tail
                        old_type = typ(v)
                    codes = by_type.pop(old_type)
                    base = min(codes)
                    varying = reduce(or_, (v^base for v in codes))
                    assert sorted(codes)==[v for v in range(1<<w) if v & ~varying == base]
                    positions = [i for i in reversed(range(w)) if varying>>i & 1]
                    # Table 9.11.3.51.1: the extra high bit of an acknowledgement is spare.
                    members = [f for f in arms if typ(f)==old_type]
                    if any(f['name'] in permitted for f in members):
                        assert nf['name']=='acknowledgement'
                        assert set(f['name'] for f in members)==permitted
                        assert positions.pop(0)==4
                    assert len(positions)==len(flags)
                    masks[nf['number']] = [base, varying, positions]
                    for f in members:
                        row(f,'header',nf['name'],symbol(m,group,f))
                assert not by_type and len(permitted)==16
                continue
            if group not in ('options','quantity'):
                new = b[name]
                ng = new['oneof_decl'][j]
                assert g==ng
                current = [f for f in new['field'] if f.get('oneof_index')==j]
                assert len(current)==len(arms)
                for f,nf in zip(arms,current):
                    assert {**f,'type_name':nf.get('type_name')}=={**nf,'type_name':nf.get('type_name')}
                    assert typ(nf)==typ(f).removesuffix('ByCode')
                    if typ(nf)!=typ(f):
                        touched.add(name)
                    row(f,'retain',nf['name'])
                continue
            w = g['options']['[codec.CHOICE]']['BIT_WIDTH']
            assert len(arms)==1<<w and len(arms)==len(m['field'])
            keyed = {symbol(m,group,f):f for f in arms}
            assert sorted(keyed)==list(range(1<<w))
            dst = name.removesuffix('ByCode')
            if dst not in a:
                created.add(dst)
            if name!=dst:
                eliminated.add(name)
            else:
                touched.add(name)
            new = b[dst]['field']
            seq = [v for v in new if v['label']=='LABEL_REPEATED']
            if seq:
                item, = seq
                lo,hi = bounds(item,'size')
                kind, tag = 'list', item['number']
                for k, f in keyed.items():
                    before = a[typ(f)]['field']
                    assert list(map(shape,before))==list(map(shape,new))
                    assert fixed(before[new.index(item)])==min(k+lo,hi)
                    assert sum(wc in v.get('options',{}) for v in before)==1
                    eliminated.add(typ(f))
            else:
                assert all(typ(f)==dst for f in arms)
                if new==a[dst]['field']:
                    kind, tag, lo, hi = 'ignore', 0, 0, 0
                else:
                    touched.add(dst)
                    assert new[1:]==a[dst]['field'] and typ(new[0])=='UInt'+str(w)
                    lo,hi = bounds(new[0],'value')
                    kind, tag = 'span',new[0]['number']
            assert dst not in plans and hi-lo < 1<<w
            plans[dst] = [kind,w,tag,lo,hi]
            for k,f in keyed.items():
                row(f,kind,dst,k)
    assert a.keys()-b.keys()==eliminated and b.keys()-a.keys()==created
    assert {n for n in a.keys() & b.keys() if a[n]!=b[n]}==touched
    totals = Counter(r[6] for r in ledger)
    assert totals==dict(list=176,span=64,ignore=32,header=28,retain=177), totals
    assert len({tuple(r[:3]) for r in ledger})==len(ledger)==477
    assert len(plans)==10 and len(masks)==6
    retained(p,ledger)
    with (p.out/'arms.csv').open('w') as fh:
        writer = csv.writer(fh)
        writer.writerow(['owner','group','arm','type','pb_number','folded_code','decision','target','same_type_arms'])
        writer.writerows(ledger)
    p.stat.update(totals)
    print('Lists audit', totals, flush=True)
    # Save the finite comparison witnesses for review. These are outputs only.
    (p.out/'projection.json').write_text(json.dumps({'sites':plans,'patterns':masks},indent=2))
    return plans, masks


class Projection:
    """Replay or canonicalize test fragments. No message or field name dispatch."""
    def __init__(self, p, plans, header, masks):
        self.p = p
        self.header = header
        self.masks = masks
        self.plans = plans
        self.evidence = None
        self.collect = None

    def hint(self, m, raw, default):
        if raw is not None:
            self.collect.append((m,raw))
            return raw
        if self.evidence is None:
            return default
        self.p.need(bool(self.evidence))
        owner, v = self.evidence.pop(0)
        self.p.need(owner is m)
        return v

    def __call__(self, x, cursor):
        p, m, read = self.p, x.DESCRIPTOR, cursor is not None
        if m is self.header:
            return self.select(x,cursor)
        if m not in self.plans:
            return p.walk(x,cursor)
        kind,w,tag,lo,hi = self.plans[m]
        fs, sizes = p.fields(m), {}
        field = m.fields_by_number[tag] if tag else None
        if read:
            code = self.hint(m,cursor.num(w),None)
            n = min(code+lo,hi)
        else:
            if kind=='span':
                num = getattr(x,field.name)
                p.need(num.HasField('value'))
                n = num.value
            else:
                n = len(getattr(x,field.name)) if field else 0
            p.need(lo<=n<=hi)
            code = self.hint(m,None,n-lo)
            p.need(min(code+lo,hi)==n)
        if kind=='list':
            sizes[field] = n
        if kind=='span':
            if read:
                getattr(x,field.name).value = n
            fs = fs[1:]
        prefix = '' if read else p.bits(code,w)
        return prefix + p.walk(x,cursor,fs,sizes)

    def select(self,x,cursor):
        p, m = self.p, x.DESCRIPTOR
        if cursor is not None:
            h = self.hint(m,cursor.num(8),None)
            matches = [k for k,(base,var,_) in self.masks.items() if (h&31)&~var==base]
            p.need(len(matches)==1)
            f = m.fields_by_number[matches[0]]
        else:
            f = m.fields_by_name.get(x.WhichOneof(m.oneofs[0].name) or '')
            p.need(f is not None)
        base, varying, positions = self.masks[f.number]
        arm = getattr(x,f.name)
        fields = p.fields(arm.DESCRIPTOR)
        value = base
        for bit,flag in zip(positions,fields):
            boolean = getattr(arm,flag.name)
            if cursor is not None:
                boolean.value = bool(h & (1<<bit))
            p.need(boolean.HasField('value'))
            value |= int(boolean.value) << bit
        if cursor is None:
            h = self.hint(m,None,value)
            keep = sum(1<<bit for bit in positions) | (31 & ~varying)
            p.need(h & keep == value)
        return ('' if cursor is not None else p.bits(h,8))+p.walk(arm,cursor,fields[len(positions):])

    def read(self,cls,wire):
        self.collect = []
        x = self.p.decode(cls,wire)
        return x,self.collect

    def write(self,x,evidence=None):
        self.evidence = list(evidence) if evidence is not None else None
        wire = self.p.encode(x)
        self.p.need(not self.evidence)
        return wire


def verify(p):
    plans,masks = compile_evidence(p)
    ie = p.ie
    assert p.stat['arms']==183
    track = Projection(p,{getattr(ie,t).DESCRIPTOR:v for t,v in plans.items()},
                       ie.SorTransparentContainer.DESCRIPTOR,masks)
    p.projection = track
    occ = p.api.RegistrationComplete.DESCRIPTOR.fields_by_name[
        'sor_transparent_container'].GetOptions().Extensions[p.opt.O]
    assert occ.format == p.opt.TLV_E and occ.iei==0x73

    def framed(raw):
        p.need(len(raw)>=3 and raw[0]==occ.iei and int.from_bytes(raw[1:3],'big')==len(raw)-3)
        return track.read(ie.SorTransparentContainer,raw[3:])

    def sor_value(x):
        label = x.WhichOneof('payload')
        arm = p.plain(getattr(x,label))
        if label=='acknowledgement':
            return {'sor_data_type':1,'acknowledgement_data':{'sor_mac_iue':arm.pop('sor_mac_iue')},**arm}
        result = {'sor_data_type':0,'ack':arm.pop('ack'),
                  'ap':{'value':'additional_parameters' in arm},
                  'list_type':{'value':label!='secured'},
                  'list_indication':arm.pop('list_indication',{'value':'plmn_id_and_access_technology_list' in arm})}
        result['update_data'] = {**arm.pop('update'),**arm}
        return result

    for name, hx, expected in json.loads((p.out/'vectors.json').read_text()):
        wire, cls = bytes.fromhex(hx), getattr(ie,name)
        sor = cls is ie.SorTransparentContainer
        if sor:
            x, evidence = framed(wire)
            assert sor_value(x)==expected
            assert bytes([occ.iei])+p.lv(track.write(x,evidence))==wire
            want = wire[3] & (15 if wire[3]&1 else 31)
            assert track.write(x)==bytes([want])+wire[4:]
            p.stat['SOR canonical changes'] += want!=wire[3]
        else:
            x, evidence = track.read(cls,wire)
            assert track.write(x,evidence)==track.write(x)==wire
            if cls is ie.QosRule:
                assert p.project(x)==expected
            else:
                assert p.plain(x)==expected
        for k in range(len(wire)):
            if sor:
                p.reject(framed,wire[:k])
            else:
                p.reject(track.read,cls,wire[:k])
            p.stat['cuts']+=1
        p.stat[name]+=1
    for h in range(256):
        if h&21==16:
            p.reject(track.read,ie.SorTransparentContainer,bytes([h])+bytes(20))
            p.stat['unassigned heads'] += 1
    for name,hx,kind,raw,n,expected in json.loads((p.out/'areas.json').read_text()):
        wire,cls = bytes.fromhex(hx),getattr(ie,name)
        x, evidence = track.read(cls,wire)
        t,body = p.key(x)
        assert t==kind and len(evidence)==1 and evidence[0][1]==raw
        role,w,tag,lo,hi = plans[body.DESCRIPTOR.name]
        if role=='span':
            expected['number_of_tais']={'value':n}
        assert p.plain(body)==expected
        assert track.write(x,evidence)==wire
        canonical = track.write(x)
        assert canonical[1:]==wire[1:]
        assert canonical[0]==wire[0]-(raw-(0 if role=='ignore' else n-lo))
        assert track.read(cls,canonical)[0]==x
        p.stat['area canonical changes']+=canonical!=wire
        p.stat['area pairs']+=1
        for k in range(len(wire)):
            p.reject(track.read,cls,wire[:k])
            p.stat['area cuts']+=1

    # Native API, no helpers: edit quantity without changing arm or type.
    entry = ie.PayloadContainerEntry(payload_container_type=1,
                                     payload_container_entry_contents=b'\x12\x01\x01')
    for n in range(16):
        wire = track.write(entry)
        assert wire[0]==16*n+1 and track.read(type(entry),wire)[0]==entry
        _, old = track.read(type(entry),wire)
        entry.optional_ies.add(type_of_optional_ie=18,ie_value=b'\x07')
        p.reject(track.write,entry,old)
        p.stat['no reselect']+=1
    p.reject(track.write,entry)
    entry.ClearField('optional_ies')
    assert track.write(entry)[0]==1
    tac = ie.PartialTrackingAreaIdentityList()
    tac.non_consecutive_tac_list.SetInParent()
    p.reject(track.write,tac)
    for clsname, (kind,w,num,lo,hi) in plans.items():
        cls = getattr(ie,clsname)
        if kind=='ignore':
            continue
        f = cls.DESCRIPTOR.fields_by_number[num]
        for n in ([lo-1] if lo else [])+[hi+1]:
            v = cls()
            if kind=='span':
                getattr(v,f.name).value=n
            else:
                for _ in range(n):
                    getattr(v,f.name).add()
            p.reject(track.write,v)
            p.stat['outside bounds']+=1
    # Encoding a singleton still requires one valid range length.
    for cls in (ie.ConsecutiveTacList,ie.ServiceAreaListConsecutiveTacList):
        obj = cls()
        assert not obj.HasField('number_of_tais')
        p.reject(track.write,obj)
    p.reject(track.read,ie.PayloadContainerMultiplePayloads,
             b'\x02'+p.lv(b'\x11\x12\x02\x00')+p.lv(b'\x01z'))
    # Same SIZE and values, two different orders and two different count codes.
    assert len({bytes([n<<4|t]) for n in range(16) for t in range(16)
                if (n<<4|t)!=(t<<4|n)})==240
    # A lower bound of one does not imply n-1. Both use SIZE(1..N).
    # The QoS filter example retains direct COUNT and the first TAI has code zero.
    assert track.write(track.read(ie.PartialTrackingAreaIdentityList,bytes(7))[0])==bytes(7)
    assert track.write(track.read(ie.QosRuleContents,b'\xa1\x01')[0])==b'\xa1\x01'
    assert p.stat['cuts']==81994 and p.stat['unassigned heads']==32

    # Both valid and invalid edits on the actual generated types.
    for name,hx,kind,raw,n,expected in json.loads((p.out/'areas.json').read_text()):
        cls = getattr(ie,name)
        x, old = track.read(cls,bytes.fromhex(hx))
        _,body = p.key(x)
        role,w,tag,lo,hi = plans[body.DESCRIPTOR.name]
        if role=='ignore':
            continue
        f = body.DESCRIPTOR.fields_by_number[tag]
        target = n+1 if n<hi else lo
        if role=='span':
            getattr(body,f.name).value=target
        else:
            ls = getattr(body,f.name)
            if target>n:
                ls.add().CopyFrom(ls[0])
            else:
                del ls[target:]
        p.reject(track.write,x,old)
        result = track.write(x)
        assert result[0] & ((1<<w)-1)==target-lo
        assert track.read(cls,result)[0]==x
        p.stat['recomputed quantities']+=1
    # Only semantic bytes are compared without the raw evidence.
    # Distinguish raw SOR leading spare bits from the old preview's spare bit 5.
    for name,hx,_ in json.loads((p.out/'vectors.json').read_text()):
        if name!='SorTransparentContainer':
            continue
        wire = bytes.fromhex(hx)
        x,old = framed(wire)
        ref = bytes([wire[3]&31])+wire[4:]
        p.stat['SOR vs B default'] += track.write(x)!=ref
        if x.WhichOneof('payload')=='acknowledgement':
            bit = x.acknowledgement.mssi
            bit.value = not bit.value
            p.reject(track.write,x,old)
            assert track.write(x)[0]==(wire[3]&15)^2
            p.stat['status edits']+=1
    for sub in ('structures','lists'):
        p.stat[sub+' pyi bytes'] = sum((p.out/sub/'bindings'/n).stat().st_size
                                        for n in ('nas_pb2.pyi','nas_ies_pb2.pyi'))
    print('Lists verified',dict(p.stat),flush=True)
    (p.out/'list-results.json').write_text(json.dumps(dict(p.stat),indent=2))
