"""Source reconstruction, occurrence cones and finite path restrictions. G only."""
from choice import classes,field,ref,got,vg,V,n,dp,keys,source,sig,target,path,clause,records
import itertools,csv
from collections import Counter,defaultdict
from hashlib import sha256
P='ca.protocol.nas.v1.'
groups={}
for cls in classes.values():
    for g in cls.DESCRIPTOR.oneofs:
        if len(g.fields)>=2:groups[g.full_name.removeprefix(P)]=g
assert len(groups)==35
dirs={'UE to network':'U','network to UE':'D','both':'B'}
roots={};ies={};children=set()
for k,c in classes.items():
    o=c.DESCRIPTOR.GetOptions()
    if o.HasExtension(n.nas_message): roots[k]=dirs[o.Extensions[n.nas_message].direction]
    if o.HasExtension(n.nas_ie): ies[k]=o.Extensions[n.nas_ie]
    children.update(f.message_type.full_name for f in c.DESCRIPTOR.fields if f.message_type)
assert (len(roots),len(ies),len(set(ies)-children))==(58,177,6)
paths=defaultdict(list);visited=set()
def walk(k,d,r,edges):
    visited.add(k)
    md=classes[k].DESCRIPTOR
    for g in md.oneofs:
        if len(g.fields)>=2:paths[g.full_name.removeprefix(P)].append((d,r,edges))
    for f in md.fields:
        if f.message_type:walk(f.message_type.full_name,d,r,edges+[f])
for k,d in sorted(roots.items()):walk(k,d,k,[])
print('ROOTS',len(visited),len(paths),sum(map(len,paths.values())))
assert len(visited)==435 and len(paths)==31
for k in sorted(set(ies)-children):walk(k,'I',k,[])
assert len(visited)==461 and len(paths)==35
rid={path(x.field):r.id for r in V.values() for x in r.condition.bindings}
tot=Counter()
# Remove all primary source triples except explicit exceptions.
# Type 6 keeps its namespace and omitted owner as given. No implicit tie break.
keep={};origins={}
for key,g in groups.items():
    deps=[];owner=g.containing_type.full_name
    for f in g.fields:
        if f.full_name not in vg:continue
        b=vg[f.full_name].expression
        parts={'operand':[b],'all_of':list(b.all_of.operands)}.get(b.WhichOneof('node'),[])
        if not parts:continue
        deps.append({clause(owner,x.operand)[0] for x in parts})
    common=set.intersection(*deps) if deps else set()
    assert len(common)<=1
    origins[key]='registry' if common and owner!=P+'Type6IeContainerEntry' else 'explicit'
    if not common or owner==P+'Type6IeContainerEntry':
        keep[key]=source(got[g.fields[0].full_name])
        tot['kept']+=len(keep[key])
        continue
    x=common.pop()
    source_owner,source_field=x.rsplit('.',1)
    anc=source_owner!=owner
    if anc:
        for d,r,edges in paths[key]:
            assert sum(e.containing_type.full_name==source_owner for e in edges)==1
    keep[key]=dict(discriminator_source_kind=n.NAS_DISCRIMINATOR_SOURCE_KIND_ANCESTOR_FIELD if anc else n.NAS_DISCRIMINATOR_SOURCE_KIND_SIBLING_FIELD,discriminator_source_message=source_owner,discriminator_source_field=source_field)
    tot['generated']+=1
    tot['generated_attributes']+=len(keep[key])
    tot['generated_members']+=len(g.fields)
assert len(keep)==35
ds=dp.FileDescriptorSet.FromString((target/'go.pb').read_bytes())
for fd in ds.file:
    for m in fd.message_type:
        for f in m.field:
            if not f.HasField('oneof_index') or f.proto3_optional:continue
            key=m.name+'.'+m.oneof_decl[f.oneof_index].name
            if key not in groups:continue
            k=fd.package+'.'+m.name+'.'+f.name
            u=f.options.Extensions[n.nas]
            for attr in [*keys,'condition_rule_id']:u.ClearField(attr)
            for attr,val in keep[key].items():setattr(u,attr,val)
            if k in rid:
                u.condition_rule_id=rid[k];tot['joins']+=1
            assert sig(u)==sig(ref[k]),k
            tot['restored']+=1
