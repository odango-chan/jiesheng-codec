"""Reproducible projections. Variables refer to value octets, never to IE totals."""
from collections import Counter
from pathlib import Path
import csv

def read(path):
    with open(path,encoding='utf-8-sig') as f:
        return list(csv.DictReader(f))
source=read(Path(__file__).with_name('repeated-v8.csv'))
facts=read('../../docs/validation/nas/t-u1-lists.csv')
joint=read('../s-t-lists.csv')
assert len(source)==len(facts)==len(joint)==94
assert len({r['path'] for r in facts})==94
checks=0
for i,(r,v,j) in enumerate(zip(source,facts,joint),1):
    assert int(v['id'])==int(r['id'])==int(j['id'])==i
    assert v['path']==j['field']==r['owner']+'.'+r['field']
    assert all(v[k]==r[k] for k in ('source','clause','gate'))
    if i==94:
        assert v['scope']=='E' and v['ceiling']==''
        continue
    a,b=int(v['charge']),int(v['budget'])
    q=int(v['quota']) if v['quota']!='-' else 65535
    high=int(v['ceiling'])
    assert high==min(b//a,q)
    if i==12:assert v['low']=='0'
    if v['scope'] not in ('S','C'):continue
    low=int(v['low'])
    assert low==int(r['active_items'].split('..')[0])
    for k in range(high+2):
        assert (low<=k<=high)==(low<=k<=q and a*k<=b)
        checks+=1
print('U1-lists',Counter(r['scope'] for r in facts),checks)
# Map every length to a bit. Keep exact holes and a constructive predecessor.
rows=[]
def record(key,n,values):
    assert values
    lo,hi=min(values),max(values)
    bits=sum(1<<i for i in values)
    assert bits.bit_count()==len(values)
    rows.append([key,n,lo,hi,len(values),hex(bits)])
def fold(key,items,n,budget,zero=False):
    prev={0}
    all_values=set()
    if zero:
        record(key,0,prev)
        all_values.add(0)
    mask=(1<<(budget+1))-1
    bits=1
    for k in range(1,n+2):
        cur={x+y for x in prev for y in items if x+y<=budget}
        bits2=0
        for x in items:
            bits2|=bits<<x
        bits=bits2&mask
        assert len(cur)==bits.bit_count() and all((bits>>x)&1 for x in cur)
        if not cur:break
        if k>n:break
        record(key,k,cur)
        all_values|=cur
        prev=cur
    return all_values
ss={2,3,5,6,9}
for key in (8,43):fold(key,{2,5},8,40)
for n in (8,16):fold('44/'+str(n),ss,n,9*n)
fold(27,{a+b for a in ss for b in ss},8,144,True)
fold(21,{1},16,253)
fold(25,{2,5},40,80)
fold('25/distinct-configured', {2,5},16,80)
windows=fold(32,{17,18,26},14,251)
assert 19 not in windows and max(windows)==251
entries={2+x+y for x in ss for y in windows if 2+x+y<=255}
times=fold(31,entries,16,255)
assert min(times)==21 and 23 in times and len([r for r in rows if r[0]==31])==12
# Separate logical identity, partial list and serialized length coordinates.
def tai(n,key):
    state={(0,0)}
    union=set()
    for k in range(1,n+1):
        state={(a+i,b+j) for a,b in state for i in range(1,n-a+1)
               for j in (4+3*i,7,1+6*i)}
        for m in range(k,n+1):
            lengths={b for a,b in state if a==m}
            record(key+'/'+str(m),k,lengths)
            union.update(lengths)
    return union
full=tai(16,'35')
partial=tai(15,'57/TAI')
assert max(full)==112 and max(partial)==105
fold(57,{x+1+y for x in ss for y in partial},7,805,True)
fold(42,{2+d+y for d in range(2,101) for y in full},8,1712,True)
fold(56,{2+d+x+y for d in range(2,101) for x in ss for y in full},8,1784,True)
for key,w,k,zero in [(7,2,256,False),(26,9,15,False),(30,8,300,False),
                     (39,4,62,True),(47,5,16,True),(53,3,85,True),
                     (73,1,254,False),(81,8,31,False),(93,1,255,True)]:
    fold(key,{w},k,w*k,zero)
fold('82/positive',{24,42},255,65535)
# Fix the number of reports: one count byte and >=1 identifier per report.
assert fold(72,set(range(2,256)),127,255)==set(range(2,256))
# 55. The absent length is not an absent list. Additional list consumes its own LV.
for lci,caili in [(0,0),(1,0),(1,1)]:
    extra=2*lci+9*caili
    maximum=(65535-6-extra)//4
    record('55/'+str(lci)+str(caili),maximum,{4*k for k in range(lci,maximum+1)})
    assert 6+extra+4*maximum<=65535<6+extra+4*(maximum+1)
# 22,23: two-byte length of entry, PLMN + flags, plain LV (at least
# one ID in this snapshot), then additional length, and seven per item.
available=65535-(2+4+2+4+2)
assert available==int(facts[21]['budget']) and available//7==9360
assert available-7-1==int(facts[22]['budget'])
# 24,25: the same 80 octets can hold 40 SSTs or 16 SST+SD.
assert 32*(4+80)+4*113==3140
assert 40*2==16*5
# 64,70: without an enclosing count the end of the filter list is
# not established by the sibling count. Do not import the count width from a different caller.
assert facts[63]['gate']=='op_or_PFPI' and facts[69]['scope']=='R'
# Count field acceptance relation, independent of the parameter table contents.
branch=[]
for key,maxn in ((61,15),(67,63)):
    for op in ('create','delete','modify'):
        for e in (0,1):
            # EPS create has conflicting E language and a release-specific NOTE.
            # Sender selects E=1. Delete emits E=0. Do not infer receiver failure.
            values=set(range(1,maxn+1)) if op=='modify' or (op=='create' and e) else (
                   {0} if op=='delete' and not e else set())
            branch.append([key,op,e,min(values) if values else '-',max(values) if values else '-'])
assert sum(row[-1]=='-' for row in branch)==4
for op in ('create','delete','add','replace','remove','unchanged'):
    for name in ('full','identifiers'):
        values={n for n in range(16) if n==0}
        if name=='full' and op in ('create','replace','add'):
            values=set(range(int(op=='add'),16))
        if name=='identifiers' and op=='remove':values=set(range(1,16))
        branch.append([64 if name=='full' else 63,op,name,min(values),max(values)])
for bound in (8,16):
    for raw in range(2*bound):
        decoded=min(raw+1,bound)
        assert decoded-1==min(raw,bound-1)
# Distinguish declared count, accepted prefix and ignored IE with a following sibling.
def ursp(value):
    pos=0
    while pos<len(value):
        k=value[pos]
        if not k:return 'ignore-IE'
        pos+=k+1
        if pos>len(value):return 'truncated'
    return 'complete' if pos else 'empty'
for n in range(1,255):
    report=bytes([n])+bytes(n)
    assert ursp(report)=='complete' and ursp(report[:-1])=='truncated'
    assert ursp(report+b'\0')=='ignore-IE'
for name,cols,data in [('sets','id count min max cardinality length_bitmap',rows),
                      ('branches','id op selector min max',branch)]:
    with open('../u1-'+name+'.csv','w',newline='') as f:
        w=csv.writer(f)
        w.writerow(cols.split())
        w.writerows(data)
print('U1-sets',len(rows),len(branch),len(times),len(windows))
