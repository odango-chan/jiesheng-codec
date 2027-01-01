"""#68 incremental proof witnesses. Isolated fixtures, never a Load input.

Use the previous path export only to locate the delta. In particular no action
table, raw preservation channel or alternate NAS schema is installed.
"""
from collections import Counter
import json

import protobuf_author as b
from protobuf_author import ies, kind, report, save
from choice_witnesses import direct, frames, read_rows, split

counts = Counter()


def pb(x):
    y = type(x).FromString(x.SerializeToString())
    assert x == y
    return y


def sources():
    # Re-walk the actual field references. A repeated scope is an instance
    # boundary. A parent selector cannot be cached under just its type name.
    seen = []
    for row in read_rows(report/'choice-reach.csv'):
        if row['category'] != 'residual':
            continue
        root, *steps = row['path'].split('.')
        m = b.all_types[root]
        scopes = {}
        trail = []
        for name in steps:
            f = m.fields_by_name[name]
            assert m.name not in scopes
            scopes[m.name] = '.'.join([root]+trail)
            trail.append(name+('[]' if f.is_repeated else ''))
            if f.message_type:
                m = f.message_type
        k = row['owner']
        assert f.containing_type.name == k and f.containing_oneof.name == row['group']
        def source(t, *names):
            fields = b.all_types[t].fields_by_name
            return ' + '.join(scopes[t]+'.'+fields[n].name for n in names)
        if 'UplinkAdditionalParameter' in scopes or 'DownlinkAdditionalParameter' in scopes:
            direction = b.all_types[root].GetOptions().Extensions[b.opt.MESSAGE].direction
            assert direction == ('UE to network' if 'UplinkAdditionalParameter' in scopes else 'network to UE')
        if k == 'FiveGsMobileIdentity':
            key = source(k, 'type_of_identity')
        elif k == 'SuciIdentity':
            key = source('FiveGsMobileIdentity','type_of_identity','supi_format')
        elif k == 'SuciImsiContent':
            key = source('FiveGsMobileIdentity','type_of_identity','supi_format')+' + '+source(k,'protection_scheme_id')
        elif k == 'PayloadContainer':
            key = source(root,'payload_container_type')+'.payload_container_type_value'
            assert kind(b.all_types[root].fields_by_name['payload_container_type']) == 'PayloadContainerType'
        elif k in ('RemoteUeId', 'RemoteUeProtocolAndAddressInformation'):
            key = (source('RemoteUeContext','remote_ue_id_type','remote_ue_id_format') if k=='RemoteUeId'
                   else source(k,'protocol_used','udp_port_range_for_ipv4_indicator','tcp_port_range_for_ipv4_indicator'))
            assert 'remote_ue_contexts[]' in key
        elif k.endswith('AdditionalParameter'):
            layer, = [t for t in scopes if t in ('UplinkAdditionalParameter','DownlinkAdditionalParameter')]
            key = scopes[layer]+' / '+layer+' / same ID16'
        elif k in ('Type6IeContainerEntry','QosFlowParameter','N3qaiParameter'):
            key = source(k,'iei' if k=='Type6IeContainerEntry' else 'identifier')
        elif k == 'ServiceLevelAaParameter':
            key = scopes[k]+' / header'
            if 'WideTLVEServiceLevelAaContainer' in scopes:
                group = 'epco'
            else:
                group = 'mandatory' if b.all_types[root].fields_by_name[steps[0]].GetOptions().HasExtension(b.opt.M) else 'optional'
            counts['aa_path_'+group] += 1
        elif k == 'PacketFilterComponent':
            key = scopes[k]+' / component octet'
            if 'Non3gppDelayBudgetEntry' in scopes:
                group = 'delay_budget'
                assert 'QosRule' not in scopes
            else:
                assert 'QosRule' in scopes
                group = 'epco' if 'WideTLVERequestedQosRules' in scopes else root
            counts['filter_path_'+group] += 1
        else:
            raise AssertionError(k)
        seen.append(dict(path=row['path'],source=key,scope=scopes[k],
                         enclosing=group if k in ('ServiceLevelAaParameter','PacketFilterComponent') else '',
                         direction=b.all_types[root].GetOptions().Extensions[b.opt.MESSAGE].direction if root in b.roots else 'seed'))
    assert len(seen) == len({r['path'] for r in seen}) == 152
    assert [counts['aa_path_'+key] for key in ('epco','mandatory','optional')] == [15,2,9]
    assert [counts['filter_path_'+key] for key in ('epco','PduSessionEstablishmentAccept',
             'PduSessionModificationCommand','PduSessionModificationRequest','delay_budget')] == [24,3,3,3,1]
    save('evidence-scopes',seen)
    print('Scopes',dict(counts),flush=True)



