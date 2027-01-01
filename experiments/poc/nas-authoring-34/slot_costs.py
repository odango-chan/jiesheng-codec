"""Disposable Editions comparisons for #68. No compiler or runtime dependency."""
from collections import Counter, defaultdict
import json
from pathlib import Path
import re
import subprocess
import sys

import protobuf_author as base
from protobuf_author import (root, report, all_types, public, products, frames, kind,
                             basic, roots, opt, keymap, save)
from pb_witnesses import fragments

library=public.DESCRIPTOR.message_types_by_name
mode=sys.argv[2]
counts=Counter()
imports=defaultdict(list)
for k,m in all_types.items():
    for f in m.fields:
        imports[kind(f)].append((k,f))


def width(f):
    if f.containing_oneof or f.is_repeated or f.GetOptions().ListFields():
        return 0
    return basic(f).get('bits',0)


def profile(m):
    # A local product has independent constant atomic widths, no guard,
    # no nested values, a one-octet IE metadata bound and actual uses.
    if not m.GetOptions().HasExtension(opt.IE) or m.oneofs:
        return None
    ie=m.GetOptions().Extensions[opt.IE]
    if (ie.value_min_octets,ie.value_max_octets)!=(1,1):
        return None
    if not m.fields or not all(width(f) for f in m.fields):
        return None
    if not all(f.enum_type or re.fullmatch(r'Boolean|UInt\d+|Spare\d+',kind(f)) for f in m.fields):
        return None
    return ie


def anchor(k):
    # Only evidence from actual occurrences. The metadata alone does not
    # distinguish a nibble from a whole octet. No field-number gap is read.
    evidence=set()
    paired=[]
    for parent,f in imports[k]:
        data=f.GetOptions()
        role=next((e for e in (opt.M,opt.O,opt.C) if data.HasExtension(e)),None)
        if role:
            p=data.Extensions[role]
            if p.format==opt.TV and p.value_bits==4:
                evidence.add(4)
            elif p.format in (opt.TLV,opt.LV,opt.TLV_E,opt.LV_E):
                evidence.add(8)
            elif p.format==opt.V:
                paired.append((parent,f))
            else:
                return None
        elif parent in frames or grouped(all_types[parent]):
            fields=all_types[parent].fields
            if kind(fields[0])=='Selector4':
                evidence.add(4)
            elif kind(fields[1]).startswith('Length'):
                evidence.add(8)
            else:
                return None
        else:
            return None
    for parent,f in paired:
        # A final high nibble paired with the remaining V before a boundary.
        # Where both partners have TV4 evidence, reuse that binding.
        siblings=all_types[parent].fields
        if evidence=={4}:
            continue
        if f.index==0 or f.index+1<len(siblings) and not siblings[f.index+1].GetOptions().HasExtension(opt.O):
            return None
        high=siblings[f.index-1]
        if not high.GetOptions().HasExtension(opt.M) or high.GetOptions().Extensions[opt.M].format!=opt.V:
            return None
        if kind(high)=='UInt4' and high.GetOptions().Extensions[opt.M].wire_role==opt.SPARE:
            evidence.add(4)
        elif kind(high) in products:
            fields=products[kind(high)].fields
            if not all(width(y)>0 for y in fields) or sum(map(width,fields))!=4:
                return None
            evidence.add(4)
        else:
            return None
    return next(iter(evidence)) if len(evidence)==1 else None


def grouped(m):
    return (len(m.oneofs)==1 and len(m.fields)>3 and kind(m.fields[0]) in ('Selector8','Selector16')
            and kind(m.fields[1]) in ('Length8','Length16') and
            all(f.containing_oneof for f in list(m.fields)[2:]))


