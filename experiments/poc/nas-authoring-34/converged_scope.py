"""Test-only comparison of the twelve authoring decisions. No production loader."""
import csv
import json
import re
import sys
from collections import Counter
from pathlib import Path

import unified_scope as u
from unified_scope import old, api, ie, o, core, fields, root, stats, require, rejects, write, take
from google.protobuf import message_factory

out = root.parent
ref = Path(sys.argv[3])
a = u.fds(ref/'bindings/nas.pb')
b = u.fds(root/'bindings/nas.pb')
assert a.keys() == b.keys()
hits = Counter()
ledger = []
roles = (o.M, o.C, o.O)


def note(k, f, data):
    hits[k] += 1
    ledger.append((k, f.full_name, data))


def width(t):
    """Library widths only, never infer a packing rule from IEI magnitude."""
    if t is None:
        return None
    if t.name == 'Boolean':
        return 1
    m = re.fullmatch(r'(UInt|Spare|Octets|Code)(\d+)', t.name)
    if m:
        return int(m[2])*(8 if m[1]=='Octets' else 1)
    return None


def span(f):
    if f.enum_type:
        return width(f.enum_type.containing_type)
    return width(f.message_type)


def role(f):
    x = f.GetOptions()
    es = [e for e in roles if x.HasExtension(e)]
    assert len(es) <= 1
    return es[0] if es else None


def occ(f):
    return f.GetOptions().Extensions[role(f)] if role(f) else None


def header(m):
    # Three NAS prefix shapes, selected structurally. No root, field or
    # business enum name lookup. An extra 4-bit field outside stays explicit.
    meta = m.GetOptions().Extensions[o.MESSAGE]
    fs = m.fields
    plain = meta.HasField('message_type_code')
    n = 4 if plain else 5
    prefix = fs[:n]
    require(all(role(f) is o.M and occ(f).format == o.V for f in prefix))
    shape = tuple(map(span,prefix))
    require(fs[0].enum_type and meta.extended_protocol_discriminator in fs[0].enum_type.values_by_number)
    if plain:
        require(fs[3].enum_type and meta.message_type_code in fs[3].enum_type.values_by_number)
    if plain and shape == (8,8,8,8):
        require(not fs[1].enum_type and not fs[2].enum_type)
        return [o.EPD,o.HEADER,o.HEADER,o.MESSAGE_CODE]
    require(fs[2].enum_type and 0 in fs[2].enum_type.values_by_number)
    if plain:
        require(shape == (8,4,4,8))
        return [o.EPD,o.SPARE,o.PLAIN,o.MESSAGE_CODE]
    require(shape == (8,4,4,32,8))
    return [o.EPD,o.SPARE,o.HEADER,o.HEADER,o.HEADER]