def binding_controls():
    # Parent format selection and child payload may separately be valid PB.
    # No attempt is made to validate the delegated NAI or subscriber data.
    def suci_matches(x):
        if not x.HasField('type_of_identity') or x.type_of_identity != 1 or x.WhichOneof('identity') != 'suci':
            return False
        if not x.HasField('supi_format'):
            return False
        child = x.suci
        if x.supi_format in (1,2,3):
            return child.WhichOneof('suci_content') == 'suci_nai'
        if child.WhichOneof('suci_content') != 'suci_imsi':
            return False
        imsi = child.suci_imsi
        if not imsi.HasField('protection_scheme_id'):
            return False
        scheme = imsi.protection_scheme_id
        if scheme not in (0,1,2,12,13,14,15):
            return False
        return imsi.WhichOneof('scheme_output') == ('msin_digits' if scheme == 0 else 'encrypted_scheme_output')

    left = ies.FiveGsMobileIdentity(type_of_identity=1,supi_format=0)
    left.suci.suci_imsi.protection_scheme_id = 0
    left.suci.suci_imsi.msin_digits = b'\x21'
    right = ies.FiveGsMobileIdentity(type_of_identity=1,supi_format=2)
    right.suci.suci_nai.suci_nai = b'n@example.org'
    assert suci_matches(pb(left)) and suci_matches(pb(right))
    for field in ('type_of_identity','supi_format','scheme','foreign_arm','missing_scheme','no_selection'):
        bad = pb(left)
        if field in ('type_of_identity','supi_format'):
            bad.ClearField(field)
        elif field == 'scheme':
            bad.suci.suci_imsi.protection_scheme_id = 1
        elif field == 'foreign_arm':
            bad.suci.CopyFrom(right.suci)
        elif field == 'missing_scheme':
            bad.suci.suci_imsi.ClearField('protection_scheme_id')
        else:
            bad.suci.ClearField('suci_content')
        assert not suci_matches(pb(bad))
        counts['suci_conflicts'] += 1

    # A known local or shared code must not be tunnelled through an unknown arm.
    common = direct(ies.CommonAdditionalParameter)
    for cls in (ies.UplinkAdditionalParameter,ies.DownlinkAdditionalParameter):
        known = direct(cls) | common
        for key in known:
            v = cls()
            v.common.unknown.container_identifier.value = key
            v.common.unknown.contents.value = b''
            y = pb(v)
            assert y.WhichOneof('value')=='common' and y.common.WhichOneof('value')=='unknown'
            assert y.common.unknown.container_identifier.value in known
            counts['epco_shadowed'] += 1
    assert counts['epco_shadowed']==15


def aa_view(raw):
    """Bounded fixture alphabet. No decoding of unrelated known parameters."""
    x = ies.ServiceLevelAaContainer()
    spans, seen = [], set()
    pos = 0
    while pos < len(raw):
        h = raw[pos]
        token = (4,h >> 4) if h >= 128 else (8,h)
        if h >= 128:
            end = pos+1
        else:
            width = 2 if h & 0x70 == 0x70 else 1
            region = split(raw[pos:],1,width,len(raw)-pos)
            if region is None:
                return None  # no partial result
            end = pos + region[1]
        spans.append((pos,end))
        if 0xa0 <= h <= 0xaf and token not in seen:
            if h & 1:
                p = x.parameters.add().service_level_aa_pending_indication.value
                p.service_level_aa_procedure_to_be_performed.value = True
        elif h == 80 and token not in seen:
            if end-pos == 3:
                p = x.parameters.add().service_level_aa_service_status_indication.value
                p.uas_services_enabled.value = bool(raw[pos+2] & 1)
        else:
            assert h not in (16,32,48,64,112) or token in seen
        seen.add(token)
        pos = end
    canonical = bytearray()
    for item in pb(x).parameters:
        if item.WhichOneof('value') == 'service_level_aa_pending_indication':
            val = item.service_level_aa_pending_indication.value.service_level_aa_procedure_to_be_performed
            assert val.HasField('value') and val.value
            canonical.append(161)
        else:
            val = item.service_level_aa_service_status_indication.value.uas_services_enabled
            assert val.HasField('value')
            canonical.extend((80,1,int(val.value)))
    # No length-zero value is authorized when the entire view disappears.
    return (bytes(canonical) or None), spans