def reductions(original):
    out={}
    for k,m in products.items():
        if not profile(m):
            continue
        atoms=list(m.fields)
        if original:
            if not kind(atoms[0]).startswith('Spare'):
                continue
            atoms=atoms[1:]
        if not atoms or any(kind(a).startswith('Spare') for a in atoms):
            continue
        n=anchor(k)
        if not n:
            continue
        pad=n-sum(map(width,atoms))
        if 0<pad<n:
            if original:
                assert width(m.fields[0])==pad,k
            out[k]=(pad,n)
    return out


def enum_block(codes,indent='  '):
    if not codes:
        return ''
    lines=['enum ValueKey {','  VALUE_UNSPECIFIED = 0;']
    lines+=['  VALUE_'+n.upper()+' = '+str(v)+';' for n,v in sorted(codes.items(),key=lambda x:x[1])]
    return '\n'.join(indent+x for x in lines+['}'])+'\n'


def factor(text):
    # A sum of products with equal, immutable tag/length *widths* can
    # share those widths. Keys and payloads stay with real oneof arms.
    generated=[]
    for k,m in products.items():
        if len(m.oneofs)!=1 or not all(f.containing_oneof for f in m.fields):
            continue
        by_prefix=defaultdict(list)
        for f in m.fields:
            if kind(f) in frames:
                parts=all_types[kind(f)].fields
                if len(parts)==3:
                    by_prefix[tuple(map(kind,list(parts)[:2]))].append(f)
        groups={}
        for prefix,fs in by_prefix.items():
            # Combining separated runs changes declaration order (AA 0x50).
            # A run already using one frame has nothing to share.
            run=[]
            for f in fs:
                if run and f.index!=run[-1].index+1:
                    break
                run.append(f)
            if len({kind(f) for f in run})>1:
                groups[prefix]=run
        if not groups:
            continue
        assert m.oneofs[0].name=='value' and not m.GetOptions().ListFields()
        keys=keymap(m,m.oneofs[0])
        changes={}
        for (tag,length),arms in groups.items():
            t=k+('Short' if length=='Length8' else 'Extended')
            group_name='short_form' if length=='Length8' else 'extended_form'
            block='message '+t+' {\n'+enum_block({f.name:keys.pop(f.name) for f in arms})
            block+='  '+tag+' tag = 1;\n  '+length+' length = 2;\n  oneof value {\n'
            for i,f in enumerate(arms,3):
                child=kind(all_types[kind(f)].fields[-1])
                block+=f'    {child} {f.name} = {i};\n'
                changes[f.name]=None
            generated.append(block+'  }\n}\n')
            changes[arms[0].name]=(t,group_name)
        block='message '+k+' {\n'+enum_block(keys)+'  oneof value {\n'
        for f in m.fields:
            replacement=changes.get(f.name,(kind(f),f.name))
            if replacement:
                block+=f'    {replacement[0]} {replacement[1]} = {f.number};\n'
        text,n=re.subn('(?ms)^message '+k+r' \{.*?^}',lambda _:block+'  }\n}',text)
        assert n==1
    for k in frames:
        if len(re.findall(r'\b'+k+r'\b',text))==1:
            text=re.sub('(?m)^message '+k+r' \{[^\n]*\n','',text)
    return text+'\n'+'\n'.join(generated)


def trial(label,spares):
    path=root/'trials'/label
    src=path/'source'
    gen=path/'bindings'
    for d in [src,gen,path/'review']:
        d.mkdir(exist_ok=True,parents=True)
    for p in (root/'source').glob('*.proto'):
        text=p.read_text()
        eligible=fixed_octets() if label=='scalar' else {}
        if p.name=='nas_types.proto':
            for k in library:
                if not imports[k] or all(owner in eligible for owner,_ in imports[k]):
                    text=re.sub('(?m)^message '+k+r' .*\n','',text)
        if p.name=='nas_ies.proto':
            for k,n in eligible.items():
                start=text.index('message '+k+' {')
                end=text.index('\n}',start)
                line=text[start:end].replace('  Octets'+str(n)+' ','  bytes ')
                text=text[:start]+line+text[end:]
            for k in spares:
                start=text.index('message '+k+' {')
                line=text.index('  Spare',start)
                assert line<text.index('\n}',start)
                text=text[:line]+text[text.index('\n',line)+1:]
            if label=='share':
                text=factor(text)
        (src/p.name).write_text(text)
    subprocess.run(['protoc','-I.',sys.argv[3],'--python_out=../bindings','--pyi_out=../bindings',
                    '--include_imports','--descriptor_set_out=../bindings/nas.pb',
                    *sorted(f.name for f in src.glob('*.proto'))],cwd=src,check=True)
    subprocess.run([sys.executable,'-B',__file__,str(path),label],check=True)
    return json.loads((path/'review/view.json').read_text())



