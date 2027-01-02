"""PR 68 review only. Compare legacy obligations with the current public source.

No CSV, comments, legacy values or this module supply information to Load.
A matching endpoint alone says nothing about a full accepted value domain.
"""
from collections import Counter, defaultdict
import json
import re

from google.protobuf import descriptor_pb2 as pb, message_factory

import protobuf_author as b
from protobuf_author import kind, root, report, save
from choice_witnesses import read_rows

base = root/'baseline'/'review'
domains = json.loads((report/'domains.json').read_text())
old = json.loads((base/'attribute-input.json').read_text())
catalog = b.public.DESCRIPTOR.message_types_by_name
uses = defaultdict(list)
for owner,m in b.all_types.items():
    for f in m.fields:
        uses[kind(f)].append((owner,f))

match, partial, gap = 'local-match','conditional','not-established'


def constants(d):
    return {e.name:{v.name:v.number for v in e.values} for e in d.enum_types}


def role(f):
    if kind(f) in catalog and not f.message_type.fields:
        e = constants(f.message_type)
        family, = set(e) & {'Count','Length','ItemLength','Fixed','Spare','Selector'}
        return family,e[family]['BITS']
    return '',None


def width(f):
    if f.is_repeated:
        return None
    if f.message_type and kind(f) in b.products:
        m = f.message_type
        if m.oneofs or any(a.GetOptions().ListFields() for a in m.fields):
            return None
        w = [width(a) for a in m.fields]
        return sum(w) if w and None not in w else None
    return role(f)[1] or b.basic(f).get('bits')


def prefix(f):
    n = 0
    visited = set()
    conditional = False
    for a in f.containing_type.fields:
        if a == f or (a.containing_oneof and a.containing_oneof == f.containing_oneof):
            break
        if a.containing_oneof:
            if a.containing_oneof.name in visited:
                continue
            visited.add(a.containing_oneof.name)
            widths = {width(v) for v in a.containing_oneof.fields}
            w = next(iter(widths)) if len(widths)==1 else None
            conditional = True
        else:
            w = width(a)
        if w is None:
            return None,True
        conditional |= bool(a.GetOptions().ListFields())
        n += w
    return n, conditional


def coords(f,prop,value,props):
    k = f.containing_type.name
    bits, assumed = prefix(f)
    if bits is None or props.get('variable_position'):
        return partial,'relative to a variable predecessor; no absolute coordinate asserted'
    if k in ('CiotControlPlaneUserData','CiotSmsData','CiotLocationServicesMessage'):
        parent, = uses[k]
        assert parent[0]=='CiotSmallDataContainer' and parent[1].containing_oneof
        consumed,_ = prefix(parent[1])
        assert consumed == 3
        bits += consumed
        assumed = True
    if k == 'ServiceLevelAaPendingIndication':
        parent, = uses[k]
        assert b.frames[parent[0]] == 'TV4'
        bits += 4
        assumed = True
    if k=='SorGeographicalAreaDescription' and f.containing_oneof:
        # The ten octet-valued arms need independent alignment evidence.
        # The polygon starts with a four-bit point count in the same octet.
        if kind(f).startswith('Octets'):
            bits = (bits+7)//8*8
        assumed = True
    got = 1+bits//8 if prop=='bit_octet' else 8-bits%8
    if got!=value and assumed:
        return partial,f'conditional prefix gives {got}; requires active branch layout'
    if got!=value:
        return gap,f'prefix gives {got} at {bits} bits'
    return (partial if assumed else match),f'{bits} bits before field'+(' under placement assumptions' if assumed else '')


def interval(f):
    t = kind(f)
    if t in b.frames:
        t = kind(f.message_type.fields[-1])
    if t.startswith('Octets'):
        n = int(t[6:])
        return (n,n),'fixed octets'
    if t=='ExtendedLadnInformation':
        ie = f.message_type.GetOptions().Extensions[b.opt.IE]
        return (ie.value_min_octets,ie.value_max_octets),'type-level IE only'
    if t=='Digit':
        return (0,9),'public decimal digit'
    if t=='bytes':
        return (0,None),'PB bytes alone'
    key = f.containing_type.name+'.'+f.name
    if key in domains:
        return domains[key],'local range'
    numeric = re.fullmatch(r'(Positive)?UInt(\d+)',t)
    if numeric:
        return (int(bool(numeric[1])),(1<<int(numeric[2]))-1),'public unsigned type'
    family,bits = role(f)
    if family=='Count':
        target = next(v for v in f.containing_type.fields[f.index+1:] if v.is_repeated)
        path = f.containing_type.name+'.'+target.name
        if path in domains:
            return domains[path],'count with list domain'
    if family in ('Spare','Fixed'):
        v = constants(f.message_type).get('Constant',{}).get('VALUE',0)
        return (v,v),'canonical send only' if family=='Spare' else 'constant'
    if family in ('Count','Length','ItemLength'):
        return (0,(1<<bits)-1),'prefix capacity'
    raise AssertionError((key,t))


