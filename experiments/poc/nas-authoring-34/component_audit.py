"""Read-only #68 COMPONENT erasure. Never emit a replacement Schema or plan."""
from collections import Counter, defaultdict
from copy import deepcopy
from itertools import product
import json

from google.protobuf import descriptor_pool, message_factory
from google.protobuf.message import DecodeError
from google.protobuf.descriptor_pb2 import FileDescriptorSet
from core import options_pb2 as core
import nas_rc1_pb2 as nas
from factoring import child, options, save


def fields(m):
    return {f.name: f for f in m.field}


def facts(p):
    return {k.name: v for k,v in p.ListFields()}


def family(p):
    # Exclusive reporting order. The ledger retains overlapping attributes.
    if p.discriminator_source_kind:
        return 'choice'
    if p.format:
        return 'framing'
    if p.count_source_field or p.repetition:
        return 'list'
    if p.value_source:
        return 'derived'
    if p.utf8 or p.decoder_only:
        return 'adapter'
    if p.bit_width:
        return 'width'
    if p.bit_octet or p.variable_position:
        return 'position'
    return 'domain'


def erase(files):
    result = deepcopy(files)
    for fd in result.file:
        if fd.options.HasExtension(nas.MODULE):
            for m in fd.message_type:
                for f in m.field:
                    f.options.ClearExtension(nas.COMPONENT)
    return result


def classes(files):
    pool = descriptor_pool.DescriptorPool()
    for fd in files.file:
        pool.AddSerializedFile(fd.SerializeToString())
    return {m.name: message_factory.GetMessageClass(pool.FindMessageTypeByName(fd.package+'.'+m.name))
            for fd in files.file if fd.options.HasExtension(nas.MODULE) for m in fd.message_type}


def pb_image(cls, f):
    obj = cls()
    d = obj.DESCRIPTOR.fields_by_name[f.name]
    v = getattr(obj, f.name)
    if d.is_repeated:
        v.add()
    elif d.message_type:
        v.SetInParent()
    else:
        setattr(obj, f.name, d.default_value)
    raw = obj.SerializeToString(deterministic=True)
    assert cls.FromString(raw) == obj
    return d.has_presence, d.is_repeated, d.containing_oneof and d.containing_oneof.name, raw


def unique_span(m, uses):
    # No hidden field option, enum names, numbers or historical widths here.
    # Require a single contiguous free region. Do not resolve a V half pair
    # from one-octet IE bounds alone.
    if len(m.field)!=1 or m.oneof_decl or not m.options.HasExtension(nas.IE):
        return
    ie = m.options.Extensions[nas.IE]
    if not ie.value_min_octets or ie.value_min_octets != ie.value_max_octets:
        return
    if not uses or any(p.format not in (nas.TV,nas.TLV,nas.TLV_E,nas.LV,nas.LV_E) for p in uses):
        return
    widths = {p.value_bits or 8*ie.value_min_octets for p in uses}
    if len(widths)!=1:
        return
    w, = widths
    offset = 4 if w==4 else 0
    free = set(range(offset, offset+w))
    if m.options.HasExtension(nas.STRUCTURE):
        for r in m.options.Extensions[nas.STRUCTURE].fixed_bit_regions:
            start = 8*(r.bit_octet-1)+8-r.bit_msb
            occupied = set(range(start,start+r.bit_width))
            if not occupied <= free:
                return
            free -= occupied
    if free and max(free)-min(free)+1 == len(free):
        return len(free)


def probe_width(n, w):
    # Independent integer and bit-vector images, including offset and guards.
    total = 0
    for x in range(1 << w) if w <= 12 else (0,1,1 << (w-1),(1 << w)-1):
        start = 3
        size = (n+start+7)//8
        before = bytes([165])*size
        shift = size*8-start-n
        word = (int.from_bytes(before,'big') & ~(((1<<n)-1)<<shift)) | (x<<shift)
        bits = ''.join(format(byte,'08b') for byte in before)
        y = bits[:start]+format(x,'0'+str(w)+'b')+bits[start+w:]
        assert word == int(y,2) and ((word>>shift)&((1<<n)-1)) == x
        total += 1
    return total


