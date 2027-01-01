"""Finite review witnesses for #68 at 6ed42db. Never used by Load.

Protocol examples and the historical oracle are test inputs, never a dispatch
table for the authored files. No per-path file is needed to compile a schema.
"""
from collections import Counter
import csv
import json
from pathlib import Path

from google.protobuf import message_factory
import protobuf_author as b
from protobuf_author import ies, kind, root, report, save

archive = Path('docs/archive/through-m')
stats = Counter()
touched = set()
keys = {}
unresolved = set()
vlan = set()


def read_rows(path):
    with path.open() as stream:
        return list(csv.DictReader(stream))


def inventory():
    for owner, m in b.products.items():
        for group in m.oneofs:
            direct = b.keymap(m, group)
            for f in group.fields:
                site = (owner, group.name, f.name)
                if f.name in direct:
                    keys[site] = direct[f.name]
                else:
                    unresolved.add(site)
                if kind(f) in ('VlanPcpDeiComponent', 'ExtendedVlanPcpDeiComponent'):
                    vlan.add(site)
    prior = read_rows(root/'baseline'/'review'/'choices.csv')
    original = {(r['owner'], r['group'], r['arm']): int(r['key']) if r['key'] else None for r in prior}
    assert original == {**dict.fromkeys(unresolved), **keys}
    assert (len(keys), len(unresolved), len(vlan)) == (164, 19, 4)
    incoming = {kind(f) for m in b.all_types.values() for f in m.fields}
    starts = sorted(b.roots | (set(b.all_types)-incoming))
    assert len(starts) == 64
    evidence = []
    def walk(k, path, stack):
        assert k not in stack
        for f in b.all_types[k].fields:
            stats['all_paths'] += 1
            here = path+'.'+f.name
            if f.containing_oneof:
                site = k, f.containing_oneof.name, f.name
                if site in unresolved or site in vlan:
                    category = 'residual' if site in unresolved else 'vlan'
                    evidence.append(dict(entry=path.split('.')[0], path=here, owner=k,
                                         group=site[1], arm=f.name, category=category))
                    stats[category+'_paths'] += 1
            if kind(f) in b.all_types:
                walk(kind(f), here, stack+(k,))
    for k in starts:
        walk(k, k, ())
    assert stats['all_paths'] == 10950
    assert (stats['residual_paths'],stats['vlan_paths']) == (152,136)
    assert {(r['owner'], r['group'], r['arm']) for r in evidence} == unresolved | vlan
    save('choice-reach', evidence)
    return evidence


def selected(x, group, arm):
    # The original discriminator and the selected Python arm are separate facts.
    y = type(x).FromString(x.SerializeToString())
    assert y == x and y.WhichOneof(group) == arm
    if arm is not None:
        touched.add((x.DESCRIPTOR.name, group, arm))
    return y


def direct(cls):
    g, = cls.DESCRIPTOR.oneofs
    return {v:k for k,v in b.keymap(cls.DESCRIPTOR, g).items()}


def frames(key, size, data):
    return bytes([key])+len(data).to_bytes(size, 'big')+data


def split(data, prefix, width, end):
    # Limit is exclusive. A following sibling cannot complete this region.
    assert end <= len(data)
    start = prefix+width
    if start > end:
        return None
    stop = start+int.from_bytes(data[prefix:start], 'big')
    if stop > end:
        return None
    return data[start:stop], stop


def fence(raw, prefix, width, sibling):
    packet = raw+sibling
    assert split(packet, prefix, width, len(packet)) == (raw[prefix+width:], len(raw))
    assert all(split(packet, prefix, width, cut) is None for cut in range(len(raw)))
    stats['bounded_cuts'] += len(raw)
    assert packet[split(packet, prefix, width, len(packet))[1]:] == sibling