def bound(f,prop,value):
    (lo,hi),why = interval(f)
    actual = lo if prop.startswith('value_min') else hi
    detail = f'{why} [{lo},{hi}]'
    if actual!=value:
        return gap,detail
    if why in ('canonical send only','PB bytes alone'):
        return partial,detail
    return match,detail


def dispatch(f,prop,props):
    m = f.containing_type
    assert f.containing_oneof
    group = f.containing_oneof
    tag = b.keymap(m,group).get(f.name)
    if 'discriminator' in props:
        assert tag==props['discriminator']
    if prop=='discriminator_kind':
        return partial,'qualified by owner and oneof; no independent legacy namespace code'
    field = props.get('discriminator_source_field')
    ancestor = props.get('discriminator_source_message')
    expected = 3 if ancestor else 1 if not field else 4 if m.name=='Type6IeContainerEntry' else 2
    assert props['discriminator_source_kind']==expected
    if ancestor:
        parent, = uses[m.name]
        assert parent[0]==ancestor.split('.')[-1]
        assert parent[1].is_repeated==(m.name=='Non3gppDevice')
        assert field in b.products[parent[0]].fields_by_name
        return partial,'unique parent candidate; no cross-level link in oneof'
    if not field:
        assert m.name=='PacketFilterComponent'
        return partial,'component type octet needs a framing rule'
    if field not in m.fields_by_name:
        assert m.name=='ServiceLevelAaParameter'
        return partial,'AA key now in per-arm frames; unknown shape is separate'
    selector = m.fields_by_name[field]
    if selector.index >= f.index:
        assert m.name in ('SorTransparentContainer','UeParametersUpdateTransparentContainer')
        return partial,'later bit in the same octet; needs independent extraction'
    if m.name=='Type6IeContainerEntry':
        assert selector.name=='iei' and width(selector)==8
        return partial,'embedded IEI; check extent and residual separately'
    if selector.enum_type and tag is not None:
        symbol = b.upper(selector.enum_type.name)+'_'+group.name.upper()+'_'+f.name.upper()
        v = selector.enum_type.values_by_name.get(symbol)
        if v and v.number == tag and group.name.title().replace('_','')+'Key' not in m.enum_types_by_name:
            return match,'same sibling enum and full arm symbol'
    return partial,'sibling exists; numeric arm or residual alone cannot prove source'


def evaluate(f,prop,p):
    v = p[prop]
    if prop.startswith(('value_min','value_max')):
        return bound(f,prop,int(v))
    if prop in ('bit_octet','bit_msb'):
        return coords(f,prop,v,p)
    if prop=='variable_position':
        assert v is True
        n,_ = prefix(f)
        return partial,('variable prefix' if n is None else 'conditional placement')+'; require boundary and progress'
    if prop.startswith('discriminator_'):
        return dispatch(f,prop,p)
    if prop=='value_source':
        if v=='inherit':
            assert kind(f) in ('Octets4','Octets16')
            return partial,'address type known; inheritance is not a second value'
        assert v=='derived'
        family,bits = role(f)
        assert family in ('Count','Length','ItemLength','Selector','Fixed')
        return match,f'no editable scalar: {family}({bits}); role only'
    if prop=='repetition':
        assert f.is_repeated and v==3
        if 'count_source_field' in p:
            counter = f.containing_type.fields_by_name[p['count_source_field']]
            assert role(counter)[0]=='Count'
            lo,hi = interval(counter)[0]
            if lo>0:
                return match,f'counted list, minimum {lo}'
        return partial,'repeated; raw count, nonempty condition and termination need separate evidence'
    if prop=='utf8':
        assert f.type==f.TYPE_STRING and v
        return match,'native string, valid text domain only'
    if prop=='decoder_only':
        parents = uses[f.containing_type.name]
        assert parents and all(a.GetOptions().Extensions[b.opt.O].decoder_only for _,a in parents)
        return partial,'decoder-only enclosing occurrence; standalone role not declared'
    if prop=='value_bits':
        assert width(f)==1 and v==4 and prefix(f)[0]==3
        return partial,'one Boolean plus three spare positions in TV4'
    if prop=='encoding_order':
        actual = [a.name for a in f.containing_type.fields if not a.name.startswith('spare_region_')]
        assert actual.index(f.name)+1==v
        if 'count_source_field' in p:
            assert actual[v-2]==p['count_source_field']
        else:
            assert role(f)[0]=='Count' and f.containing_type.fields_by_name[actual[v]].is_repeated
        return match,'relative ordinal after excluding added spare fields'
    raise AssertionError(prop)

