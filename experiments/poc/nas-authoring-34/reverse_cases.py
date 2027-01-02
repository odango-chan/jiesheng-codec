"""Independent use-site expectations and local controls, never a Load input."""
from collections import Counter
from itertools import product
from google.protobuf import message_factory
import protobuf_author as b
from protobuf_author import opt, kind, ies, save
from boundary_audit import occurrence, frame, take, accept
from domain_audit import source_encode, source_decode

profiles={}
def identity(arm,code=None):
    args=dict(present=[arm],selector='type_of_identity')
    if code is not None:
        args['code']=code
    return args

for owner,field in (('RegistrationRequest','requested_nssai'),
                    ('RegistrationAccept','allowed_nssai'),
                    ('ConfigurationUpdateCommand','allowed_nssai')):
    profiles[owner,field]=[dict(member='snssai_values',min_size=1,max_size=8)]
for owner,field in (('RegistrationRequest','additional_guti'),
                    ('RegistrationAccept','five_g_guti'),
                    ('ConfigurationUpdateCommand','five_g_guti')):
    profiles[owner,field]=[identity('five_g_guti')]
profiles['ServiceRequest','five_g_s_tmsi']=[identity('five_g_s_tmsi')]
profiles['SecurityModeComplete','imeisv']=[identity('imei_or_imeisv',5)]
profiles['SecurityModeComplete','non_imeisv_pei']=[identity('mac_address'),identity('eui64')]
profiles['RegistrationComplete','sor_transparent_container']=[
    dict(present=['acknowledgement_data'],selector='sor_data_type')]
for suffix in ('Command','Complete','Result'):
    profiles['NetworkSliceSpecificAuthentication'+suffix,'s_nssai']=[
        dict(absent=['mapped_hplmn_sst','mapped_hplmn_sd'])]
profiles['RelayAuthenticationRequest','eap_message']=[dict(member='value',first_octet=1)]
profiles['PduSessionEstablishmentRequest','suggested_interface_identifier']=[
    dict(present=['pdu_address_ipv6'],absent=['smf_ipv6_link_local_address'],
         selector='pdu_session_type_value',clear='si6lla')]
policy={
    ('RegistrationAccept','ciphering_key_data'):
        dict(send_min_octets=31,send_max_octets=2672,receive_prefix_octets=2672,
             list_member='ciphering_data_sets',send_max_items=16,receive_keep_items=16),
    ('PduSessionModificationRequest','non_3gpp_delay_budget'):dict(send_min_octets=5)}
assert sum(map(len,profiles.values()))==16

def duplicate(f,s):
    if not s.HasField('min_size') or s.HasField('max_size'):
        return False
    m=f.message_type
    a=f.GetOptions().Extensions[getattr(opt,occurrence(f)[0])]
    return (len(m.fields)==1 and not m.oneofs and kind(m.fields[0])=='bytes' and
            not m.fields[0].is_repeated and s.member==m.fields[0].name and
            a.HasField('value_min_octets') and a.value_min_octets==s.min_size and
            {p.name for p,_ in s.ListFields()}=={'min_size','member'})

def selector(f,s):
    if not s.HasField('selector'):
        return None
    m=f.message_type
    arm,=s.present
    choice=m.fields_by_name[arm].containing_oneof
    code=b.keymap(m,choice).get(arm)
    if code is None:
        assert arm=='imei_or_imeisv' and s.HasField('code')
        return None
    assert code in m.fields_by_name[s.selector].enum_type.values_by_number
    assert not s.HasField('code') or code==s.code
    return code

def classify(f,s):
    if s.HasField('first_octet'):
        return 'NAS / EAP'
    if s.HasField('member'):
        return 'SIZE'
    if s.HasField('clear'):
        return 'WITH COMPONENTS / FALSE'
    return 'WITH COMPONENTS'

def original(x,s):
    if not all(x.HasField(p) for p in s.present) or any(x.HasField(p) for p in s.absent):
        return False
    if s.selector and (not x.HasField(s.selector) or getattr(x,s.selector)!=s.code):
        return False
    if s.clear:
        bit=getattr(x,s.clear)
        if not x.HasField(s.clear) or not bit.HasField('value') or bit.value:
            return False
    if s.member:
        value=getattr(x,s.member)
        if s.HasField('min_size') and len(value)<s.min_size:
            return False
        if s.HasField('max_size') and len(value)>s.max_size:
            return False
        if s.HasField('first_octet') and (not value or value[0]!=s.first_octet):
            return False
    return True

