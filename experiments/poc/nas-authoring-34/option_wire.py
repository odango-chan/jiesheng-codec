"""Local transfer comparisons using the *candidate's* options and Python API."""
from collections import Counter
from itertools import product
import json

from google.protobuf import message_factory
import protobuf_author as b
from protobuf_author import ies, kind, opt
from adoption import counts, octets

fields=('sst','sd','mapped_hplmn_sst','mapped_hplmn_sd')


def reference(report):
    # Reuse independent TS table from the original audit in the control
    # process only. No candidate is allowed to supply expected values.
    from domain_audit import source_encode, source_decode
    out={}
    for mask in product((0,1),repeat=4):
        for vals in product((0,1,255),(0,0x010203,0xffffff),(0,127,255),(0,0x123456,0xffffff)):
            key=''.join(map(str,mask))+':'+','.join(map(str,vals))
            try:
                raw=source_encode(tuple(n if on else None for on,n in zip(mask,vals)))
                out[key]=raw.hex()
            except ValueError:
                out[key]=None
    reads=[]
    for n in range(256):
        for data in (bytes(n),bytes(range(n)),b'\xff'*n):
            buf=bytes([n])+data+b'ZZ'
            for end in (0,n,n+1,n+2):
                try:
                    reads.append(source_decode(buf,end))
                except ValueError:
                    reads.append(None)
    (report/'option-control.json').write_text(json.dumps([out,reads]))


