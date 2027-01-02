"""Independent TS fragment oracle and generated-class checks. Not imported by the interpreter."""
from collections import Counter
from pathlib import Path
import json
from google.protobuf import message_factory
import nas_pb2 as api
import nas_ies_pb2 as ie
import nas_options_pb2 as opt
from core import options_pb2 as core
from wire_trial import Trial, slot, relation, alternatives, disjoint, reject, resolve, binary

stat = Counter()
codec = Trial()
seen = []
ops = ('create','delete_rule','add_filters','replace_filters','delete_filters','modify_without_filters')


def pb(x):
    y = type(x).FromString(x.SerializeToString())
    assert x == y
    return y


def census():
    assert len(api.DESCRIPTOR.message_types_by_name) == 58
    assert sum(m.GetOptions().HasExtension(opt.IE)
               for m in ie.DESCRIPTOR.message_types_by_name.values()) == 178
    for mod in (api, ie):
        for m in mod.DESCRIPTOR.message_types_by_name.values():
            if m is ie.Constraint.DESCRIPTOR:
                continue
            stat['types'] += 1
            stat['groups'] += len(m.oneofs)
            for f in m.fields:
                x = message_factory.GetMessageClass(m)()
                if f.is_repeated:
                    stat['lists'] += 1
                    if f.message_type:
                        getattr(x, f.name).add()
                    else:
                        getattr(x, f.name).append(b'')
                elif f.message_type:
                    getattr(x, f.name).SetInParent()
                else:
                    setattr(x, f.name, f.default_value)
                y = pb(x)
                if f.has_presence:
                    assert y.HasField(f.name)
                if f.containing_oneof:
                    stat['arms'] += 1
                    assert y.WhichOneof(f.containing_oneof.name) == f.name
                y.ClearField(f.name)
                assert y == type(y)()
                stat['fields'] += 1

def lv(data):
    return len(data).to_bytes(2,'big')+data


def sample(x, wire):
    actual, raw = codec.read(type(x),wire)
    assert actual==pb(x), (wire.hex(),actual,x)
    assert codec.write(actual,raw)==wire
    assert codec.write(x)==wire
    for end in range(len(wire)):
        reject(codec.read,type(x),wire[:end])
    stat['cuts']+=len(wire)
    stat[type(x).__name__]+=1
    seen.append((type(x).__name__,wire.hex()))


def ordinary():
    for h in range(256):
        count, code = divmod(h, 16)
        for trailer in (b'', b'\x12\x01\x37\xff'):
            x = ie.PayloadContainerMultiplePayloads()
            wire = b'\x02'
            for header, data in ((h, trailer), (0x01, b'Z')):
                e = x.entries.add()
                e.payload_container_type = header & 15
                v = bytes([header])
                for i in range(header >> 4):
                    item = e.optional_ies.add()
                    item.type_of_optional_ie = (0x12, 0x24, 0xab)[i % 3]
                    item.ie_value = bytes(range(i % 4))
                    v += bytes([item.type_of_optional_ie, len(item.ie_value)]) + item.ie_value
                e.payload_container_entry_contents = data
                wire += lv(v + data)
            sample(x, wire)

    # TS 24.501 9.11.4.13. Structural samples include non-sending combinations.
    for op, name in enumerate(ops, 1):
        for dqr in (0, 1):
            for n in range(16):
                if (op in (2, 6) and n) or (op in (3, 5) and n == 0):
                    continue
                for tail in ([2] if op == 1 else [0] if op == 2 else [0, 1, 2]):
                    q = ie.QosRule()
                    q.qos_rule_identifier.value = 7
                    body = getattr(q.contents, name)
                    body.dqr.value = bool(dqr)
                    w = bytes([op << 5 | dqr << 4 | n])
                    for i in range(n):
                        if op == 5:
                            body.identifiers.add().identifier.value = i
                            w += bytes([i])
                        else:
                            p = body.filters.add()
                            p.direction = 3
                            p.identifier.value = i
                            p.components.add().match_all.SetInParent()
                            w += bytes([48+i, 1, 1])
                    if tail:
                        t = body if op == 1 else body.tail
                        t.precedence.value = 0
                        w += b'\0'
                        if tail == 2:
                            t.flow.segregation.value = True
                            t.flow.qos_flow_identifier.value = 5
                            w += b'\x45'
                    sample(q, b'\x07' + lv(w))


