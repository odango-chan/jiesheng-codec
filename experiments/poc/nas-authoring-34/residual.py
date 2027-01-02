"""#68: migrate a disposable copy, then read it back without a lookup table.

Only the 521 residual sites from the previous screen are in scope. Never
publish trial descriptors as a profile. No Load or production codec imports.
"""
from collections import Counter, defaultdict
from pathlib import Path
from tempfile import TemporaryDirectory
import csv
import json
import re
import shutil
import subprocess

from google.protobuf.descriptor_pb2 import FileDescriptorSet
from core import options_pb2 as core
import nas_rc1_pb2 as nas
from component_audit import facts, classes, fields, pb_image
from factoring import options, child, save


def library(ds):
    fd, = [d for d in ds.file if d.name == 'common/types.proto']
    return {m.name: m.field[0] for m in fd.message_type}


def modules(ds):
    return {m.name:m for fd in ds.file if fd.options.HasExtension(nas.MODULE)
            for m in fd.message_type}


def host(f):
    o = f.options
    if o.HasExtension(core.BITS):
        return ('bool' if f.type == f.TYPE_BOOL else 'uint', o.Extensions[core.BITS])
    if o.HasExtension(core.OCTET_STRING):
        return 'octets', 8*o.Extensions[core.OCTET_STRING].SIZE.FIXED
    return 'bits', o.Extensions[core.BIT_STRING].SIZE.FIXED


def locations(m, lib):
    # Predict local fixed-prefix positions WITHOUT consuming any position
    # hints. A dynamic region, guard, gap of unknown size or choice stops us.
    fixed = set()
    if m.options.HasExtension(nas.STRUCTURE):
        for reg in m.options.Extensions[nas.STRUCTURE].fixed_bit_regions:
            start = 8*(reg.bit_octet-1)+8-reg.bit_msb
            fixed.update(range(start, start+reg.bit_width))
    pos = 0
    result = {}
    for f in m.field:
        if (f.HasField('oneof_index') or f.label == f.LABEL_REPEATED or
                any(f.options.HasExtension(e) for e in (nas.M, nas.C, nas.O))):
            break
        p = options(f)
        if p.variable_position or p.format or p.encoding_order:
            break
        w = host(lib[child(f)])[1] if child(f) in lib else p.bit_width
        while pos in fixed:
            pos += 1
        if not w or any(b in fixed for b in range(pos, pos+w)):
            break
        result[f.name] = pos
        pos += w
    return result


def at(p):
    return 8*(p.bit_octet-1)+8-(p.bit_msb or 8)


