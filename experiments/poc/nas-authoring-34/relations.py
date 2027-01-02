"""#68 isolated validation of relations remaining after the type experiment.

Read historical ledgers only to compare conclusions, never to build the trial.
No generated report, test oracle or experiment enters a codec.
"""
from collections import Counter, defaultdict
from copy import deepcopy
from pathlib import Path
import csv
import json

import nas_rc1_pb2 as nas
from component_audit import classes, facts, fields, pb_image
from factoring import save, options, child


def history(path):
    with (Path('docs/archive')/path).open(encoding='utf-8-sig') as fh:
        return list(csv.DictReader(fh))


def sole(m,f):
    return (len(m.field)==1 and m.options.HasExtension(nas.IE)
            and m.options.Extensions[nas.IE].value_min_octets>0
            and not m.options.HasExtension(nas.STRUCTURE)
            and f.label==f.LABEL_REPEATED and not f.HasField('oneof_index'))


def counted(m,f,host):
    # The explicit relation remains. Never guess the unit from adjacency.
    targets = [g for g in m.field if options(g).count_source_field==f.name]
    return (len(targets)==1 and targets[0].label==f.LABEL_REPEATED
            and f.type==f.TYPE_UINT32 and options(f).bit_width>0
            and not host.DESCRIPTOR.fields_by_name[f.name].has_presence
            and not f.options.HasExtension(nas.C))


def positive(m,f):
    p = options(f)
    if f.label!=f.LABEL_REPEATED or not p.count_source_field:
        return False
    g = fields(m)[p.count_source_field]
    return (g.options.HasExtension(nas.COMPONENT) and options(g).value_min>0
            and not g.HasField('oneof_index'))


def shrink(ds,scope,hosts,modules):
    result = deepcopy(ds)
    delta = {}
    for k,m in modules(result).items():
        for f in m.field:
            key = (k,f.name)
            if key not in scope:
                continue
            p = options(f)
            if sole(m,f) and set(facts(p))=={'repetition'}:
                f.options.ClearExtension(nas.COMPONENT)
                delta[key]='physical-minimum'
            elif counted(m,f,hosts[k]) and p.value_source=='derived':
                p.ClearField('value_source')
                delta[key]='count-owner'
            elif positive(m,f) and p.repetition:
                p.ClearField('repetition')
                delta[key]='positive-count'
    return result,delta


def signatures(ds,modules,hosts):
    # Blind normalization. Does not read original properties or the mask.
    out = {}
    for k,m in modules(ds).items():
        for f in m.field:
            p = facts(options(f))
            if sole(m,f) or positive(m,f):
                p.setdefault('repetition',nas.NAS_IE_REPETITION_REPEATED_REQUIRED)
            if counted(m,f,hosts[k]):
                p.setdefault('value_source','derived')
            out[k,f.name] = (f.type,f.type_name,f.number,f.label,
                f.oneof_index if f.HasField('oneof_index') else None,p)
    return out


def selectors(ds,types,scope,stats):
    rows = []
    for k,m in types.items():
        for i,grp in enumerate(m.oneof_decl):
            arms = [f for f in m.field if f.HasField('oneof_index') and f.oneof_index==i]
            if not any((k,f.name) in scope and options(f).discriminator_source_kind for f in arms):
                continue
            assert all((k,f.name) in scope and options(f).discriminator_source_kind for f in arms)
            ps = [options(f) for f in arms]
            codes = [p.discriminator if p.HasField('discriminator') else None for p in ps]
            source = fields(m).get(ps[0].discriminator_source_field)
            enum = []
            if source and source.type==source.TYPE_ENUM:
                enum = [v.number for v in ds[k].DESCRIPTOR.fields_by_name[source.name].enum_type.values if v.number!=0]
            explicit = [x for x in codes if x is not None]
            if not enum:
                state = 'no sibling enum'
            elif not explicit:
                state = 'no independent arm keys'
            elif len(enum)!=len(explicit):
                state = 'different cardinality'
            else:
                state = 'ordered agreement' if enum==explicit else 'ordering changes selection'
                stats['zip_differences'] += sum(x!=y for x,y in zip(enum,explicit))
            stats[state]+=1
            pool = Counter((f.type,f.type_name) for f in arms)
            stats['shared_payload_arms'] += sum(n for n in pool.values() if n>1)
            rows.append(dict(owner=k,group=grp.name,enum_probe=state,enum_values=enum,arm_keys=codes,
                             same_payload_sites=sum(n for n in pool.values() if n>1)))
    assert len(rows)==11
    return rows