def vlan_cases():
    # TS 24.501 9.11.4.13.7/8. Four code points. Independent wire oracle
    # below uses explicit masks. Candidate uses widths, conditionals and order.
    controls = direct(ies.PacketFilterComponent)
    for code in (0x85, 0x86, 0x8a, 0x8b):
        arm = controls[code]
        ext = code >= 0x8a
        domain = set()
        for octet in range(256):
            item = ies.PacketFilterComponent()
            x = getattr(item, arm)
            x.SetInParent()
            spare, *values = x.DESCRIPTOR.fields
            assert [kind(f) for f in values] == ['UInt3', 'Boolean']
            assert all(f.GetOptions().HasExtension(b.opt.C) == ext for f in values)
            high = 8-spare.message_type.enum_types_by_name['Spare'].values_by_name['BITS'].number
            cursor = high-(len(values) if ext else 0)
            shifts = []
            for i, f in enumerate(values):
                cursor -= b.basic(f)['bits']
                present = high-i-1 if ext else None
                shifts.append((f.name, cursor, present))
                if not ext or octet & (1 << present):
                    val = (octet >> cursor) & ((1 << b.basic(f)['bits'])-1)
                    getattr(x, f.name).value = bool(val) if kind(f) == 'Boolean' else val
            assert cursor == 0
            y = getattr(selected(item, 'component', arm), arm)
            pcp = (octet >> 1) & 7 if not ext or octet & 32 else None
            dei = bool(octet & 1) if not ext or octet & 16 else None
            state = tuple(getattr(y, field).value if y.HasField(field) else None for field in ('pcp','dei'))
            assert state == (pcp, dei)
            if ext and octet in (0,16,17,32):
                assert state == {0:(None,None),16:(None,False),17:(None,True),32:(0,None)}[octet]
            domain.add(state)
            canonical = 0
            for field, shift, flag in shifts:
                if y.HasField(field):
                    value = getattr(y, field)
                    assert value.HasField('value')
                    canonical |= value.value << shift
                    if flag is not None:
                        canonical |= 1 << flag
            expected = (octet & 48 if ext else 0) | ((pcp or 0) << 1) | int(dei or False)
            assert canonical == expected
            stats['vlan_headers'] += 1
            stats['vlan_canonical'] += int(octet == canonical)
            if ext and bool(octet & 32) != bool(octet & 16):
                stats['vlan_wrong_presence'] += 1
                stats['vlan_wrong_bytes'] += int(bool(octet & 1))
        assert len(domain) == (27 if ext else 16)
    assert (stats['vlan_headers'], stats['vlan_canonical']) == (1024, 86)
    assert (stats['vlan_wrong_presence'], stats['vlan_wrong_bytes']) == (256, 128)

