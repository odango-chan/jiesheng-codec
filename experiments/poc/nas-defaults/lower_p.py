"""Compile encoding relations from the annotated descriptor in a fresh process."""
from pathlib import Path
import json

def lower(ns):
    import wire_p_pb2 as w
    ms,group,guards,lens,default_guard,repeat,lib,bit=[ns[x] for x in
        ('msgs','group','guards','lens','default_guard','repeat','links','bit')]
    domains={x.group:x for x in lib.DESCRIPTOR.GetOptions().Extensions[lib.DOMAIN]}
    hints={}
    tables=[]
    def put(site,kind,v=True):
        assert (site,kind) not in hints
        hints[site,kind]=v
    for o,m in ms.items():
        ref={f.number:f for f in m.field}
        rank={f.number:i for i,f in enumerate(m.field)}
        opt=m.options
        if opt.HasExtension(w.support):
            put(o,'status',{w.PARTIAL:'INCOMPLETE',w.EXTERNAL:'DELEGATED'}[opt.Extensions[w.support]])
        if opt.HasExtension(w.prefix):
            units=opt.Extensions[w.prefix].octet
            nums=[num for u in units for num in u.field]
            assert nums and nums==[f.number for f in m.field][-len(nums):]
            for u in units:
                assert u.field
                for num in u.field:
                    f=ref[num]
                    assert not repeat(f) and not group(o,f) and (o,f.name) in guards
                    put(o+'.'+f.name,'guard','')
        if opt.HasExtension(w.lists):
            a=opt.Extensions[w.lists]
            assert rank[a.second]==rank[a.first]+1 and repeat(ref[a.first]) and repeat(ref[a.second])
            tables.append(a)
            # Lossy control for the old Go instruction. Native execution uses both tables.
            down=sorted(a.down.wide)
            put(o+'.'+ref[a.first].name,'lookahead','2 '+','.join(map(str,down)))
        for g in m.oneof_decl:
            key=o+'.'+g.name
            branches=[f for f in m.field if group(o,f)==g.name]
            if not branches:continue
            if g.options.HasExtension(w.selection):
                sel=g.options.Extensions[w.selection]
                put(key,{w.IN_TAG_OCTET:'shared',w.TAG_U8:'tag8'}[sel])
            d=domains.get(key)
            # An absent alternative with individual guards needs branch-level
            # evaluation unless a single outer condition already gates the CHOICE.
            if d and any(x.classification=='absent' for x in d.actions) and not default_guard(o,g.name,None):
                assert all((o,f.name) in guards for f in branches)
                put(key,'expand')
        for f in m.field:
            k=(o,f.name)
            site=o+'.'+f.name
            a=f.options
            if a.HasExtension(w.octets_by):
                src=ref[a.Extensions[w.octets_by]]
                assert rank[src.number]<rank[f.number] and src.type==src.TYPE_UINT32
                assert f.type==f.TYPE_BYTES and not repeat(f) and 0<bit(src)<8
                assert not ns['default_source'](o,f.name)
                put(site,'from',src.name)
            if a.HasExtension(w.carrier):
                assert k in lens and not ns['default_length'](*k)
                put(site,'width',{w.U8:'ONE_OCTET',w.U16:'TWO_OCTETS'}[a.Extensions[w.carrier]])
            if a.HasExtension(w.presence):
                assert k in guards
                if a.Extensions[w.presence]==w.SELECTED_LENGTH:assert k in lens
                else:assert f.type==f.TYPE_BOOL
                put(site,'guard','')
    table,=tables
    # Evidence is output only. Resolve each annotation back to its actual owner.
    ownership={}
    for (site,kind),value in hints.items():
        o,_,key=site.partition('.')
        owner=ms[o]
        fields={f.name:f for f in owner.field}
        if kind=='guard' and fields[key].options.HasExtension(w.presence):
            label=w.Presence.Name(fields[key].options.Extensions[w.presence])
            row=['INLINE','presence',label]
        elif kind=='guard':row=['GROUPED','prefix','OCTET_PREFIX']
        elif kind=='expand':row=['DERIVED','DOMAIN absent + component predicates','BRANCH_SCOPE']
        elif kind=='lookahead':row=['REPLACED','lists','DIRECTIONAL_FRAME_ONLY']
        else:
            typ,scope={'width':('carrier','PHYSICAL_WIDTH'),'from':('octets_by','COUNTED_OCTETS'),
                       'shared':('selection','IN_TAG_OCTET'),'tag8':('selection','TAG_U8'),
                       'status':('support','SUPPORT_LIMIT')}[kind]
            row=['INLINE',typ,scope]
        assert site not in ownership
        ownership[site]=row
    (ns['M']/'gen'/'ownership.json').write_text(json.dumps(ownership,sort_keys=True))
    print('P-LOWER',sorted(hints))
    assert len(hints)==21
    return hints,table