def fixed_octets():
    # Only a sole required content field in a fixed IE with proven
    # full-octet occurrences. Never use the old nested type to infer N.
    out={}
    for k,m in products.items():
        if len(m.fields)!=1 or not m.GetOptions().HasExtension(opt.IE) or not imports[k]:
            continue
        ie=m.GetOptions().Extensions[opt.IE]
        if not (0<ie.value_min_octets==ie.value_max_octets):
            continue
        f=m.fields[0]
        if f.containing_oneof or f.is_repeated or f.GetOptions().ListFields():
            continue
        if kind(f)!='bytes' and not re.fullmatch(r'Octets\d+',kind(f)):
            continue
        full=True
        for owner,member in imports[k]:
            data=member.GetOptions()
            role=next((e for e in (opt.M,opt.C,opt.O) if data.HasExtension(e)),None)
            if role is None:
                full=False
                break
            p=data.Extensions[role]
            if p.value_bits or p.format not in (opt.LV,opt.TLV,opt.TV,opt.LV_E,opt.TLV_E):
                full=False
                break
        if full:
            out[k]=ie.value_min_octets
    return out


def octets_probe(ts):
    eligible=fixed_octets()
    rows=[]
    for k,n in eligible.items():
        m=products[k]
        f=m.fields[0]
        cls=base.message_factory.GetMessageClass(m)
        direct=kind(f)=='bytes'
        if direct:
            item=ts[k]['members'][0]
            assert mode=='scalar' and item['size']==(n,n)
            item['bits']=8*n
        else:
            assert kind(f)=='Octets'+str(n)
            x=cls()
            getattr(x,f.name).SetInParent()
            assert x.HasField(f.name) and not getattr(x,f.name).HasField('value')
        assert not cls().HasField(f.name)
        for size in sorted({0,n-1,n,n+1}):
            raw=bytes(size)
            x=cls()
            if direct:
                setattr(x,f.name,raw)
            else:
                getattr(x,f.name).value=raw
            y=cls.FromString(x.SerializeToString())
            assert y.HasField(f.name)
            payload=getattr(y,f.name)
            assert (payload if direct else payload.value)==raw
            counts['octets_valid' if size==n else 'octets_outside']+=1
        rows.append(dict(ie=k,clause=m.GetOptions().Extensions[opt.IE].clause,
                         field=f.name,octets=n,carrier=kind(f),sites=len(imports[k])))
    save('fixed-octets',rows)
    counts['octet_candidates']=len(rows)


def uas(ts):
    # TS 24.501 9.11.2.18 table: UAS is bit 1. Bits 8..2 encode as zero.
    from nas_ies_pb2 import ServiceLevelAaServiceStatusIndication as Status
    m=ts[Status.DESCRIPTOR.name]['members']
    assert sum(a['bits'] for a in m)==(1 if mode=='baseline' else 8)
    if mode!='baseline':
        assert m[0]['restricted-to']==(0,0) and m[0]['bits']==7
        for flag in (False,True):
            msg=Status()
            msg.uas_services_enabled.value=flag
            clone=Status.FromString(msg.SerializeToString())
            assert clone.uas_services_enabled.HasField('value')
            key=next(a['tag']['number'] for a in ts['ServiceLevelAaParameter']['members']
                     if a['name']=='service_level_aa_service_status_indication')
            actual=bytes([key,1,int(clone.uas_services_enabled.value)])
            assert actual==bytes.fromhex('500101' if flag else '500100')
            counts['uas_examples']+=1


