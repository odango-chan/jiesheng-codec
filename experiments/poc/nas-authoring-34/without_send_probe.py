"""Independent review witness, scoped to the tested NAS uses. No production import."""
from collections import Counter
import json
from pathlib import Path
import sys
from google.protobuf import message_factory
import protobuf_author as b
from protobuf_author import opt, ies, root, kind
from option_navigation import navigate

# This is test code for the proposed separation, not a proposed author notation.
# Bind exact parent and field. A restriction on one reference must not leak to another.
checks={}
def register(owner,name,t,test):
    f=b.all_types[owner].fields_by_name[name]
    assert kind(f)==t and f not in checks and owner in b.roots
    checks[f]=test

def mobile(x):
    return x.WhichOneof('identity'),x.type_of_identity

def guti(x):
    return mobile(x)==('five_g_guti',2)

def auth_slice(x):
    return not x.HasField('mapped_hplmn_sst') and not x.HasField('mapped_hplmn_sd')

def interface(x):
    return (x.pdu_session_type_value==2 and x.WhichOneof('pdu_address_information')=='pdu_address_ipv6'
            and not x.HasField('smf_ipv6_link_local_address')
            and x.si6lla.HasField('value') and not x.si6lla.value)

def bind():
    for owner in ('RegistrationAccept','RegistrationReject','DeregistrationRequestUeTerminated',
                  'ServiceReject'):
        name='access_technology_utilization_control'
        f=b.all_types[owner].fields_by_name[name]
        minimum=f.GetOptions().Extensions[opt.O].value_min_octets
        assert minimum==2
        register(owner,name,'AccessTechnologyUtilizationControl',lambda x,m=minimum: len(x.value)>=m)
    for owner in ('RegistrationRequest','RegistrationAccept','ConfigurationUpdateCommand'):
        request=owner=='RegistrationRequest'
        register(owner,'requested_nssai' if request else 'allowed_nssai',
                 'Nssai',lambda x: 1<=len(x.snssai_values)<=8)
        register(owner,'additional_guti' if request else 'five_g_guti','FiveGsMobileIdentity',guti)
    register('ServiceRequest','five_g_s_tmsi','FiveGsMobileIdentity',
             lambda x: mobile(x)==('five_g_s_tmsi',4))
    register('SecurityModeComplete','imeisv','FiveGsMobileIdentity',
             lambda x: mobile(x)==('imei_or_imeisv',5))
    register('SecurityModeComplete','non_imeisv_pei','FiveGsMobileIdentity',
             lambda x: mobile(x) in (('mac_address',6),('eui64',7)))
    register('RegistrationComplete','sor_transparent_container','SorTransparentContainer',
             lambda x: x.sor_data_type==1 and x.WhichOneof('payload')=='acknowledgement_data')
    for suffix in ('Command','Complete','Result'):
        register('NetworkSliceSpecificAuthentication'+suffix,'s_nssai','Snssai',auth_slice)
    register('PduSessionEstablishmentRequest','suggested_interface_identifier','PduAddress',interface)
    register('RelayAuthenticationRequest','eap_message','EapMessage',
             lambda x: x.value[:1]==bytes([1]))
    assert len(checks)==19
    for k,n in [('ConfigurationUpdateCommand','access_technology_utilization_control'),
                ('AuthenticationRequest','eap_message'),('RegistrationAccept','sor_transparent_container')]:
        assert b.all_types[k].fields_by_name[n] not in checks
    assert sum(len(b.all_types[k].fields) for k in b.roots)==670

def limits(f):
    o=f.GetOptions()
    a=o.Extensions[opt.M if o.HasExtension(opt.M) else opt.O]
    ie=f.message_type.GetOptions().Extensions[opt.IE]
    low=max(ie.value_min_octets,a.value_min_octets)
    high=min(ie.value_max_octets,a.value_max_octets if a.HasField('value_max_octets') else 65535)
    return a,low,high

def envelope(f,v,good):
    a,lo,hi=limits(f)
    prefix={opt.LV:1,opt.LV_E:2,opt.TLV:1,opt.TLV_E:2}[a.format]
    tag=bytes([a.iei]) if a.format in (opt.TLV,opt.TLV_E) else b''
    wire=tag+len(v).to_bytes(prefix,'big')+v
    encoded=wire if good and lo<=len(v)<=hi else None
    buf=wire+b'!'
    start=len(tag)+prefix
    end=start+int.from_bytes(buf[len(tag):start],'big')
    assert end<=len(buf) and buf[end:]==b'!' and buf[:len(tag)]==tag
    # Envelope observation only. Never use good to choose a receive extent.
    return [encoded.hex() if encoded else None,buf[start:end].hex(),end]

def evaluate(samples):
    out=[]
    differences=Counter()
    for k,number,source,payload,v in samples:
        f=b.all_types[k].fields_by_number[number]
        x=message_factory.GetMessageClass(f.message_type).FromString(bytes.fromhex(payload))
        ok=checks[f](x)
        assert x.SerializeToString().hex()==payload
        result=envelope(f,bytes.fromhex(v),ok) if v is not None else None
        out.append([ok,result])
        if not ok and v is not None and envelope(f,bytes.fromhex(v),True)[0] is not None:
            differences[k+'.'+f.name]+=1
    assert sum(differences.values())==735
    (root/'review'/'unconditional.json').write_text(json.dumps(differences,indent=2))
    return out