def publish(ns,plan,pub,tags,table):
    from google.protobuf import text_format
    from compare import files
    import importlib
    home=ns['M']
    assert not list(home.glob('*.in'))
    gen=home/'gen'
    assert len(plan)==218
    t=ns['shapes'](plan)
    assert sum(map(len,t.values()))==932
    (gen/'rules.json').write_text(json.dumps({o:text_format.MessageToString(r) for o,r in plan.items()},sort_keys=True))
    (gen/'bindings.json').write_text(json.dumps([pub,tags],sort_keys=True))
    (gen/'table.pb').write_bytes(table.SerializeToString())
    nfields=nclasses=0
    for f in files:
        mod=importlib.import_module(f[:-6]+'_pb2')
        for m in mod.DESCRIPTOR.message_types_by_name.values():
            cls=getattr(mod,m.name)
            assert cls.FromString(cls().SerializeToString())==cls()
            nclasses+=1
            nfields+=len(m.fields)
    assert (nclasses,nfields)==(461,1930)
    print('P-SELF-CONTAINED',len(plan),sum(map(len,t.values())),nclasses,nfields)

def compare(ns,plan,pub,tags):
    from google.protobuf import text_format
    gen=ns['root']/'typed-p'/'gen'
    loaded={o:text_format.Parse(s,ns['n'].NasRuleDefinition()) for o,s in json.loads((gen/'rules.json').read_text()).items()}
    assert loaded.keys()==plan.keys()
    assert json.loads((gen/'bindings.json').read_text())==[pub,tags]
    diff=[o for o in loaded if loaded[o]!=plan[o]]
    print('P-RULE-DELTA',diff)
    assert diff==['RemoteUeContext']
    assert ns['stubs'](ns['M'])==ns['stubs'](ns['root']/'typed-p')
    print('P-STUBS identical')
    import csv
    # Only the post-build audit may read the legacy inputs and the decision ledger.
    ledger=Path(__file__).resolve().parents[3]/'docs/validation/nas/o-p-ownership.csv'
    with ledger.open() as f: rows=list(csv.DictReader(f))
    old=ns['facts']('facts-o.in')
    assert len(rows)==len(old)==23 and {(r['site'],r['O_kind']) for r in rows}==old.keys()
    for r in rows:
        raw=r['O_value']
        expected=True if raw=='' else '' if raw=='-' else raw
        assert old[r['site'],r['O_kind']]==expected
    owners=json.loads((gen/'ownership.json').read_text())
    for r in rows:
        if r['decision']=='REMOVED':
            owner,field=r['site'].split('.')
            step,=[x for x in loaded[owner].element_layout.steps if x.field==field]
            if r['scope']=='MEASURE_OWNER':assert step.length_derivation_rule_id=='R-LENGTH-REMOTE-UE-ID'
            else:assert r['scope']=='MEASURE_TARGET' and step.length_from_field=='length_of_remote_ue_id'
        else:assert owners.pop(r['site'])==[r['decision'],r['P_owner'],r['scope']],r
    assert not owners
    print('P-LEDGER',len(rows))