def normalized():
    trial_run=mode!='baseline'
    ts=base.study(trial=trial_run)
    chunks={k for k,m in products.items() if grouped(m)}
    for k,t in list(ts.items()):
        if k in chunks or t.get('type')!='CHOICE':
            continue
        arms=[]
        for a in t['members']:
            child=a['type']
            if child not in chunks:
                arms.append(a)
                continue
            tag,lens,g=ts[child]['members']
            assert g['type']=='CHOICE'
            family={('Selector8','Length8'):'TLV',('Selector16','Length8'):'WideTLV',
                    ('Selector16','Length16'):'WideTLV-E'}[tag['type'],lens['type']]
            for arm in g['members']:
                payload={**arm,'name':'value'}
                code=payload.pop('tag')
                arms.append(dict(type=family,name=arm['name'],tag=code,**{'actual-parameters':[payload]}))
        t['members']=arms
    for k in chunks:
        del ts[k]
    # Each process uses ONLY its own descriptors. Infer positions before
    # comparing with the explicit source, never from an erasure list.
    gaps=reductions(not trial_run)
    if trial_run:
        for k,(pad,n) in gaps.items():
            ts[k]['members'].insert(0,dict(type='Spare'+str(pad),name='spare_region_1',
                                             bits=pad,**{'restricted-to':(0,0)}))
    assert len(ts)==474
    for k,t in ts.items():
        m=products[k]
        t['metadata']=m.GetOptions().SerializeToString(deterministic=True).hex()
        opt={f.name:f.GetOptions().SerializeToString(deterministic=True).hex()
             for f in m.fields if f.GetOptions().ListFields()}
        t['options']=opt
    return gaps,ts,chunks


def short_cases(gaps):
    # Explicit high-to-low fields vs right-aligned payload reconstructed
    # from the low bits. Report the dirty-high-bit set separately.
    for k,(pad,n) in gaps.items():
        fs=list(products[k].fields)
        if mode=='baseline':
            fs=fs[1:]
        widths=list(map(width,fs))
        assert sum(widths)+pad==n
        counts['pad_'+str(n)]+=1
        for b in range(1<<n):
            pos=n-pad
            explicit=[]
            for w in widths:
                pos-=w
                explicit.append(b>>pos & ((1<<w)-1))
            x=b
            inferred=[]
            for w in reversed(widths):
                inferred.insert(0,x%(1<<w))
                x>>=w
            assert inferred==explicit and pos==0
            wire=0
            for part,w in zip(inferred,widths):
                wire=(wire<<w)|part
            assert wire==b%2**(n-pad)
            assert (b==wire)==(x==0)
            if n==4:
                for high in range(0,256,16):
                    assert (high|wire)&240==high
                    counts['sibling_checks']+=1
            counts['nonzero_high' if x else 'canonical']+=1