def identity():
    # 9.11.3.4. Only test the discriminating envelope. No validation of a
    # home network, credentials, NAI syntax or the contents of a scheme output.
    assert set(direct(ies.FiveGsMobileIdentity)) == {0, 1, 2, 4, 6, 7}
    examples = {3: bytes.fromhex('1b 32 54 76 98 10 32 54'),
                5: bytes.fromhex('15 32 54 76 98 10 32 54 f6')}
    for t, raw in examples.items():
        x = ies.FiveGsMobileIdentity()
        x.type_of_identity = raw[0] & 7
        x.identity_digit_1.value = raw[0] >> 4
        x.odd_even_indication.value = bool(raw[0] & 8)
        x.imei_or_imeisv.identity_digits = raw[1:]
        y = selected(x, 'identity', 'imei_or_imeisv')
        assert y.type_of_identity == t and y.odd_even_indication.value == (t == 3)
        head = y.identity_digit_1.value << 4 | y.odd_even_indication.value << 3 | y.type_of_identity
        assert bytes([head])+y.imei_or_imeisv.identity_digits == raw
        assert (raw[-1] >> 4 == 15) == (t == 5)
    assert set(direct(ies.SuciIdentity)) == set(direct(ies.SuciImsiContent)) == {0}
    # Ancestor CHOICE first. The NAI arm never opens an IMSI header.
    for fmt in range(8):
        x = ies.FiveGsMobileIdentity()
        head = 1 | fmt << 4
        x.type_of_identity = head & 7
        x.supi_format = (head >> 4) & 7
        if fmt in (1, 2, 3):
            x.suci.suci_nai.suci_nai = b'user@example.org'
            y = selected(x, 'identity', 'suci')
            assert selected(y.suci, 'suci_content', 'suci_nai').suci_nai.suci_nai == b'user@example.org'
            stats['nai_headers'] += 1
            continue
        assert fmt == 0 or fmt >= 4
        for scheme in range(16):
            z = x.suci.suci_imsi
            z.Clear()
            z.protection_scheme_id = scheme
            if 3 <= scheme <= 11:
                assert z.WhichOneof('scheme_output') is None
                stats['reserved_schemes'] += 1
                continue
            arm = 'msin_digits' if scheme == 0 else 'encrypted_scheme_output'
            setattr(z, arm, b'\x21\x43')
            y = selected(x, 'identity', 'suci')
            imsi = selected(y.suci, 'suci_content', 'suci_imsi').suci_imsi
            box = selected(imsi, 'scheme_output', arm)
            assert getattr(box, arm) == b'\x21\x43' and box.protection_scheme_id == scheme
            assert y.HasField('supi_format') and y.supi_format == fmt
            stats['receive_only_imsi' if fmt else 'ordinary_imsi'] += 1
    return examples