def candidate(f,x):
    # Explicit value subsets for active occurrences. Never run these on receive.
    t=kind(f)
    if t=='AccessTechnologyUtilizationControl':
        return len(x.value)>=f.GetOptions().Extensions[opt.O].value_min_octets
    if t=='Nssai':
        return 1<=len(x.snssai_values)<=8
    if t=='Snssai':
        return not (x.HasField('mapped_hplmn_sst') or x.HasField('mapped_hplmn_sd'))
    if t=='EapMessage':
        return x.value.startswith(b'\x01')
    if t=='SorTransparentContainer':
        return x.WhichOneof('payload')=='acknowledgement_data' and x.sor_data_type==1
    if t=='FiveGsMobileIdentity':
        values={'additional_guti':{('five_g_guti',2)},'five_g_guti':{('five_g_guti',2)},
                'five_g_s_tmsi':{('five_g_s_tmsi',4)},'imeisv':{('imei_or_imeisv',5)},
                'non_imeisv_pei':{('mac_address',6),('eui64',7)}}
        return (x.WhichOneof('identity'),x.type_of_identity) in values[f.name]
    assert t=='PduAddress'
    return (x.WhichOneof('pdu_address_information')=='pdu_address_ipv6' and
            x.pdu_session_type_value==2 and x.si6lla.HasField('value') and
            x.si6lla.value is False and not x.HasField('smf_ipv6_link_local_address'))


def values(f):
    t=kind(f)
    if t=='Nssai':
        for n,w in product(range(19),(1,8)):
            x=ies.Nssai()
            for _ in range(n):
                z=x.snssai_values.add().snssai
                z.sst.value=0
                if w==8:
                    z.sd.value=z.mapped_hplmn_sst.value=z.mapped_hplmn_sd.value=0
            yield x,b''.join(bytes([w])+bytes(w) for _ in range(n))
        return
    if t=='Snssai':
        for flags in product((None,0),repeat=4):
            x=ies.Snssai()
            for a,v in zip(x.DESCRIPTOR.fields,flags):
                if v is not None:
                    getattr(x,a.name).value=v
            raw=accept(source_encode,flags)
            yield x,None if raw is None else raw[1:]
        return
    if t=='EapMessage':
        for n in (0,4,5,1501,1502):
            for first in range(256) if n else (0,):
                raw=bytes([first])+bytes(n-1) if n else b''
                yield ies.EapMessage(value=raw),raw
        return
    if t=='AccessTechnologyUtilizationControl':
        for n in range(5):
            yield ies.AccessTechnologyUtilizationControl(value=bytes(n)),bytes(n)
        return
    for group,sel in [('identity','type_of_identity'),('payload','sor_data_type'),
                      ('pdu_address_information','pdu_session_type_value')]:
        if group not in f.message_type.oneofs_by_name:
            continue
        arms=[None]+[a.name for a in f.message_type.oneofs_by_name[group].fields]
        width=b.basic(f.message_type.fields_by_name[sel])['bits']
        for arm,num in product(arms,[None,*range(1<<width)]):
            for flag,tail in (product((None,'empty',False,True),(False,True)) if t=='PduAddress'
                              else [(None,False)]):
                x=message_factory.GetMessageClass(f.message_type)()
                if arm:
                    getattr(x,arm).SetInParent()
                if num is not None:
                    setattr(x,sel,num)
                if flag=='empty':
                    x.si6lla.SetInParent()
                elif flag is not None:
                    x.si6lla.value=flag
                if tail:
                    x.smf_ipv6_link_local_address.value=bytes(16)
                # States include impossible pairs. Compare the predicate alone.
                yield x,None
        return
    raise AssertionError(t)

