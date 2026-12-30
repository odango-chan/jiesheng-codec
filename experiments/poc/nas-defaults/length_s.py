"""Read the native candidate and both expanded descriptor sets in isolation."""
from collections import Counter,defaultdict
from pathlib import Path
import sys,csv
from google.protobuf import descriptor_pb2 as dp
from google.protobuf import text_format
sys.path.insert(0,str(Path('../typed-p/gen').resolve()))

from nascodec.v1 import nas_options_pb2 as n
def read(path):
    ds=dp.FileDescriptorSet.FromString(Path(path).read_bytes())
    ms={m.name:m for f in ds.file if f.package=='ca.protocol.nas.v1' for m in f.message_type}
    rr={r.id:r for f in ds.file if f.options.HasExtension(n.nas_file) for r in f.options.Extensions[n.nas_file].rules}
    return ds,ms,rr

def enum(m,k):
    return m.DESCRIPTOR.fields_by_name[k].enum_type.values_by_number[getattr(m,k)].name

def fields(m):
    return {a.name:v for a,v in m.ListFields()}
def short(s):return s.split('.')[-1]
def val(m,k):return getattr(m,k) if m.HasField(k) else None
def opts(m):
    return [val(m,'value_'+k+'_octets') for k in ('min','max')]
def text(m):return text_format.MessageToString(m,as_one_line=True)
def write(name,columns,rows):
    with open('../s-'+name+'.csv','w',newline='') as fh:
        out=csv.writer(fh);out.writerow(columns.split());out.writerows(rows)
orig,base,registry=read('../R/gen/all.pb')
ds,ms,plan=read('../T/gen/p-bound.pb')

# Disjoint overlays. Preserve the source descriptor and its conflict records.
def arms():
    for name,wide,aa_min in [('lv',False,3),('wide',True,3),('aa',True,1)]:
        candidate=dp.FileDescriptorSet()
        candidate.CopyFrom(ds)
        changed=[]
        for file in candidate.file:
            for m in file.message_type:
                if m.name=='RelayKeyRequestParameters':
                    m.options.Extensions[n.nas_ie].value_max_octets=65535
                for f in m.field:
                    if not f.options.HasExtension(n.nas):continue
                    a=f.options.Extensions[n.nas]
                    if a.value_max_octets!=65536 or not m.options.HasExtension(n.nas_message):continue
                    changed.append((m.name,f.name))
                    a.value_max_octets=65535
                    if m.name=='RelayKeyRequest':
                        if wide:
                            a.format=n.NAS_IE_FORMAT_LV_E
                            a.category=n.NAS_IE_CATEGORY_TYPE_6
                            a.length_indicator=n.NAS_LENGTH_INDICATOR_TWO_OCTETS
                        else:a.value_max_octets=255
                    if f.name=='service_level_aa_container':a.value_min_octets=aa_min
        assert len(changed)==4,changed
        Path('../s-'+name+'.pb').write_bytes(candidate.SerializeToString())
arms()
_,expanded,_=read("../s-wide.pb")

import nas_compact_pb2 as c,nas_links_pb2 as links,nas_scalar_pb2 as scalar,wire_p_pb2
typed,native,_=read('../typed-p/gen/all.pb')
for name,D,R in [('source',base,registry),('active',ms,plan),('typed',native,{})]:
    print('S-inventory',name,len(D),sum(len(m.field) for m in D.values()),len(R),Counter(enum(r,'kind') for r in R.values()))
    print('S-extensions',name,Counter(a.full_name for m in D.values() for f in m.field for a,v in f.options.ListFields()))
    print('S-types',name,Counter(a.full_name for m in D.values() for a,v in m.options.ListFields()))
    for k in ('PduSessionEstablishmentAccept','PduSessionModificationCommand','RelayKeyRequest'):
        for f in D[k].field:
            if f.name in ('authorized_qos_rules','relay_key_request_parameters'):
                print('S-example',name,k,text(f.options)[:260])
    if not R:continue
    H=Counter()
    for m in D.values():
        for f in m.field:
            if not f.options.HasExtension(n.nas):continue
            a=f.options.Extensions[n.nas];t=D.get(short(f.type_name))
            cat='site' if m.options.HasExtension(n.nas_message) and t and t.options.HasExtension(n.nas_ie) else 'other'
            for i,x in enumerate(opts(a)):
                if x is None:continue
                y=opts(t.options.Extensions[n.nas_ie])[i] if t and t.options.HasExtension(n.nas_ie) else None
                H[cat,i,'type' if x==y else 'no-type' if y is None else 'override']+=1
    print('S-site',name,H)
    print('S-measure',name,Counter(enum(r.length_derivation,'default_measure') for r in R.values() if r.HasField('length_derivation')))