def remote(examples):
    # 9.11.4.29. Keep uncertain transmit cases out of the round-trip set.
    ids = {1:'nai', 2:'nai', 9:'pruk_id_64bit', 3:'mobile_identity', 4:'mobile_identity',
           11:'mobile_identity', 12:'mobile_identity'}
    ipv4 = {1:'ipv4_address_information', 9:'ipv4_tcp_port_range_information',
            17:'ipv4_udp_port_range_information', 25:'ipv4_udp_tcp_port_range_information'}
    assert set(direct(ies.RemoteUeProtocolAndAddressInformation)) == {2,5}
    assert not direct(ies.RemoteUeId)
    snapshots = []
    for d in range(16):
        for h in range(32):
            proto, typ = h & 7, d & 7
            if typ not in (1,2,3,4) or proto in (3,6,7):
                state = 'reserved'
            elif d == 10:
                state = 'undefined'
            elif h >= 8 and proto != 1:
                state = 'non_ipv4_flags'
            elif d in (11,12):
                state = 'mobile_format_one'
            else:
                state = 'sample'
            stats['remote_'+state] += 1
            snapshots.append(dict(id_header=d, address_header=h, outcome=state,
                                  id_arm=ids.get(d,''), ipv4_arm=ipv4.get(h,'')))
            if state != 'sample':
                continue
            ident = (examples[3 if d == 3 else 5] if d in (3,4)
                     else b'12345678' if d == 9 else b'ab@example.org')
            suffix = b'\x64\xf0\x10' if d == 9 else b''
            addr = {0:b'', 1:b'\xc0\x00\x02\x01', 2:b'\x20\x01\x0d\xb8'+bytes(4),
                    4:b'', 5:b'\x02\x01\x02\x03\x04\x05'}[proto]
            ports = (bytes.fromhex('0100 0101') if h & 16 else b'') + (
                     bytes.fromhex('0200 0201') if h & 8 else b'')
            body = bytes([d,len(ident)])+ident+bytes([h])+addr+ports+suffix
            raw = bytes([len(body)])+body
            fence(raw, 0, 1, b'\xff')
            x = ies.RemoteUeContext()
            x.remote_ue_id_format, x.remote_ue_id_type = raw[1] >> 3, raw[1] & 7
            value, cursor = split(raw, 2, 1, len(raw))
            branch = ids[d]
            box = getattr(x.remote_ue_id, branch)
            if d == 9:
                box.pruk_id_64bit.value = value
                x.hplmn_id.value = raw[-3:]
            else:
                setattr(box, branch, value)
            info = x.protocol_and_address_information
            info.protocol_used = raw[cursor] & 7
            info.udp_port_range_for_ipv4_indicator.value = bool(raw[cursor] & 16)
            info.tcp_port_range_for_ipv4_indicator.value = bool(raw[cursor] & 8)
            cursor += 1
            arm = ipv4.get(h, direct(type(info)).get(proto))
            if arm:
                sub = getattr(info, arm)
                for field in sub.DESCRIPTOR.fields:
                    if kind(field) == 'RemoteUePortRange':
                        pair = getattr(sub,field.name)
                        pair.lowest_port.value = int.from_bytes(raw[cursor:cursor+2],'big')
                        pair.highest_port.value = int.from_bytes(raw[cursor+2:cursor+4],'big')
                        assert pair.lowest_port.value == (256 if field.name == 'udp_port_range' else 512)
                        cursor += 4
                    else:
                        width = b.basic(field)['bits']//8
                        getattr(sub,field.name).value = raw[cursor:cursor+width]
                        cursor += width
            assert cursor == len(raw)-len(suffix)
            y = type(x).FromString(x.SerializeToString())
            ident_box = selected(y.remote_ue_id, 'remote_ue_id', branch)
            part = getattr(getattr(ident_box, branch), branch)
            value = part.value if branch == 'pruk_id_64bit' else part
            info = selected(y.protocol_and_address_information, 'address_information', arm)
            header = (info.udp_port_range_for_ipv4_indicator.value << 4 |
                      info.tcp_port_range_for_ipv4_indicator.value << 3 | info.protocol_used)
            result = bytes([y.remote_ue_id_format << 3 | y.remote_ue_id_type,len(value)])+value+bytes([header])
            if arm:
                for f,v in getattr(info,arm).ListFields():
                    result += (v.lowest_port.value.to_bytes(2,'big')+v.highest_port.value.to_bytes(2,'big')
                               if kind(f)=='RemoteUePortRange' else v.value)
            result += y.hplmn_id.value if y.HasField('hplmn_id') else b''
            assert bytes([len(result)])+result == raw
    save('remote-domains', snapshots)
    assert [stats['remote_'+k] for k in ('reserved','undefined','non_ipv4_flags',
                                         'mobile_format_one','sample')] == [352,20,84,16,40]
    return snapshots

def payload():
    # Type at the containing message, not at a preceding arbitrary offset.
    enum = ies.PayloadContainerType.DESCRIPTOR.fields[0].enum_type
    opaque = {v.number for v in enum.values if v.number} - set(direct(ies.PayloadContainer))
    assert opaque == set(range(1,10)) | {11,12}
    parents = [m for m in b.products.values() if any(kind(f)=='PayloadContainer' for f in m.fields)]
    assert {m.name for m in parents} == {'RegistrationRequest','UlNasTransport',
                                        'DlNasTransport','ControlPlaneServiceRequest'}
    for m in parents:
        for code in range(16):
            obj = message_factory.GetMessageClass(m)()
            obj.payload_container_type.payload_container_type_value = code
            if code in (0,13,14):
                assert code not in opaque
                continue
            if code not in opaque:
                assert direct(ies.PayloadContainer)[code] in ('event_notification','multiple_payloads')
                continue
            # Opaque boundary only. Procedure and delegated contents are not validated.
            if m.name == 'RegistrationRequest' and code != 5:
                continue
            if m.name == 'ControlPlaneServiceRequest' and code not in (2,7,8):
                continue
            raw = b'\x01\x02'
            obj.payload_container.payload_content = raw
            y = type(obj).FromString(obj.SerializeToString())
            assert y.payload_container_type.payload_container_type_value == code
            assert selected(y.payload_container, 'content', 'payload_content').payload_content == raw
            stats['opaque_shapes'] += 1
    assert stats['opaque_shapes'] == 26
    # A missing type is a third state. Neither reserved zero nor raw bytes
    # determine the discriminant, even if PB round-trips the fragment.
    sample = b'\x01\x00\x00'
    x = b.messages.RegistrationRequest()
    x.payload_container.payload_content = sample
    assert not x.HasField('payload_container_type')
    x.payload_container_type.payload_container_type_value = 0
    assert x.payload_container_type.HasField('payload_container_type_value')
    assert x.payload_container_type.payload_container_type_value not in opaque
    for code in (10,15):
        x.payload_container_type.payload_container_type_value = code
        assert direct(ies.PayloadContainer)[code] != selected(
            x.payload_container, 'content', 'payload_content').WhichOneof('content')