data=ds.SerializeToString(deterministic=True)
assert data==(target/'go.pb').read_bytes() and tot['restored']==154
(target/'joint.pb').write_bytes(data)
print('REBUILD',tot,sha256(data).hexdigest())
def write(name,cols,rows):
    file=target/(name+'.csv')
    with file.open('w',newline='') as out:
        w=csv.writer(out,lineterminator='\n');w.writerow(cols.split());w.writerows(rows)
    print('CSV',name,len(rows),sha256(file.read_bytes()).hexdigest())
    for x in file.read_text().splitlines():print('DATA-'+name,x)
def locus(r,edges):return '.'.join([r.removeprefix(P),*(f.name for f in edges)])
def policy(r,edges,d,w):
    # Projected *necessary* gates only. No assumption that higher layer state holds.
    start=locus(r,edges)
    if w in ('SuciIdentity','SuciImsiContent'):
        if start.split('.')[1] not in {'five_gs_mobile_identity','mobile_identity','relay_key_request_parameters'}:return 'blocked-identity'
    if w=='SorCmciRule' and d!='D':return 'blocked-ack'
    if 'non_3gpp_delay_budget' in start:return 'partition-open'
    return 'candidate'
def presence(d,edges):
    if d=='I':return 'IE'
    u=ref[edges[0].full_name]
    return n.NasIePresence.Name(u.presence).rsplit('_',1)[1][0]
def witness(d,r,edges,g,a):
    root=classes[r]();cur=root;chain=[]
    for f in edges:
        chain.append((cur,f))
        if f.label==f.LABEL_REPEATED:cur=getattr(cur,f.name).add()
        else:cur=getattr(cur,f.name);cur.SetInParent()
    if a.message_type:getattr(cur,a.name).SetInParent()
    else:setattr(cur,a.name,a.default_value)
    cp=classes[r].FromString(root.SerializeToString())
    for f in edges:
        if f.label==f.LABEL_REPEATED:
            assert len(getattr(cp,f.name))==1
            cp=getattr(cp,f.name)[0]
        else:
            assert cp.HasField(f.name)
            cp=getattr(cp,f.name)
    assert cp.WhichOneof(g.name)==a.name
    for obj,f in reversed(chain):
        obj.ClearField(f.name)
        if f.label==f.LABEL_REPEATED:assert len(getattr(obj,f.name))==0
        else:assert not obj.HasField(f.name)
    return len(chain)
sites=[]
for key,ps in sorted(paths.items()):
    owner=key.split('.')[0]
    for d,r,edges in ps:
        status=policy(r,edges,d,owner)
        if d=='I':lo,hi=ies[r].value_min_octets,ies[r].value_max_octets
        else:
            u=ref[edges[0].full_name]
            lo,hi=u.value_min_octets,u.value_max_octets
            if u.length_indicator:hi=min(hi,(1<<(8*u.length_indicator))-1)
        assert lo<=hi
        guards='|'.join(ref[e.full_name].condition_rule_id for e in edges if ref[e.full_name].condition_rule_id)
        repeat=sum(e.label==e.LABEL_REPEATED for e in edges)
        for a in groups[key].fields:
            tot['edges']+=witness(d,r,edges,groups[key],a);tot['carriers']+=1
        sites.append([key,d,locus(r,edges),presence(d,edges),lo,hi,repeat,guards,status])
write('paths','choice dir path role min max lists conditions reach',sites)
print('SITES',Counter(x[1] for x in sites),Counter(x[-1] for x in sites),tot)
# Every reserved witness must be an actual hole in the corresponding condition table.
from choice import tables
from joint_vectors import reserved
by_owner={k.split('.')[0]:k for k in groups}
domains=Counter()
with (target/'reserved.csv').open() as file: assert len(list(csv.reader(file)))==572
for clause_no,owner,raw,scope,wire in reserved:
    key=by_owner[owner]
    dims,lookup,default=tables[key]
    xs=tuple(map(int,raw.split('|')))
    assert len(xs)==len(dims) and all(v<2**w for v,w in zip(xs,dims.values()))
    assert lookup.get(xs,default)==None,(key,xs)
    domains[key]+=1