def aa():
    # TS 24.007 11.2.4 and TS 24.501 9.11.2.10. The span oracle uses
    # the original packet only. It is deliberately unavailable to pb(x).
    tagset = set(direct(ies.ServiceLevelAaParameter))
    assert tagset == {10,16,32,48,64,80,112}
    prior, after = b'\xa1', b'\x50\x01\x00'
    rows = []
    for h in range(256):
        if 160 <= h <= 175 or h in tagset-{10}:
            continue
        width = 0 if h >= 128 else 2 if h >= 112 else 1
        data = b'\xa1\x50\x01\x01' if width else b''
        raw = frames(h,width,data)
        fixture = prior+raw+after
        # Also cover a real outer 72 TLV-E and ePCO 0041 with the same value.
        for prefix in (b'\x72',b'\x00\x41'):
            wire = prefix+len(fixture).to_bytes(2,'big')+fixture
            assert split(wire+b'\x01\x00',len(prefix),2,len(wire)+2) == (fixture,len(wire))
        view, spans = aa_view(fixture)
        assert view == prior+after
        assert spans == [(0,1),(1,len(raw)+1),(len(raw)+1,len(fixture))]
        assert b''.join(fixture[a:z] for a,z in spans) == fixture
        assert aa_view(raw)[0] is None
        assert aa_view(view)[0] == view
        for cut in range(1,len(raw)):
            assert aa_view(prior+raw[:cut]) is None
            counts['aa_truncated'] += 1
        # Code + bytes can physically survive PB even when the declared
        # LVBytes framing cannot reproduce the original NAS item.
        u = ies.UnknownServiceLevelAaParameter()
        u.parameter_type, u.contents.value = h,data
        y = pb(u)
        assert y.HasField('parameter_type') and y.contents.HasField('value')
        assert b.frame(y.contents.DESCRIPTOR) == 'LV'
        as_declared = frames(y.parameter_type,1,y.contents.value)
        assert (as_declared == raw) == (width == 1)
        counts['aa_shape_'+str(width)] += 1
        rows.append(dict(key=f'{h:02X}', width=width, raw=raw.hex(), lv=as_declared.hex(),
                         matches=int(raw == as_declared), retained=view.hex()))
    assert len(rows)==234 and sum(r['matches'] for r in rows)==107
    assert [counts['aa_shape_'+str(i)] for i in range(3)]==[112,107,15]
    assert counts['aa_truncated']==625
    assert len({r['retained'] for r in rows})==1
    save('aa-projection',rows)
    for h in range(113,128):
        for n in (0,1,255,256,65528):
            raw = frames(h,2,b'\xa1'*n)
            src = prior+raw+after
            assert len(src) <= 65535
            assert aa_view(src)[0] == prior+after and aa_view(prior+raw[:-1]) is None
            counts['aa_long_lengths'] += 1
    assert aa_view(b'\xa0\xa1')[0] is None
    assert aa_view(b'\xa1\xa0')[0] == prior
    assert aa_view(b'\xa3')[0] == prior
    assert aa_view(b'\x50\x00'+after)[0] is None
    assert aa_view(prior+b'\x70\x00') is None
    assert aa_view(b'\x0a\x00'+prior)[0] == prior  # full 0A is not the A- nibble