def spans(f,m):
    # One actual oneof is one slot. This is deliberately independent of the
    # historical length owner. It predicts shape, not the unit of a prefix.
    rest = list(m.field)[list(m.field).index(f)+1:]
    n = len({('arm',g.oneof_index) if g.HasField('oneof_index') else ('field',g.name) for g in rest})
    return n,rest


def measurement(k,m,f,ref,stats):
    p = options(f)
    n,rest = spans(f,m)
    assert p.bit_width==int(ref['effective_bits'])
    named = ref['measure']=='NAMED_FIELD_OCTETS'
    header = ref['origin']=='AFTER_HEADER_OCTET'
    if named:
        assert rest[0].name==ref['target']
    mode = ('shared-header' if header else 'single-slot' if n==1 else
            'first-of-many' if named else 'whole-suffix')
    stats[mode]+=1
    # Compare span arithmetic over abstract slot costs, including zero.
    # A shape test need not be a valid payload for a real message.
    for first in (0,1,2,7):
        for other in ((0,) if n==1 else (0,1,4)):
            costs = [first]+[other]*(n-1)
            legacy = costs[0] if named else sum(costs[1:] if header else costs)
            if header:
                # The first field shares the high-nibble length carrier.
                assert p.bit_width==4 and options(rest[0]).bit_width==4
                proposed = sum(costs[1:])
            elif n==1:
                proposed = first
            else:
                proposed = sum(costs)
                stats['suffix_overcounts'] += proposed!=legacy
                stats['first_undercounts'] += first!=legacy
            if mode in ('single-slot','shared-header'):
                assert proposed==legacy
            stats['span_trials'] += 1
    return mode


