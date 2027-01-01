"""Structural tests of the registry-free draft. Compare only after projection."""
from collections import Counter, defaultdict
from copy import deepcopy
import json
from pathlib import Path
import re
import sys

root = Path(sys.argv[1])
sys.path.insert(0, str(root/'native/gen'))
from google.protobuf.descriptor_pb2 import FileDescriptorSet
from google.protobuf import descriptor_pool, message_factory
from core import options_pb2 as core
import nas_rc1_pb2 as nas

ROLES = (nas.M, nas.C, nas.O, nas.COMPONENT)


def read(mode):
    files = {f.name: f for f in FileDescriptorSet.FromString((root/mode/'gen/all.pb').read_bytes()).file}
    return files, {m.name: m for f in files.values() if f.options.HasExtension(nas.MODULE)
                   for m in f.message_type}


def short(f):
    return f.type_name.split('.')[-1]


def opt(f):
    found = [f.options.Extensions[k] for k in ROLES if f.options.HasExtension(k)]
    assert len(found) <= 1
    return found[0] if found else nas.Component()


def fields(m):
    return {f.name: f for f in m.field}


def position(p):
    return (p.bit_octet-1)*8 + 8 - (p.bit_msb or 8) if p.bit_octet else None


def fixed(m):
    return {position(r): r.bit_width for r in m.options.Extensions[nas.STRUCTURE].fixed_bit_regions}


new, after = read('native')
widths = {m.name: m.field[0].options.Extensions[core.BITS]
          for m in new['common/types.proto'].message_type}
assert widths == dict(Boolean=1, UInt3=3, UInt4=4, UInt8=8)
assert 'nas_rules.proto' not in new
for path in (root/'native/src').rglob('*.proto'):
    if path.name in ('nas_rc1.proto', 'nas_format.proto', 'options.proto'):
        continue
    assert not re.search(r'\b\w*rule_ids?\s*:|\bR-[A-Z0-9]+-|nas_rules\.proto|^\s*rules\s*\{',
                         path.read_text(), re.M), path


def scalar(m, f):
    p = opt(f)
    if p.bit_width:
        return p.bit_width
    if short(f) in widths:
        return widths[short(f)]
    if len(m.field) == 1 and f.type == f.TYPE_BYTES and m.options.HasExtension(nas.IE):
        ie = m.options.Extensions[nas.IE]
        if ie.value_min_octets == ie.value_max_octets:
            return ie.value_min_octets * 8
    return 0


def extent(m):
    # A local fixed-size product, never recursively sum lists/alternatives.
    parts = [scalar(m, d) for d in m.field]
    if (not parts or not all(parts) or m.oneof_decl or
            any(d.label == d.LABEL_REPEATED or d.options.HasExtension(nas.C) for d in m.field)):
        return 0
    return sum(parts) + sum(fixed(m).values())


def project(types):
    # Compute local evidence for every member before reading the old FDS.
    # Only compare absolute coordinates where the baseline actually has one.
    uses = defaultdict(list)
    header_types = set()
    for m in types.values():
        for f in m.field:
            p = opt(f)
            uses[short(f)].append(p)
            if p.wire_role == nas.PLAIN and f.type_name:
                header_types.add(f.type_name)
    local = {name: extent(m) for name, m in types.items()}
    spans = {}
    for name, m in types.items():
        half = (any(p.format == nas.V for p in uses[name]) and local[name] == 4 or
                uses[name] and all(p.format == nas.TV and p.value_bits == 4 for p in uses[name]))
        cursor = 4 if half else 0
        head = 0
        gaps = fixed(m)
        for f in m.field:
            p = opt(f)
            w = scalar(m, f) or local.get(short(f), 0)
            if p.format == nas.V and (p.wire_role == nas.SPARE or f.type_name in header_types or w == 4):
                start = head + (4 if head % 8 == 0 else -4)
                head += 4
                w = 4
            else:
                if p.format == nas.V:
                    head += 8 * (p.value_min_octets or 1)
                if p.bit_octet:
                    start = position(p)
                else:
                    while cursor in gaps:
                        cursor += gaps[cursor]
                    start = cursor
            spans[name, f.name] = start, w
            cursor = start+w if start is not None and w else None
    return spans