def paths():
    from functools import lru_cache
    @lru_cache(None)
    def expand(k):
        c = Counter()
        for f in b.all_types[k].fields:
            c[k,f.name] += 1
            if kind(f) in b.all_types:
                c.update(expand(kind(f)))
        return c
    starts = sorted(b.roots | (set(b.all_types)-set(uses)))
    assert len(starts)==64
    total = Counter()
    for start in starts:
        total.update(expand(start))
    assert sum(total.values())==10950
    return total


def collision_checks():
    def ext(ds):
        return {(e.extendee,e.number):(fd.package+'.'+e.name,e.type_name)
                for fd in ds.file for e in fd.extension}
    legacy = ext(pb.FileDescriptorSet.FromString((root/'baseline/previous/all.pb').read_bytes()))
    candidate = ext(pb.FileDescriptorSet.FromString((root/'bindings/nas.pb').read_bytes()))
    common = sorted(legacy.keys() & candidate.keys())
    assert len(common)==len(candidate)==6
    assert all(legacy[k] != candidate[k] for k in common)
    save('extension-identity',[dict(host=k[0],number=k[1],prior=legacy[k],direct=candidate[k]) for k in common])


def identity_headers():
    # TS 24.501 V19.6.2 figures 9.11.3.4.1-8, table 9.11.3.4.1.
    # Compare only the first value octet, without assuming valid suffixes.
    m = b.products['FiveGsMobileIdentity']
    f = m.fields_by_name['type_of_identity']
    assert prefix(f)==(0,False) and width(f)==3
    arms = b.keymap(m,m.oneofs_by_name['identity'])
    assert arms==dict(no_identity=0,suci=1,five_g_guti=2,five_g_s_tmsi=4,mac_address=6,eui64=7)
    cls = message_factory.GetMessageClass(m)
    by_code = {n:name for name,n in arms.items()}
    by_code.update({3:'imei_or_imeisv',5:'imei_or_imeisv'})
    rows = []
    for octet in range(256):
        code = octet & 7
        head = octet >> 3
        assert (head << 3) | code == octet
        first = octet >> 5
        v = cls(type_of_identity=code)
        getattr(v,by_code[code]).SetInParent()
        y = cls.FromString(v.SerializeToString())
        assert y.HasField(f.name) and y.type_of_identity==code
        assert y.WhichOneof('identity')==by_code[code]
        rows.append(dict(octet=f'{octet:02X}',low=code,high=first,physical_arm=by_code[code],
                         sequential_arm=by_code[first],same_code=code==first,
                         same_arm=by_code[code]==by_code[first]))
    assert sum(not r['same_code'] for r in rows)==224
    assert sum(not r['same_arm'] for r in rows)==216
    fixed = m.fields_by_name['guti_or_stmsi_fixed_bits']
    assert interval(fixed)[0]==(30,30)
    for code,wire,ordered in [(2,0xf2,0x5e),(4,0xf4,0x9e)]:
        assert (30 << 3) | code == wire and (code << 5) | 30 == ordered
        assert rows[wire]['sequential_arm']=='eui64'
    save('identity-headers',rows)
    print('Identity octets 256, differing keys 224, differing arms 216',flush=True)