def transfer(f,v,stats):
    name,fmt=occurrence(f)
    a=f.GetOptions().Extensions[getattr(opt,name)]
    tag=bytes([a.iei]) if name=='O' else b''
    count=2 if fmt.endswith('_E') else 1
    raw=tag+len(v).to_bytes(count,'big')+v
    assert frame(fmt,v,tag)==raw
    body,end=take(fmt,raw+b'!',0,len(raw)+1,tag)
    assert body==v and end==len(raw)
    assert accept(take,fmt,raw+b'!',0,len(raw)-1,tag) is None
    if kind(f)=='Snssai':
        assert source_encode(source_decode(raw,end))==raw
    if kind(f)=='Nssai':
        pos=0
        while pos<len(body):
            item=body[pos:pos+1+body[pos]]
            assert source_encode(source_decode(item,len(item)))==item
            pos+=len(item)
        assert pos==len(body)
    stats['frame_controls']+=1

def boundaries(stats):
    for (owner,field),expected in policy.items():
        f=b.all_types[owner].fields_by_name[field]
        a=f.GetOptions().Extensions[opt.O]
        assert opt.NasIeFormat.Name(a.format)=='TLV_E'
        tag=bytes([a.iei])
        if kind(f)=='CipheringKeyData':
            # Independent boundary conditions, not arbitrary valid set layouts.
            for size,n in product((29,30,31,32,2671,2672,2673,65535),(0,1,15,16,17)):
                ok=a.send_min_octets<=size<=a.send_max_octets and n<=a.send_max_items
                assert ok==(31<=size<=2672 and n<=16)
                raw=tag+size.to_bytes(2,'big')+bytes(size)+b'!'
                v,end=take('TLV_E',raw,0,len(raw),tag)
                assert raw[end:]==b'!' and len(v[:a.receive_prefix_octets])==min(size,2672)
                assert min(n,a.receive_keep_items)==min(n,16)
                stats['independent_bounds']+=1
            # Complete equal-width data sets with no optional TAI list.
            unit=bytes(18)+b'\x01'+bytes(12)
            assert len(unit)==31
            for n in (15,16,17):
                raw=frame('TLV_E',unit*n,tag)+b'!'
                v,end=take('TLV_E',raw,0,len(raw),tag)
                assert len(v)==n*31 and raw[end:]==b'!'
                assert len(v[:a.receive_prefix_octets])//31==n
                assert len(v[:a.receive_keep_items*31])==31*min(n,16)
                stats['count_vs_prefix']+=1
        else:
            for n in range(2,7):
                assert (n>=a.send_min_octets)==(n>=5)
                stats['delay_bounds']+=1


def paired(f,x,v,allowed,stats):
    """Local transfer with an already encoded V. Does not validate opaque children."""
    label,fmt=occurrence(f)
    a=f.GetOptions().Extensions[getattr(opt,label)]
    meta=f.message_type.GetOptions().Extensions[opt.IE]
    lo=max(meta.value_min_octets,a.value_min_octets)
    hi=min(meta.value_max_octets,a.value_max_octets if a.HasField('value_max_octets') else 65535)
    tag=bytes([a.iei]) if label=='O' else b''
    n=2 if fmt.endswith('_E') else 1
    original_bytes=tag+len(v).to_bytes(n,'big')+v
    old=original_bytes if lo<=len(v)<=hi and allowed else None
    new=frame(fmt,v,tag) if candidate(f,x) and len(v) in range(lo,hi+1) else None
    assert old==new
    stats['local_send_ok' if old else 'local_send_reject']+=1
    # No send predicate is part of the receiver's envelope decision.
    transfer(f,v,stats)
    if lo<=len(v)<=hi and not allowed:
        stats['in_bounds_without_send_match']+=1