def areas():
    plmn = bytes.fromhex('21f354')
    for cls, nt, flags in ((ie.PartialTrackingAreaIdentityList,3,1),
                           (ie.ServiceAreaListPartialList,4,2)):
        for flag in range(flags):
            for t in range(nt):
                for code in range(32):
                    n = min(16,code+1)
                    h = flag << 7 | t << 5 | code
                    tacs = [(i+100).to_bytes(3,'big') for i in range(n)]
                    tail = (plmn+b''.join(tacs),plmn+tacs[0],
                            b''.join(plmn+s for s in tacs),plmn)[t]
                    wire = bytes([h])+tail
                    x,raw = codec.read(cls,wire)
                    arm = ('non_consecutive_tac_list','consecutive_tac_list',
                           'different_plmn_tai_list','all_tais')[t]
                    assert x.WhichOneof('content')==arm
                    if flags==2:
                        assert x.allowed_type.value==bool(flag)
                    y = getattr(x,arm)
                    if t==0:
                        assert [a.tac.value for a in y.tacs] == list(range(100,100+n))
                    if t==1:
                        assert y.number_of_tais.value==n and y.first_tac.tac.value==100
                    if t==2:
                        assert len(y.tai_entries if nt==3 else y.tais)==n
                    area_case(x,wire,raw,(h&224) | (0 if t==3 else n-1),t==3)
    for timed in (0,1):
        for code in range(16):
            n = min(code+1,8)
            wire = bytes([timed<<4|code])+(b'\xb1' if timed else b'')
            wire += b''.join(bytes([0x11,i+1]) for i in range(n))
            x,raw = codec.read(ie.ExtendedRejectedNssaiPartialList,wire)
            y = x.with_back_off_timer if timed else x.without_back_off_timer
            if timed:
                assert y.back_off_timer_value.value==177
            assert [i.sst.value for i in y.rejected_snssais]==list(range(1,n+1))
            area_case(x,wire,raw,(timed<<4)|(n-1),False)


def area_case(x,wire,raw,head,ignore):
    assert codec.write(x,raw)==wire
    canonical = codec.write(x)
    assert canonical==bytes([head])+wire[1:] and codec.read(type(x),canonical)[0]==x
    stat['normalized area']+=canonical!=wire
    for cut in range(len(wire)):
        reject(codec.read,type(x),wire[:cut])
    stat['area cuts']+=len(wire)
    stat['area']+=1
    seen.append((type(x).__name__,wire.hex()))
    if not ignore:
        y = getattr(x,x.WhichOneof('content'))
        f,w,values=slot(y.DESCRIPTOR)
        v = getattr(y,f.name)
        if f.is_repeated:
            if len(v)==max(values):
                del v[1:]
            else:
                v.add().CopyFrom(v[0])
        else:
            v.value = 1 if v.value==max(values) else v.value+1
        reject(codec.write,x,raw)
        assert codec.read(type(x),codec.write(x))[0]==x
        stat['area edits']+=1