def collisions(fds, stripped, types, hosts):
    # Independent non-injectivity witnesses. Mutate test descriptors only.
    found = []
    def trial(owner, keys, test, left, right):
        alt = deepcopy(fds)
        m, = [m for fd in alt.file if fd.options.HasExtension(nas.MODULE)
              for m in fd.message_type if m.name==owner]
        ps = [options(fields(m)[k]) for k in keys]
        original = left(ps)
        test(ps)
        revised = right(ps)
        assert original != revised and erase(alt) == stripped
        found.append([owner, original, revised])

    def widths(ps):
        ps[0].bit_width, ps[1].bit_width = 8,8

    def word(ps):
        assert sum(p.bit_width for p in ps)==16
        result = (1<<ps[1].bit_width) | 1
        return result.to_bytes(2,'big').hex()

    trial('FiveGsGutiIdentity', ['amf_set_id','amf_pointer'], widths, word, word)
    assert found[-1][1:] == ['0041','0101']

    def swap(ps):
        ps[0].discriminator,ps[1].discriminator = ps[1].discriminator,ps[0].discriminator

    def select(ps):
        return ['remote','local'][[p.discriminator for p in ps].index(16)]

    trial('PacketFilterComponent', ['ipv4_remote_address','ipv4_local_address'], swap, select, select)
    trial('QosAddFilters', ['count'], lambda p:setattr(p[0],'value_min',0),
          lambda p:p[0].value_min==0, lambda p:p[0].value_min==0)
    trial('DownlinkAdditionalParameter', ['qos_rules'], lambda p:setattr(p[0],'format',nas.TLV),
          lambda p:(4).to_bytes(2 if p[0].format==nas.TLV_E else 1,'big').hex(),
          lambda p:(4).to_bytes(2 if p[0].format==nas.TLV_E else 1,'big').hex())
    # Explicit counterexample for empty PB lists.
    assert not hosts['PacketFilter']().components
    assert options(fields(types['PacketFilter'])['components']).repetition == nas.NAS_IE_REPETITION_REPEATED_REQUIRED
    assert options(fields(types['UnknownInformationElements'])['elements']).decoder_only
    return found


def strings(a, b, types, clean):
    # This tests the proposed adapter's value mapping. It is not Load.
    name = 'ServiceLevelDeviceId'
    full, bare = types[name].field[0], clean[name].field[0]
    assert full.type==full.TYPE_STRING and facts(options(full))=={'utf8':True}
    assert not bare.HasField('oneof_index') and bare.label!=bare.LABEL_REPEATED
    assert not bare.options.HasExtension(nas.COMPONENT)
    ie = clean[name].options.Extensions[nas.IE]
    assert (ie.value_min_octets,ie.value_max_octets)==(1,255)
    cases = Counter()
    for value in ['', 'A', '\0', '\ufeffX', 'é', 'e\u0301', '结绳', '🧶', 'A'*255, 'A'*256, '界'*85, '界'*86]:
        body = value.encode('utf-8', errors='strict')
        valid = 1 <= len(body) <= 255
        for cls in (a[name], b[name]):
            obj = cls(device_id=value)
            obj = cls.FromString(obj.SerializeToString())
            assert obj.HasField('device_id') and not cls().HasField('device_id')
            assert obj.device_id.encode('utf-8') == body
            assert body.decode('utf-8') == obj.device_id
            assert (ie.value_min_octets <= len(obj.device_id.encode()) <= ie.value_max_octets) == valid
        cases['inside' if valid else 'outside'] += 1
    for raw in ('80','c080','eda080','e282','f4908080'):
        data = bytes.fromhex(raw)
        try:
            data.decode('utf-8', errors='strict')
        except UnicodeDecodeError:
            cases['invalid_utf8'] += 1
        else:
            raise AssertionError(raw)
        for cls in (a[name], b[name]):
            try:
                cls.FromString(bytes([10,len(data)])+data)
            except (ValueError, DecodeError):
                cases['pb_invalid'] += 1
            else:
                raise AssertionError(raw)
    return cases