assert len({(r[1],r[2]) for r in reserved})==571
print('RESERVED',len(domains),domains)
# Joint finite projection. Remove incompatible use sites; keep unknown rows and
# unclassified conditions as possible. This is not full protocol reachability.
def identity(site,t):
    return t in {'additional_guti':{2},'five_g_guti':{2},'five_g_s_tmsi':{4},'imeisv':{5},'non_imeisv_pei':{6,7},'relay_key_request_parameters':{1}}.get(site,set(range(8)))
def allows(owner,d,root,edges,x):
    site=edges[0].name if edges else ''
    if owner=='FiveGsMobileIdentity':
        if site=='five_gs_mobile_identity' and x==4:return False
        if not identity(site,x):return False
        v=ref[edges[0].full_name]
        size=(1,13,11,8,7,9,7,9)[x]+(22 if site=='relay_key_request_parameters' else 0)
        return v.value_min_octets<=size<=v.value_max_octets
    if owner in ('SorTransparentContainer','PeipsAssistanceInformationTypeParameter','LpWuspsAssistanceInformationType'):return x==int(d=='U')
    if owner=='PduAddress' and d=='U':return x==2
    if owner=='QosFlowParameter' and d=='U' and x==7:return False
    if owner=='QosRule' and root.endswith('EstablishmentAccept'):return x==1
    if owner=='AdditionalParameter' and d=='D' and x in (35,36):return False
    return True
summary=[];routed=Counter()
for key,ps in sorted(paths.items()):
    owner=key.split('.')[0]
    dims,lookup,default=tables[key]
    orig=active=mr=0
    dirs2=Counter();branches=Counter()
    for d,r,edges in ps:
        dirs2[d]+=1
        possible=set()
        for xs,tag in lookup.items():
            orig+=1
            if policy(r,edges,d,owner).startswith('blocked') or not allows(owner,d,r,edges,xs[0]):continue
            possible.add(tag);active+=1
        mr+=len(possible)
        if policy(r,edges,d,owner).startswith('blocked'):continue
        for clause_no,nm,raw,_,wire in reserved:
            if nm!=owner:continue
            route=presence(d,edges)
            if any(f.containing_type.name=='Type6IeContainerEntry' for f in edges):route='T6'
            if owner=='QosRule': route='Q-'+route
            routed[route]+=1;branches[route]+=1
    summary.append([key,dirs2['U'],dirs2['D'],dirs2['I'],len(groups[key].fields),orig,active,mr,domains[key],sum(branches.values()),origins[key],len(keep[key])])
write('joint','choice up down standalone members explicit projected tags_per_path_sum reserved reserved_sites source source_attributes',summary)
print('PROJECT',list(map(sum,zip(*(r[1:10] for r in summary)))),routed)
# TS 24.008 10.5.6.3.1. Compare every registry width with an independent table.
width=V['R-EPCO-CONTAINER-LENGTH-WIDTH'].length_width
for direction,ids in [(n.NAS_MESSAGE_DIRECTION_MS_TO_NETWORK,{65,81,86}),(n.NAS_MESSAGE_DIRECTION_NETWORK_TO_MS,{35,36,48,49,50,65,81,86})]:
    active={r.when_value:r.width for r in width.cases if r.direction==direction}
    assert len(active)==8
    for code in range(65536):
        assert active.get(code,width.default_width)==1+(code in ids)
print('WIDTH',2*65536)
# All logical selector masks in one octet. Compare tuple extraction and reconstruction.
bitstats=Counter()
for key,(dims,lookup,default) in tables.items():
    if '$octet' in dims:continue
    meta=[ref[k] for k in dims]
    if any(u.bit_width>8 for u in meta):continue
    assert len({k.rsplit('.',1)[0] for k in dims})==1
    masks=[((1<<u.bit_width)-1)<<(u.bit_msb-u.bit_width) for u in meta]
    assert len({u.bit_octet for u in meta})==1 and sum(masks)==__import__('functools').reduce(int.__or__,masks)
    for octet in range(256):
        values=tuple((octet&m)>>(u.bit_msb-u.bit_width) for u,m in zip(meta,masks))
        assert sum(v<<(u.bit_msb-u.bit_width) for u,v in zip(meta,values))==octet&sum(masks)
        bitstats['octets']+=1
    bitstats['groups']+=1
print('MASKS',bitstats)