def ladn_occurrences():
    # TS 24.501 V19.6.2 tables 8.2.7.54.1.1 and 8.2.19.1.1.
    # Test the length envelope alone and one distinguishable empty content.
    key = 'extended_ladn_information'
    direct = b.products['ConfigurationUpdateCommand']
    parent = b.products['RegistrationAccept']
    embedded = b.products['Type6IeContainerEntry']
    nested = 'registration_accept_type_6_ie_container'
    a = direct.fields_by_name[key]
    z = embedded.fields_by_name[key]
    assert a.message_type is z.message_type
    assert interval(z)[0]==(0,1784)
    assert b.keymap(embedded,z.containing_oneof)[key]==1
    for field,tag in [(a,0x78),(parent.fields_by_name[nested],0x7d)]:
        use = field.GetOptions().Extensions[b.opt.O]
        assert use.iei==tag and b.opt.NasIeFormat.Name(use.format)=='TLV_E'
    direct_cls = message_factory.GetMessageClass(direct)
    registration_cls = message_factory.GetMessageClass(parent)
    x = direct_cls()
    assert not x.HasField(key)
    getattr(x,key).SetInParent()
    y = direct_cls.FromString(x.SerializeToString())
    assert y.HasField(key) and not getattr(y,key).ladns
    u = registration_cls()
    e = getattr(u,nested).entries.add(iei=1)
    getattr(e,key).SetInParent()
    v = registration_cls.FromString(u.SerializeToString())
    item, = getattr(v,nested).entries
    assert item.iei==1 and item.WhichOneof('value')==key and not getattr(item,key).ladns
    counts = Counter()
    samples = []
    for n in range(65536):
        total = 3+n
        ok_direct = 3<=total<=1787
        ok_embedded = 15<=total<=1787
        assert not ok_embedded or ok_direct
        counts[ok_direct,ok_embedded] += 1
        if n<13 or n in (1783,1784,1785,65535):
            samples.append(dict(length=n,tlve=total,direct=ok_direct,embedded=ok_embedded))
    assert counts=={(True,True):1773,(True,False):12,(False,False):63751}
    save('ladn-lengths',samples)
    print('LADN length envelopes',counts,flush=True)


def counterexamples():
    # Independently pinned TS 24.501 V19.6.2, pp. 932, 1084, 1101.
    # These are raw local values. Do not interpret PB acceptance as NAS acceptance.
    cases = [('CipheringDataSet','c0_length',5,0,16),
             ('IpHeaderCompressionConfiguration','max_cid',16,1,16383),
             ('PduSessionPairId','pdu_session_pair_id',8,0,6)]
    # Include every other raw UIntN gap; only the three controls above
    # have independent protocol endpoints in this test.
    checked = {(k,name):(w,lo,hi) for k,name,w,lo,hi in cases}
    cases = []
    for r in old:
        k,name,p = r['owner'],r['field'],r['properties']
        f = b.products[k].fields_by_name[name]
        if not re.fullmatch(r'UInt\d+',kind(f)) or 'value_min' not in p or 'value_max' not in p:
            continue
        lo,hi = int(p['value_min']),int(p['value_max'])
        if interval(f)[0] != (0,(1<<width(f))-1) or (lo,hi)==interval(f)[0]:
            continue
        cases.append((k,name,width(f),lo,hi))
    assert len(cases)==14
    rows = []
    for k,name,w,lo,hi in cases:
        m = b.products[k]
        f = m.fields_by_name[name]
        cls = message_factory.GetMessageClass(m)
        (left,right),why = interval(f)
        assert (left,right)==(0,(1<<w)-1)
        excluded = 0
        for n in range(1<<w):
            x = cls()
            getattr(x,name).value = n
            y = cls.FromString(x.SerializeToString())
            box = getattr(y,name)
            assert box.HasField('value') and box.value==n
            excluded += int(not lo<=n<=hi)
        assert excluded==(1<<w)-(hi-lo+1)>0
        if (k,name) in checked:
            assert checked[k,name]==(w,lo,hi)
        rows.append(dict(owner=k,field=name,domain=why,width=w,lower=lo,upper=hi,
                         basis='table' if (k,name) in checked else 'historical',
                         candidates=1<<w,outside=excluded))
    assert sorted(r['outside'] for r in rows if r['basis']=='table')==[15,249,49153]
    save('scalar-controls',rows)
    for basis in ('table','historical'):
        batch = [r for r in rows if r['basis']==basis]
        print('Scalar controls',basis,len(batch),sum(r['candidates'] for r in batch),
              sum(r['outside'] for r in batch),flush=True)