observed = project(after)
assert len(observed) == 1930
old, before = read('base')
previous, previous_types = read('draft')
assert before.keys() == after.keys() == previous_types.keys()
reference, candidate = {}, {}
replacements = []
totals = Counter()
for name, m in after.items():
    prior = previous_types[name]
    assert list(fields(prior)) == list(fields(m))
    choice = name == 'PayloadContainer'
    if choice:
        assert not prior.oneof_decl and [o.name for o in m.oneof_decl] == ['content']
    else:
        assert prior.oneof_decl == m.oneof_decl
    assert prior.enum_type == m.enum_type
    assert prior.reserved_range == m.reserved_range and prior.reserved_name == m.reserved_name
    assert fixed(prior) == fixed(m)
    for f, d in zip(m.field, prior.field):
        k = name, f.name
        a, b = deepcopy(f), deepcopy(d)
        a.ClearField('options')
        b.ClearField('options')
        if choice:
            assert a.HasField('oneof_index') and a.oneof_index == 0 and not b.HasField('oneof_index')
            a.ClearField('oneof_index')
        assert a == b, k
        assert f.options.Extensions[nas.SEND] == d.options.Extensions[nas.SEND]
        if choice:
            assert d.options.HasExtension(nas.C) and not any(f.options.HasExtension(r) for r in ROLES)
        else:
            assert [f.options.HasExtension(r) for r in ROLES[:3]] == [d.options.HasExtension(r) for r in ROLES[:3]]
        p, q = opt(f), opt(d)
        for key in ('format', 'iei', 'wire_role', 'value_bits', 'value_min', 'value_max',
                    'value_min_octets', 'value_max_octets', 'bit_msb', 'bit_octet',
                    'discriminator', 'discriminator_kind', 'discriminator_source_field'):
            if key == 'value_min' and k == ('UrspRuleEnforcementReport', 'number_of_connection_capability_identifiers'):
                assert p.value_min == 1 and not q.HasField(key)
            else:
                assert getattr(p, key) == getattr(q, key), (k, key)
        if p.bit_width != q.bit_width:
            assert not q.bit_width and p.bit_width
            replacements.append(['.'.join(k), p.bit_width])
        totals['members'] += 1
        t = opt(fields(before[name])[f.name])
        if not t.bit_width:
            continue
        ref = position(t), t.bit_width
        start, width = observed[k]
        reference[k] = ref
        candidate[k] = start if ref[0] is not None else None, width
        assert candidate[k] == ref, (k, ref, candidate[k])
assert len(reference) == 930 and sum(a is None for a, w in reference.values()) == 13
assert len(replacements) == 93
print('registry-free: 1930 members, 930 widths, 917 absolute positions; 13 width-only; 93 primitive widths restored', flush=True)


def oracle(bits, start, width, value=None):
    # Base diagram, literal bit-string splice.
    s = ''.join(format(b, '08b') for b in bits)
    if value is None:
        return int(s[start:start+width], 2)
    new = s[:start] + format(value, '0%db' % width) + s[start+width:]
    return int(new, 2).to_bytes(len(bits), 'big')


def packed(bits, start, width, value=None):
    # Draft layout, integer mask and shift.
    shift = len(bits)*8 - start - width
    mask = (1 << width)-1
    n = int.from_bytes(bits, 'big')
    if value is None:
        return (n >> shift) & mask
    if not 0 <= value <= mask:
        raise ValueError(value)
    return ((n & ~(mask << shift)) | (value << shift)).to_bytes(len(bits), 'big')


