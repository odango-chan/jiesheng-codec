"""Isolated NAS source study. Nothing here is linked to the codec.

Build values from NAS.asn before the historical descriptor is even compiled.
The comparison reads the historical graph only as an oracle.
"""
from collections import Counter
import csv
import json
from pathlib import Path
import re
import subprocess
import sys

import asn1tools
from google.protobuf.descriptor_pb2 import FileDescriptorSet

source = Path('examples/NAS-ASN1/NAS.asn')
out = Path(sys.argv[1])
bindings = out/'bindings'
reports = out/'review'
for folder in [bindings,reports]:
    folder.mkdir(exist_ok=True)
module = asn1tools.parse_files(str(source))['JieshengNAS']
types = module['types']
products = {k:d for k,d in types.items() if d['type'] in ('SEQUENCE','CHOICE') and not d.get('parameters')}


def pb(name):
    return name.replace('-','_')


def table(name,rows):
    with (reports/(name+'.csv')).open('w',newline='') as stream:
        w=csv.DictWriter(stream,fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)


def slots(t):
    # Pure choices become one real PB oneof. Inline choices retain their names.
    for f in t['members']:
        if f['name'].startswith('spare-region-'):
            continue
        if t['type']=='CHOICE':
            yield 'alternative',f
        elif f['type']=='CHOICE':
            for g in f['members']:
                yield pb(f['name']),g
        else:
            yield '',f


def inner(f):
    if f['type']=='SEQUENCE OF':
        return f['element']
    if 'actual-parameters' in f:
        return f['actual-parameters'][0]
    return f


def storage(t):
    if t in ('OCTET STRING','BIT STRING'):
        return 'bytes'
    if t=='UTF8String':
        return 'string'
    if t=='BOOLEAN':
        return 'bool'
    if t=='INTEGER':
        return 'uint32'
    if t in products or types[t].get('named-numbers') or t=='Boolean' or re.fullmatch(r'(UInt|Bit)\d+',t):
        return t
    return 'uint32'


def project():
    lines = ['// Generated from NAS.asn. Value projection only. No transfer rules.',
             'edition = "2023";','package jiesheng.study.nas;','']
    for name,t in types.items():
        if t.get('parameters'):
            continue
        if 'named-numbers' in t:
            lines.append('enum '+name+' {')
            for item,code in t['named-numbers'].items():
                lines.append(f'  {pb(item).upper()} = {code};')
            lines.append('}\n')
        elif name=='Boolean' or re.fullmatch(r'(UInt|Bit)\d+',name):
            value = storage(t['type'])
            if value=='uint32' and t['restricted-to'][0][1]>2**32-1:
                value='uint64'
            lines.append(f'message {name} {{ {value} value = 1; }}')
    for name,t in products.items():
        lines.append('message '+name+' {')
        current = ''
        for i,(group,f) in enumerate(slots(t),1):
            if types.get(f['type'],{}).get('type')=='NULL':
                continue
            if group!=current:
                if current:
                    lines.append('  }')
                if group:
                    lines.append('  oneof '+group+' {')
                current=group
            prefix='repeated ' if f['type']=='SEQUENCE OF' else ''
            kind=storage(inner(f)['type'])
            lines.append(('    ' if group else '  ')+f'{prefix}{kind} {pb(f["name"])} = {i};')
        if current:
            lines.append('  }')
        lines.append('}\n')
    return '\n'.join(lines)


def dump():
    print('Native definitions',len(types),len(products),flush=True)
    data=project()
    assert not any(s in data for s in ('(COMPONENT)','option (','extend google','import "'))
    (bindings/'nas_values.proto').write_text(data)
    subprocess.run(['protoc','--python_out=.','--pyi_out=.','--descriptor_set_out=values.pb',
                    'nas_values.proto'],cwd=bindings,check=True)
    codec=asn1tools.compile_files(str(source),'uper')
    print('Native compiled',len(codec.types),flush=True)
    return codec


def catalog():
    sys.path.insert(0,str(out/'previous'))
    import nas_rc1_pb2 as nas
    fds=FileDescriptorSet.FromString((out/'previous/all.pb').read_bytes())
    originals={m.name:m for fd in fds.file if fd.options.HasExtension(nas.MODULE)
               for m in fd.message_type}
    return nas,originals