def filters():
    # A reserved ID followed by 40 00 50 admits no independent split.
    # Construct two distinct candidate PB trees, not two legal encodings.
    component = ies.PacketFilterComponent
    tags = direct(component)
    assert tags[64]=='single_local_port'
    def candidate_wire(components):
        raw = bytearray()
        for c in components:
            if c.WhichOneof('component')=='unknown':
                raw.append(c.unknown.type_identifier.value)
                raw.extend(c.unknown.value)
            else:
                raw.append(64)
                raw.extend(c.single_local_port.port.value.to_bytes(2,'big'))
        return bytes(raw)

    def probe(wire, end):
        region = split(wire,1,2,end)
        if region is None:
            return 'rule-cut'
        body, stop = region
        assert body[0]>>5 in (1,3,4)
        filter_span = split(body[1:],1,1,len(body)-1)
        if filter_span is None:
            return 'filter-cut'
        data, next_filter = filter_span
        if data[0] not in tags:
            # Return an error coordinate and known outer endpoints, never a
            # decoded component, successful rule or a guessed next type.
            return 'filter-syntax',6,4+next_filter,stop
        return 'known'

    next_filter = bytes.fromhex('32 03 40 00 51')
    next_rule = bytes.fromhex('02 00 01 40')
    rows=[]
    for h in sorted(set(range(256))-set(tags)):
        one = ies.PacketFilter()
        item = one.components.add()
        item.unknown.type_identifier.value = h
        item.unknown.value = b'\x40\x00\x50'
        two = pb(one)
        two.components[0].unknown.value = b''
        two.components.add().single_local_port.port.value = 80
        data = bytes([h,64,0,80])
        assert pb(one)!=pb(two)
        assert candidate_wire(pb(one).components)==candidate_wire(pb(two).components)==data
        first = frames(0x31,1,data)
        for operation in (1,3,4):
            header = bytes([operation<<5 | 2])
            tail = b'\x01\x01' if operation==1 else b''
            raw = frames(1,2,header+first+next_filter+tail)
            packet = raw+next_rule
            outcome,at,after,stop = probe(packet,len(packet))
            assert outcome=='filter-syntax' and at==6 and packet[at]==h
            assert packet[after:after+len(next_filter)]==next_filter
            assert packet[stop:]==next_rule and stop==len(raw)
            assert probe(packet,stop-1)=='rule-cut'
            overlong = bytearray(packet)
            overlong[5] = stop-6+1
            assert probe(overlong,len(packet))=='filter-cut'
            counts['filter_scopes'] += 1
        # 9.11.4.37 supplies PFPI but no QoS rule, DQR, or local list count.
        delay = frames(0x73,2,b'\x00\x01\x01'+first)
        assert split(delay+next_rule,1,2,len(delay))[1]==len(delay)
        assert delay[8]==h and delay[6:]==first
        rows.append(dict(code=h,offset=at,component_ends='unavailable',
                         possible_pb_trees=2,rule_operations='1,3,4',delay_budget='no rule scope'))
    assert len(rows)==231
    save('filter-scopes',rows)