cases = Counter()
for k, (start, w) in candidate.items():
    a, size = reference[k]
    if start is None:
        continue
    n = (a+size+7)//8 + 1
    limit = (1 << size)-1
    values = range(limit+1) if size <= 8 else sorted({0, 1, limit, limit-1, 1 << (size-1), limit//3, limit*2//3})
    for i, v in enumerate(values):
        buf = bytes((0xa5+i+j*37) & 255 for j in range(n))
        assert oracle(buf, a, size) == packed(buf, start, w), k
        x = oracle(buf, a, size, v)
        y = packed(buf, start, w, v)
        assert x == y and oracle(y, a, size) == packed(x, start, w) == v, k
        cases['roundtrips'] += 1
    for invalid in (-1, limit+1):
        try:
            packed(buf, start, w, invalid)
        except ValueError:
            cases['bounds'] += 1
        else:
            raise AssertionError(k)

# Two real composed sites. Exhaust the shared octet; this is a bit-domain
# check, not a claim that all 256 combinations are NAS-valid instructions.
slot = ('RegistrationRequest', 'ng_ksi')
peer = ('RegistrationRequest', 'five_gs_registration_type')
flag = ('NasKeySetIdentifier', 'tsc')
ident = ('NasKeySetIdentifier', 'nas_key_set_identifier')
for byte in range(256):
    frame = bytes([0x7e, 0, 0x41, byte])
    for codec, spans in ((oracle, reference), (packed, candidate)):
        ksi = codec(frame, *spans[slot])
        reg = codec(frame, *spans[peer])
        assert ksi == byte >> 4 and reg == byte & 15
        inner = bytes([ksi])
        tsc = codec(inner, *spans[flag])
        key = codec(inner, *spans[ident])
        assert (tsc, key) == (byte >> 7, (byte >> 4) & 7)
        inner = codec(codec(b'\x00', *spans[flag], tsc), *spans[ident], key)
        buf = codec(frame[:3]+b'\xff', *spans[peer], reg)
        assert codec(buf, *spans[slot], inner[0]) == frame
    cases['shared'] += 1


# Exercise the PB carrier for all wrapper sites in separate dynamic pools.
# These are carrier/width probes; admissibility constraints are a separate layer.



def classes(files):
    pool = descriptor_pool.DescriptorPool()
    for fd in files.values():
        pool.AddSerializedFile(fd.SerializeToString())
    return {name: message_factory.GetMessageClass(pool.FindMessageTypeByName('ca.protocol.nas.v1.'+name))
            for name in before}


def set_value(obj, member, value, wrapped):
    if wrapped:
        setattr(getattr(obj, member), 'value', value)
    else:
        setattr(obj, member, value)


def read_value(obj, member, wrapped):
    assert obj.HasField(member)
    val = getattr(obj, member)
    if wrapped:
        assert val.HasField('value')
        return val.value
    return val


def copy_pb(obj):
    return type(obj).FromString(obj.SerializeToString())


base_classes, draft_classes = classes(old), classes(new)
for name, m in after.items():
    for f in m.field:
        t = short(f)
        if t not in widths:
            continue
        k = name, f.name
        cases['wrapper_sites'] += 1
        for i in range(1 << widths[t]):
            v = bool(i) if t == 'Boolean' else i
            for wrapped, catalog in [(False, base_classes), (True, draft_classes)]:
                obj = catalog[name]()
                set_value(obj, f.name, v, wrapped)
                assert read_value(copy_pb(obj), f.name, wrapped) == v
            cases['wrapper_values'] += 1
        if t != 'Boolean':
            # PB itself does not enforce codec.BITS.
            obj = draft_classes[name]()
            set_value(obj, f.name, 1 << widths[t], True)
            assert read_value(copy_pb(obj), f.name, True) == 1 << widths[t]
            cases['out_of_width_pb_accepted'] += 1
assert cases['wrapper_sites'] == 464 and cases['out_of_width_pb_accepted'] == 102

# TS 24.501 8.2.1 / 8.2.5. Use the existing RC1 ABBA and RAND fixture
# (experiments/poc/nas-rc1/check.py::generated) and hard-coded outer octets.
# Only this exact subset of complete frames is asserted here.
for wrapped, catalog, owners, spans, codec in [
        (False, base_classes, before, reference, oracle), (True, draft_classes, after, candidate, packed)]:
    for owner, code in [('AuthenticationReject', 0x58), ('AuthenticationRequest', 0x56)]:
        cls = catalog[owner]
        meta = owners[owner].options.Extensions[nas.MESSAGE]
        header = bytes([meta.extended_protocol_discriminator, 0, meta.message_type_code])
        assert header == bytes([0x7e, 0, code])
        if owner == 'AuthenticationReject':
            assert not copy_pb(cls()).HasField('eap_message')
            assert header == bytes.fromhex('7e0058')
            continue
        outer = spans[owner, 'ng_ksi']
        assert outer == (28, 4)
        spare = spans[owner, 'spare_half_octet_2']
        assert spare == (24, 4)
        rand = 'authentication_parameter_rand'
        rand_tag = opt(fields(owners[owner])[rand]).iei
        assert rand_tag == 0x21
        for raw in range(16):
            for present in (False, True):
                frame = bytes.fromhex('7e0056') + bytes([raw, 2, 0, 0])
                if present:
                    frame += bytes([0x21])+bytes(range(16))
                assert frame[:3] == header and codec(frame, *spare) == 0
                inner = bytes([codec(frame, *outer)])
                request = cls()
                set_value(request.ng_ksi, flag[1], bool(codec(inner, *spans[flag])), wrapped)
                set_value(request.ng_ksi, ident[1], codec(inner, *spans[ident]), wrapped)
                tail = 5 + frame[4]
                request.abba.value = frame[5:tail]
                if len(frame) > tail:
                    assert frame[tail] == rand_tag and len(frame)-tail == 17
                    request.authentication_parameter_rand.value = frame[tail+1:]
                request = copy_pb(request)
                assert request.HasField(rand) == present
                assert read_value(request.ng_ksi, flag[1], wrapped) == bool(raw & 8)
                assert read_value(request.ng_ksi, ident[1], wrapped) == raw & 7
                inner = b'\x00'
                for site in (flag, ident):
                    inner = codec(inner, *spans[site], int(read_value(request.ng_ksi, site[1], wrapped)))
                out = codec(header+b'\xff', *spare, 0)
                out = codec(out, *outer, inner[0])
                out += bytes([len(request.abba.value)]) + request.abba.value
                if request.HasField(rand):
                    out += bytes([rand_tag]) + request.authentication_parameter_rand.value
                assert out == frame
                cases['draft_frames' if wrapped else 'base_frames'] += 1


# Deliberately test where an information-losing projection is ambiguous.
# The baseline is only the oracle. Do not feed its branches into the draft.
reg = {r.id: r for r in previous['nas_rules.proto'].options.Extensions[nas.MODULE].rules}
assert len(reg) == 833
# Compare at-most-one value states. PB assignment replaces a previous arm;
# this does not validate the enclosing NAS selector or reject duplicated input.
exclusion = reg['R-5GMM-PAYLOAD-CONTAINER-CONTENT-EXCLUSIVITY'].consistency
group = draft_classes['PayloadContainer'].DESCRIPTOR.oneofs_by_name['content']
assert {f.name for f in group.fields} == {x.field for x in exclusion.fields}
for mask in range(8):
    obj = draft_classes['PayloadContainer']()
    for i, field in enumerate(group.fields):
        if mask & (1 << i):
            if field.message_type:
                getattr(obj, field.name).SetInParent()
            else:
                setattr(obj, field.name, b'')
    restored = copy_pb(obj)
    image = sum(1 << i for i, f in enumerate(group.fields) if restored.HasField(f.name))
    assert (image == mask) == (mask.bit_count() <= 1)
    cases['choice_masks'] += 1

# Reconstruct a direct count domain without relying on property spelling.
for rule in reg.values():
    if not rule.HasField('count') or rule.count.cases:
        continue
    rel = rule.count
    assert rel.list_field.message == rel.count_field.message
    owner = after[rel.list_field.message.split('.')[-1]]
    fs = fields(owner)
    items = fs[rel.list_field.field]
    source = opt(items).count_source_field
    assert items.label == items.LABEL_REPEATED and source == rel.count_field.field
    spec = opt(fs[source])
    low = spec.value_min
    high = spec.value_max if spec.HasField('value_max') else (1 << spec.bit_width)-1
    assert (low, high) == (rel.min_count, rel.max_count), rule.id
    cases['local_count_domains'] += 1
assert cases['local_count_domains'] == 25

# Flat NAS framing only. Body bytes are opaque. Check prefix construction
# against dev and parse back with candidate options at each LV/TLV site.
def framing(owners, stats):
    for owner, m in owners.items():
        if not m.options.HasExtension(nas.MESSAGE):
            continue
        for f in m.field:
            orig = opt(fields(before[owner])[f.name])
            form = orig.format
            if form not in (nas.LV, nas.LV_E, nas.TLV, nas.TLV_E):
                continue
            p = opt(f)
            tag = bytes([orig.iei]) if form in (nas.TLV, nas.TLV_E) else b''
            size = 2 if form in (nas.LV_E, nas.TLV_E) else 1
            stats['length_sites'] += 1
            for n in (0, 1, 255) if size == 1 else (0, 1, 255, 256, 65535):
                data = b'\xa5'*n
                frame = tag + n.to_bytes(size, 'big') + data
                offset = int(p.format in (nas.TLV, nas.TLV_E))
                width = 1 + int(p.format in (nas.TLV_E, nas.LV_E))
                if offset:
                    assert frame[0] == p.iei
                length = int.from_bytes(frame[offset:offset+width], 'big')
                body = frame[offset+width:offset+width+length]
                assert length == n and body == data
                prefix = bytes([p.iei]) if offset else b''
                assert prefix + len(body).to_bytes(width, 'big') + body == frame
                stats['framing_probes'] += 1


framing(after, cases)
_, latest = read('candidate')
outer = Counter()
framing(latest, outer)
assert outer == {'length_sites': 335, 'framing_probes': 1257}
print('Candidate outer framing vs base', dict(outer), flush=True)
(root/'candidate/framing.json').write_text(json.dumps(outer, indent=2))

witness = reg['R-PACKET-FILTER-EXTENDED-VLAN-PCP-DEI'].condition
assert len(witness.bindings) == 2
for flags in range(4):
    for presence in range(4):
        obj = draft_classes['ExtendedVlanPcpDeiComponent']()
        obj.pcp_present.value = bool(flags & 2)
        obj.dei_present.value = bool(flags & 1)
        if presence & 2:
            obj.pcp.value = 0
        if presence & 1:
            obj.dei.value = False
        recovered = copy_pb(obj)
        assert recovered == obj
        valid = True
        for b in witness.bindings:
            op = b.expression.operand
            assert b.presence_relation == nas.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
            assert op.operator == nas.NAS_CONDITION_OPERATOR_EQUALS
            target, = op.integer_values
            active = getattr(recovered, op.field.field).value == target
            valid &= active == recovered.HasField(b.field.field)
        assert valid == (flags == presence)
        cases['predicate_required' if not valid else 'predicate_match'] += 1

# ePCO: only show the length-prefix cut. The dummy byte is opaque.
rule = reg['R-EPCO-CONTAINER-LENGTH-WIDTH'].length_width
declared = observed['AdditionalParameter', 'length'][1]
assert declared == 8
examples = []
for row in rule.cases:
    assert row.discriminator_field == 'container_identifier'
    n = {nas.NAS_LENGTH_INDICATOR_ONE_OCTET: 1, nas.NAS_LENGTH_INDICATOR_TWO_OCTETS: 2}[row.width]
    header = row.when_value.to_bytes(2, 'big')
    wire = header + (1).to_bytes(n, 'big') + b'\xaa'
    encoded = header + (1).to_bytes(declared//8, 'big') + b'\xaa'
    observed_length = int.from_bytes(wire[2:2+declared//8], 'big')
    assert (wire == encoded) == (observed_length == 1)
    cases['epco_equal' if wire == encoded else 'epco_width_delta'] += 1
    examples.append(dict(code=hex(row.when_value), direction=nas.NasMessageDirection.Name(row.direction),
                         expected=wire.hex(), fixed_width=encoded.hex(), read_length=observed_length))
assert cases['epco_width_delta'] == 11 and cases['predicate_required'] == 12
print('Registry-free finite tests, expected differences included', cases, flush=True)
print('::warning::NON-EQUIVALENT: fixed ePCO width is direction-blind. PB alone does not enforce VLAN relations.')
output = root/'comparison'
output.mkdir(exist_ok=True)
(output/'results.json').write_text(json.dumps(dict(
    equivalent=False, scope='structural draft; not usable as an RC1 runtime input',
    cases=cases, local_widths=replacements, epco=examples,
    sites={'.'.join(k): v for k, v in candidate.items()}), indent=2, sort_keys=True))
