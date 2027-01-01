"""Finite NAS differential for #34, NOT a loadable V1 codec.

Use the old audit's scope (names of bit sites, relative-only sites and Type 1
classification). Never use old widths/coordinates to fill in new ones. Exercise
two different bit kernels, including non-zero neighbours and non-octet fields.
"""
from collections import Counter, defaultdict
from copy import deepcopy
import json
from pathlib import Path
import sys

root = Path(sys.argv[1])
sys.path.insert(0, str(root/'draft/gen'))
from google.protobuf.descriptor_pb2 import FileDescriptorSet
from google.protobuf import descriptor_pool, message_factory
from core import options_pb2 as core
import nas_rc1_pb2 as nas

TYPE1 = set("""NasKeySetIdentifier FiveGsRegistrationType PayloadContainerType
DeRegistrationType ServiceType FiveGsIdentityType AccessType ControlPlaneServiceType
PduSessionType SscMode""".split())
BITS = ('bit_octet', 'bit_msb', 'bit_width')
ROLES = (nas.M, nas.C, nas.O, nas.COMPONENT)


def read(mode):
    fds = FileDescriptorSet.FromString((root/mode/'gen/all.pb').read_bytes())
    files = {f.name: f for f in fds.file}
    messages = {m.name: m for f in fds.file if f.options.HasExtension(nas.MODULE)
                for m in f.message_type}
    reg = files['nas_rules.proto'].options.Extensions[nas.MODULE]
    return files, messages, {r.id: r for r in reg.rules}


def short(f):
    return f.type_name.split('.')[-1]


def opt(f):
    found = [f.options.Extensions[k] for k in ROLES if f.options.HasExtension(k)]
    assert len(found) <= 1
    return found[0] if found else nas.Component()


def fields(m):
    return {f.name: f for f in m.field}


def stripped(f):
    d = deepcopy(f)
    d.ClearField('number')
    for k in ROLES:
        if not d.options.HasExtension(k):
            continue
        p = d.options.Extensions[k]
        for name in BITS:
            p.ClearField(name)
        if k == nas.COMPONENT and not p.ListFields():
            d.options.ClearExtension(k)
    if not d.options.ListFields():
        d.ClearField('options')
    return d


def position(p):
    return (p.bit_octet-1)*8 + 8 - (p.bit_msb or 8) if p.bit_octet else None


old, before, rules = read('base')
new, after, current = read('draft')
assert before.keys() == after.keys() and len(before) == 461
assert rules.keys() == current.keys() and len(rules) == 833
for name, fd in old.items():
    if fd.options.HasExtension(nas.MODULE):
        assert fd.enum_type == new[name].enum_type

widths = {}
for m in new['common/types.proto'].message_type:
    v, = m.field
    assert v.name == 'value' and v.type == (v.TYPE_BOOL if m.name == 'Boolean' else v.TYPE_UINT32)
    widths[m.name] = v.options.Extensions[core.BITS]
assert widths == dict(Boolean=1, UInt3=3, UInt4=4, UInt8=8)

steps_changed = []
lengths = {}
delegates = {}
kinds = Counter()
for key, r in current.items():
    kinds[nas.NasRuleKind.Name(r.kind)] += 1
    src = rules[key]
    owner = r.element_layout.element_message.split('.')[-1]
    if src != r:
        assert owner in after
        a, b = deepcopy(src), deepcopy(r)
        sa, sb = a.element_layout.steps, b.element_layout.steps
        assert Counter(t.SerializeToString() for t in sa) == Counter(t.SerializeToString() for t in sb)
        order = list(fields(after[owner]))
        for i, (x, y) in enumerate(zip(sa, sb)):
            if x == y:
                continue
            assert x.kind == y.kind == nas.NAS_LAYOUT_STEP_KIND_FIELD
            assert y.field in order
        moved = [y.field for x, y in zip(sa, sb) if x != y]
        assert moved == sorted(moved, key=order.index), (owner, moved)
        del sa[:], sb[:]
        assert a == b
        steps_changed.append(key)
    for step in r.element_layout.steps:
        if step.kind == nas.NAS_LAYOUT_STEP_KIND_LENGTH_FIELD and step.length_width:
            lengths[owner, step.field] = {nas.NAS_LENGTH_INDICATOR_ONE_OCTET: 8,
                                         nas.NAS_LENGTH_INDICATOR_TWO_OCTETS: 16}[step.length_width]
    if r.delegated.boundary_known and r.delegated.fixed_octets:
        delegates[key] = r.delegated.fixed_octets*8
assert len(steps_changed) == 22
print('rules', kinds, 'permutations', len(steps_changed), flush=True)

