"""Compare the entire F business graph to the existing ledger, then compile G through L."""
import csv
import json
import re
import subprocess
import sys
from pathlib import Path
from collections import Counter
from google.protobuf import descriptor_pb2 as pb

root=Path(sys.argv[1])
old=root/'trials'/'extent'/'F'
src=Path(__file__).parent/'preview-f'
out=root/'trials'/'nested'
out.mkdir()
sys.path.insert(0,str(old/'bindings'))
import nas_ies_pb2 as ie
import nas_options_pb2 as o


def ds(folder):
    return {f.name:f for f in pb.FileDescriptorSet.FromString(
        (folder/'bindings'/'nas.pb').read_bytes()).file}


def role(f):
    m=f.message_type
    if m and not m.fields:
        for e in m.enum_types:
            if e.name in ('Length','ItemLength','Selector','Count'):
                return e.name,e.values_by_name['BITS'].number
    return '',0


def inventory():
    # Validate the old graph before joining its paths and historical evidence.
    a,b=ds(root),ds(old)
    def graph(files):
        rows={}
        for name in ['nas.proto','nas_ies.proto']:
            for m in files[name].message_type:
                if name=='nas_ies.proto' and m.name not in old_names:
                    continue
                for f in m.field:
                    f.ClearField('options')
                rows[m.name]=([x.SerializeToString() for x in m.field],
                              [x.SerializeToString() for x in m.oneof_decl])
        return rows
    old_names={m.name for m in a['nas_ies.proto'].message_type}
    assert graph(a)==graph(b) and len(graph(b))==488
    records={}
    for name in ['messages','lengths','counts','selectors','lists','review-numeric']:
        with (root/'review'/('boundary-'+name+'.csv')).open() as file:
            rows=list(csv.DictReader(file))
            records[name]={(r['owner'],r['field']):r for r in rows}
            assert len(rows)==len(records[name])
        if name=='messages':
            assert a['nas.proto'].name==b['nas.proto'].name
    markers={}
    sites=Counter()
    lists=set()
    numbers=[]
    actions={}
    moves={}
    for owner in ie.DESCRIPTOR.message_types_by_name.values():
        if owner.name not in old_names:
            continue
        fields=list(owner.fields)
        for i,f in enumerate(fields):
            key=owner.name,f.name
            family,bits=role(f)
            if f.is_repeated:
                lists.add(key)
            if family=='Count':
                r=records['counts'][key]
                target=next(z for z in fields[i+1:] if z.is_repeated)
                assert target.name==r['target'] and bits==int(r['bits'])
                markers[key]='counts'
                actions[key]='measure physical entries; keep count'
            elif family=='Selector':
                markers[key]='selectors'
                actions[key]='retain tag or selector'
            elif family:
                markers[key]='lengths'
                r=records['lengths'][key]
                span=fields[i+1:i+2] if family=='ItemLength' else fields[i+1:]
                assert bits==int(r['bits']) and r['family']==family
                if bits==4:
                    span=span[1:]
                assert [z.name for z in span]==r['target'].split()
                if bits not in (8,16):
                    actions[key]='keep nonstandard width'
                elif len(span)!=1 or span[0].containing_oneof:
                    actions[key]='keep composite scope'
                elif f.GetOptions().ListFields() or span[0].GetOptions().ListFields():
                    actions[key]='keep independent presence'
                else:
                    fmt='LV' if bits==8 else 'LV_E'
                    t=span[0]
                    from google.protobuf import message_factory
                    obj=message_factory.GetMessageClass(owner)()
                    assert not obj.HasField(f.name)
                    getattr(obj,f.name).SetInParent()
                    assert type(obj).FromString(obj.SerializeToString()).HasField(f.name)
                    moves[key]=(f,t,fmt)
                    actions[key]=fmt+(' on entire list' if t.is_repeated else ' on field')
                    sites[r['scope']]+=1
            else:
                numbers.append((key,'list' if f.is_repeated else 'component'))
    for name in ['counts','lengths','selectors']:
        assert {k for k,v in markers.items() if v==name}==set(records[name])
    assert lists==set(records['lists']) and len(markers)==138
    assert len(markers)+len(numbers)==2134-670
    counts=Counter()
    routes=[]
    for m in b['nas.proto'].message_type:
        for f in m.field:
            # Use the actual preview descriptors, not the legacy message conditions.
            import nas_pb2
            field=nas_pb2.DESCRIPTOR.message_types_by_name[m.name].fields_by_number[f.number]
            opts=field.GetOptions()
            ext,=[z for z in (o.M,o.C,o.O) if opts.HasExtension(z)]
            v=opts.Extensions[ext]
            fmt=o.NasIeFormat.Name(v.format) if v.HasField('format') else 'receive-only'
            r=records['messages'][m.name,f.name]
            assert r['format']==fmt and r['role']==ext.name
            counts[fmt]+=1
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        if m.name not in old_names:
            continue
        for f in m.fields:
            key=m.name,f.name
            category=markers.get(key,'lists' if f.is_repeated else 'component')
            row=records.get(category,{}).get(key,{})
            routes.append([*key,f.number,category,row.get('scope',''),row.get('target',''),
                           actions.get(key,'preserve'),row.get('paths',''),row.get('old_check',''),
                           row.get('items',''),row.get('table',''),row.get('count',''),
                           key in records['review-numeric']])
    with (out/'fields.csv').open('w',newline='') as file:
        w=csv.writer(file)
        w.writerow('owner field number category scope targets decision paths history item_L table_L count numeric_review'.split())
        w.writerows(routes)
    stats=dict(moved=len(moves),scopes=sites,formats=counts,paths=sum(int(records['lengths'][k]['paths']) for k in moves),
               prior=Counter(records['lengths'][k]['old_check'] for k in moves),
               bits=Counter(role(v[0])[1] for v in moves.values()),fields=len(routes),
               preserved_markers=len(markers)-len(moves))
    print('Nested inventory',stats,flush=True)
    return moves,stats