def remote():
    # 6.6.2.2 and 9.11.4.29. Only structural bytes. Neither NAI syntax nor
    # subscriber data, emergency use, security plane or NAT state is inferred.
    ids = {1:b'up@example.org',2:b'cp@example.org',9:b'12345678',
           3:bytes.fromhex('1b 32 54 76 98 10 32 54'),4:bytes.fromhex('15 32 54 76 98 10 32 54 f6')}
    ids.update({11:ids[3],12:ids[4]})
    hplmn = bytes.fromhex('64 f0 10')
    samples = {0:b'',1:bytes.fromhex('c0 00 02 01'),2:bytes.fromhex('20010db800000000'),
               4:b'',5:bytes.fromhex('020102030405')}
    def make(d,h):
        proto = h & 7
        value = ids[d]
        addr = samples[proto]
        if proto == 1:
            if h & 16:
                addr += bytes.fromhex('00010002')
            if h & 8:
                addr += bytes.fromhex('00030004')
        body = frames(d,1,value)+bytes([h])+addr+(hplmn if d==9 else b'')
        return bytes([len(body)])+body

    def bounded(raw):
        if not raw or raw[0]!=len(raw)-1 or len(raw)<4:
            return False
        d,n = raw[1:3]
        if d not in ids or n!=len(ids[d]) or 3+n>=len(raw):
            return False
        h = raw[3+n]
        proto = h & 7
        if proto not in samples:
            return False
        size = len(samples[proto])
        if proto == 1:
            size += 4*((h>>3)&3).bit_count()
        return len(raw)==4+n+size+3*(d==9)

    def field_probe(d,h,wire):
        # Resolve against the current instance. No retained sibling facts.
        assert bounded(wire)
        x = ies.RemoteUeContext()
        x.remote_ue_id_format, x.remote_ue_id_type = d>>3,d&7
        src = wire[3:3+wire[2]]
        if d==9:
            x.remote_ue_id.pruk_id_64bit.pruk_id_64bit.value = src
            x.hplmn_id.value = wire[-3:]
        elif d&7 in (3,4):
            assert src[0]&7 == (3 if d&7==3 else 5)
            x.remote_ue_id.mobile_identity.mobile_identity = src
        else:
            x.remote_ue_id.nai.nai = src
        a = x.protocol_and_address_information
        a.protocol_used = h&7
        a.udp_port_range_for_ipv4_indicator.value = bool(h&16)
        a.tcp_port_range_for_ipv4_indicator.value = bool(h&8)
        pos = 4+len(src)
        if h&7==1:
            suffix = ('udp_' if h&16 else '')+('tcp_' if h&8 else '')
            target = 'ipv4_address_information'
            if suffix:
                target = 'ipv4_'+suffix+'port_range_information'
            item = getattr(a,target)
            item.ipv4_address.value = wire[pos:pos+4]
            pos += 4
            for bit,name in [(16,'udp_port_range'),(8,'tcp_port_range')]:
                if h&bit:
                    ports = getattr(item,name)
                    ports.lowest_port.value = int.from_bytes(wire[pos:pos+2],'big')
                    ports.highest_port.value = int.from_bytes(wire[pos+2:pos+4],'big')
                    pos += 4
        elif h&7==2:
            a.ipv6_address_information.ipv6_prefix.value = wire[pos:pos+8]
            pos += 8
        elif h&7==5:
            a.ethernet_address_information.mac_address.value = wire[pos:pos+6]
            pos += 6
        else:
            assert a.WhichOneof('address_information') is None
        assert pos+3*(d==9)==len(wire)
        return pb(x)

    def observed(x):
        arm = x.remote_ue_id.WhichOneof('remote_ue_id')
        value = getattr(getattr(x.remote_ue_id,arm),arm)
        if arm=='pruk_id_64bit':
            value=value.value
        a=x.protocol_and_address_information
        assert a.HasField('protocol_used') and x.HasField('remote_ue_id_format')
        h = a.protocol_used | (a.udp_port_range_for_ipv4_indicator.value<<4) | (
            a.tcp_port_range_for_ipv4_indicator.value<<3)
        d = x.remote_ue_id_type | (x.remote_ue_id_format<<3)
        body = frames(d,1,value)+bytes([h])
        arm = a.WhichOneof('address_information')
        if arm:
            for field,v in getattr(a,arm).ListFields():
                if kind(field)=='RemoteUePortRange':
                    body += v.lowest_port.value.to_bytes(2,'big')+v.highest_port.value.to_bytes(2,'big')
                else:
                    body += v.value
        if x.HasField('hplmn_id'):
            body += x.hplmn_id.value
        return bytes([len(body)])+body

    records = read_rows(report/'remote-domains.csv')
    assert len(records)==512
    pair = make(9,1)
    anchor = field_probe(9,1,pair)
    rows=[]
    for r in records:
        d,h = int(r['id_header']),int(r['address_header'])
        category = r['outcome']
        if d&7 not in (1,2,3,4) or h&7 in (3,6,7):
            assert category=='reserved'
            counts['reserved']+=1
            continue
        if d==10:
            assert category=='undefined'
            counts['cp_binary']+=1
            continue
        flags = h&7!=1 and bool(h&24)
        mobile = d in (11,12)
        assert category == ('non_ipv4_flags' if flags else 'mobile_format_one' if mobile else 'sample')
        if not flags and not mobile:
            continue  # the 40 unambiguous control cases already ran
        raw = make(d,h)
        box = field_probe(d,h,raw)
        assert observed(box) == raw
        assert not bounded(raw[:-1]) and not bounded(raw+b'\0')
        if flags:
            # An extra port range would cross a confirmed extent or leave bytes.
            wrong = bytes([raw[0]+4])+raw[1:]+b'\0'*4
            assert not bounded(wrong)
        altered = make(d&7 if mobile else d,h&7 if flags else h)
        assert altered != raw and len(altered)==len(raw)
        for name,tag in [('remote_ue_context_connected',118),('remote_ue_context_disconnected',112)]:
            for first in (True,False):
                report_value = b.messages.RemoteUeReport()
                seq = getattr(report_value,name)
                assert report_value.DESCRIPTOR.fields_by_name[name].GetOptions().Extensions[b.opt.O].iei == tag
                seq.remote_ue_contexts.extend([box,anchor] if first else [anchor,box])
                received = getattr(pb(report_value),name)
                expected = (raw+pair if first else pair+raw)
                rebuilt = b''.join(observed(x) for x in received.remote_ue_contexts)
                assert frames(tag,2,bytes([len(received.remote_ue_contexts)])+rebuilt) == frames(tag,2,b'\x02'+expected)
                counts['remote_pairs'] += 1
        counts['both' if flags and mobile else 'flags_only' if flags else 'mobile_only'] += 1
        rows.append(dict(id_header=d,address_header=h,raw=raw.hex(),control=altered.hex(),
                         flag_conflict=int(flags),format_one=int(mobile),result='shape only'))
    assert len(rows)==100 and counts['remote_pairs']==400
    assert [counts[k] for k in ('reserved','cp_binary','flags_only','mobile_only','both')]==[352,20,60,16,24]
    save('remote-replay',rows)


if __name__ == '__main__':
    sources()
    binding_controls()
    aa()
    filters()
    remote()
    (report/'receive-summary.json').write_text(json.dumps(counts,indent=2,sort_keys=True))
    print('Receive',json.dumps(counts,sort_keys=True),flush=True)