def envelope_cases(ts):
    # Whole range of one/two-octet length prefixes, independent of the
    # valid payload domain. For a sample at each width, protect a successor.
    rows=[]
    for k,t in ts.items():
        if t.get('type')!='CHOICE':
            continue
        for a in t['members']:
            if 'actual-parameters' not in a:
                continue
            fmt=a['type']
            code=a['tag']['number']
            if fmt=='TV4':
                for i in range(16):
                    assert divmod(code*16+i,16)==(code,i)
                    counts['packed_nibble']+=1
                continue
            nw=2 if fmt.startswith('Wide') else 1
            nl=2 if fmt.endswith('-E') else 1
            tag=code.to_bytes(nw,'big')
            for i in range(1<<(8*nl)):
                header=tag+i.to_bytes(nl,'big')
                assert int.from_bytes(header[:nw],'big')==code
                assert int.from_bytes(header[nw:],'big')==i
                counts['framed_prefix']+=1
            for i in ([0,1,255] if nl==1 else [0,1,255,256,65535]):
                header=tag+i.to_bytes(nl,'big')
                data=header+bytes(i)+b'\xf3'
                claimed=nw+nl+int.from_bytes(data[nw:nw+nl],'big')
                assert data[claimed:]==b'\xf3'
                for end in set([0,nw-1,nw,len(header)-1,claimed-1]):
                    assert end<nw+nl or int.from_bytes(data[nw:nw+nl],'big')>end-nw-nl
                    counts['framed_cuts']+=1
                counts['framed_edges']+=1
            rows.append((k,tag.hex(),nl))
    assert len(rows)==18
    # Concrete collision for proposals that discard independent framing.
    assert ('DownlinkAdditionalParameter','0023',2) in rows
    assert ('UplinkAdditionalParameter','0023',1) in rows


def usage(gaps,ts,chunks):
    users=Counter()
    paths=Counter()
    def visit(k,stack):
        assert k not in stack
        users[k]+=1
        if k not in all_types:
            return 0
        fields=all_types[k].fields
        return len(fields)+sum(visit(kind(f),stack|{k}) for f in fields)
    starts=roots|{k for k in ts if not imports[k]}
    assert len(starts)==64
    for k in sorted(starts):
        paths[k]=visit(k,set())
    rows=[]
    for k,m in library.items():
        refs=imports[k]
        role=('value' if m.fields else 'length' if k.startswith(('Size','Length')) else
              'selector' if k.startswith('Selector') else 'count' if 'Count' in k else 'constant')
        rows.append(dict(type=k,role=role,sites=len(refs),paths=users[k],
                         uses=' '.join(owner+'.'+f.name for owner,f in refs)))
        counts[role+'_types']+=1
        counts[role+'_sites']+=len(refs)
        counts[role+'_paths']+=users[k]
        counts['unused' if not refs else 'once' if len(refs)==1 else 'multiple']+=1
    save('public',rows)
    spare=[]
    for k,m in products.items():
        for f in m.fields:
            if not f.name.startswith('spare_region_'):
                continue
            b=kind(f)
            group=('upper padding' if k in gaps else 'variable tail' if b=='bytes' else
                   'nonzero' if not b.startswith('Spare') else 'other prefix' if f.index==0 else
                   'trailing' if f.index==len(m.fields)-1 else 'interior')
            spare.append(dict(owner=k,member=f.name,slot=f.index+1,type=b,group=group,paths=users[k]))
            counts['spare_'+group]+=1
            counts['spare_paths']+=users[k]
        if k in gaps:
            counts['pad_paths']+=users[k]
    save('spares',spare)
    save('frames',[dict(type=k,frame=frames.get(k,'shared'),sites=len(imports[k]),
                         paths=users[k],fields=len(all_types[k].fields),
                         uses=' '.join(owner+'.'+f.name for owner,f in imports[k]))
                   for k in sorted(set(frames)|chunks)])
    counts.update(library=len(library),spares=len(spare),frames=len(frames)+len(chunks),
                  frame_fields=sum(len(all_types[k].fields) for k in set(frames)|chunks),
                  business_and_frame_slots=sum(len(m.fields) for m in all_types.values()),
                  public_empty=sum(not m.fields for m in library.values()),
                  expanded_with_frames=sum(paths.values()),
                  source_bytes=sum(p.stat().st_size for p in (root/'source').glob('*.proto')),
                  descriptor_bytes=(root/'bindings/nas.pb').stat().st_size,
                  generated_stub_bytes=sum(p.stat().st_size for p in (root/'bindings').glob('*.pyi')))
    # Additional invalid host state, possible only in the grouped candidate.
    for name in sorted(chunks):
        for parent,f in imports[name]:
            cls=base.message_factory.GetMessageClass(all_types[parent])
            obj=cls()
            getattr(obj,f.name).SetInParent()
            obj=cls.FromString(obj.SerializeToString())
            assert obj.WhichOneof('value')==f.name and getattr(obj,f.name).WhichOneof('value') is None
            counts['empty_group']+=1
    return dict(paths)