def replace(text,moves):
    lines=text.splitlines()
    owner=None
    seen=set()
    targets={(k[0],v[1].number):v for k,v in moves.items()}
    prefixes={(k[0],v[0].number):k for k,v in moves.items()}
    for i,line in enumerate(lines):
        if line.startswith('message '):
            owner=line.split()[1]
        if line=='}':
            owner=None
        m=re.match(r'^  (?:repeated )?(?:[\w.]+) (\w+) = (\d+);(.*)$',line)
        if not m:
            continue
        key=owner,int(m[2])
        if key in prefixes:
            oldkey=prefixes[key]
            assert m[1]==oldkey[1]
            lines[i]='  reserved '+m[2]+';'+m[3]
            seen.add(oldkey)
        elif key in targets:
            f,t,fmt=targets[key]
            assert t.name==m[1]
            lines[i]=line.replace(';',' [(M) = {format: '+fmt+'}];',1)
            seen.add(key)
    assert len(seen)==len(moves)*2,(set(moves)-seen,set(targets)-seen)
    return '\n'.join(lines)+'\n'


def build(name,body):
    dest=out/name
    work=dest/'source'
    work.mkdir(parents=True)
    (dest/'bindings').mkdir()
    files=sorted(src.glob('*.proto'))
    for p in files:
        (work/p.name).write_text(body if p.name=='nas_ies.proto' else p.read_text())
    subprocess.run(['protoc','-I.',sys.argv[2],'--include_imports','--descriptor_set_out=../bindings/nas.pb',
                    '--python_out=../bindings','--pyi_out=../bindings',*[p.name for p in files]],cwd=work,check=True)
    return [sum(p.stat().st_size for p in work.glob('*.proto')),(dest/'bindings'/'nas.pb').stat().st_size]


def compare(moves):
    a,b=ds(old),ds(out/'G')
    for name,file in a.items():
        if name!='nas_ies.proto':
            assert file==b[name],name
    new=b['nas_ies.proto']
    for (owner,_),(f,t,fmt) in moves.items():
        m,=[z for z in new.message_type if z.name==owner]
        target,=[z for z in m.field if z.number==t.number]
        assert target.options.Extensions[o.M].format==o.NasIeFormat.Value(fmt)
        target.ClearField('options')
        assert not any(z.number==f.number for z in m.field)
        assert any(z.start<=f.number<z.end for z in m.reserved_range)
    for m in a['nas_ies.proto'].message_type:
        for i in reversed(range(len(m.field))):
            if (m.name,m.field[i].name) in moves:
                del m.field[i]
    for m in new.message_type:
        keep=[z for z in m.reserved_range if not any(k[0]==m.name and f.number==z.start and
              z.end==z.start+1 for k,(f,_,_) in moves.items())]
        del m.reserved_range[:]
        m.reserved_range.extend(keep)
    assert new==a['nas_ies.proto']