def epco():
    # TS 24.008 10.5.6.3.1, additional-parameter phase only. The common
    # child reuses the already read key. No key is consumed twice.
    shared = direct(ies.CommonAdditionalParameter)
    assert set(shared) == {65,81,86}
    for cls in (ies.UplinkAdditionalParameter, ies.DownlinkAdditionalParameter):
        down = cls == ies.DownlinkAdditionalParameter
        local = direct(cls)
        assert not (set(local) & set(shared))
        assert set(local) == ({13,35,36,48,49,50} if down else {13,35,36})
        for key in range(65536):
            stats['epco_direction_keys'] += 1
            if key in (0xc021,0xc023,0xc223,0x8021):
                assert key not in local and key not in shared
                continue
            branch = local.get(key, 'common')
            if branch == 'common' and key not in shared:
                # Only the frame is asserted here, never that an unlisted key
                # is a valid container. A pre-established phase is essential.
                width = 1
            else:
                owner, arm = (cls,branch) if branch != 'common' else (ies.CommonAdditionalParameter,shared[key])
                wrapper = owner.DESCRIPTOR.fields_by_name[arm].message_type
                assert b.frame(wrapper) in ('WideTLV','WideTLV-E')
                width = 2 if b.frame(wrapper) == 'WideTLV-E' else 1
            expected = 2 if key in (65,81,86) or (down and key in (35,36,48,49,50)) else 1
            assert width == expected
            if key not in local and key not in shared and key != 0xff00:
                continue
            raw = key.to_bytes(2,'big') + bytes(expected)
            fence(raw,2,width,b'\x00\x0d\x00')
            x = cls()
            if branch == 'common':
                child = x.common
                if key in shared:
                    getattr(child, shared[key]).SetInParent()
                    selected(child,'value',shared[key])
                else:
                    child.unknown.container_identifier.value = key
                    child.unknown.contents.value = b''
                    selected(child,'value','unknown')
            else:
                getattr(x,branch).SetInParent()
            y = selected(x,'value',branch)
            if branch == 'common':
                name = y.common.WhichOneof('value')
                k = y.common.unknown.container_identifier.value if name == 'unknown' else next(
                    v for v, a in shared.items() if a == name)
            else:
                k = next(v for v,a in local.items() if a == y.WhichOneof('value'))
            assert k.to_bytes(2,'big')+bytes(width) == raw
            stats['epco_envelopes'] += 1