def sor():
    occurrence = api.RegistrationComplete.DESCRIPTOR.fields_by_name['sor_transparent_container']
    enc = occurrence.GetOptions().Extensions[opt.O]
    assert enc.format==opt.TLV_E and enc.iei==0x73
    allowed, = occurrence.GetOptions().Extensions[ie.CONSTRAINT].with_components
    assert allowed.present.sor.WhichOneof('payload')=='acknowledgement'
    def receive(buf):
        from wire_trial import need
        need(len(buf)>=3 and buf[0]==enc.iei and int.from_bytes(buf[1:3],'big')==len(buf)-3)
        return codec.read(ie.SorTransparentContainer,buf[3:])
    for h in range(256):
        response, ap, lt, li = h&1,h&16,h&4,h&2
        if not response and ap and not lt:
            reject(codec.read,ie.SorTransparentContainer,bytes([h])+bytes(20))
            stat['unassigned']+=1
            continue
        for n in (range(17) if not response and lt and li else [0]):
            for cmci in ([False,True] if not response and ap else [False]):
                wire = bytes([h])+bytes(range(16))
                if response:
                    target = 'acknowledgement'
                else:
                    wire += b'\x01\x02'
                    if not lt:
                        target = 'secured'
                        wire += b'\x01\x00\xff'
                    elif li:
                        target = 'list_with_parameters' if ap else 'list'
                        if ap:
                            wire += bytes([n*5])
                        wire += b''.join(bytes([0x21,0xf3,i,0x40,0]) for i in range(n))
                    else:
                        target = 'parameters_only' if ap else 'unchanged'
                    if ap:
                        wire += b'\x02\0\0' if cmci else b'\0'
                buf = b'\x73'+lv(wire)
                x,raw = receive(buf)
                assert x.WhichOneof('payload')==target
                y = getattr(x,target)
                if response:
                    assert [y.msssnpnsils.value,y.mssnpnsi.value,y.mssi.value]==[bool(h&b) for b in (8,4,2)]
                else:
                    assert y.ack.HasField('value') and y.ack.value==bool(h&8)
                    if lt and li:
                        assert y.HasField('plmn_id_and_access_technology_list')
                        assert len(y.plmn_id_and_access_technology_list.entries)==n
                    if ap:
                        assert y.additional_parameters.HasField('sor_cmci')==cmci
                assert codec.write(x,raw)==wire
                canonical = bytes([h & (15 if response else 31)])+wire[1:]
                assert codec.write(x)==canonical
                assert codec.read(type(x),canonical)[0]==x
                stat['normalized SOR']+=canonical!=wire
                for end in range(len(buf)):
                    reject(receive,buf[:end])
                stat['cuts']+=len(buf)
                stat['SOR']+=1
                seen.append((type(x).__name__,buf.hex()))

def mutations():
    patterns = alternatives(ie.SorTransparentContainer.DESCRIPTOR.oneofs[0])
    assert len(patterns)==6
    reject(disjoint,list(patterns.values())+['?????'])
    reject(resolve,patterns,'')
    stat['overlap and short header']+=2
    count = 0
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        site = slot(m)
        if not site:
            continue
        f,w,values = site
        count+=1
        stat['raw inputs']+=len(values)
        stat['noncanonical']+=len(values)-len(set(values))
        opts = type(f.GetOptions()).FromString(f.GetOptions().SerializeToString())
        def trial():
            return relation(opts,f.is_repeated,None if f.is_repeated else w)
        opts.Extensions[core.LAYOUT].ClearField('AT_BIT')
        reject(trial)
        opts.Extensions[core.LAYOUT].AT_BIT=1
        reject(trial)
        opts.Extensions[core.LAYOUT].AT_BIT=0
        stat['layout mutations']+=2
        if opts.HasExtension(core.DERIVE):
            expr = opts.Extensions[core.DERIVE].COMPUTE
            expr.ARG[1].ARG[1].U=0
            reject(trial)
            expr.ARG[1].ARG[1].U=1
            expr.ARG[2].U=2
            _,other = trial()
            assert other!=values and 2 in other
            expr.ARG[0].ARG[0].PEEK.WIDTH=w+1
            reject(trial)
            stat['formula mutations']+=3
        for n in ([min(values)-1] if min(values) else [])+[max(values)+1]:
            obj=message_factory.GetMessageClass(m)()
            field=getattr(obj,f.name)
            if f.is_repeated:
                for _ in range(n):
                    field.add()
            else:
                field.value=n
            reject(codec.write,obj)
            stat['size rejects']+=1
    assert count==9
    # A normal direct COUNT with lower bound 1, compared with a coded count.
    assert codec.write(codec.read(ie.QosRuleContents,b'\xa1\x01')[0])==b'\xa1\x01'
    assert codec.write(codec.read(ie.PartialTrackingAreaIdentityList,bytes(7))[0])==bytes(7)
    entry = ie.PayloadContainerEntry(payload_container_type=1,payload_container_entry_contents=b'')
    for n in range(16):
        h=codec.write(entry)
        assert h[0]==n*16+1
        _,raw=codec.read(type(entry),h)
        entry.optional_ies.add(type_of_optional_ie=18,ie_value=b'\x00')
        reject(codec.write,entry,raw)
        stat['payload edits']+=1
    reject(codec.write,entry)
    print('Wire patterns',patterns)


census()
mutations()
ordinary()
areas()
sor()
assert len(seen)==2236 and stat['cuts']+stat['area cuts']==94434
assert stat['area edits']==320 and stat['unassigned']==32
print('Wire results',dict(stat))
Path('wire-results.json').write_text(json.dumps(dict(stat),indent=2))
Path('new-samples.json').write_text(json.dumps(seen))