steps=defaultdict(list)
def descend(o,seq):
    for step in seq:
        steps[o,step.field].append(step)
        yield step
        yield from descend(o,step.steps)
for r in plan.values():
    if r.HasField('element_layout'):
        list(descend(short(r.element_layout.element_message),r.element_layout.steps))
def ref(a):return short(a.message),a.field
def meta(a):
    owner,k=ref(a)
    return next(f for f in ms[owner].field if f.name==k).options.Extensions[n.nas]
L=[(r.id,r.length_derivation) for r in plan.values() if r.HasField('length_derivation')]
def capacity(width):
    return (1<<width)-1 if width else None
# Value sets and length-field capacities have different units.
relations=[];branches=[];counts=[];edges=[];stats=Counter()
for rid,r in L:
    o,k=ref(r.length_field)
    a=meta(r.length_field)
    widths=set(s.length_width*8 for s in steps[o,k] if s.length_derivation_rule_id==rid and s.length_width)
    dynamic=r.length_width_rule_id
    if dynamic:
        d=plan[dynamic].length_width
        widths={8*x.width for x in d.cases}|{8*d.default_width}
        branches.append([rid,'width-default',d.default_width])
        branches.extend([rid,'width',text(x)] for x in d.cases)
    # Preserve both pieces of evidence on a conflict.
    bits=a.bit_width or a.value_bits
    if bits and not widths:widths.add(bits)
    reason='selected' if dynamic else 'static' if len(widths)==1 and (not bits or bits in widths) else 'review'
    if 0 in widths:reason='branch with no length'
    target='.'.join(ref(r.measured_field)) if r.HasField('measured_field') else ''
    if r.default_measure==2:assert target and meta(r.measured_field) is not None
    stats[reason,tuple(sorted(widths)),r.includes_length_field_itself,len(r.cases)>0]+=1
    branches.extend([rid,'measure',text(x)] for x in r.cases)
    relations.append([rid,o,k,enum(r,'default_measure'),target,r.includes_length_field_itself,dynamic,
                      val(a,'bit_width'),val(a,'value_bits'),val(a,'value_min'),val(a,'value_max'),
                      sorted(widths),[capacity(i) for i in sorted(widths)],reason,len(r.cases)])
for rid,r in plan.items():
    if r.HasField('count'):
        d=r.count
        counts.append([rid,'.'.join(ref(d.count_field)),'.'.join(ref(d.list_field)),enum(d,'default_source'),d.default_constant,d.min_count,d.max_count,text(d)])
        branches.extend([rid,'count',text(x)] for x in d.cases)
    if r.HasField('element_layout'):
        def walk(seq,path):
            for index,x in enumerate(seq):
                address=path+'/'+str(index)
                edges.append([rid,address,x.field,enum(x,'kind'),x.octets,x.length_width,x.length_derivation_rule_id,
                              x.length_from_field,x.element_layout_rule_id,x.count_rule_id,x.condition_rule_id,x.delegation_rule_id,x.shares_discriminator_octet])
                walk(x.steps,address)
        walk(r.element_layout.steps,'')
assert len(relations)==82 and len(counts)==28
write('measurements','rule owner length measure target includes_self selector bit_width value_bits min max widths capacities decision cases',relations)
write('cases','rule kind case',branches)
write('counts','rule counter list default constant min max details',counts)
write('steps','rule path field kind octets width measure source child count guard delegate shared',edges)
print('S-relations',len(edges),sum(bool(e[7]) for e in edges),sum(bool(e[8]) for e in edges),Counter(b[1] for b in branches))
print('S-caps',stats)
# Compare independently generated P/S and reference projections by logical name.
_,compact,_=read('../typed-s/gen/restored.pb')
assert base.keys()==ms.keys()==compact.keys()==native.keys() and len(base)==461
def ie(m):return m and m.options.HasExtension(n.nas_ie)
def slot(f):
    return next(f.options.Extensions[e] for e in (c.M,c.C,c.O) if f.options.HasExtension(e))
