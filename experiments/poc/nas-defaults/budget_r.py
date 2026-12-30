"""Test the cost algebra separately from NAS values and the Go allocator.
Run from trial/reference. One synthetic instance per declaration edge.
"""
import csv
from functools import lru_cache
from pathlib import Path
import sys
from google.protobuf.descriptor_pb2 import FileDescriptorSet

g=Path('../T/gen').resolve()
sys.path.insert(0,str(g))
from nascodec.v1 import nas_options_pb2 as n
ds=FileDescriptorSet.FromString((g/'p-bound.pb').read_bytes())
types={m.name:m for f in ds.file if f.package=='ca.protocol.nas.v1' for m in f.message_type}
roots=[k for k,m in types.items() if m.options.HasExtension(n.nas_message)]
assert (len(types),sum(len(m.field) for m in types.values()),len(roots))==(461,1930,58)
graph={k:tuple(f.type_name.split('.')[-1] for f in m.field if f.type==f.TYPE_MESSAGE and f.type_name.split('.')[-1] in types) for k,m in types.items()}
assert [k for k in graph if 'Type6IeContainer' in graph[k]]==['RegistrationAccept']
sites=[]
for k in roots:
    for f in types[k].field:
        t=f.type_name.split('.')[-1]
        if t in types and types[t].options.HasExtension(n.nas_ie):
            opt=f.options.Extensions[n.nas]
            sites.append((k,f.name,t,opt.iei,n.NasIePresence.Name(opt.presence) if hasattr(n,'NasIePresence') else opt.presence,opt.condition_rule_id))
with open('../r-sites.csv','w') as fh:
    wr=csv.writer(fh)
    wr.writerow('message field type iei presence condition'.split());wr.writerows(sites)
print('R-schema',len(types),len(roots),len(sites),'edges',sum(map(len,graph.values())))

# Effects (extent, steps, repeats, allocation, high water, depth, retained).
# Compare the compositional result to independent push/pop execution.
# A node consumes one unit at entry, holds scratch, retains result or omits it.
def combine(children,work,keep):
    x,s,r,a,p,d,h=1,2,1,work,work,1,0
    for xx,ss,rr,aa,pp,dd,hh in children:
        x+=xx;s+=ss;r+=rr;a+=aa
        p=max(p,work+h+pp);d=max(d,1+dd)
        h+=hh
    return x,s,r,a,p,d,(h+1 if keep else 0)

@lru_cache(None)
def effect(k,mode):
    return combine((effect(c,mode) for c in graph[k]),*params(k,mode))

def params(k,mode):
    # Both schedules include live scratch. Encode keeps all staged chunks.
    return (2+len(types[k].field)%5+mode,mode==1 or len(types[k].field)%3!=0)

def schedule(k,mode):
    pending=[(k,True)]
    while pending:
        name,enter=pending.pop()
        yield enter,*params(name,mode)
        if enter:
            pending.append((name,False))
            pending.extend((c,True) for c in reversed(graph[name]))

def execute(events,limits=None,fail_at=None):
    live=0;stack=[];used=(0,)*6
    for index,(enter,work,keep) in enumerate(events):
        x,s,r,a,p,d=used
        if enter:
            trial=(x+1,s+1,r+1,a+work,max(p,live+work),max(d,len(stack)+1))
        else:
            trial=(x,s+1,r,a,p,d)
        if limits is not None and any(i>j for i,j in zip(trial,limits)) or index==fail_at:
            # No publication. Release even retained siblings and keep the high water.
            while stack:
                live=stack.pop()
            assert live==0
            return None,used,index
        used=trial
        if enter:
            stack.append(live);live+=work
        else:
            saved=stack.pop()
            live=live-work+1 if keep else saved
    assert not stack
    return live,used,None

def check(events,expected,all_steps=False):
    assert execute(events)==execute(events,expected[:6])==(expected[6],expected[:6],None)
    for axis in range(6):
        limit=list(expected[:6]);limit[axis]-=1
        public,used,pos=execute(events,limit)
        assert public is None and pos is not None and all(x<=y for x,y in zip(used,limit))
    if all_steps:
        for i in range(len(events)):
            v,u,j=execute(events,fail_at=i)
            assert v is None and u[1]==j==i

with open('../r-cost.csv','w') as fh:
    wr=csv.writer(fh);wr.writerow('type mode extent steps instances allocation peak depth retained'.split())
    for k in sorted(types):
        for mode in (0,1):
            value=effect(k,mode)
            check(list(schedule(k,mode)),value)
            wr.writerow((k,mode,*value))
print('R-composition',2*len(types),'max depth',max(effect(k,0)[5] for k in graph))
# Exhaust plane rooted shapes of <=6 nodes and every keep/omit mask.
@lru_cache(None)
def forests(nnodes):
    if not nnodes:return ((),)
    return tuple((child,)+tail for n1 in range(nnodes) for child in forests(n1) for tail in forests(nnodes-1-n1))