def headings():
    left = a['nas.proto'].message_type
    right = b['nas.proto'].message_type
    for x, y in zip(left, right, strict=True):
        m = api.DESCRIPTOR.message_types_by_name[y.name]
        pattern = header(m)
        for i, r in enumerate(pattern):
            f = m.fields[i]
            z = y.field[i].options.Extensions[o.M]
            assert not z.HasField('wire_role')
            z.wire_role = r
            assert z.wire_role == x.field[i].options.Extensions[o.M].wire_role
            note('header',f,o.NasWireRole.Name(r))
        # Encode legal/raw header shapes independently, with sentinels.
        meta = m.GetOptions().Extensions[o.MESSAGE]
        for v in range(256):
            vals = [meta.extended_protocol_discriminator]
            if pattern[1] == o.HEADER:
                vals.extend([v,255-v,meta.message_type_code])
                wire = bytes(vals)
            elif pattern[2] == o.PLAIN:
                vals.extend([0,0,meta.message_type_code])
                wire = bytes([vals[0],0,meta.message_type_code])
            else:
                vals.extend([0,v&15,v*0x01010101,255-v])
                wire = bytes([vals[0],v&15])+bytes([v])*4+bytes([255-v])
            bits = ''.join(format(val, '0%db'%span(f)) for val,f in zip(vals,m.fields[:len(vals)],strict=True))
            assert int(bits,2).to_bytes(len(bits)//8,'big') == wire
            rest = bin(int.from_bytes(wire,'big'))[2:].zfill(len(bits))
            for val,f in zip(vals,m.fields):
                w = span(f)
                assert int(rest[:w],2) == val
                rest = rest[w:]
            assert not rest
            hits['header round trips'] += 1
        for before, after, f in zip(x.field,y.field,m.fields,strict=True):
            e = role(f)
            p,q = before.options.Extensions[e],after.options.Extensions[e]
            if p.HasField('repetition') and not p.repetition:
                assert not q.HasField('repetition') and not q.repetition
                p.ClearField('repetition')
                note('default repetition',f,'unspecified')
            if p.HasField('encoding_order'):
                assert q.decoder_only and e is o.O and not q.HasField('format')
                assert not q.HasField('encoding_order') and f.index == len(m.fields)-1
                assert q.repetition == o.NAS_IE_REPETITION_REPEATED_OPTIONAL
                assert len(f.message_type.fields)==1 and f.message_type.fields[0].is_repeated
                note('inactive send order',f,p.encoding_order)
                p.ClearField('encoding_order')
            if occ(f).HasField('wire_role'):
                assert occ(f).wire_role == o.SPARE and f.index>=len(pattern)
                note('retain body spare',f,'not implied by UInt4')


def tv(f, before, after):
    e = role(f)
    if not e or occ(f).format != o.TV:
        return
    x = before.options.Extensions[e]
    y = after.options.Extensions[e]
    nested = f.message_type.fields
    sizes = [span(v) for v in nested]
    if (all(sizes) and sum(sizes)==4 and
            all(not v.is_repeated and not v.containing_oneof and not role(v) for v in nested)):
        assert not y.HasField('value_bits')
        y.value_bits = sum(sizes)
        note('infer TV4',f,str(sizes))
    elif y.HasField('value_bits'):
        assert sizes == [8] and y.value_bits == 4
        note('retain TV4',f,'opaque octet')
    assert x == y
    if not y.HasField('value_bits'):
        hits['ordinary TV'] += 1
        return
    assert y.value_bits == 4 and 8 <= y.iei < 16
    for v in range(16):
        raw = bytes([(x.iei<<4)|v])
        assert raw == bytes([y.iei*2**y.value_bits+v])
        assert divmod(raw[0],16) == (y.iei,v)
        hits['TV4 round trips'] += 1


def axes(f):
    a = f.GetOptions()
    seq = a.Extensions[core.SEQUENCE_OF]
    b = a.Extensions[core.FRAME].PREFIX_BITS if a.HasExtension(core.FRAME) else 0
    if seq.HasField('format'):
        require(not b and seq.format == o.LV)
        b = 8
    c = seq.COUNT.PREFIX_BITS if seq.HasField('COUNT') else 0
    if seq.HasField('COUNT'):
        require(0<c<=64)
    low = seq.size.range.min
    high = (1 << (c or 64))-1
    if seq.size.range.HasField('max'):
        high = min(high,seq.size.range.max)
    if a.HasExtension(ie.CONSTRAINT):
        for v in a.Extensions[ie.CONSTRAINT].size.range:
            low = max(v.min,low)
            if v.HasField('max'):
                high = min(high,v.max)
    ac = occ(f)
    n = u.widths[ac.format] if ac and ac.HasField('format') else 0
    return b,c,low,high,n


def lists():
    # Missing COUNT must never manufacture a prefix from the member default.
    default = core.Count.DESCRIPTOR.fields_by_name['PREFIX_BITS'].default_value
    def bits(s):
        if not s.HasField('COUNT'):
            return 0
        require(0<s.COUNT.PREFIX_BITS<=64)
        return s.COUNT.PREFIX_BITS
    assert bits(core.SequenceOfOptions()) == 0
    assert bits(core.SequenceOfOptions(COUNT=core.Count())) == default == 8
    assert bits(core.SequenceOfOptions(COUNT=core.Count(PREFIX_BITS=8))) == 8
    rejects(bits,core.SequenceOfOptions(COUNT=core.Count(PREFIX_BITS=0)))
    rejects(bits,core.SequenceOfOptions(COUNT=core.Count(PREFIX_BITS=65)))
    for f in fields.values():
        if not f.is_repeated or f.containing_type is ie.Constraint.DESCRIPTOR:
            continue
        z = f.GetOptions()
        v = axes(f)
        if v[0] or v[1]:
            note('list bound',f,v)
        if z.HasExtension(core.SEQUENCE_OF):
            s = z.Extensions[core.SEQUENCE_OF]
            if s.HasField('size'):
                assert s.size.range.HasField('min')
                note('physical size',f,s.size.range.min)
        if z.HasExtension(core.FRAME):
            assert v[0] == 24
            note('exception',f,'24-bit octet length')
    for raw in (b'\0\0\0',b'\0\0\3',b'\0\1\0',b'\1\0\0',b'\xff'*3):
        n = int.from_bytes(raw,'big')
        assert (n==int.from_bytes(raw[1:],'big')) == (raw[0]==0)
        assert n==raw[0]*65536+int.from_bytes(raw[1:],'big')
    # A tag width cannot be obtained from the largest observed tag.
    assert max((13,35,36,48,49,50,65,81,86)).bit_length()==7
    # Same PB repeated value with a missing count or a present zero.
    for f in fields.values():
        if not f.message_type or 'Count' not in f.message_type.enum_types_by_name or role(f) is not o.C:
            continue
        rows = f.containing_type.fields[f.index+1]
        assert rows.is_repeated and not rows.has_presence
        cls = message_factory.GetMessageClass(f.containing_type)
        absent, present = cls(), cls()
        getattr(present,f.name).SetInParent()
        assert len(getattr(absent,rows.name))==len(getattr(present,rows.name))==0
        assert absent.SerializeToString()!=present.SerializeToString()
        assert not absent.HasField(f.name) and present.HasField(f.name)
        hits['conditional count collisions']+=1
    assert hits['conditional count collisions']==5
    # The parent may rule out large lengths. Still consume three length
    # octets even at small values. Neither a tag nor a two-byte L does this.
    raw = bytes.fromhex('000006000003010203ff')
    body,pos = take(3,raw,0,9)
    value,stop = take(3,body,0,len(body))
    assert value==b'\1\2\3' and stop==6 and pos==9 and raw[pos:]==b'\xff'
    assert write(3,write(3,value)) == raw[:pos] and take(2,raw,0,9)[1]==2


def choice(m):
    # An explicit key enum and exactly one unkeyed continuation per layer.
    if len(m.oneofs)!=1 or len(m.enum_types)!=1:
        return None
    group, enum = m.oneofs[0], m.enum_types[0]
    if group.name.title()+'Key' != enum.name or len(m.fields)!=len(group.fields):
        return None
    keyed, rest = {}, []
    for f in group.fields:
        key = enum.values_by_name.get((group.name+'_'+f.name).upper())
        if key is None:
            rest.append(f)
        else:
            require(key.number not in keyed)
            keyed[key.number]=f
    if len(rest)!=1 or not keyed or not rest[0].message_type:
        return None
    return keyed,rest[0].message_type


def wide_tables():
    tables = {}
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        if not choice(m):
            continue
        cur, arms, path = m, {}, set()
        while choice(cur):
            require(cur not in path)
            path.add(cur)
            layer, cur = choice(cur)
            require(not set(layer).intersection(arms))
            arms.update(layer)
        if len(cur.fields)!=2 or span(cur.fields[0])!=16 or not occ(cur.fields[1]):
            continue
        # The terminal unknown arm owns the same ID. Nothing about an
        # arbitrary CHOICE implies this convention without shared-tag evidence.
        assert cur.fields[1].type==cur.fields[1].TYPE_BYTES and occ(cur.fields[1]).format==o.LV
        assert not cur.oneofs
        for tag,field in arms.items():
            assert field.message_type and len(field.message_type.fields)==1
            value, = field.message_type.fields
            assert 0<=tag<65536 and occ(value).format in (o.LV,o.LV_E)
        tables[m]=(path,arms,cur)
    assert len(tables)==3
    roots = [m for m,(path,_,_) in tables.items() if len(path)>1]
    assert len(roots)==2
    wrappers = set()
    for m in roots:
        path,arms,last = tables[m]
        width_bytes = span(last.fields[0])//8
        by_id = {k:u.widths[occ(f.message_type.fields[0]).format] for k,f in arms.items()}
        wrappers.update(f.message_type.name for f in arms.values())
        # Compare the independent two-octet tag split to a single read
        # through the nested choice on every code (not full IE validity).
        for key in range(65536):
            encoded = bytes(divmod(key,256))
            raw = key.to_bytes(width_bytes,'big')
            assert raw == encoded
            got = int.from_bytes(raw,'big')
            node = m
            while node in tables:
                group,nxt = choice(node)
                if got in group:
                    target=group[got]
                    assert target is arms[key]
                    break
                node=nxt
            else:
                assert node is last and key not in arms and got==key
            hits['tag probes'] += 1
        # Independent protocol witnesses from TS 24.008 table 10.5.154,
        # scoped to modeled known arms. Never consulted by the candidate.
        common = {0x41:2,0x51:2,0x56:2}
        uplink = {13:1,35:1,36:1,**common}
        downlink = {13:1,35:2,36:2,48:2,49:2,50:2,**common}
        assert by_id in (uplink,downlink)
        expected_width = uplink if by_id == uplink else downlink
        hits['uplink table' if by_id==uplink else 'downlink table']+=1
        for tag,n in by_id.items():
            for length in (0,1,3,255,256**n-1):
                val = bytes(length)
                expected = bytes(divmod(tag,256))+length.to_bytes(expected_width[tag],'big')+val
                raw = tag.to_bytes(width_bytes,'big')+write(n,val)
                assert raw==expected
                assert take(n,raw+b'!',width_bytes,len(raw))==(val,len(raw))
                rejects(take,n,raw,width_bytes,len(raw)-1)
                hits['known envelopes'] += 1
    assert hits['uplink table']==hits['downlink table']==1
    assert len(wrappers)==6
    return wrappers


def carriers():
    # Compare source and target data declarations after accounting for
    # removed nullary derived carriers only. Never fabricate their values.
    stripped = wide_tables()
    before = a['nas_ies.proto']
    after = b['nas_ies.proto']
    moved = set()
    for m,p in zip(before.message_type,after.message_type,strict=True):
        assert m.name == p.name
        if len(m.field)==len(p.field):
            continue
        assert len(m.field)==len(p.field)+1
        first = m.field[0]
        assert first.number==1 and not first.HasField('options')
        line=ie.DESCRIPTOR.message_types_by_name[m.name]
        if m.name in stripped:
            assert first.type_name.endswith('.Selector16')
            note('shared discriminator',line,'fallback UInt16')
        else:
            assert first.type_name.endswith('.Length8')
            assert [span(f) for f in line.fields]==[24,24]
            moved.add(m.name)
            note('lift length',line,'all incoming LV')
        assert (p.reserved_range[0].start,p.reserved_range[0].end)==(1,2)
        del p.reserved_range[0]
        del m.field[0]
    assert len(moved)==1
    for mod in ('nas.proto','nas_ies.proto'):
        runtime = api if mod=='nas.proto' else ie
        for x,y in zip(a[mod].message_type,b[mod].message_type,strict=True):
            desc = runtime.DESCRIPTOR.message_types_by_name[y.name]
            for orig,new,f in zip(x.field,y.field,desc.fields,strict=True):
                assert orig.name == new.name == f.name
                tv(f,orig,new)
                if f.message_type and f.message_type.name in moved:
                    assert not f.is_repeated and role(f) is o.M and occ(f).format==o.LV
                    assert not orig.HasField('options')
                    new.ClearField('options')
                    note('lifted use',f,'LV')
                    for length in (3,6):
                        for val in (bytes(length),bytes(range(length)),b'\xff'*length):
                            body = write(u.widths[occ(f).format],val)
                            assert body == bytes([length])+val
                            assert take(1,body+b'!',0,len(body)+1)==(val,len(body))
                            for end in range(len(body)):
                                rejects(take,1,body,0,end)
                            hits['moved envelopes']+=1
                if f.GetOptions().HasExtension(core.SEQUENCE_OF):
                    z = new.options.Extensions[core.SEQUENCE_OF]
                    if z.HasField('COUNT') and not z.COUNT.HasField('PREFIX_BITS'):
                        z.COUNT.PREFIX_BITS=axes(f)[1]
                        note('count default',f,z.COUNT.PREFIX_BITS)
                if role(f) and not occ(f).ListFields():
                    note('retain empty '+role(f).name,f,'role carries information')
                if f.message_type and not f.message_type.fields:
                    for k in ('Length','ItemLength','Count','Selector'):
                        if k in f.message_type.enum_types_by_name:
                            note('retain '+k,f,f.message_type.name)
                assert orig==new, (f.full_name,orig,new)
    # Real references to the unknown catch-all are retained. Erasing their
    # direction creates an equally shaped, sendable field; it cannot be
    # recovered from the PB type alone.
    for m in api.DESCRIPTOR.message_types_by_name.values():
        for f in m.fields:
            v=occ(f)
            if not v.decoder_only:
                continue
            alternate=o.Occurrence()
            alternate.CopyFrom(v)
            alternate.ClearField('decoder_only')
            assert not alternate.decoder_only and v.decoder_only
            assert alternate.repetition == v.repetition
            hits['direction controls']+=1
    assert hits['direction controls']==1
    for name in b:
        if name!='core/options.proto':
            assert a[name]==b[name],name


def probe_bindings():
    # Every business slot in the new generated classes, including all
    # oneof arms. PB preservation is separate from NAS wire equivalence.
    for mod in (api,ie):
        for m in mod.DESCRIPTOR.message_types_by_name.values():
            if m is ie.Constraint.DESCRIPTOR:
                continue
            cls=message_factory.GetMessageClass(m)
            for f in m.fields:
                obj=cls()
                if f.is_repeated:
                    v=getattr(obj,f.name)
                    if f.message_type:
                        v.add()
                    else:
                        v.append(b'')
                elif f.message_type:
                    getattr(obj,f.name).SetInParent()
                else:
                    setattr(obj,f.name,f.default_value)
                restored=cls.FromString(obj.SerializeToString(deterministic=True))
                assert restored==obj
                if f.containing_oneof:
                    assert restored.WhichOneof(f.containing_oneof.name)==f.name
                if f.has_presence:
                    assert restored.HasField(f.name)
                obj.ClearField(f.name)
                assert obj==cls()
                hits['PB fields']+=1


def costs():
    def measure(d):
        result=[]
        for file in ('nas.proto','nas_ies.proto'):
            text=(d/file).read_text().split('\nmessage Constraint {')[0]
            text=re.sub(r'//[^\n]*','',text)
            result.append(len(re.sub(r'\s+','',text)))
        return result
    print('Twelve cost',measure(ref),measure(root),flush=True)
    assert measure(ref)==[65425,78101]
    assert measure(root)==[60486,77698]


if __name__=='__main__':
    costs()
    headings()
    lists()
    carriers()
    probe_bindings()
    print('Twelve inventory',dict(hits),flush=True)
    for name,n in [('PB fields',1990),('header',233),('retain body spare',8),('infer TV4',32),
                   ('retain TV4',4),('ordinary TV',21),('TV4 round trips',576),
                   ('default repetition',4),('inactive send order',1),('physical size',12),
                   ('count default',18),('shared discriminator',6),('tag probes',131072),
                   ('lifted use',2),('retain Length',11),('retain ItemLength',2),
                   ('retain Selector',2),('retain Count',6),('retain empty M',1),
                   ('retain empty O',115),('retain empty C',77)]:
        assert hits[name]==n,(name,hits[name])
    with (out/'sites.csv').open('w') as fp:
        w=csv.writer(fp)
        w.writerow(['decision','position','evidence'])
        w.writerows(sorted(ledger))
    (out/'inventory.json').write_text(json.dumps(hits,indent=2))
    old.axes=u.axes=axes
    u.boundary()
    old.paired()
    old.frame_cases()
    old.counter_cases()
    old.presence()
    old.values()
    old.lists(json.loads((Path(sys.argv[2])/'extent.json').read_text())['lists'])
    old.conditional()
    previous=json.loads((ref.parent/'replay.json').read_text())
    for name,n in previous.items():
        if not name.startswith('format_') and name!='negative_controls':
            assert stats[name]==n,(name,stats[name],n)
    print('Twelve replay',dict(stats),flush=True)
    (out/'replay.json').write_text(json.dumps(stats,indent=2))