def view(m,f):
    x=slot(f)
    ty=m[short(f.type_name)].options.Extensions[n.nas_ie]
    return enum(x,'form').replace('TV4','TV'),[val(x,y+'_octets') if x.HasField(y+'_octets') else v for y,v in zip(('min','max'),opts(ty))]
def shape(f):
    return (f.name,f.number,f.label,f.type,f.type_name,val(f,'oneof_index'),f.proto3_optional)
def lookup(m):return {f.name:f for f in m.field}
def fmt(a):return enum(a,'format').replace('NAS_IE_FORMAT_','')
def carrier(form):
    return {'LV':1,'TLV':1,'LV_E':2,'TLV_E':2}.get(form,0)
siteRows=[];fieldRows=[];typeRows=[]
sites=Counter();ends=Counter();kind=Counter()
graph=defaultdict(list)
for owner,m in base.items():
    pm,sm=native[owner],compact[owner]
    assert list(map(shape,pm.field))==list(map(shape,sm.field))
    assert len(m.field)==len(pm.field)
    typ=ie(m)
    t=m.options.Extensions[n.nas_ie] if typ else None
    cat='message' if m.options.HasExtension(n.nas_message) else 'IE' if typ else 'helper'
    typeRows.append([owner,cat,len(m.field),len(m.oneof_decl),*(opts(t) if typ else [None,None]),
                     *(opts(sm.options.Extensions[n.nas_ie]) if typ else [None,None]),t.clause if typ else ''])
    for f in m.field:
        a=f.options.Extensions[n.nas]
        pf,sf=lookup(pm)[f.name],lookup(sm)[f.name]
        u=short(f.type_name)
        if u in base:graph[owner].append((f.name,u))
        tag='SEQUENCE OF' if pf.label==3 else 'CHOICE arm' if pf.HasField('oneof_index') and not pf.proto3_optional else enum(pf,'type')
        kind[tag]+=1
        fieldRows.append([owner,f.name,f.number,u,tag,val(pf,'oneof_index'),pf.proto3_optional,text(sf.options),
                          val(a,'bit_width'),val(a,'value_bits'),val(a,'value_min'),val(a,'value_max'),*opts(a),
                          a.count_rule_id,a.length_derivation_rule_id,a.delegation_rule_id,a.spec_clause])
        if cat!='message' or not ie(base.get(u)):continue
        oldfmt=fmt(a); old=opts(a)
        assert view(native,pf)==(oldfmt,old),(owner,f.name,view(native,pf),oldfmt,old)
        newfmt,new=view(compact,sf)
        out=lookup(expanded[owner])[f.name].options.Extensions[n.nas]
        assert (newfmt,new)==(fmt(out),opts(out)),(owner,f.name,newfmt,new,fmt(out),opts(out))
        assert newfmt==('LV_E' if owner=='RelayKeyRequest' and f.name=='relay_key_request_parameters' else oldfmt)
        assert new==[old[0],min(old[1],65535)]
        origType=opts(base[u].options.Extensions[n.nas_ie])
        newType=opts(compact[u].options.Extensions[n.nas_ie])
        cap=capacity(8*carrier(newfmt))
        assert None not in new and new[0]<=new[1] and (not cap or new[1]<=cap),(owner,f.name,new,cap)
        sites[newfmt]+=1
        decisions=[]
        for i in (0,1):
            ends['P',i,old[i]==origType[i]]+=1
            ends['S',i,new[i]==newType[i]]+=1
            decisions.append('inherit' if new[i]==newType[i] else 'retain')
        siteRows.append([owner,f.name,u,*origType,*old,oldfmt,capacity(8*carrier(oldfmt)),*newType,*new,newfmt,cap,*decisions,a.spec_table,a.spec_clause])
write('sites','owner field type type_min type_max site_min site_max form capacity S_type_min S_type_max S_site_min S_site_max S_form S_capacity lower upper table clause',siteRows)
write('fields','owner field number target kind group optional native_options bit_width value_bits lower upper Vmin Vmax count length delegate source',fieldRows)
write('types','owner kind fields groups Vmin Vmax S_Vmin S_Vmax clause',typeRows)
print('S-fields',kind)
print('S-form',sites,ends)
print('S-refs',sum(map(len,graph.values())),len({u for q in graph.values() for f,u in q}))
assert (len(typeRows),len(fieldRows),len(siteRows))==(461,1930,427)
assert sum(ends['S',i,True] for i in (0,1))==800
# Cover every raw count up to 16 bits and the edges of the 24-bit form.
# This independent arithmetic oracle has no access to the Go probe outcomes.
def residual(r,h,s):
    if h>r or s>r-h:return None
    return r-h-s