def shared_wrappers(h,product_name):
    # Compare complete signatures including field numbers, options and reservations.
    # Only the isolated trial considers folding value wrappers of this product type.
    messages=ds(out/'H')['nas_ies.proto'].message_type
    typed={m.name for m in messages if m.options.HasExtension(ie.TYPE_CONSTRAINT)}
    groups={}
    for m in messages:
        if len(m.field)!=1 or m.field[0].type_name.split('.')[-1] not in typed:
            continue
        f=m.field[0]
        if not f.options.HasExtension(o.M) or f.options.Extensions[o.M].format!=o.LV:
            continue
        key=pb.DescriptorProto()
        key.CopyFrom(m)
        key.ClearField('name')
        groups.setdefault(key.SerializeToString(deterministic=True),[]).append(m.name)
    pairs=[names for names in groups.values() if len(names)>1]
    assert len(pairs)==2 and all(len(p)==2 for p in pairs)
    changes=[]
    for a,b in pairs:
        m,=[x for x in messages if x.name==a]
        name=product_name if m.field[0].options.HasExtension(ie.CONSTRAINT) else a
        h,n=re.subn(r'(?ms)^message '+b+r' \{.*?^\}\n\n','',h)
        assert n==1
        h=re.sub(r'\b(?:'+a+'|'+b+r')\b',name,h)
        changes.append((a,b,name))
    return h,changes


def check_fold(changes):
    before=ds(out/'H')['nas_ies.proto']
    after=ds(out/'J')['nas_ies.proto']
    for a,b,name in changes:
        other,=[m for m in before.message_type if m.name==b]
        before.message_type.remove(other)
        for m in before.message_type:
            if m.name==a:
                m.name=name
            for f in m.field:
                if f.type_name.split('.')[-1] in (a,b):
                    f.type_name=f.type_name.rsplit('.',1)[0]+'.'+name
    assert before==after


def direct_arms(text,block):
    from protobuf_author import keymap
    owner=block.split()[1]
    desc=ie.DESCRIPTOR.message_types_by_name[owner]
    group,=desc.oneofs
    keys=keymap(desc,group)
    witness=[]
    for arm in group.fields:
        if arm.name not in keys:
            continue
        wrapper=arm.message_type
        fields=wrapper.fields
        assert role(fields[0])[0]=='Selector'
        bits=role(fields[0])[1]
        length=0 if len(fields)==2 else role(fields[1])[1]//8
        witness.append([arm.name,keys[arm.name],bits,length,fields[-1].message_type.full_name])
        text,n=re.subn(r'(?ms)^message '+wrapper.name+r' \{.*?^\}\n*','',text)
        assert n==1
    text,n=re.subn(r'(?ms)^message '+owner+r' \{.*?^\}',lambda _:block,text)
    assert n==1 and len(witness)==7
    return text,witness


def lift(text,single_use=False):
    # Only a leading unconditional L over the whole product, all uses singular.
    # Use the F graph, then verify the actual delta against compiled K below.
    import nas_pb2
    refs={}
    for mod in (ie,nas_pb2):
        for m in mod.DESCRIPTOR.message_types_by_name.values():
            for f in m.fields:
                if f.message_type:
                    refs.setdefault(f.message_type.full_name,[]).append(f)
    rows=[]
    for m in ie.DESCRIPTOR.message_types_by_name.values():
        if len(m.fields)<3:
            continue
        lead=m.fields[0]
        kind,bits=role(lead)
        if kind!='Length' or bits not in (8,16) or lead.GetOptions().ListFields():
            continue
        uses=refs.get(m.full_name,[])
        if not uses or any(f.is_repeated or f.file!=ie.DESCRIPTOR for f in uses):
            continue
        if single_use and len(uses)!=1:
            continue
        fmt='LV' if bits==8 else 'LV_E'
        text,n=re.subn(r'(?m)^  \w+ '+lead.name+r' = '+str(lead.number)+r';',
                       '  reserved '+str(lead.number)+';',text)
        assert n==1
        for f in uses:
            conditional=f.GetOptions().HasExtension(o.C)
            assert len(f.GetOptions().ListFields())==int(conditional)
            marker='C' if conditional else 'M'
            field=m.name+' '+f.name+' = '+str(f.number)
            old=field+(' [(C) = {}]' if conditional else '')+';'
            new=field+' [('+marker+') = {format: '+fmt+'}];'
            assert text.count(old)==1
            text=text.replace(old,new)
            rows.append([f.containing_type.name,f.number,m.name,lead.number,marker,fmt])
    assert (len(rows),len({r[2] for r in rows}))==((2,2) if single_use else (4,3))
    print('Nested singular',rows,flush=True)
    return text,rows