def walk(node,mask,events):
    i=len(events)
    work=2+i%4
    keep=bool(next(mask))
    events.append((True,work,keep))
    value=combine((walk(c,mask,events) for c in node),work,keep)
    events.append((False,work,keep))
    return value
tested=faults=0
for size in range(1,7):
    for tree in forests(size-1):
        for bits in range(1<<size):
            events=[]
            expected=walk(tree,iter(bits>>i&1 for i in range(size)),events)
            check(events,expected,True)
            tested+=1;faults+=len(events)
# Counterexample to max(child peak) plus parent, ignoring retained siblings.
leaf=combine([],4,True)
assert combine([leaf,leaf],2,True)[4]==7>2+4
assert combine([leaf,leaf],2,False)[6]==0
depth=4096
chain=[(True,2,True)]*depth+[(False,2,True)]*depth
check(chain,(depth,depth*2,depth,depth*2,depth*2,depth,depth))
print('R-shapes',tested,'injected failures',faults,'chain',depth)

assert len(sites)==427
expected={
    ('RelayKeyRequest','relay_key_request_parameters'),
    ('PduSessionEstablishmentAccept','authorized_qos_rules'),
    ('ServiceLevelAuthenticationCommand','service_level_aa_container'),
    ('ServiceLevelAuthenticationComplete','service_level_aa_container'),
}
overflow=set()
with open('../r-widths.csv','w') as fh:
    wr=csv.writer(fh)
    wr.writerow('message field declared width effective'.split())
    for k in roots:
        for f in types[k].field:
            opt=f.options.Extensions[n.nas]
            width={n.NAS_LENGTH_INDICATOR_ONE_OCTET:1,n.NAS_LENGTH_INDICATOR_TWO_OCTETS:2}.get(opt.length_indicator)
            if not width or not opt.value_max_octets:continue
            hi=(1<<(8*width))-1
            cap=min(hi,opt.value_max_octets)
            wr.writerow((k,f.name,opt.value_max_octets,width,cap))
            if opt.value_max_octets>hi:
                assert opt.value_max_octets==65536
                if k=='RelayKeyRequest':
                    assert width==1 and opt.format==n.NAS_IE_FORMAT_LV
                else:assert width==2 and opt.format==n.NAS_IE_FORMAT_LV_E
                overflow.add((k,f.name))
                assert cap.to_bytes(width,'big')==b'\xff'*width
                try:(cap+1).to_bytes(width,'big')
                except OverflowError:pass
                else:raise AssertionError('length wrapped')
assert overflow==expected,overflow
for k in ('PduSessionEstablishmentAccept','PduSessionModificationCommand','PduSessionModificationRequest'):
    f,=[f for f in types[k].field if f.type_name.endswith('.RequestedQosRules')]
    opt=f.options.Extensions[n.nas]
    if k=='PduSessionEstablishmentAccept':
        assert opt.format==n.NAS_IE_FORMAT_LV_E and opt.presence==n.NAS_IE_PRESENCE_MANDATORY
    else:
        assert opt.iei==122 and opt.format==n.NAS_IE_FORMAT_TLV_E and opt.presence==n.NAS_IE_PRESENCE_OPTIONAL
print('R-widths',len(overflow),'unrepresentable endpoints')

# A call with live ancestors and a retained sibling. Split immediately
# before the delegate, supply residual limits, then compare with inline work.
# Parent scratch 4, earlier child allocated 3 and retained 1.
prefix=[(True,4,True),(True,3,True),(False,3,True)]
close=[(False,4,True)]
base=(2,3,2,7,5,1)
def merged(used):
    return tuple(base[i]+used[i] for i in range(4))+(max(7,5+used[4]),max(2,1+used[5]))
calls=0
for k in sorted(types):
    for mode in (0,1):
        inner=[(True,3,True)]+list(schedule(k,mode))+[(False,3,True)]
        value=combine([effect(k,mode)],3,True)
        need=merged(value)
        for axis in range(-1,6):
            limit=list(need)
            limit[1]+=1 # outer close
            if axis>=0:limit[axis]-=1
            if axis==1:limit[1]-=1 # fail inside delegate
            budget=tuple(x-y for x,y in zip(limit,base))
            held,usage,pos=execute(inner,budget)
            result,observed,cut=execute(prefix+inner+close,limit)
            if axis==-1:
                assert result==2+held and pos is None and cut is None
                assert observed==tuple(x+(i==1) for i,x in enumerate(merged(usage)))
            else:
                assert result is held is None and cut==len(prefix)+pos
                assert observed==merged(usage)
            calls+=1
print('R-delegates',calls,'residual limit and inline comparisons')