def from_headers(f,stats):
    import csv
    t=kind(f)
    if t=='FiveGsMobileIdentity':
        # Reuse the prior independent header and discriminator ledger.
        with (b.report/'identity-headers.csv').open() as stream:
            for r in csv.DictReader(stream):
                h=int(r['octet'],16)
                code=int(r['low'])
                width={0:1,2:11,3:8,4:7,5:9,6:7,7:9}.get(code)
                if not width:
                    continue  # SUCI has no one fixed length
                x=ies.FiveGsMobileIdentity(type_of_identity=code)
                getattr(x,r['physical_arm']).SetInParent()
                assert (h//8)*8+x.type_of_identity==h
                yield x,bytes([h])+bytes(width-1)
    elif t=='PduAddress':
        for code,arm,width in [(1,'pdu_address_ipv4',4),(2,'pdu_address_ipv6',8),
                               (3,'pdu_address_ipv4v6',12)]:
            for extra in (False,True):
                head=code+8*extra
                x=ies.PduAddress(pdu_session_type_value=head&7)
                x.si6lla.value=bool(head&8)
                getattr(x,arm).SetInParent()
                if extra:
                    x.smf_ipv6_link_local_address.value=bytes(16)
                assert head==(x.si6lla.value<<3)|x.pdu_session_type_value
                yield x,bytes([head])+bytes(width+16*extra)
    elif t=='SorTransparentContainer':
        for code,arm,n in [(0,'update_data',19),(1,'acknowledgement_data',17)]:
            x=ies.SorTransparentContainer(sor_data_type=code)
            getattr(x,arm).SetInParent()
            yield x,bytes([code])+bytes(n-1)

def placement(stats):
    # Check the reverse inference against the observed NAS type roles and
    # independently extracted widths. Never infer C vs O from an IEI.
    from boundary_audit import span
    for k in b.roots:
        m=b.all_types[k]
        meta=m.GetOptions().Extensions[opt.MESSAGE]
        for f in m.fields:
            label,fmt=occurrence(f)
            a=f.GetOptions().Extensions[getattr(opt,label)]
            if fmt=='TV' and span(kind(f))==(4,4):
                bits=span(kind(f))[0]
                assert a.value_bits==bits
                for value in range(1<<bits):
                    old=bytes([(a.iei<<a.value_bits)|value])
                    new=(a.iei*(1<<bits)+value).to_bytes(1,'big')
                    assert old==new and divmod(new[0],1<<bits)==(a.iei,value)
                    stats['tv4']+=1
            if a.wire_role in (opt.EPD,opt.MESSAGE_CODE):
                old=(meta.extended_protocol_discriminator if a.wire_role==opt.EPD else meta.message_type_code)
                new=(meta.extended_protocol_discriminator if kind(f)=='ExtendedProtocolDiscriminator'
                     else meta.message_type_code)
                assert bytes([old])==bytes([new]) and b.basic(f)['bits']==8
                stats['header_octets']+=1

def check_all():
    stats=Counter()
    results=[]
    for owner in sorted(b.roots):
        for f in b.all_types[owner].fields:
            rules=f.GetOptions().Extensions[opt.SEND]
            if not rules:
                if kind(f)=='AccessTechnologyUtilizationControl':
                    assert not f.GetOptions().Extensions[opt.O].HasField('value_min_octets')
                    stats['unrestricted_site']+=1
                continue
            checked=passed=0
            for x,v in values(f):
                y=type(x).FromString(x.SerializeToString())
                old=any(original(y,r) for r in rules)
                new=candidate(f,y)
                assert old==new,(owner,f.name,str(y)[:140])
                assert x==y
                checked+=1
                passed+=old
                if kind(f)=='FiveGsMobileIdentity' and f.name=='imeisv':
                    stats['arm_only_false_positive']+=int(y.HasField('imei_or_imeisv') and not old)
                if kind(f)=='Snssai' and v is not None and len(v)<=4 and not old:
                    stats['length_only_false_positive']+=1
                if kind(f)=='Nssai' and 2<=len(v)<=72 and not old:
                    stats['octets_only_false_positive']+=1
                if v is not None:
                    paired(f,y,v,old,stats)
            for x,v in from_headers(f,stats):
                y=type(x).FromString(x.SerializeToString())
                passed_guard=any(original(y,r) for r in rules)
                assert candidate(f,y)==passed_guard
                paired(f,y,v,passed_guard,stats)
                stats['header_shapes']+=1
            assert 0<passed<checked
            results.append(dict(owner=owner,field=f.name,rows=len(rules),checks=checked,passed=passed))
            stats['states']+=checked
            stats['passed']+=passed
    assert len(results)==19 and stats['unrestricted_site']==1
    assert stats['arm_only_false_positive']==8 and stats['length_only_false_positive']==3
    save('reverse-predicates',results)
    boundaries(stats)
    placement(stats)
    return stats