def compare_lift(rows,name):
    before=ds(out/'K')['nas_ies.proto']
    after=ds(out/name)['nas_ies.proto']
    old={m.name:m for m in before.message_type}
    new={m.name:m for m in after.message_type}
    for owner,num,target,prefix,marker,fmt in rows:
        f,=[x for x in new[owner].field if x.number==num]
        ref,=[x for x in old[owner].field if x.number==num]
        assert f.type_name.split('.')[-1]==target and f.label!=f.LABEL_REPEATED
        assert f.options.Extensions[getattr(o,marker)].format==o.NasIeFormat.Value(fmt)
        f.options.Extensions[getattr(o,marker)].ClearField('format')
        if marker=='M':
            f.options.ClearExtension(o.M)
            if not f.options.ListFields():
                f.ClearField('options')
        assert f==ref
    for target,prefix in {(r[2],r[3]) for r in rows}:
        assert old[target].field[0].number==prefix
        del old[target].field[0]
        old[target].reserved_range.add(start=prefix,end=prefix+1)
    assert before==after


def main():
    moves,stats=inventory()
    doc=Path('examples/NAS-Protobuf/nested-review.md').read_text()
    sample,=re.findall(r'^```protobuf\n(.*?)\n```',doc,re.M|re.S)
    blocks,common,arms=re.findall(r'^~~~protobuf\n(.*?)\n~~~',doc,re.M|re.S)
    original=(src/'nas_ies.proto').read_text()
    lines=original.splitlines()
    positions=re.findall(r'^\| \[(\w+)\.(\w+)\]\(.*?/preview-f/nas_ies.proto#L(\d+)\) \| (\w+) \|',doc,re.M)
    assert len(positions)==len({r[2] for r in positions})==138
    for owner,field,line,marker in positions:
        f=ie.DESCRIPTOR.message_types_by_name[owner].fields_by_name[field]
        assert f.message_type.name==marker and role(f)[0]
        assert lines[int(line)-1].strip().startswith(marker+' '+field+' = '+str(f.number))
    g=replace(original,moves)
    assert sample in re.sub(r'  //.*','',g)
    h=g
    for block in blocks.split('\n\n'):
        h,n=re.subn(r'(?ms)^message '+block.split()[1]+r' \{.*?^\}',lambda _:block,h)
        assert n==1
    stats['costs']={'F':[sum(p.stat().st_size for p in src.glob('*.proto')),(old/'bindings'/'nas.pb').stat().st_size],
                    'G':build('G',g),'H':build('H',h)}
    compare(moves)
    j,changes=shared_wrappers(h,common.split()[1])
    assert common in j
    stats['costs']['J']=build('J',j)
    check_fold(changes)
    k,stats['tag_oracle']=direct_arms(j,arms)
    stats['costs']['K']=build('K',k)
    last,stats['singular']=lift(k)
    stats['costs']['L']=build('L',last)
    compare_lift(stats['singular'],'L')
    picked,stats['single_use']=lift(k,single_use=True)
    stats['costs']['review']=build('review',picked)
    compare_lift(stats['single_use'],'review')
    assert stats['costs']['review'][0]==232232 and stats['costs']['L'][0]==232249
    stats['reserves']=sum(len(l.split(';')[0])+1 for l in g.splitlines() if l.startswith('  reserved '))-sum(
        len(l.split(';')[0])+1 for l in original.splitlines() if l.startswith('  reserved '))
    print('Nested folds',changes,flush=True)
    print('Nested costs',stats['costs'],flush=True)
    stats['examples']=[[a,b,f.number,t.name,t.number,fmt] for (a,b),(f,t,fmt) in moves.items()]
    (out/'summary.json').write_text(json.dumps(stats,indent=2))
    for variant in ['G','H','J','K','L','review']:
        subprocess.run([sys.executable,'-B',str(Path(__file__).with_name('nested_probe.py')),
                        str(out/variant),str(old)],check=True,timeout=100)


if __name__=='__main__':
    main()