def policy(tests):
    out=[]
    for k,number,n,count in tests:
        f=b.all_types[k].fields_by_number[number]
        if k=='RegistrationAccept' and f.name=='ciphering_key_data':
            assert f.message_type.fields_by_name['ciphering_data_sets'].is_repeated
            out.append([31<=n<=2672 and count<=16,min(n,2672),min(count,16),n])
        else:
            assert k=='PduSessionModificationRequest' and f.name=='non_3gpp_delay_budget'
            out.append([n>=5,n,count,n])
    return out


# Complete plain messages for two exact layouts. Keep transfer acceptance
# distinct from the procedure's permission to originate the same value.
def require(ok):
    if not ok:
        raise ValueError('outside witness')

def decode(k,raw):
    m=b.all_types[k]
    meta=m.GetOptions().Extensions[opt.MESSAGE]
    require(raw[:3]==bytes([meta.extended_protocol_discriminator,0,meta.message_type_code]))
    x=message_factory.GetMessageClass(m)()
    x.extended_protocol_discriminator=raw[0]
    x.security_header_type=0
    x.message_type=raw[2]
    pos=3
    for f in list(m.fields)[4:]:
        a,lo,hi=limits(f)
        w={opt.V:0,opt.LV:1,opt.LV_E:2}[a.format]
        require(pos+w<=len(raw))
        size=int.from_bytes(raw[pos:pos+w],'big') if w else 1
        pos+=w
        require(lo<=size<=hi and pos+size<=len(raw))
        v=raw[pos:pos+size]
        pos+=size
        if kind(f)=='Snssai':
            require(size in (1,2,4))
            x.s_nssai.sst.value=v[0]
            if size==2:
                x.s_nssai.mapped_hplmn_sst.value=v[1]
            if size==4:
                x.s_nssai.sd.value=int.from_bytes(v[1:],'big')
        elif kind(f)=='EapMessage':
            x.eap_message.value=v
        else:
            require(kind(f)=='ProSeRelayTransactionIdentity' and size==1)
            x.prti.pro_se_relay_transaction_identity_value.value=v[0]
    require(pos==len(raw))
    return type(x).FromString(x.SerializeToString())

def encode(x):
    m=x.DESCRIPTOR
    buf=bytearray([x.extended_protocol_discriminator,0,x.message_type])
    for f in list(m.fields)[4:]:
        require(x.HasField(f.name))
        child=getattr(x,f.name)
        if f in checks:
            require(checks[f](child))
        if kind(f)=='Snssai':
            require(child.sst.HasField('value'))
            v=bytes([child.sst.value])
            if child.HasField('sd'):
                require(child.sd.HasField('value'))
                v+=child.sd.value.to_bytes(3,'big')
        elif kind(f)=='EapMessage':
            v=child.value
        else:
            v=bytes([child.pro_se_relay_transaction_identity_value.value])
        a,lo,hi=limits(f)
        require(lo<=len(v)<=hi)
        if a.format==opt.LV_E:
            buf.extend(len(v).to_bytes(2,'big'))
        elif a.format==opt.LV:
            buf.append(len(v))
        else:
            require(a.format==opt.V and len(v)==1)
        buf.extend(v)
    return bytes(buf)

def exercise():
    command='NetworkSliceSpecificAuthenticationCommand'
    relay='RelayAuthenticationRequest'
    examples=[
        (command,'7e 00 50 01 01 00 05 01 07 00 05 01',True),
        (command,'7e 00 50 04 01 00 00 00 00 05 01 07 00 05 01',True),
        (command,'7e 00 50 02 01 02 00 05 01 07 00 05 01',False),
        (relay,'7e 00 6c 01 00 05 01 07 00 05 01',True),
        (relay,'7e 00 6c 01 00 05 02 07 00 05 01',False)]
    results=[]
    for k,h,ok in examples:
        raw=bytes.fromhex(h)
        x=decode(k,raw)
        if k==command and raw[3]==4:
            assert x.s_nssai.sd.HasField('value') and x.s_nssai.sd.value==0
        if k==command and raw[3]==1:
            assert not x.s_nssai.HasField('sd')
        original=x.SerializeToString()
        try:
            out=encode(x)
        except ValueError:
            out=None
        assert original==x.SerializeToString()
        assert out==(raw if ok else None)
        for data in [raw[:i] for i in range(len(raw))]+[raw+b'\x00']:
            try:
                decode(k,data)
            except ValueError:
                continue
            raise AssertionError(data.hex())
        results.append(dict(message=k,input=h,value=str(x),output=out.hex(' ') if out else None,
                            cuts=len(raw),extra=1))
    (root/'review'/'examples.json').write_text(json.dumps(results,indent=2))
    print('Plain layouts',len(results),'cuts',sum(x['cuts'] for x in results),flush=True)

if __name__=='__main__':
    assert len(b.roots)==58 and not hasattr(opt,'SEND') and not hasattr(opt,'SendCondition')
    assert set(opt.DESCRIPTOR.extensions_by_name)=={'IE','MESSAGE','M','C','O'}
    assert not any(f.number in range(42,48) for f in opt.Occurrence.DESCRIPTOR.fields)
    b.probe_values()
    assert all(navigate(root))
    bind()
    probe=Path(sys.argv[2])
    samples,tests=json.loads(probe.read_text())
    out=evaluate(samples)
    results=policy(tests)
    exercise()
    (probe.parent/'observations.json').write_text(json.dumps([out,[f.full_name for f in checks],results]))