def targets(ds, remaining):
    lib = library(ds)
    selected = {}
    anchors = {}
    for k,m in modules(ds).items():
        loc = locations(m,lib)
        ok = True
        for f in m.field:
            key = (k, f.name)
            p = options(f)
            if p.bit_octet:
                ok &= loc.get(f.name) == at(p)
                anchors[key] = (loc.get(f.name), at(p), ok)
            if key not in remaining or f.HasField('oneof_index') or f.label == f.LABEL_REPEATED:
                continue
            if set(facts(p)) - {'bit_width','value_min','value_max','bit_octet','bit_msb'}:
                continue
            if (p.bit_octet and not ok) or (p.bit_msb and not p.bit_octet):
                continue
            n = p.bit_width
            if n and f.type in (f.TYPE_UINT32, f.TYPE_UINT64):
                if p.value_min or (p.HasField('value_max') and p.value_max != (1<<n)-1):
                    continue
                selected[key] = 'UInt'+str(n)
            elif n and n%8 == 0 and f.type == f.TYPE_BYTES and not (p.HasField('value_min') or p.HasField('value_max')):
                selected[key] = 'Octets'+str(n//8)
            elif not n and child(f) in lib and p.bit_octet and not (p.HasField('value_min') or p.HasField('value_max')):
                selected[key] = child(f)
    return selected, anchors


def declaration(name):
    n = int(re.search(r'\d+',name)[0])
    if name.startswith('UInt'):
        t = 'uint32' if n<=32 else 'uint64'
        opt = '(codec.BITS) = '+str(n)
    else:
        t = 'bytes'
        opt = '(codec.'+('OCTET' if name.startswith('Octets') else 'BIT')+'_STRING).SIZE.FIXED = '+str(n)
    return 'message '+name+' {\n  option (codec.SEQUENCE) = true;\n  '+t+' value = 1 ['+opt+'];\n}\n'


def compile_shadow(out, selected, existing, order=None):
    # Whole source closure. Only change the selected type references and
    # remove whole annotations. No edits to M/C/O, enum or other options.
    seen = set()
    with TemporaryDirectory() as folder:
        root = Path(folder)/'src'
        shutil.copytree(out/'candidate/src',root)
        net = 0
        def product(match):
            k = match[1]
            def member(line):
                key = k, line[2]
                if key not in selected:
                    return line[0]
                assert key not in seen
                seen.add(key)
                return selected[key]+' '+line[2]+' = '+line[3]+';'
            result = re.sub(r'\b(\w+)\s+(\w+)\s*=\s*(\d+)\s*\[\s*\(COMPONENT\)\s*=\s*\{[^}]*\}\s*\]\s*;',member,match[0])
            if order and k in order:
                pattern = r'(?m)^  UInt4 (\w+) = \d+;$'
                lines = {x[1]:x[0] for x in re.finditer(pattern,result)}
                replacement = iter(lines[n] for n in order[k])
                assert len(lines)==len(order[k])
                result = re.sub(pattern,lambda _:next(replacement),result)
            return result
        for path in root.glob('nas_*.proto'):
            s = path.read_text()
            updated = re.sub(r'(?ms)^message (\w+) \{.*?^}',product,s)
            net += len(s)-len(updated)
            path.write_text(updated)
        assert seen==set(selected),set(selected)-seen
        # Bit3/Bit4/Bit8/Bit64 serve as independent unit and padding controls.
        controls = {'Bit3','Bit4','Bit8','Bit64'}
        additions = sorted(set(selected.values())-set(existing)-{'bytes'})
        common = root/'common/types.proto'
        extra = ''.join('\n'+declaration(n) for n in additions)
        common.write_text(common.read_text()+extra+''.join('\n'+declaration(n) for n in sorted(controls)))
        sources = sorted(str(p.relative_to(root)) for p in root.rglob('*.proto'))
        assert len(sources)==69
        subprocess.run(['protoc','-I.', '-I'+str(Path(shutil.which('protoc')).resolve().parent.parent/'include'),
                        '--include_imports','--descriptor_set_out=../trial.pb','--python_out=..','--pyi_out=..',*sources],
                       cwd=root,check=True)
        ds = FileDescriptorSet.FromString((root.parent/'trial.pb').read_bytes())
        return ds, additions, len(extra), net-len(extra)


def image(kind,n,x):
    if kind=='uint':
        if not 0 <= x < (1<<n):
            return None
        return f'{x:0{n}b}'
    if len(x)!=(n+7)//8:
        return None
    data = ''.join(f'{b:08b}' for b in x)
    if '1' in data[n:]:
        return None
    return data[:n]


def inverse(kind,n,bits):
    if len(bits)<n:
        return None
    word = int(bits[:n],2)
    return word if kind=='uint' else (word<<(-n%8)).to_bytes((n+7)//8,'big')


def check_slot(k,f,wrapped,lib,a,b,cost):
    t,n = host(lib[child(wrapped)])
    p = options(f)
    assert p.bit_width == n
    assert not wrapped.options.HasExtension(nas.COMPONENT)
    assert a.DESCRIPTOR.fields_by_name[f.name].has_presence
    assert b.DESCRIPTOR.fields_by_name[f.name].has_presence
    assert not a().HasField(f.name) and not b().HasField(f.name)
    empty = b()
    getattr(empty,f.name).SetInParent()
    empty = b.FromString(empty.SerializeToString())
    assert empty.HasField(f.name) and not getattr(empty,f.name).HasField('value')
    cost['new_empty_wrapper_states'] += 1
    if t=='uint':
        xs = list(range(1<<n)) if n<=12 else [0,1,(1<<n)-1]+[1<<i for i in range(n)]
        assert image(t,n,-1) is None and image(t,n,1<<n) is None
    else:
        assert t=='octets' and n%8==0 and f.type==f.TYPE_BYTES
        xs = [bytes(n//8),bytes([255])*(n//8),bytes(range(n//8))]
        xs += [(1<<i).to_bytes(n//8,'big') for i in range(n)]
        assert image(t,n,bytes(n//8-1)) is None and image(t,n,bytes(n//8+1)) is None
    cost['invalid_values'] += 2
    for x in xs:
        original = a(**{f.name:x})
        alternative = b()
        getattr(alternative,f.name).value = x
        original = a.FromString(original.SerializeToString())
        alternative = b.FromString(alternative.SerializeToString())
        assert original.HasField(f.name) and getattr(alternative,f.name).HasField('value')
        old = getattr(original,f.name)
        ref = int.from_bytes(old,'big') if isinstance(old,bytes) else old
        actual = image(t,n,getattr(alternative,f.name).value)
        assert len(actual)==p.bit_width and int(actual,2)==ref
        assert inverse(t,n,actual+'101')==old
        assert inverse(t,n,actual[:-1]) is None
        cost['slot_roundtrips'] += 1
    for cut in range(n):
        assert inverse(t,n,'1'*cut) is None
        cost['short_slots'] += 1


def bit_controls(lib):
    for n in (3,4,8,64):
        t,w = host(lib['Bit'+str(n)])
        assert (t,w)==('bits',n)
        for x in range(1<<n) if n<=8 else [0,1,1<<63,(1<<64)-1]:
            v = (x<<(-n%8)).to_bytes((n+7)//8,'big')
            out = image(t,n,v)
            assert out == image('uint',n,x) and inverse(t,n,out)==v
            if n%8:
                assert image(t,n,v[:-1]+bytes([v[-1]|1])) is None
    assert image('bits',4,b'\xa0')=='1010' and image('bits',4,b'\x0a') is None
    assert image('uint',4,10)=='1010' and image('uint',4,0xa0) is None


def chains(k,m,alt,lib,chosen,cost):
    # Reference places fields by source coordinates. Trial is a cursor
    # walk over the recompiled types. Compare isolated fully fixed prefixes.
    loc = locations(alt,lib)
    spans = []
    pos = 0
    fixed = set()
    if m.options.HasExtension(nas.STRUCTURE):
        for r in m.options.Extensions[nas.STRUCTURE].fixed_bit_regions:
            begin = 8*(r.bit_octet-1)+8-r.bit_msb
            fixed.update(range(begin,begin+r.bit_width))
    for f,g in zip(m.field,alt.field):
        if f.name not in loc:
            break
        p = options(f)
        while pos in fixed:
            pos += 1
        if p.bit_octet and at(p)!=pos:
            break
        n = p.bit_width or host(lib[child(f)])[1]
        assert loc[g.name]==pos
        spans.append((pos,n,(k,f.name) in chosen))
        pos += n
    if len(spans)<2 or not any(x[2] for x in spans):
        return
    cost['prefixes'] += 1
    for hot in [None]+[b for start,n,_ in spans for b in range(start,start+n)]:
        src = 0 if hot is None else 1<<(pos-1-hot)
        stream = ''
        for start,n,_ in spans:
            stream += '0'*(start-len(stream))
            val = (src>>(pos-start-n)) & ((1<<n)-1)
            stream += image('uint',n,val)
        assert int(stream,2)==src
        for start,n,_ in spans:
            assert inverse('uint',n,stream[start:]) == ((src>>(pos-start-n))&((1<<n)-1))
        cost['prefix_vectors'] += 1


def groups(types,remaining,cost):
    rows = []
    for k,m in types.items():
        for idx,one in enumerate(m.oneof_decl):
            arms = [f for f in m.field if f.HasField('oneof_index') and f.oneof_index==idx]
            group = [f for f in arms if (k,f.name) in remaining]
            if not group:
                continue
            ps = [options(f) for f in group]
            if any(p.discriminator_source_kind for p in ps):
                src = [(p.discriminator_source_kind,p.discriminator_source_message,
                        p.discriminator_source_field) for p in ps]
                common = len(set(src))==1 and len(arms)==len(group)
                tags = [(p.discriminator,f.name) for p,f in zip(ps,group) if p.HasField('discriminator')]
                assert len(dict(tags))==len(tags) and all(0<=d<256 for d,_ in tags)
                if common:
                    cost['single_scope_groups'] += 1
                    cost['shared_source_parameters'] += (len(ps)-1)*sum(
                        len(set(facts(p)) & {'discriminator_source_kind','discriminator_source_message',
                                              'discriminator_source_field'}) for p in ps[:1])
                if tags:
                    for code in range(256):
                        prior = [f.name for f,p in zip(group,ps) if p.HasField('discriminator') and p.discriminator==code]
                        assert prior==([dict(tags)[code]] if code in dict(tags) else [])
                        cost['key_domain_probes'] += 1
                    cost['explicit_keys'] += len(tags)
                    for value,name in tags:
                        assert dict((n,d) for d,n in tags)[name]==value
                cost['unkeyed_arms'] += len(group)-len(tags)
                kind = 'selector'
                keys = len(tags)
            else:
                kind = 'envelope'
                common = False
                keys = sum(p.HasField('iei') for p in ps)
            repeated_hosts = Counter(child(f) or str(f.type) for f in group)
            rows.append(dict(owner=k,group=one.name,kind=kind,members=len(arms),sites=len(group),
                             common_source=common,keys=keys,
                             reused_host_sites=sum(n for n in repeated_hosts.values() if n>1)))
    return rows


def lists(types,remaining,cost):
    rows = []
    prefixes = set()
    for k,m in types.items():
        for idx,f in enumerate(m.field):
            p = options(f)
            if (k,f.name) not in remaining or not p.count_source_field:
                continue
            lead = fields(m)[p.count_source_field]
            q = options(lead)
            n = q.bit_width
            adjacent = idx>0 and m.field[idx-1].name==lead.name
            internal = (k,lead.name) in remaining
            if internal:
                assert (k,lead.name) not in prefixes
                prefixes.add((k,lead.name))
            if not internal:
                why = 'conditional-source'
            elif not adjacent:
                why = 'separated'
            elif not n:
                why = 'missing-width'
            else:
                assert q.value_source=='derived' and n<=16
                assert f.label==f.LABEL_REPEATED
                why = 'local-pair'
                lo = max(q.value_min,int(bool(p.repetition)))
                hi = q.value_max if q.HasField('value_max') else (1<<n)-1
                for x in range(-1,(1<<n)+1):
                    ref = (0<=x<(1<<n) and q.value_min<=x and
                           (not q.HasField('value_max') or x<=q.value_max) and (not p.repetition or x>0))
                    assert ref == (lo<=x<=hi)
                    cost['count_domains'] += 1
                    if ref:
                        bits = image('uint',n,x)
                        assert inverse('uint',n,bits+'101')==x
                        cost['count_words'] += 1
                if p.repetition and q.value_min>0:
                    cost['duplicate_lower_bounds'] += 1
            cost[why] += 1
            rows.append(dict(owner=k,count=lead.name,member=f.name,adjacent=adjacent,internal=internal,
                             width=n or '',required=bool(p.repetition),screen=why))
    return rows,prefixes



def final_bytes(types,labels,cost):
    # Hypothesis only: the penultimate derived value prefixes exactly the
    # final bytes. Do not infer the target from an identifier or comment.
    reports = []
    for k,m in types.items():
        if len(m.field)<2:
            continue
        f,g = m.field[-2:]
        if labels.get((k,f.name))!='other-derived' or g.type!=g.TYPE_BYTES:
            continue
        if any(x.HasField('oneof_index') or x.label==x.LABEL_REPEATED or
               x.options.HasExtension(nas.C) or x.options.HasExtension(nas.O) for x in (f,g)):
            continue
        p,q = options(f),options(g)
        if set(facts(q))-{'value_min','value_max'}:
            continue
        n = p.bit_width
        assert n in (8,16)
        lo = max(p.value_min,q.value_min)
        hi = min([2**n-1]+[a.value_max for a in (p,q) if a.HasField('value_max')])
        assert lo<=hi
        for length in range((1<<n)+1):
            ref = length<1<<n and all(a.value_min<=length and
                    (not a.HasField('value_max') or length<=a.value_max) for a in (p,q))
            assert ref==(lo<=length<=hi)
            cost['length_domain_checks'] += 1
        for length in sorted({lo,hi,(lo+hi)//2}):
            payload = bytes([69])*length
            old = length.to_bytes(n//8,'big')+payload
            prefix = image('uint',n,len(payload))
            assert int(prefix,2).to_bytes(n//8,'big')+payload==old
            # End is independent of the valid bytes that follow.
            def split(stream,end):
                if end<n//8:
                    return None
                size = int.from_bytes(stream[:n//8],'big')
                if not lo<=size<=hi or size>end-n//8:
                    return None
                return stream[n//8:n//8+size],n//8+size
            full = old+b'\xff\xaa'
            assert split(full,len(full))==(payload,len(old))
            assert split(full,len(old)-1) is None
            cost['length_frames'] += 1
        reports.append(dict(owner=k,source=f.name,target=g.name,width=n,low=lo,high=hi,
                            status='requires independent target and octet unit'))
    cost['terminal_bytes'] = len(reports)
    return reports

def audit(out,dest,entries):
    baseline = FileDescriptorSet.FromString((out/'candidate/gen/all.pb').read_bytes())
    with (dest/'components-all.csv').open() as fh:
        ledger = list(csv.DictReader(fh))
    rows = {(r['owner'],r['member']):r for r in ledger if r['local_candidate']=='retain'}
    assert len(rows)==521
    original,lib0 = modules(baseline),library(baseline)
    chosen,coords = targets(baseline,rows)
    trial,added,chars,net = compile_shadow(out,chosen,lib0)
    lib,types = library(trial),modules(trial)
    assert original.keys()==types.keys()
    bit_controls(lib)
    cost = Counter()
    counts = Counter(chosen.values())
    a,b = classes(baseline),classes(trial)
    labels = {}
    for k,m in original.items():
        t = types[k]
        assert len(m.field)==len(t.field)
        for f,g in zip(m.field,t.field):
            key = (k,f.name)
            assert f.name==g.name and f.number==g.number and f.label==g.label
            if key not in chosen:
                assert f==g
                assert pb_image(a[k],f)==pb_image(b[k],g)
                cost['unchanged_fields'] += 1
            else:
                assert not g.options.HasExtension(nas.COMPONENT)
                assert child(g)==chosen[key]
                if f.type==f.TYPE_MESSAGE:
                    assert child(f)==child(g)
                    assert pb_image(a[k],f)==pb_image(b[k],g)
                    labels[key]='ordered-existing'
                else:
                    check_slot(k,f,g,lib,a[k],b[k],cost)
                    labels[key]='unsigned' if child(g).startswith('UInt') else 'octet-projection'
            if key in rows:
                p = options(f)
                if key in coords:
                    pred,actual,ok = coords[key]
                    rows[key].update(predicted=pred,declared=actual,ordered=ok)
                    cost['coordinate_agree' if ok else 'coordinate_unknown' if pred is None else 'coordinate_review'] += 1
                if f.type==f.TYPE_ENUM and p.bit_width:
                    cost['enum_widths'] += 1
        chains(k,m,t,lib,chosen,cost)
    group_rows = groups(original,rows,cost)
    list_rows,prefixes = lists(original,rows,cost)
    save(dest,'residual-groups',group_rows)
    save(dest,'residual-counts',list_rows)
    for key,r in rows.items():
        f = fields(original[key[0]])[key[1]]
        p = options(f)
        if key in labels:
            continue
        if p.discriminator_source_kind:
            cat = 'choice'
        elif p.format:
            cat = 'frame'
        elif p.count_source_field:
            cat = 'counted-list'
        elif p.repetition:
            cat = 'other-list'
        elif key in prefixes:
            cat = 'count-source'
        elif p.value_source:
            cat = 'other-derived'
        elif p.decoder_only:
            cat = 'receive'
        elif f.type==f.TYPE_ENUM and p.bit_width:
            cat = 'enum'
        elif p.variable_position or p.bit_octet:
            cat = 'position'
        else:
            cat = 'domain'
        labels[key] = cat
    assert labels.keys()==rows.keys()
    for key,r in rows.items():
        r.update(route=labels[key],trial=chosen.get(key,''))
        for name in ('predicted','declared','ordered'):
            r.setdefault(name,'')

    paths = Counter()
    def walk(k,total):
        for f in types[k].field:
            key = k,f.name
            total['paths'] += 1
            if key in rows:
                total['residual'] += 1
            if key in chosen:
                total['trial'] += 1
            if child(f) in types:
                walk(child(f),total)
    reach = []
    for k,(n,_) in entries.items():
        hits = Counter()
        walk(k,hits)
        assert hits['paths']==n
        reach.append(dict(root=k,paths=n,residual=hits['residual'],trial=hits['trial'],
                          untested=hits['residual']-hits['trial']))
        paths.update(hits)
    assert paths['paths']==9238
    assert paths['trial']==sum(int(rows[key]['expanded']) for key in chosen)
    refined = rerun(out,baseline,chosen,Counter(),rows,reach,dest)
    print('Residual refined',dict(refined['validation']),flush=True)
    save(dest,'residual-lengths',final_bytes(original,labels,cost))
    rest = Counter(labels[key] for key,r in rows.items() if not r['refined_trial'])
    assert sum(rest.values())+refined['validation']['trial_sites']==521
    refined['outstanding'] = rest
    print('Residual outstanding',dict(rest),flush=True)
    save(dest,'residual-521',list(rows.values()))
    save(dest,'residual-reach',reach)
    cost['trial_roots'] = sum(r['trial']>0 for r in reach)
    cost['residual_roots'] = sum(r['residual']>0 for r in reach)
    cost['remaining_roots'] = sum(r['untested']>0 for r in reach)
    cost['trial_parameters'] = sum(len(json.loads(rows[key]['attributes'])) for key in chosen)
    cost['all_parameters'] = sum(len(json.loads(r['attributes'])) for r in rows.values())
    cost['shared_only'] = sum(n for typ,n in counts.items() if n>1 or typ in lib0)
    cost['remaining_components'] = sum(f.options.HasExtension(nas.COMPONENT) for m in types.values() for f in m.field)
    assert cost['remaining_components']==553-len(chosen)
    data = dict(routes=Counter(labels.values()),paths=paths,trial_types=counts,added=added,
                added_chars=chars,probes=cost,scope='local types and structure only, no Load or whole-codec equality')
    for name,v in data.items():
        print('Residual',name,dict(v) if isinstance(v,Counter) else v,flush=True)
    data['refined'] = refined
    (dest/'residual-summary.json').write_text(json.dumps(data,indent=2,sort_keys=True))

def streamlined(base,chosen):
    # Prefer an already fixed local product to introducing a wrapper. Test
    # reorder only for whole products of explicitly anchored nibbles.
    trial = dict(chosen)
    order = {}
    for k,m in modules(base).items():
        if len(m.field)==1 and m.options.HasExtension(nas.STRUCTURE):
            f = m.field[0]
            s = m.options.Extensions[nas.STRUCTURE]
            if (k,f.name) in trial and f.type==f.TYPE_BYTES and s.value_octets and not s.fixed_bit_regions:
                assert s.value_octets*8 == options(f).bit_width
                trial[k,f.name] = 'bytes'
        if not m.field or not all(f.type==f.TYPE_UINT32 and f.options.HasExtension(nas.COMPONENT)
                                  and set(facts(options(f))) <= {'bit_width','bit_octet','bit_msb'}
                                  and options(f).bit_width==4 and options(f).bit_octet for f in m.field):
            continue
        offsets = [at(options(f)) for f in m.field]
        if sorted(offsets)!=list(range(0,4*len(offsets),4)) or offsets==sorted(offsets):
            continue
        assert not m.oneof_decl and not m.options.HasExtension(nas.STRUCTURE)
        order[k] = [f.name for f in sorted(m.field,key=lambda f:at(options(f)))]
        for f in m.field:
            trial[k,f.name]='UInt4'
    return trial,order


def rerun(out,base,chosen,cost,rows,reach,dest):
    selected,order = streamlined(base,chosen)
    assert list(order)==['PlmnIdentity']
    trial,added,chars,net = compile_shadow(out,selected,library(base),order)
    old,new = modules(base),modules(trial)
    lib = library(trial)
    a,b = classes(base),classes(trial)
    cost['source_chars_saved'] = net
    cost['new_type_count'] = len(added)
    cost['new_type_chars'] = chars
    cost['trial_sites'] = len(selected)
    cost['trial_attributes'] = sum(len(json.loads(rows[key]['attributes'])) for key in selected)
    for k,m in old.items():
        assert fields(m).keys()==fields(new[k]).keys()
        for f in m.field:
            g = fields(new[k])[f.name]
            key = k,f.name
            assert g.number==f.number
            if key not in selected:
                assert f==g
                assert pb_image(a[k],f)==pb_image(b[k],g)
                continue
            assert not g.options.HasExtension(nas.COMPONENT)
            if selected[key]=='bytes':
                assert g.type==g.TYPE_BYTES and pb_image(a[k],f)==pb_image(b[k],g)
                n = new[k].options.Extensions[nas.STRUCTURE].value_octets
                assert n*8==options(f).bit_width
                cost['bare_structures'] += 1
                for length in (0,n-1,n,n+1):
                    value = bytes(range(length))
                    x = a[k](**{f.name:value})
                    y = b[k](**{f.name:value})
                    assert x.SerializeToString()==y.SerializeToString()
                    assert (len(value)*8==options(f).bit_width)==(length==n)
                    assert (image('octets',n*8,value) is not None)==(length==n)
                    cost['bare_length_cases'] += 1
                for i in range(n*8):
                    value = (1<<i).to_bytes(n,'big')
                    assert inverse('octets',n*8,image('octets',n*8,value))==value
                    cost['bare_vectors'] += 1
            else:
                assert child(g)==selected[key]
                check_slot(k,f,g,lib,a[k],b[k],cost)
        if k not in order:
            assert [f.name for f in m.field]==[g.name for g in new[k].field]
            chains(k,m,new[k],lib,selected,cost)
        else:
            assert order[k]==[g.name for g in new[k].field]
            assert order[k][0]!=m.field[0].name
            for pair in range(3):
                for byte in range(256):
                    raw = byte<<(8*(2-pair))
                    ref = {f.name:(raw>>(20-at(options(f))))&15 for f in m.field}
                    obj = b[k]()
                    for g in new[k].field:
                        getattr(obj,g.name).value = ref[g.name]
                    obj = b[k].FromString(obj.SerializeToString())
                    data = ''.join(image('uint',4,getattr(obj,g.name).value) for g in new[k].field)
                    assert int(data,2)==raw
                    assert {g.name:inverse('uint',4,data[4*i:]) for i,g in enumerate(new[k].field)}==ref
                    cost['nibble_pairs'] += 1
    chosen_types = Counter(selected.values())
    cost['shared_sites'] = sum(n for name,n in chosen_types.items() if name not in added or n>1)
    cost['remaining_expanded'] = sum(int(r['expanded']) for key,r in rows.items() if key not in selected)
    cost['trial_expanded'] = sum(int(rows[key]['expanded']) for key in selected)
    cost['still_annotated'] = sum(f.options.HasExtension(nas.COMPONENT) for m in new.values() for f in m.field)
    assert cost['still_annotated']==553-len(selected)
    # Check the actual graph after erasing everything else. This is NOT a
    # positive NAS oracle. Two different required facts still collide.
    from component_audit import erase
    from copy import deepcopy
    stripped = erase(trial)
    z = classes(stripped)
    assert all(not f.options.HasExtension(nas.COMPONENT) for m in modules(stripped).values() for f in m.field)
    for k,m in new.items():
        for f in m.field:
            assert pb_image(b[k],f)==pb_image(z[k],f)
            cost['zero_pb_images'] += 1
    for k,attr in [('QosAddFilters','value_min'),('DownlinkAdditionalParameter','format')]:
        mutated = deepcopy(trial)
        member = fields(modules(mutated)[k])['count' if attr=='value_min' else 'qos_rules']
        p = options(member)
        if attr=='value_min':
            assert p.value_min==1
            p.value_min = 0
        else:
            assert p.format==nas.TLV_E
            p.format = nas.TLV
        assert mutated!=trial and erase(mutated)==stripped
        cost['surviving_collisions'] += 1
    def visit(k):
        sites = 0
        for f in new[k].field:
            sites += int((k,f.name) in selected)
            if child(f) in new:
                sites += visit(child(f))
        return sites
    for r in reach:
        n = visit(r['root'])
        r['refined_trial'] = n
        r['refined_outstanding'] = r['residual']-n
        cost['trial_roots'] += n>0
        cost['outstanding_roots'] += r['residual']>n
    assert sum(r['refined_trial'] for r in reach)==cost['trial_expanded']
    for key,r in rows.items():
        r['refined_trial'] = selected.get(key,'')
        r['prior_order_changed'] = key[0] in order
    from relations import audit as check_relations
    check_relations(trial,rows,reach,dest)
    print('Residual refined types',dict(chosen_types),flush=True)
    return dict(types=chosen_types,added=added,order=order,validation=cost)