def witness(types,pb,stats):
    # TS 24.501 V19.6.2 pp. 292, 373, 449, 1031-32. Empty explicit IE
    # and omission remain different after a PB round trip.
    for root in ('RegistrationAccept','ConfigurationUpdateCommand'):
        f = fields(types[root])['alternative_nssai']
        assert options(f).iei==76 and options(f).format==nas.TLV
        for present in (False,True):
            obj = pb[root]()
            if present:
                obj.alternative_nssai.SetInParent()
            got = pb[root].FromString(obj.SerializeToString())
            assert got.HasField('alternative_nssai')==present
            wire = bytes([options(f).iei,0]) if got.HasField(f.name) else b''
            assert wire==(b'\x4c\x00' if present else b'')
            stats['clear_presence']+=1
    for k,name in [('AlternativeNssai','entries'),('SorCmci','rules')]:
        assert options(fields(types[k])[name]).repetition==nas.NAS_IE_REPETITION_REPEATED_REQUIRED
    f = fields(types['SorCmci'])['length_of_sor_cmci_contents']
    assert options(f).bit_width==16 and options(f).value_min==0
    parent = pb['SorAdditionalParameters']()
    parent.sor_cmci.SetInParent()
    assert pb['SorAdditionalParameters'].FromString(parent.SerializeToString()).HasField('sor_cmci')
    assert (0).to_bytes(options(f).bit_width//8,'big')==bytes(2)
    stats['overstrict_minima']=2

    # TS 24.501 9.11.4.36. Two counts, an identifier and a length in octets.
    # Only test 5QI and unsupported IDs. Do not interpret delegated contents.
    m = types['N3qaiEntry']
    assert not options(fields(m)['number_of_n3qai_parameters']).HasField('bit_width')
    arms = [f for f in types['N3qaiParameter'].field if f.HasField('oneof_index')]
    assert len(arms)==16 and all(not options(f).HasField('discriminator') for f in arms)
    def read(buf,end):
        i = 0
        def take(n):
            nonlocal i
            if n>end-i:
                raise ValueError
            i += n
            return buf[i-n:i]
        q = take(take(1)[0])
        count = take(1)[0]
        kept = []
        for _ in range(count):
            tag,size = take(2)
            v = take(size)
            if tag==1:
                if size!=1:
                    raise ValueError
                kept.append(v)
            elif tag<=15:
                raise AssertionError('outside the test domain')
        return q,count,kept,i
    for tag in range(16,256):
        for size in (0,1,255):
            unknown = bytes([tag,size])+bytes(size)
            suffix = b'\x01\x01\x09'
            data = b'\x01\x05\x02'+unknown+suffix
            q,n,kept,end = read(data+b'\x01\x00',len(data))
            assert (q,n,kept,end)==(b'\x05',2,[b'\x09'],len(data))
            stats['n3qai_frames']+=1
            assert bytes([len(q)])+q+bytes([len(kept)])+suffix!=data
            for limit in {0,1,2,3,4,len(data)-4,len(data)-1}:
                try:
                    read(data+b'\x01\x01\x09',limit)
                except ValueError:
                    stats['n3qai_short']+=1
                else:
                    raise AssertionError(limit)

    # TS 24.501 §§9.11.4.12, .38, 9.11.3.98. Synthetic branch/count
    # domains and local receiver scope, never application procedures.
    for op in (1,2,3):
        for e in (0,1):
            for n in range(64):
                ok = (op==1 and e==1 and n>0 or op==2 and e==0 and n==0 or op==3 and n>0)
                stats['flow_shape_pass' if ok else 'flow_shape_fail']+=1
    assert options(fields(types['UrspRuleEnforcementReport'])['number_of_connection_capability_identifiers']).value_min==1
    def reports(data):
        i = 0
        stored = []
        while i<len(data):
            size = data[i]
            if not size:
                return 'ignore-ie',[]
            if size>len(data)-i-1:
                return 'short',[]
            stored.append(data[i+1:i+1+size])
            i += 1+size
        return 'retain',stored
    assert reports(b'\x01\x01\x00')==('ignore-ie',[])
    assert reports(b'\x01\x01')==('retain',[b'\x01'])
    assert reports(b'\x02\x01')==('short',[])
    # One complete unknown embedded type-6 element can leave zero retained.
    unknown = b'\xfe\x00\x00'
    physical = 1 if len(unknown)==3+int.from_bytes(unknown[1:],'big') else 0
    assert physical==1 and unknown[0] not in range(1,5)
    assert types['Type6IeContainer'].options.Extensions[nas.IE].value_min_octets==len(unknown)


def audit(ds,rows,reach,dest):
    from residual import modules
    scope = {key:r['route'] for key,r in rows.items() if not r['refined_trial'] and
             r['route'] in ('choice','count-source','counted-list','other-list','other-derived')}
    assert len(scope)==251
    a = classes(ds)
    reduced,delta = shrink(ds,scope,a,modules)
    b = classes(reduced)
    orig,trial = modules(ds),modules(reduced)
    assert signatures(ds,modules,a)==signatures(reduced,modules,b)
    stats = Counter()
    for k,m in orig.items():
        for f,g in zip(m.field,trial[k].field):
            assert pb_image(a[k],f)==pb_image(b[k],g)
            stats['pb_probes']+=1
            if (k,f.name) not in delta:
                assert f==g
    assert stats['pb_probes']==1973
    assert Counter(delta.values())=={'count-owner':26,'physical-minimum':11,'positive-count':8}
    # Check raw facts against candidate completion only on changed sites.
    # Avoid proving equality by applying the same inference on both sides.
    projected = signatures(reduced,modules,b)
    for key in delta:
        k,f = key
        assert projected[key][-1]==facts(options(fields(orig[k])[f]))
    witness(trial,b,stats)
    local_differential(orig,trial,a,b,stats)
    save(dest,'selector-order',selectors(b,trial,scope,stats))
    # No archive input is consulted above. Only now compare against earlier
    # decisions. No row of these ledgers can repair a declaration.
    cases = {(r['choice'].split('.')[0],r['member']):r for r in history('through-m/choices-v8.csv')}
    lengths = {(r['owner'],r['prefix']):r for r in history('through-m/length-boundary-v8.csv')}
    counts = {r['default_list']:r for r in history('through-m/count-v8.csv')}
    lists = {r['path']:r for r in history('m-u1/t-u1-lists.csv')}
    print('Relations archive',len(lengths),len(counts),len(lists),flush=True)
    clauses = defaultdict(set)
    def visit(k,cl,totals):
        m = trial[k]
        if m.options.HasExtension(nas.IE):
            cl = m.options.Extensions[nas.IE].clause
        for f in m.field:
            key=k,f.name
            totals['paths']+=1
            if key in scope:
                assert cl
                clauses[key].add(cl)
                totals['scope']+=1
                totals[delta.get(key,'retained')]+=1
            if child(f) in trial:
                visit(child(f),cl,totals)
    roots = []
    for root in reach:
        tally = Counter()
        visit(root['root'],None,tally)
        assert tally['paths']==root['paths']
        roots.append(dict(root=root['root'],**{k:tally[k] for k in
            ['paths','scope','physical-minimum','count-owner','positive-count','retained']}))
    save(dest,'relation-roots',roots)
    for key in roots[0]:
        if key!='root':
            stats['paths_'+key] = sum(r[key] for r in roots)
            stats['roots_'+key] = sum(r[key]>0 for r in roots)
    assert stats['paths_paths']==9238
    stats['clauses']=len(set().union(*clauses.values()))
    stats['types']=len({k for k,_ in scope})
    results = []
    for key,category in sorted(scope.items()):
        k,name = key
        path = k+'.'+name
        m = orig[k]
        f = fields(m)[name]
        p = options(f)
        g = fields(trial[k])[name]
        prev = lists.get(path,{})
        cnt = counts.get(path,{})
        h = lengths.get(key,{})
        case = cases.get(key,{}) if category=='choice' else {}
        if case:
            stats['prior_arms']+=1
            if case['discriminator']:
                assert p.HasField('discriminator') and p.discriminator==int(case['discriminator'])
                stats['old_explicit_keys']+=1
            elif case['predicate']=='otherwise':
                stats['old_fallbacks']+=1
            else:
                assert not p.HasField('discriminator')
                stats['prior_predicate_only']+=1
        if h:
            n,rest = spans(f,m)
            if n==1:
                z = rest[0]
                kind = ('choice' if z.HasField('oneof_index') else
                        'list' if z.label==z.LABEL_REPEATED else
                        'conditional' if z.options.HasExtension(nas.C) else
                        'bytes' if z.type==z.TYPE_BYTES else 'singular')
                stats['single_'+kind]+=1
        if category=='other-derived':
            if h:
                mode = measurement(k,m,f,h,stats)
            elif any(options(x).discriminator_source_field==name for x in m.field):
                mode = 'selector-code'
            else:
                assert p.HasField('value_max') and p.value_min==p.value_max==0
                mode = 'constant-zero'
        elif category=='choice':
            mode = 'tagged' if p.HasField('discriminator') else 'key-missing-or-fallback'
        elif category=='count-source':
            mode = 'count-prefix' if p.bit_width else 'unresolved-width'
        else:
            mode = 'count-relation' if p.count_source_field else 'needs-independent-end'
            if prev:
                stats['prior_list']+=1
            if cnt:
                stats['prior_count']+=1
                assert cnt['count_field']==p.count_source_field
        if h:
            stats['prior_length']+=1
        assert clauses[key]
        stats['source_args']+=len(facts(p))
        stats['reduced_args']+=len(facts(options(g)))
        stats['trial_annotations']+=g.options.HasExtension(nas.COMPONENT)
        results.append(dict(owner=k,member=name,category=category,role=mode,source_clauses='|'.join(sorted(clauses[key])),
                            trial=delta.get(key,'retain'),list_row=prev.get('id',''),old_gate=prev.get('scope',''),
                            count_id=cnt.get('rule_id',''),length_id=h.get('rule_id',''),
                            archived_predicate=case.get('predicate',''),origin=h.get('origin',''),target=h.get('target',''),width=p.bit_width or '',
                            expanded=rows[key]['expanded']))
    assert sum(int(r['expanded']) for r in results)==stats['paths_scope']
    assert (stats['prior_length'],stats['prior_count'],stats['prior_list'])==(73,27,52)
    assert stats['trial_annotations']==240
    assert stats['prior_arms']==73 and stats['prior_predicate_only']==15
    save(dest,'relations-251',results)
    # Complete erasure would conflate opposite decisions even after the
    # constrained types have already been introduced.
    def mask(fds):
        copy = deepcopy(fds)
        for k,m in modules(copy).items():
            for f in m.field:
                if (k,f.name) in scope:
                    f.options.ClearExtension(nas.COMPONENT)
        return copy
    blank = mask(reduced)
    alt = deepcopy(reduced)
    ms = modules(alt)
    group = fields(ms['QosFlowParameter'])
    u,v = (options(group[x]) for x in ('gfbr_uplink','gfbr_downlink'))
    assert (u.discriminator,v.discriminator)==(2,3)
    u.discriminator,v.discriminator = 3,2
    assert alt!=reduced and mask(alt)==blank
    alt = deepcopy(reduced)
    p = options(fields(modules(alt)['PayloadContainerEntry'])['optional_ies'])
    assert p.count_source_field=='number_of_optional_ies'
    p.count_source_field = 'length_of_entry'
    assert alt!=reduced and mask(alt)==blank
    alt = deepcopy(reduced)
    p = options(fields(modules(alt)['QosRule'])['length_of_qos_rule'])
    assert p.bit_width==16
    p.bit_width = 8
    assert alt!=reduced and mask(alt)==blank
    report=dict(changes=Counter(delta.values()),stats=stats,roles=Counter(r['role'] for r in results),
                limitations='local fact comparison and scoped probes, no profile admission or runtime equivalence')
    print('Relations stats',dict(stats),flush=True)
    print('Relations roles',dict(report['roles']),flush=True)
    (dest/'relations.json').write_text(json.dumps(report,indent=2,sort_keys=True))

def local_differential(orig,trial,a,b,stats):
    # Two encoders over original and inferred facts, with independently
    # constructed frames. No list consumes its following sibling.
    def roundtrip(host,obj):
        return host.FromString(obj.SerializeToString(deterministic=True))

    for types,pool,implicit in ((orig,a,False),(trial,b,True)):
        k = 'PduSessionReactivationResultErrorCause'
        m = types[k]
        f = m.field[0]
        lo = m.options.Extensions[nas.IE].value_min_octets
        hi = m.options.Extensions[nas.IE].value_max_octets
        assert bool(options(f).repetition)!=implicit
        assert not implicit or sole(m,f)
        # TS 24.501 9.11.3.43. One-byte PSI followed by one-byte cause.
        for length in range(hi+3):
            data = (b'\x01\x16'*((length+1)//2))[:length]+b'\x02\x16'
            legal = lo<=length<=hi and length%2==0 and (not options(f).repetition or length>0)
            assert legal==(2<=length<=512 and length%2==0)
            if not legal:
                stats['bounded_pair_reject']+=1
                continue
            x = pool[k]()
            for i in range(0,length,2):
                pair = x.entries.add()
                pair.pdu_session_id.value = data[i]
                pair.cause_value.value = data[i+1]
            y = roundtrip(pool[k],x)
            wire = bytes(u for e in y.entries for u in (e.pdu_session_id.value,e.cause_value.value))
            assert wire==data[:length] and data[length:]==b'\x02\x16'
            stats['bounded_pair_pass']+=1

        k = 'OperatorDefinedDnnCriteria'
        m = types[k]
        prefix,items = m.field
        p,q = options(prefix),options(items)
        assert (p.value_source=='derived')!=implicit and bool(q.repetition)!=implicit
        if implicit:
            assert counted(m,prefix,pool[k]) and positive(m,items)
        # 9.11.3.38. Structural frames only. Do not assert global DNN
        # membership, uniqueness or fit in the enclosing criteria.
        def emit(obj):
            n = len(obj.dnn_pairs)
            if (not p.value_min<=n<=p.value_max or (q.repetition and n==0)
                or getattr(obj,q.count_source_field) not in (0,n)):
                return None
            parts = []
            for item in obj.dnn_pairs:
                v = item.dnn_value
                if item.dnn_value_length not in (0,len(v)):
                    return None
                parts.append(bytes([len(v)])+v)
            return n.to_bytes(p.bit_width//8,'big')+b''.join(parts)
        for n in (0,1,2,3,15,83,84,255,256):
            x = pool[k]()
            for _ in range(n):
                x.dnn_pairs.add(dnn_value=b'\x01a')
            ref = bytes([n])+b'\x02\x01a'*n if 1<=n<=255 else None
            assert emit(roundtrip(pool[k],x))==ref
            if not ref:
                stats['count_rejections']+=1
                continue
            x.number_of_dnn_pairs = n
            assert emit(x)==ref
            x.number_of_dnn_pairs = n+1
            assert emit(x) is None
            for cut in range(len(ref)+1):
                wire = ref+b'\x01\x02\x01b'
                y = pool[k]()
                i = 1
                ok = cut>0 and wire[0]>=p.value_min
                for _ in range(wire[0]):
                    if i>=cut or wire[i]>cut-i-1:
                        ok = False
                        break
                    value = wire[i+1:i+1+wire[i]]
                    y.dnn_pairs.add(dnn_value_length=len(value),dnn_value=value)
                    i+=len(value)+1
                assert ok==(cut==len(ref))
                if ok:
                    assert emit(roundtrip(pool[k],y))==ref
                    stats['count_frames']+=1
                else:
                    stats['count_cuts']+=1