def compare():
    nas,old=catalog()
    assert set(products)==set(old),set(products)^set(old)
    s=Counter()
    rows=[]
    roots=set()
    graph={}
    for k,t in products.items():
        orig=old[k]
        if orig.options.HasExtension(nas.MESSAGE):
            roots.add(k)
        target={pb(f['name']):(g,f) for g,f in slots(t)}
        assert len(target)==len(orig.field) and set(target)=={f.name for f in orig.field},k
        graph[k]=[]
        ordered=list(target)
        s['reordered_products']+=ordered!=[f.name for f in orig.field]
        s['choices']+=len(orig.oneof_decl)
        s['pure_choices']+=t['type']=='CHOICE'
        s['fixed_regions']+=sum(f['size'][0][1] if f['name']=='spare-region-tail' else 1
                                for f in t['members'] if f['name'].startswith('spare-region-'))
        for i,f in enumerate(orig.field):
            group,g=target[f.name]
            base=inner(g)
            name=base['type']
            previous=f.type_name.split('.')[-1]
            assert (f.label==f.LABEL_REPEATED)==(g['type']=='SEQUENCE OF')
            assert bool(group)==f.HasField('oneof_index')
            if group:
                peers={p.name for p in orig.field if p.HasField('oneof_index') and p.oneof_index==f.oneof_index}
                assert peers=={n for n,(tag,_) in target.items() if tag==group}
                s['arms']+=1
            if previous in old:
                assert previous==name,(k,f.name,previous,name)
                graph[k].append(name)
            if types.get(name,{}).get('type')=='NULL':
                s['selector_slots']+=1
            elif f.type==f.TYPE_ENUM:
                assert previous==name
            if name in ('UInt64','UInt36'):
                assert f.type==f.TYPE_UINT64 or previous==name
            s['fields']+=1
            s['repeated']+=f.label==f.LABEL_REPEATED
            s['old_Component_sites']+=f.options.HasExtension(nas.COMPONENT)
            tag=g.get('tag',{})
            fmt=g['type'] if 'actual-parameters' in g else ''
            ext=next((e for e in (nas.M,nas.C,nas.O,nas.COMPONENT) if f.options.HasExtension(e)),None)
            p=f.options.Extensions[ext] if ext else nas.Component()
            if p.HasField('iei'):
                assert tag.get('number')==p.iei,(k,f.name,tag,p.iei)
                s['iei']+=1
            if p.HasField('discriminator'):
                assert tag.get('number')==p.discriminator,(k,f.name)
                s['explicit_selectors']+=1
            if p.format:
                family=nas.DESCRIPTOR.message_types_by_name['Component'].fields_by_name['format'].enum_type
                expected=family.values_by_number[p.format].name.replace('_','-')
                if expected=='V':
                    assert not fmt
                else:
                    assert fmt==('Wide' if p.iei_width_bits==16 else '')+expected+('4' if expected=='TV' and p.value_bits==4 else ''),(k,f.name,fmt,expected)
                s['formats']+=1
            if p.bit_width:
                width=None
                if name=='OCTET STRING':
                    width=base['size'][0]*8
                elif name=='Boolean':
                    width=1
                elif name in types and 'named-numbers' in types[name]:
                    width=types[name]['restricted-to'][0][1].bit_length()
                elif name not in products:
                    suffix=re.search(r'(\d+)$',name)
                    if suffix:
                        width=int(suffix[1])
                assert width==p.bit_width,(k,f.name,width,p.bit_width)
                s['widths']+=1
            rows.append(dict(owner=k,member=f.name,source_no=f.number,ordinal=ordered.index(f.name)+1,
                             host=previous or f.Type.Name(f.type),abstract_type=name,
                             choice=group,tag_class=tag.get('class',''),tag=tag.get('number',''),
                             envelope=fmt,old_annotation=f.options.HasExtension(nas.COMPONENT)))
    starts=set(graph)-{n for kids in graph.values() for n in kids}
    assert len(roots)==58 and len(starts-roots)==6
    def visit(k,stack):
        assert k not in stack
        return len(old[k].field)+sum(visit(n,stack|{k}) for n in graph[k])
    paths=[dict(name=k,kind='message' if k in roots else 'IE',paths=visit(k,set())) for k in sorted(roots|starts)]
    s['paths']=sum(r['paths'] for r in paths)
    s['messages']=len(roots)
    s['structures']=len(old)
    assert (s['paths'],s['fields'],s['repeated'],s['choices'],s['arms'],s['old_Component_sites'])==(9238,1973,100,39,183,553)
    assert s['selector_slots']==2
    s['projected_fields']=s['fields']-s['selector_slots']
    print('Native graph',dict(s),flush=True)
    table('members',rows)
    table('roots',paths)
    (reports/'graph.json').write_text(json.dumps(s,indent=2,sort_keys=True))

if __name__=='__main__':
    if '--compare' in sys.argv:
        compare()
    else:
        from native_cases import verify
        verify(dump(),types,products,bindings,reports)