def open_cases():
    # Observe physical count and a following known field before dropping the
    # unsupported parameter. The PB unknown arm is a representability probe.
    for cls, hi, arm, field in [(ies.QosFlowParameter,7,'unknown','value'),
                                (ies.N3qaiParameter,15,'unknown_parameter','parameter_contents')]:
        known = direct(cls)
        assert set(known) == set(range(1,hi+1))
        which = cls.DESCRIPTOR.oneofs[0].name
        width = b.basic(cls.DESCRIPTOR.fields[1])['bits']//8
        assert width == 1
        for k in set(range(256))-set(known):
            x = cls()
            x.identifier = k
            setattr(getattr(x,arm),field,b'\x01\x01\x09')
            y = selected(x,which,arm)
            assert y.HasField('identifier') and y.identifier == k
            raw = frames(k,1,b'\x01\x01\x09')
            following = b'\x01\x01\x09'
            fence(raw,1,width,following)
            assert frames(y.identifier,width,getattr(getattr(y,arm),field)) == raw
            data, count, kept = raw+following, 0, []
            while data:
                value, stop = split(data,1,width,len(data))
                if data[0] in known:
                    kept.append(data[:stop])
                count += 1
                data = data[stop:]
            assert count == 2 and kept == [following]
            stats[cls.__name__+'_discard'] += 1
    # 24.501 7.6.4, 9.11.3.98. All have the TLV-E shape, including bit 8 set.
    cls = ies.Type6IeContainerEntry
    assert set(direct(cls)) == {1,2,3,4}
    for k in set(range(256))-set(direct(cls)):
        raw = frames(k,2,b'\x40\x00')
        x = cls()
        x.iei, x.unknown.contents = k, raw[3:]
        y = selected(x,'value','unknown')
        width = b.basic(cls.DESCRIPTOR.fields[1])['bits']//8
        assert frames(y.iei,width,y.unknown.contents) == raw
        fence(raw,1,width,b'\x03\x00\x00')
        required = (k & 0xfe) == 0x7e
        assert required == (k in (126,127))
        stats['type6_required' if required else 'type6_ignore'] += 1
    # No component length. Two possible boundaries produce indistinguishable
    # input. The bytes 40 00 50 may be part of the unknown value.
    cls = ies.PacketFilterComponent
    known = direct(cls)
    assert len(known) == 25 and known[64] == 'single_local_port'
    for k in set(range(256))-set(known):
        x = cls()
        x.unknown.type_identifier.value = k
        x.unknown.value = b'\x40\x00\x50'
        a = selected(x,'component','unknown')
        assert bytes([a.unknown.type_identifier.value])+a.unknown.value == bytes([k,64,0,80])
        assert not any(kind(f).startswith(('Length','Size')) for f in a.unknown.DESCRIPTOR.fields)
        stats['filter_unbounded'] += 1
    # AA identifies the A- nibble BEFORE classifying whole-octet tags.
    cls = ies.ServiceLevelAaParameter
    known = direct(cls)
    inline = {k for k,v in known.items() if b.frame(cls.DESCRIPTOR.fields_by_name[v].message_type)=='TV4'}
    assert inline == {10}
    for key in range(256):
        if key >> 4 in inline:
            stats['aa_pending' if key & 1 else 'aa_reserved'] += 1
            continue
        if key in set(known)-inline:
            stats['aa_known_full'] += 1
            continue
        width = 0 if key & 128 else 2 if key >= 112 else 1
        stats['aa_unlisted_'+str(width)] += 1
        if width:
            raw = frames(key,width,b'\xa1')
            fence(raw,1,width,b'\xa1')
        else:
            assert bytes([key,0xa1])[1:] == b'\xa1'
        if width == 1:
            x = cls()
            x.unknown.parameter_type = key
            x.unknown.contents.value = raw[2:]
            y = selected(x,'value','unknown')
            assert frames(y.unknown.parameter_type,1,y.unknown.contents.value) == raw
    assert stats['aa_known_full'] == 6
    assert [stats['aa_unlisted_'+str(i)] for i in range(3)] == [112,107,15]
    assert stats['aa_reserved'] == stats['aa_pending'] == 8