def run(base,rules,ie,sends):
    def allows(d,n):
        return any(a<=n<=z for a,z in d)
    def roundtrip(x):
        return type(x).FromString(x.SerializeToString(deterministic=True))

    # Recover the two native limits from this particular variant.
    legacy={'.'.join(k):v[1][0] for k,v in rules.items() if not v[2]}
    stats=Counter({**counts(legacy),**octets(legacy)})
    for (owner,name),(axis,d,send) in rules.items():
        if axis!='range' or not send:
            continue
        m=b.all_types[owner]
        f=m.fields_by_name[name]
        cls=message_factory.GetMessageClass(m)
        w=b.basic(f)['bits']
        for n in range(1<<w):
            x=cls()
            getattr(x,name).value=n
            y=roundtrip(x)
            if f.containing_oneof:
                assert y.WhichOneof(f.containing_oneof.name)==name
            value=getattr(y,name)
            assert value.HasField('value') and value.value==n
            stats['scalar_codes']+=1
            if not allows(d,value.value):
                stats['outside_contract']+=1
        if f.containing_oneof:
            alt,=[a for a in f.containing_oneof.fields if a!=f]
            setattr(x,alt.name,0)
            assert not x.HasField(name) and roundtrip(x).WhichOneof(alt.containing_oneof.name)==alt.name
            stats['choice_controls']+=1
    assert stats['outside_contract']==50503 and stats['choice_controls']==2

    # The two independent UInt4 domains in one owner must not be swapped.
    k='Truncated5gSTmsiConfiguration'
    for byte in range(256):
        x=ies.Truncated5gSTmsiConfiguration()
        x.truncated_amf_set_id_value.value=byte>>4
        x.truncated_amf_pointer_value.value=byte&15
        y=roundtrip(x)
        valid=all(allows(rules[k,f.name][1],getattr(y,f.name).value) for f in y.DESCRIPTOR.fields)
        assert valid==(1<=byte>>4<=10 and 1<=byte&15<=6)
        stats['two_fields_ok' if valid else 'two_fields_reject']+=1
    # Use the actual reference IDs resolved in the owner descriptor.
    required=rules['Snssai','mapped_hplmn_sd'][1]
    width=[b.basic(ies.Snssai.DESCRIPTOR.fields_by_name[k])['bits']//8 for k in fields]
    def legal(present):
        return 'sst' in present and ('mapped_hplmn_sd' not in present or set(required)<=present)
    def encode(x):
        present={k for k in fields if x.HasField(k)}
        if not legal(present) or any(not getattr(x,k).HasField('value') for k in present):
            return None
        raw=b''.join(getattr(x,k).value.to_bytes(w,'big') for k,w in zip(fields,width) if k in present)
        return bytes([len(raw)])+raw if allows(ie['Snssai'],len(raw)) else None
    # Enumerate only boolean shapes, never trial-decode the wire as several arms.
    masks={}
    for mask in product((0,1),repeat=len(fields)):
        subset={k for k,on in zip(fields,mask) if on}
        size=sum(w for w,on in zip(width,mask) if on)
        if legal(subset) and allows(ie['Snssai'],size):
            assert size not in masks
            masks[size]=subset
    assert sorted(masks)==[1,2,4,5,8]

    def decode(raw,end):
        if not end or raw[0]+1!=end or raw[0] not in masks:
            return None
        x=ies.Snssai()
        pos=1
        for k,w in zip(fields,width):
            if k in masks[raw[0]]:
                getattr(x,k).value=int.from_bytes(raw[pos:pos+w],'big')
                pos+=w
        assert pos==end and encode(x)==raw[:end]
        return [getattr(x,k).value if x.HasField(k) else None for k in fields]

    enc,dec=json.loads((base/'review'/'option-control.json').read_text())
    blank=ies.Snssai()
    blank.sst.SetInParent()
    assert encode(roundtrip(blank)) is None
    for key,expected in enc.items():
        flags,vals=key.split(':')
        x=ies.Snssai()
        for f,on,n in zip(fields,flags,map(int,vals.split(','))):
            if on=='1':
                getattr(x,f).value=n
        raw=encode(roundtrip(x))
        assert (raw.hex() if raw else None)==expected
        stats['encoded' if raw else 'rejected']+=1
    i=0
    for n in range(256):
        for data in (bytes(n),bytes(range(n)),b'\xff'*n):
            buf=bytes([n])+data+b'ZZ'
            for end in (0,n,n+1,n+2):
                got=decode(buf,end)
                assert got==dec[i]
                stats['decoded' if got else 'bad_input']+=1
                i+=1
    assert i==len(dec)==3072

    # The four new send bounds must not change receiver retention. Count
    # complete items only. Unknown malformed suffix behaviour is out of scope.
    for (owner,name),(member,low,high) in sends.items():
        f=b.all_types[owner].fields_by_name[name]
        occ=f.GetOptions().Extensions[opt.O]
        assert opt.NasIeFormat.Name(occ.format)=='TLV'
        for n in (0,1,high-1,high,high+1):
            msg=message_factory.GetMessageClass(b.all_types[owner])()
            target=getattr(msg,name)
            target.SetInParent()
            for _ in range(n):
                item=getattr(target,member).add()
                if member=='snssai_values':
                    item.snssai.sst.value=1
                else:
                    item.mapped_hplmn_sst.value=1
            value=getattr(roundtrip(msg),name)
            num=len(getattr(value,member))
            assert (low<=num<=high)==(1<=n<=(16 if name in ('configured_nssai','pending_nssai') else 8))
            stats['send_counts']+=1
            if name in ('configured_nssai','pending_nssai','allowed_nssai') and n==high+1:
                wire=bytes([occ.iei,n*2])+b'\x01\x01'*n+b'!'
                end=2+wire[1]
                assert wire[end:]==b'!' and end-2-high*2==2
                assert all(decode(wire[j:j+2],2)==[1,None,None,None] for j in range(2,2+high*2,2))
                stats['retention_controls']+=1
    for n in (15,16,17):
        assert allows(rules['NssrgValuesForSnssai','nssrg_values'][1],n)==(n<=16)
    d=rules['RtpPayloadType','rtp_payload_type'][1]
    for n in range(256):
        assert [v for v in [0,n,127] if allows(d,v)]==([0,n,127] if n<128 else [0,127])
    return dict(stats)