def audit(out, dest, original, types, entries):
    fds = FileDescriptorSet.FromString((out/'candidate/gen/all.pb').read_bytes())
    stripped = erase(fds)
    clean = {m.name:m for fd in stripped.file if fd.options.HasExtension(nas.MODULE) for m in fd.message_type}
    a, b = classes(fds), classes(stripped)
    assert a.keys() == b.keys() == clean.keys() == types.keys()
    wraps = {m.name:m.field[0].options.Extensions[core.BITS] for fd in stripped.file
             if fd.name=='common/types.proto' for m in fd.message_type}
    uses = defaultdict(list)
    hits = defaultdict(Counter)
    def walk(root, k):
        hits[k][root] += 1
        for f in clean[k].field:
            if child(f) in clean:
                walk(root,child(f))
    for k in entries:
        walk(k,k)
    for m in clean.values():
        for f in m.field:
            assert not f.options.HasExtension(nas.COMPONENT)
            uses[child(f)].append(options(f))
    # All structural predictions precede unmasking. A singleton SEQUENCE
    # cannot choose between a V half-octet and a whole octet on its own.
    spans = {k:unique_span(m, uses[k]) for k,m in clean.items()}
    old = {(k,f.name):facts(options(f)) for k,m in original.items() for f in m.field
           if f.options.HasExtension(nas.COMPONENT)}
    ledger, groups = [], []
    totals, reasons, attrs, delta, selector = (Counter() for _ in range(5))
    blank = Counter()
    hits_by_root = Counter()
    for k, m in sorted(clean.items()):
        if not m.oneof_decl:
            totals['plain_products'] += 1
        elif len(m.oneof_decl)==1 and all(f.HasField('oneof_index') for f in m.field):
            totals['pure_choice_types'] += 1
        else:
            totals['mixed_products'] += 1
        src = types[k]
        for idx, grp in enumerate(m.oneof_decl):
            arms = [f for f in src.field if f.HasField('oneof_index') and f.oneof_index==idx]
            n = sum(f.options.HasExtension(nas.COMPONENT) for f in arms)
            tags = [options(f).discriminator for f in arms if options(f).HasField('discriminator')]
            totals['arms'] += len(arms)
            totals['component_arms'] += n
            totals['groups_touched'] += n>0
            groups.append(dict(owner=k, group=grp.name, arms=len(arms), annotated=n,
                               tagged=len(tags), tag_values=tags, numbers=[f.number for f in arms]))
        for i, f in enumerate(m.field):
            assert pb_image(a[k],f) == pb_image(b[k],f)
            totals['pb_fields'] += 1
            totals['repeated'] += f.label == f.LABEL_REPEATED
            full = src.field[i]
            if not full.options.HasExtension(nas.COMPONENT):
                continue
            p = options(full)
            args = facts(p)
            attrs.update(args.keys())
            key = k,f.name
            origin = 'added' if key not in old else 'same' if old[key]==args else 'edited'
            delta[origin] += 1
            cat = family(p)
            reasons[cat] += 1
            hits_by_root.update(hits[k])
            wrap = wraps.get(child(f))
            control = 'retain'
            if wrap and args == dict(value_min=0,value_max=(1<<wrap)-1):
                control = 'wrapper-domain'
                for x in range(-1,(1<<wrap)+1):
                    assert (0<=x<1<<wrap)==(p.value_min<=x<=p.value_max)
                    totals['wrapper_probes'] += 1
            elif set(args)=={'bit_width'} and spans[k]:
                assert spans[k] == p.bit_width, (k,spans[k],p.bit_width)
                control = 'bounded-singleton'
                totals['bit_probes'] += probe_width(p.bit_width,spans[k])
            elif args==dict(bit_octet=1) and not i and not m.oneof_decl and not m.options.HasExtension(nas.STRUCTURE):
                control = 'local-origin'
            elif args==dict(utf8=True) and f.type==f.TYPE_STRING and len(m.field)==1 and m.options.HasExtension(nas.IE):
                control = 'proposed-string'
            if p.discriminator_source_kind:
                selector[nas.NasDiscriminatorSourceKind.Name(p.discriminator_source_kind)] += 1
                if p.HasField('discriminator'):
                    totals['same_tag_number'] += p.discriminator == f.number
            if p.bit_width and f.type == f.TYPE_ENUM:
                enum = a[k].DESCRIPTOR.fields_by_name[f.name].enum_type
                bits = max(1,max(enum.values_by_number).bit_length())
                totals['enum_fields'] += 1
                totals['enum_max_misses'] += bits != p.bit_width
            blank[control] += 1
            ledger.append(dict(owner=k, member=f.name, pb_number=f.number,
                field_type=f.type_name or f.Type.Name(f.type), family=cat,
                choice=m.oneof_decl[f.oneof_index].name if f.HasField('oneof_index') else '',
                repeated=f.label==f.LABEL_REPEATED, attributes=json.dumps(args,sort_keys=True),
                prior=origin, local_candidate=control, roots=len(hits[k]),
                expanded=sum(hits[k].values())))
    totals['choice_groups'] = len(groups)
    totals['owners'] = len({r['owner'] for r in ledger})
    totals['expanded'] = sum(hits_by_root.values())
    totals['entries_touched'] = len(hits_by_root)
    assert len(ledger)==553 and delta=={'same':505,'added':46,'edited':2}
    assert (totals['pb_fields'],totals['arms'],totals['repeated']) == (1973,183,100)
    assert blank['wrapper-domain']==19
    assert blank=={'wrapper-domain':19,'bounded-singleton':10,'local-origin':2,'proposed-string':1,'retain':521}
    examples = collisions(fds, stripped, types, b)
    text_checks = strings(a,b,types,clean)
    print('Collision witnesses', examples, flush=True)
    print('Normalization UTF8',dict(text_checks), flush=True)
    save(dest,'components-all',ledger)
    save(dest,'choice-groups',groups)
    save(dest,'component-reach',[dict(root=r, paths=entries[r][0], annotated=hits_by_root[r])
                                 for r in sorted(entries)])
    print('Erasure totals',dict(totals),flush=True)
    print('Erasure families',dict(reasons),dict(selector),sum(attrs.values()),flush=True)
    print('Erasure local',dict(blank),[r['owner'] for r in ledger if r['local_candidate'] in
          ('bounded-singleton','local-origin')],flush=True)
    summary = dict(collisions=examples, string_trials=text_checks, families=reasons,attributes=attrs,prior=delta,controls=blank,totals=totals,
                   selectors=selector,scope='PB projection and scoped counterexamples only')
    (dest/'component-audit.json').write_text(json.dumps(summary,indent=2,sort_keys=True))