def check_size(parent,header,suffix,width,n):
    left=residual(parent,header,suffix)
    return left is not None and n>=0 and n<=min(left,capacity(width))
vectors=0
for bits in sorted({i for row in relations for i in row[11] if i}):
    cap=capacity(bits)
    domain=range(cap+2) if bits<=16 else [0,1,cap-1,cap,cap+1]
    for candidate_size in domain:
        for h,s in ((0,0),(1,2),(3,0),(6,0),(22,0)):
            for r in (0,h+candidate_size+s-1,h+candidate_size+s,h+candidate_size+s+1,65535):
                if r<0:continue
                expected=candidate_size.bit_length()<=bits and h+candidate_size+s<=r
                assert check_size(r,h,s,bits,candidate_size)==expected
                vectors+=1
    print('S-oracle',bits,cap,len(domain))
print('S-composition',vectors)
# Cross-check the actual enum sets and per-field constraints, including helpers.
def enums(data):
    def visit(node,owner):
        for e in node.enum_type:
            yield (owner,e.name,[(v.name,v.number) for v in e.value])
        for child in getattr(node,'nested_type',()):yield from visit(child,owner+'.'+child.name)
    for file in data.file:
        if file.package!='ca.protocol.nas.v1':continue
        yield from visit(file,file.package)
        for m in file.message_type:yield from visit(m,m.name)
es=sorted(enums(typed))
assert es==sorted(enums(read('../typed-s/gen/all.pb')[0]))
write('enums','owner enum symbol code',[(o,e,k,v) for o,e,q in es for k,v in q])
print('S-enum',len(es),sum(len(q) for o,e,q in es))
constraints=Counter()
sizes=[]
for o,m in compact.items():
    for f in m.field:
        prev=lookup(native[o])[f.name]
        if (o,f.name) not in {(z[0],z[1]) for z in siteRows if z[6]==65536}:
            assert f.options==prev.options,(o,f.name)
        a=lookup(ms[o])[f.name].options.Extensions[n.nas]
        for ext,v in f.options.ListFields():
            constraints[ext.full_name]+=1
            if hasattr(v,'ListFields') and 'lo' in fields(v) and 'hi' in fields(v):
                assert v.lo<=v.hi
                constraints['range']+=1
        if f.label==3:
            listed=[r[0] for r in counts if r[2]==o+'.'+f.name]
            sizes.append([o,f.name,short(f.type_name),f.options.HasExtension(scalar.SIZE),text(f.options),listed,a.count_source_field,a.count_rule_id])
assert len(sizes)==94
write('lists','owner field element SIZE native count_default source count_rule',sizes)
print('S-constraints',constraints)
print('S-sizes',Counter((row[3],bool(row[5])) for row in sizes))
# Keep a direct nesting inventory. Show every inherited occurrence on every path,
# including paths crossing conditional arms. Reachability is a separate obligation.
paths=[]
byOwner=defaultdict(list)
for row in relations:byOwner[row[1]].append(row[0])
def walkRefs(owner,ancestors,parts,root):
    assert owner not in ancestors
    for rid in byOwner[owner]:paths.append([root,'.'.join(parts),owner,rid])
    for k,u in graph[owner]:walkRefs(u,ancestors+(owner,),parts+[k],root)
for root,m in base.items():
    if m.options.HasExtension(n.nas_message) or ie(m):walkRefs(root,(),[],root)
write('paths','root path owner rule',paths)
print('S-paths',len(paths),len({p[-1] for p in paths}),len({p[0] for p in paths}))
assert len({p[-1] for p in paths})==82
assert len(graph)>=1 and sum(map(len,graph.values()))==737
assert sum(x[3] for x in sizes)==34
assert Counter(x[11][0] for x in relations if x[13]=='static')=={4:2,6:1,8:48,16:26,24:2}
assert len(edges)==932 and len(branches)==32
assert sum(ends['P',i,True] for i in (0,1))==797
# Independent upper envelopes. No identifier syntax is inferred from the carrier.
for width in (8,16):
    outer=capacity(width)
    assert residual(outer,22,0)==(233 if width==8 else 65513)
    assert 20+min(254,residual(outer,20,0))==(255 if width==8 else 274)
assert residual(65535,3,0)==65532 and residual(65535,6,0)==65529