def erasure_controls():
    # Empty PB children still have observable host presence. At erasure
    # compare field descriptors byte for byte, excluding no ordinary field.
    from google.protobuf import descriptor_pb2 as pb
    source=pb.FileDescriptorSet.FromString((root/'bindings/nas.pb').read_bytes())
    markers={k for k,m in library.items() if not m.fields}
    def erased(change):
        ds=pb.FileDescriptorSet()
        ds.CopyFrom(source)
        by_name={m.name:m for fd in ds.file if fd.package=='nas.study' for m in fd.message_type}
        change(by_name)
        for m in by_name.values():
            for i in reversed(range(len(m.field))):
                if m.field[i].type_name.split('.')[-1] in markers:
                    del m.field[i]
        return ds.SerializeToString(deterministic=True)
    def change_width(d):
        f=d['QosRule'].field[1]
        assert f.type_name.endswith('.Length16')
        f.type_name='.nas.study.Length8'
    def change_count(d):
        for k in ('QosAddFilters','QosDeleteFilters'):
            f=d[k].field[0]
            assert f.type_name.endswith('.PositiveCount4')
            f.type_name='.nas.study.Count4'
    def move_key(d):
        fs=d['QosRule'].field
        assert fs[2].type_name.endswith('.Selector3')
        fs.insert(3,fs.pop(2))
    def move_pad(d):
        fs=d['MaxNumberOfSupportedPacketFilters'].field
        assert fs[1].type_name.endswith('.Spare5')
        fs.insert(0,fs.pop(1))
    ref=erased(lambda d:None)
    for edit in [change_width,change_count,move_key,move_pad]:
        assert erased(edit)==ref
    assert len(markers)==29
    assert (1).to_bytes(2,'big')!=(1).to_bytes(1,'big')
    # Structural cases only. Flipping DQR and key moves the operation.
    for op in range(1,7):
        for d in [0,1]:
            for n in range(16):
                a=op*32+d*16+n
                b=d*128+op*16+n
                assert a!=b
                counts['order_octets']+=1
                # Four tail sizes, two directions. Only op 3/5 differ.
                for tail in range(4):
                    if op in (3,5) and tail<=2 and n==0:
                        counts['additional_empty_lists']+=2
    for value in range(17,1025):
        assert (value<<5)!=value
        counts['trailing_counterexamples']+=1
    for name in markers:
        for owner,f in imports[name]:
            cls=base.message_factory.GetMessageClass(all_types[owner])
            obj=cls()
            assert not obj.HasField(f.name)
            getattr(obj,f.name).SetInParent()
            assert cls.FromString(obj.SerializeToString()).HasField(f.name)
            counts['empty_presence']+=1
            counts['conditional_empty']+=int(f.GetOptions().HasExtension(opt.C))
    print('Cost controls',counts['empty_presence'],counts['conditional_empty'],
          counts['order_octets'],counts['additional_empty_lists'],counts['trailing_counterexamples'],flush=True)



def host_frames(chunks):
    # Use each candidate's own generated classes, including the extra oneof.
    # These are host shape probes, not fabricated valid NAS payloads.
    for k,m in products.items():
        if k in chunks:
            continue
        for f in m.fields:
            if kind(f) not in set(frames)|chunks:
                continue
            cls=base.message_factory.GetMessageClass(m)
            wrapper=all_types[kind(f)]
            children=wrapper.oneofs[0].fields if wrapper.oneofs else [wrapper.fields[-1]]
            for c in children:
                x=cls()
                obj=getattr(x,f.name)
                if c.message_type:
                    getattr(obj,c.name).SetInParent()
                else:
                    setattr(obj,c.name,b'')
                y=cls.FromString(x.SerializeToString())
                assert y.HasField(f.name) and getattr(y,f.name).HasField(c.name)
                if f.containing_oneof:
                    assert y.WhichOneof(f.containing_oneof.name)==f.name
                if c.containing_oneof:
                    assert getattr(y,f.name).WhichOneof(c.containing_oneof.name)==c.name
                counts['host_frames']+=1
    assert counts['host_frames']==22