reference = {}
uses = defaultdict(list)
totals = Counter()
for name, m in after.items():
    a, b = fields(before[name]), fields(m)
    assert a.keys() == b.keys()
    totals['reordered'] += list(a) != list(b)
    baseline, meta = deepcopy(before[name]), deepcopy(m)
    baseline.ClearField('field')
    meta.ClearField('field')
    assert baseline == meta, name
    for member, f in b.items():
        x = a[member]
        p = opt(x)
        k = name, member
        uses[short(f)].append(opt(f))
        if p.bit_width:
            reference[k] = position(p), p.bit_width
        totals['renumbered'] += f.number != x.number
        for role, q in [('old', p), ('draft', opt(f))]:
            totals[role] += sum(q.HasField(t) for t in BITS)
        left, right = stripped(x), stripped(f)
        if short(f) in widths:
            assert f.type_name == '.ca.protocol.' + short(f)
            assert x.type == (x.TYPE_BOOL if short(f) == 'Boolean' else x.TYPE_UINT32)
            right.type = x.type
            right.ClearField('type_name')
        assert left == right, (k, left, right)
print('structure', totals, flush=True)
assert totals == Counter(old=2736, draft=447, reordered=54, renumbered=601)


def fixed(m):
    return {position(r): r.bit_width for r in m.options.Extensions[nas.STRUCTURE].fixed_bit_regions}


def half(f):
    p = opt(f)
    return p.format == nas.V and (short(f) in TYPE1 or short(f) == 'SecurityHeaderType' or p.wire_role == nas.SPARE)


def width(name, f):
    p = opt(f)
    if p.bit_width:
        return p.bit_width
    if half(f):
        return 4
    t = short(f)
    if t in widths:
        return widths[t]
    if (name, f.name) in lengths:
        return lengths[name, f.name]
    if p.delegation_rule_id in delegates:
        return delegates[p.delegation_rule_id]
    assert t in ('ProtocolDescriptionFlags', 'RtpHeaderExtensionInformation', 'RemoteUePortRange'), (name, f)
    return sum(width(t, x) for x in after[t].field) + sum(fixed(after[t]).values())


candidate = {}
for name, m in after.items():
    low = name in TYPE1 or (uses[name] and all(p.format == nas.TV and p.value_bits == 4 for p in uses[name]))
    cursor = 4 if low else 0
    skip = fixed(m)
    head = 0
    for f in m.field:
        k = name, f.name
        p = opt(f)
        if k not in reference:
            assert not p.bit_width and not p.bit_octet and short(f) not in widths
            if m.options.HasExtension(nas.MESSAGE) and p.format == nas.V:
                head += 8
            continue
        w = width(name, f)
        if half(f):
            start = head + (4 if head % 8 == 0 else -4)
            head += 4
        elif p.bit_octet:
            start = position(p)
        elif reference[k][0] is None:  # relative field; never synthesize an absolute offset
            start = None
        else:
            while cursor in skip:
                cursor += skip[cursor]
            start = cursor
        candidate[k] = start, w
        cursor = None if start is None else start+w
        assert candidate[k] == reference[k], (k, candidate[k], reference[k])
assert len(candidate) == 930 and sum(a is None for a, w in candidate.values()) == 13
print('bit sites 930, positioned 917, relative 13, mismatches 0', flush=True)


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

# Focused registry witness. Independently vary both flags and both
# presences. Explicit zero/false must count as present.
key = 'R-PACKET-FILTER-EXTENDED-VLAN-PCP-DEI'
for flags in range(4):
    for present in range(4):
        for wrapped, catalog, registry in [(False, base_classes, rules), (True, draft_classes, current)]:
            obj = catalog['ExtendedVlanPcpDeiComponent']()
            set_value(obj, 'pcp_present', bool(flags & 2), wrapped)
            set_value(obj, 'dei_present', bool(flags & 1), wrapped)
            if present & 2:
                set_value(obj, 'pcp', 0, wrapped)
            if present & 1:
                set_value(obj, 'dei', False, wrapped)
            obj = copy_pb(obj)
            row = registry[key].condition
            assert len(row.bindings) == 2
            accepts = True
            for b in row.bindings:
                op = b.expression.operand
                assert b.presence_relation == nas.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL
                assert op.operator == nas.NAS_CONDITION_OPERATOR_EQUALS
                target, = op.integer_values
                active = read_value(obj, op.field.field, wrapped) == target
                accepts &= obj.HasField(b.field.field) == active
            assert accepts == (flags == present)
        cases['condition_pass' if accepts else 'condition_reject'] += 1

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

print('finite NAS bit differential', cases, flush=True)
(root/'layout.json').write_text(json.dumps({
    'scope': 'Named bit sites, not complete message replay',
    'structure': totals, 'rule_kinds': kinds, 'reordered_rules': steps_changed, 'cases': cases,
    'sites': {'.'.join(k): v for k, v in candidate.items()}
}, indent=2, sort_keys=True))