def audit():
    coverage = paths()
    members = read_rows(base/'members.csv')
    moved = {(r['owner'],r['field']) for r in members if r['evidence']=='framed choice'}
    assert moved=={('ServiceLevelAaParameter',s) for s in ('parameter_type','length')}
    prior = {(r['owner'],r['field']):r for r in members
             if r['old_role']=='COMPONENT' and r['unproven'] and r['new_number']}
    comp = [r for r in old if r['old_role']=='COMPONENT']
    assert len(prior)==len(comp)==371,(len(prior),len(comp))
    side = [r for r in old if r['old_role']!='COMPONENT']
    print('Side',Counter(r['old_role'] for r in side),
          Counter(x for r in side for x in r['unchecked']),flush=True)
    assert Counter(r['old_role'] for r in side)=={'C':120,'O':5}
    retained = {(r['owner'],r['field']):r for r in members if r['unproven'] and r['new_number']}
    assert set(retained)=={(r['owner'],r['field']) for r in old}
    compare(comp,prior,coverage,'attribute',846)
    compare(side,retained,coverage,'occurrence',296)


def compare(comp,prior,coverage,label,expected):
    rows,sites = [],[]
    byprop = defaultdict(Counter)
    for r in comp:
        k,n = r['owner'],r['field']
        f = b.products[k].fields_by_name[n]
        assert prior[k,n]['unproven'].split(' | ')==r['unchecked']
        assert coverage[k,n]>0
        outcomes = Counter()
        for prop in r['unchecked']:
            try:
                status,reason = evaluate(f,prop,r['properties'])
            except Exception as exc:
                raise ValueError((k,n,kind(f),prop,r['properties'])) from exc
            outcomes[status] += 1
            byprop[prop][status] += 1
            rows.append(dict(owner=k,field=n,old_number=r['old_number'],new_number=f.number,
                      role=r['old_role'],type=kind(f),paths=coverage[k,n],attribute=prop,value=r['properties'][prop],
                      status=status,reason=reason))
        worst = gap if outcomes[gap] else partial if outcomes[partial] else match
        sites.append(dict(owner=k,field=n,paths=coverage[k,n],status=worst,
                          local=outcomes[match],conditional=outcomes[partial],open=outcomes[gap]))
    assert len(rows)==len({(r['owner'],r['field'],r['attribute']) for r in rows})==expected
    save(label+'-ledger',rows)
    save(label+'-sites',sites)
    save(label+'-gaps',[r for r in rows if r['status']==gap])
    summary = {}
    for name,items in [('attributes',rows),('sites',sites)]:
        summary[name]=Counter(r['status'] for r in items)
    summary['paths'] = {s:sum(r['paths'] for r in sites if r['status']==s) for s in (match,partial,gap)}
    coordinates = {(r['owner'],r['field'],r['attribute']) for r in rows
                   if r['status']==gap and not r['attribute'].startswith('value_')}
    assert coordinates==({('FiveGsMobileIdentity','type_of_identity','bit_msb')} if label=='attribute'
                         else {('ExtendedVlanPcpDeiComponent','pcp','bit_msb')})
    assert (summary['attributes'],summary['sites'])==(
        ({match:492,partial:249,gap:105},{match:182,partial:120,gap:69}) if label=='attribute'
        else ({match:164,partial:118,gap:14},{match:67,partial:48,gap:10}))
    summary['by_property']=byprop
    summary['open_fields_by_type']=Counter(dict(((r['owner'],r['field']),r['type'])
                                               for r in rows if r['status']==gap).values())
    (report/(label+'-summary.json')).write_text(json.dumps(summary,sort_keys=True,indent=2))
    print('Ledger',label,json.dumps(summary,sort_keys=True),flush=True)
    print('Local gaps',label,[(r['owner'],r['field'],r['reason']) for r in rows if r['status']==gap
                         and not r['attribute'].startswith('value_')],flush=True)
    print('Raw scalar gaps',label,sorted(set((r['owner'],r['field']) for r in rows
          if r['status']==gap and r['type'].startswith('UInt'))),flush=True)
    print('Open endpoints',Counter(r['type'] for r in rows if r['status']==gap),flush=True)


if __name__=='__main__':
    collision_checks()
    counterexamples()
    identity_headers()
    ladn_occurrences()
    audit()