def absent_markers():
    # Negative control. Remove public singletons and their uses from a
    # temporary copy, including inline frames. Compile real PB code.
    markers={k for k,m in library.items() if not m.fields}
    pattern=r'\b(?:'+'|'.join(sorted(markers))+r')\s+\w+\s*=\s*\d+(?:\s*\[[^\]]*\])?;'
    out=root/'trials'/'erase'
    out.mkdir(parents=True,exist_ok=True)
    removed=0
    for path in (root/'source').glob('*.proto'):
        source=path.read_text()
        if path.name=='nas_types.proto':
            source=re.sub(r'(?m)^message \w+ \{\}\n','',source)
        else:
            source,n=re.subn(pattern,'',source)
            removed+=n
        (out/path.name).write_text(source)
    assert removed==264
    subprocess.run(['protoc','-I.',sys.argv[3],'--python_out=.','--pyi_out=.',
                    '--descriptor_set_out=negative.pb',*sorted(p.name for p in out.glob('*.proto'))],
                   cwd=out,check=True)
    subprocess.run([sys.executable,'-B','-c',
        'import nas_pb2,nas_ies_pb2 as m\n'
        'assert not m.QosDelete.DESCRIPTOR.fields\n'
        'assert [f.name for f in m.QosAddFilters.DESCRIPTOR.fields]==["filters","tail"]\n'
        'assert [f.name for f in m.WideTLVERequestedQosRules.DESCRIPTOR.fields]==["value"]\n'
        'assert not hasattr(m.QosRule(),"rule_operation_code")\n'],cwd=out,check=True)
    counts['markers_erased']=removed

if mode=='baseline':
    erasure_controls()
    absent_markers()
gaps,ts,chunks=normalized()
print('Cost inferred',mode,len(gaps),sorted(gaps),flush=True)
host_frames(chunks)
octets_probe(ts)
uas(ts)
short_cases(gaps)
envelope_cases(ts)
paths=usage(gaps,ts,chunks)
witness=Counter()
fragments(ts,witness)
base.probe_values()
print('Cost results',mode,dict(counts),flush=True)
view=dict(gaps=gaps,types=ts,counts=counts,paths=paths,witness=witness)
(report/'view.json').write_text(json.dumps(view,sort_keys=True))
if mode=='baseline':
    assert (len(gaps),counts['library'],counts['spares'],counts['frames'])==(40,75,121,14)
    results={'baseline':json.loads((report/'view.json').read_text())}
    for label in ['trim','share','scalar']:
        res=trial(label,gaps)
        original=results['baseline']
        assert not (original['gaps'].keys()-res['gaps'].keys())
        changed={k for k in ts if original['types'][k]!=res['types'][k]}
        print('Cost protocol delta',label,changed,flush=True)
        assert changed==res['gaps'].keys()-original['gaps'].keys()
        assert changed=={'ServiceLevelAaServiceStatusIndication'}
        for k in changed:
            assert res['gaps'][k]==[7,8]
            assert res['types'][k]['members'][1:]==original['types'][k]['members']
        assert res['witness']==original['witness']
        results[label]=res
    assert results['trim']['types']==results['share']['types']==results['scalar']['types']
    save('cost-roots',[dict(root=k,**{n:r['paths'][k] for n,r in results.items()}) for k in paths])
    (report/'costs.json').write_text(json.dumps({n:r['counts'] for n,r in results.items()},indent=2))
    print('Cost comparison OK',len(ts),len(paths),dict(witness),flush=True)