def cross_check(remote_rows):
    # Compare the finite historical truth sets AFTER generating the examples.
    # Only the ten specified archive rows are read. No parser for a rule language.
    prior = {(r['choice'].split('.')[0],r['member']):r for r in read_rows(archive/'choices-v8.csv')}
    comparisons = []
    for k,g,arm in sorted(unresolved):
        actual = set()
        if k == 'FiveGsMobileIdentity':
            actual = {3,5}
        elif k == 'SuciIdentity':
            actual = {1,2,3}
        elif k == 'SuciImsiContent':
            actual = {1,2,12,13,14,15}
        elif k == 'RemoteUeId':
            actual = {r['id_header'] for r in remote_rows if r['id_arm']==arm}
        elif k == 'RemoteUeProtocolAndAddressInformation':
            actual = {r['address_header'] for r in remote_rows if r['ipv4_arm']==arm}
        else:
            continue
        row = prior[k,arm]
        terms = dict(t.split('=') for t in row['predicate'].split('&'))
        field, = [name for name in terms if name == row['selector'].split('.')[-1]]
        base = {int(v) for v in terms.pop(field).split('|')}
        if k == 'RemoteUeId':
            formats = terms.pop('remote_ue_id_format','0|1')
            expected = {t+8*int(f) for t in base for f in formats.split('|')}
        elif k == 'RemoteUeProtocolAndAddressInformation':
            udp = int(terms.pop('udp_port_range_for_ipv4_indicator'))
            tcp = int(terms.pop('tcp_port_range_for_ipv4_indicator'))
            expected = {t+16*udp+8*tcp for t in base}
        else:
            expected = base
        assert not terms and actual == expected and len(actual) == int(row['hits'])
        comparisons.append(dict(owner=k,arm=arm,source=row['selector'],
                                predicate=row['predicate'],headers=sorted(actual)))
    assert len(comparisons) == 10
    save('choice-domains',comparisons)
    # Raw code cannot be recovered from an arm shared by several keys.
    # Conversely PB can carry an inconsistent code and a valid oneof.
    for cls,field,group,arm,codes in [
            (ies.FiveGsMobileIdentity,'type_of_identity','identity','imei_or_imeisv',(3,5,1)),
            (ies.SuciImsiContent,'protection_scheme_id','scheme_output','encrypted_scheme_output',(1,2,0))]:
        same = []
        for code in codes:
            x = cls()
            setattr(x,field,code)
            if cls == ies.SuciImsiContent:
                setattr(x,arm,b'\x01')
            else:
                getattr(x,arm).identity_digits = b'\x21'
            y = selected(x,group,arm)
            assert y.HasField(field) and getattr(y,field) == code
            y.ClearField(field)
            same.append(y.SerializeToString())
        assert len(set(same)) == 1
        assert codes[-1] in direct(cls) and direct(cls)[codes[-1]] != arm
        stats['noninvertible_arms'] += 1


def main():
    paths = inventory()
    vlan_cases()
    headers = remote(identity())
    payload()
    epco()
    open_cases()
    cross_check(headers)
    assert (unresolved | vlan) <= touched, (unresolved | vlan)-touched
    # Historical linkage happens after the probes, never as a lookup for encoding.
    previous = read_rows(archive/'choice-open-v8.csv')
    for label, key in [('qfd','QosFlowParameter_discard'),('n3qai','N3qaiParameter_discard'),
                       ('pf-next','filter_unbounded'),('t6-ignored','type6_ignore'),('t6-required','type6_required')]:
        assert sum(int(r['count']) for r in previous if r['family']==label) == stats[key]
    rows = []
    for owner, group, arm in sorted(unresolved | vlan):
        witnesses = [p for p in paths if (p['owner'],p['group'],p['arm']) == (owner,group,arm)]
        rows.append(dict(owner=owner,group=group,arm=arm,paths=len(witnesses),
                         roots=len({p['entry'] for p in witnesses}),key=keys.get((owner,group,arm)),
                         python_state='observed'))
    save('choice-sites',rows)
    for row in rows:
        print('Witness',row['owner'],row['arm'],row['paths'],row['roots'])
    print('Residual',json.dumps(stats,sort_keys=True),flush=True)
    (report/'choice-summary.json').write_text(json.dumps(stats,sort_keys=True,indent=2))


if __name__ == '__main__':
    main()
