"""T: bounded projections. Never treat a graph path as a satisfying assignment."""
from collections import Counter, defaultdict
from pathlib import Path
from functools import lru_cache
import csv

def table(path):
    with open(path, encoding='utf-8-sig') as fh:
        return list(csv.DictReader(fh))

def write(name,header,rows):
    with open('../s-t-'+name+'.csv','w',newline='') as fh:
        out=csv.writer(fh)
        out.writerow(header.split())
        out.writerows(rows)

docs=Path('../../docs/validation/nas')
def pair(r):
    return r['owner'],r['field']
listed={pair(r):r for r in table(Path(__file__).with_name('repeated-v8.csv'))}
refs={(r['message'],r['field']):r for r in table(docs/'delegated-structure-registry-v8.csv')}
rules={r['rule_id']:r for r in table(docs/'schema-rules-v8.csv') if r['kind']=='DELEGATED_STRUCTURE'}
types={r['owner']:r for r in table('../s-types.csv')}
fields={pair(r):r for r in table('../s-fields.csv')}
sites={pair(r):r for r in table('../s-sites.csv')}
meta={pair(r):r for r in table('../s-lists.csv')}
assert len(fields)==1930 and len(types)==461 and set(meta)==set(listed)
assert len(refs)==123 and len(rules)==115 and set(rules)=={r['rule_id'] for r in refs.values()}
assert {k:r['delegate'] for k,r in fields.items() if r['delegate']}=={k:r['rule_id'] for k,r in refs.items()}
assert len(sites)==427
children=defaultdict(list)
for k,r in fields.items():
    children[k[0]].append((k,r['target']))
def name(k):return '.'.join(k)
@lru_cache(None)
def under(owner):
    out=set()
    for k,target in children[owner]:
        if k in refs or k in listed:out.add(k)
        if target in types:out.update(under(target))
    return frozenset(out)

# Each cap below assumes an active octet-progressing branch. Unmodelled
# siblings cost zero in this relaxation. Never assume a successful delegate.
widths={3:17,4:2,7:2,8:2,10:3,11:6,12:4,13:9,14:9,15:12,16:12,17:3,
        23:16,26:9,27:4,28:3,29:14,30:8,31:21,32:17,33:3,35:7,36:3,37:6,39:4,41:2,42:10,44:2,
        47:5,48:16,49:7,53:3,55:4,56:12,57:10,58:3,59:3,62:4,64:2,66:3,67:2,
        74:2,75:4,76:4,77:4,78:4,81:8,83:6,84:2}
# Additional local inequalities. Port projections assume a nonempty ID.
local={1:252,2:250,3:250,4:250,31:255,32:251,75:248,76:232,77:248,78:248}
paths=defaultdict(list)
def visit(owner,parts,cap,stack,guards,lists,scope):
    assert owner not in stack
    for k,target in children[owner]:
        r=fields[k]
        branch=guards
        if r['kind']=='CHOICE arm':
            branch=guards+[owner+'#'+r['group']+'='+k[1]]
        here=parts+[k[1]]
        bound=cap
        if k in sites:
            bound=int(sites[k]['S_site_max'])
            if target=='EapMessage':bound=1500
        if k in listed or k in refs:
            paths[k].append((scope,'.'.join(here),bound,'|'.join(branch),'|'.join(lists)))
        if target in types:
            visit(target,here,bound,stack+(owner,),branch,lists+([name(k)] if k in listed else []),scope)
for root,t in types.items():
    if t['kind']=='helper':continue
    cap=int(t['S_Vmax']) if t['S_Vmax'] else None
    visit(root,[root],1500 if root=='EapMessage' else cap,(),[],[],t['kind'])

def ceiling(k,cap):
    if k not in listed or listed[k]['class']=='E':return ''
    r=listed[k]
    idx=int(r['id'])
    hi=r['active_items'].split('..')[-1]
    candidates=[int(hi)] if hi.isdigit() else []
    for v in (cap,local.get(idx)):
        if v is not None:candidates.append(v//widths.get(idx,1))
    return min(candidates) if candidates else ''
details=[]
for k in sorted(set(refs)|set(listed)):
    for scope,path,cap,guards,parents in paths[k]:
        details.append([name(k),scope,path,cap,guards,parents,ceiling(k,cap)])
write('paths','field scope path enclosing_octets choice_arms parent_lists conditional_item_ceiling',details)
print('T-paths',len(details),Counter(r[1] for r in details),[name(k) for k in [*refs,*listed] if not paths[k]])
def nested(k,collection):
    return sorted(under(fields[k]['target']) & collection.keys())
def count(k,scope):
    return sum(p[0]==scope for p in paths[k])
def group(k):
    evidence=rules[refs[k]['rule_id']]['delegation_evidence']
    shape=rules[refs[k]['rule_id']]['shape']
    if evidence=='trace_nested':return shape
    if evidence=='outer_TV-1':return 'shared-low-nibble'
    if evidence=='outer_TV-3':return 'fixed-TV'
    if evidence.startswith('outer_'):return 'framed'
    return evidence
delegates=[]
for k,d in refs.items():
    rid=d['rule_id']
    owners=sorted({s for p in paths[k] for s in p[4].split('|') if s})
    delegates.append([rid,name(k),d['readiness'],group(k),d['bit_width'],rules[rid]['shape'],
                      count(k,'message'),count(k,'IE'),'|'.join(owners),d['delegated_specification'],
                      d['delegated_clause'],d['boundary_spec_ref']])
write('delegates','rule field readiness evidence local_bits source_shape message_paths IE_paths parent_lists owner clause boundary',delegates)
print('T-delegates',Counter(r[3] for r in delegates),sum(bool(r[8]) for r in delegates),
      len({r[0] for r in delegates if r[8]}))
lists=[]
for k,r in listed.items():
    i=int(r['id'])
    dependencies=nested(k,refs)
    inherited=[p[2] for p in paths[k] if p[2]!=None]
    cap=max(inherited,default=None)
    limit=ceiling(k,cap)
    flags=[]
    if r['class']=='E':flags.append('decoder-evidence')
    if r['class']=='U':flags.append('unsettled')
    if r['class']=='B':flags.append('branch')
    if r['class']=='D':flags.append('receive-disposition')
    if any(refs[x]['readiness']=='INCOMPLETE' for x in dependencies):flags.append('incomplete-child')
    if i in (70,71):flags.append('incomplete-layout')
    if i==27:flags.append('zero-clear-or-positive')
    lists.append([i,name(k),r['clause'],r['gate'],r['active_items'],meta[k]['SIZE'],r['count_rule'],
                  r['framing'],count(k,'message'),count(k,'IE'),cap,widths.get(i,1) if i!=94 else '',
                  local.get(i),limit,'|'.join(map(name,nested(k,listed))),
                  '|'.join(sorted({refs[z]['rule_id'] for z in dependencies})),'|'.join(flags)])
write('lists','id field clause guard active SIZE counter termination message_paths IE_paths outer_max min_charge local_budget conditional_count_max child_lists delegates caveats',lists)
print('T-lists',Counter(r[16] for r in lists),sum(bool(r[15]) for r in lists),
      sum(bool(r[14]) for r in lists),sum(bool(r[6]) for r in lists),sum(r[13]!='' for r in lists))
assert len(lists)==94 and sum(bool(r[6]) for r in lists)==29
for row in lists:
    if row[0] in local or row[13]=='':print('T-count',*row[:14])

ledger=table(docs/'s-t-endpoints.csv')
index={(r['path'],r['side']):r for r in ledger}
actual={}
for k,r in sites.items():
    for side in ('min','max'):
        left,right=r['S_type_'+side],r['S_site_'+side]
        if left!=right:actual[name(k),side]=(r['type'],left,right)
assert len(actual)==len(index)==len(ledger)==54
assert actual=={k:(r['type'],r['S_type'],r['S_site']) for k,r in index.items()}
assert len(set(r['path'] for r in ledger))==48
joint=[]
for r in ledger:
    k=tuple(r['path'].split('.'))
    d=nested(k,refs)
    ids=sorted({refs[z]['rule_id'] for z in d})
    ls=nested(k,listed)
    joint.append([r['path'],r['side'],r['decision'],sites[k]['S_capacity'],r['S_site'],
                  '|'.join(ids),'|'.join(map(name,ls))])
write('endpoints','path side decision capacity S_site delegate_rules descendant_lists',joint)
print('T-endpoints',Counter(r[2] for r in joint),Counter((bool(r[5]),bool(r[6])) for r in joint))
# Finite structural length sets. The three TAI encodings carry k logical
# identities in one region. Index by logical count to prevent overspending.
tai=[{0}]+[set() for _ in range(16)]
for total in range(1,17):
    for k in range(1,total+1):
        tai[total].update(x+y for x in tai[total-k] for y in (4+3*k,7,1+6*k))
t=set.union(*tai[1:])
assert min(t)==7 and max(t)==112 and 8 not in t
ss={2,3,5,6,9}
ladn={2+d+v for v in t for d in range(1,101)}
def sums(label,items,limit,zero):
    row={0}
    union=set(row) if zero else set()
    for n in range(1,limit+1):
        row={x+y for x in row for y in items}
        union.update(row)
        sizes.append([label,n,min(row),max(row),len(row),'|'.join(map(str,sorted(set(range(min(row),max(row)+1))-row)))])
    print('T-domain',label,min(union),max(union),len(union),'holes',sorted(set(range(min(union),max(union)+1))-union)[:18])
    return union
sizes=[]
for i,row in enumerate(tai[1:],1):
    sizes.append(['TAI',i,min(row),max(row),len(row),'|'.join(map(str,sorted(set(range(min(row),max(row)+1))-row)))])
assert max(sums('requested-or-allowed',ss,8,False))==72
assert max(sums('configured-or-pending',ss,16,False))==144
assert sums('LADN',ladn,8,True)=={0,*range(10,1713)}
assert sums('PLMN',{3},85,True)==set(range(0,256,3))
assert sums('reactivation-pairs',{2},256,False)==set(range(2,513,2))
assert max(sums('alternative-positive',{x+y for x in ss for y in ss},8,False))==144
print('T-TAI',len(t),sorted(set(range(7,113))-t))
# Independent wire witnesses. The aggregate TAI cap concerns identities,
# even when consecutive identities do not consume additional octets.
tais=b''.join(b'\x00\x00\xf1\x10'+i.to_bytes(3,'big') for i in range(1,17))
assert len(tais)==112
values=[]
for i in range(8):
    dnn=b'\x31'+bytes([97+i])*49+b'\x31'+b'b'*49
    values.append(bytes([len(dnn)])+dnn+bytes([len(tais)])+tais)
assert len(b''.join(values))==1712
# 8-bit definition region minus precedence, category, criteria length,
# component type and count. Every additional sibling spends that same budget.
for cost,bound in [(1,250),(17,14),(2,125)]:
    assert 5+cost*bound<=255<5+cost*(bound+1)
assert (255-5)//18==13
# Non-3GPP device: include each port count iff that list is active.
# Enumerate both the original six-bit and the seven-bit candidates.
cases=[]
for width in (6,7):
    for ident in range(1,1<<width):
        for mode,v4,v6 in [('IPv4',0,0),('IPv4',4,0),('IPv6',0,16),('IPv6',0,17),
                           ('dual',0,16),('dual',0,17),('dual',4,16),('dual',4,17)]:
            columns=2 if mode=='dual' else 1
            fixed=2+ident+v4+v6+columns
            upper=(255-fixed)//4
            # Construct all active splits at the frontier and one beyond.
            for total in [upper,upper+1]:
                for a in (range(1,total) if columns==2 else [total if mode=='IPv4' else 0]):
                    b=total-a
                    def ports(q):
                        return bytes([q])+b''.join(i.to_bytes(2,'big')*2 for i in range(1,q+1)) if q else b''
                    flags=(2+bool(v4) if mode=='IPv4' else 2+int(v6==17) if mode=='IPv6'
                           else (1 if v4 else 2)+4+(8 if v6==16 else 16)+32)
                    body=bytes([ident])+b'a'*ident+bytes([flags])+bytes(v4)+ports(a)+bytes(v6)+ports(b)
                    assert (len(body)<=255)==(total==upper)
                    if total==upper:
                        raw=bytes([len(body)])+body
                        end=raw[0]+1
                        cursor=2+raw[1]+1+v4
                        if a:cursor+=1+4*raw[cursor]
                        cursor+=v6
                        if b:cursor+=1+4*raw[cursor]
                        assert cursor==end==len(raw)
            cases.append([width,ident,mode,v4,v6,upper,fixed+4*upper,upper+1,fixed+4*(upper+1)])
write('ports','width id_octets form IPv4 IPv6 sum_max body_octets next_count next_body',cases)
print('T-ports',len(cases),[r for r in cases if r[0]==7 and r[1] in (1,127)])

def device(w,width):
    # One entry in the suspension branch, with no connection information.
    if not w or w[0]!=len(w)-1 or len(w)<2:return 'outer'
    n=w[1]&((1<<width)-1)
    if n!=len(w)-2:return 'residue-or-short'
    return 'bounded'
for width in (6,7):
    for size in (1,63,64,127,128):
        raw=bytes([size+1,size])+b'a'*size
        assert (device(raw,width)=='bounded')==(size<1<<width)
        assert device(raw[:-1],width)=='outer'
        assert device(raw+b'\0',width)=='outer'
        print('T-id',width,size,device(raw,width))

# TS 24.501 9.11.3.38. Each positive witness uses SST + SD. Category
# and precedence are distinct. No opaque OS identifier is needed.
def definition(i):
    item=b''.join(bytes([4,1])+int(1+i*50+k).to_bytes(3,'big') for k in range(50))
    criteria=bytes([2,50])+item
    body=bytes([i,i,len(criteria)])+criteria
    assert len(criteria)==252 and len(body)==255
    return bytes([len(body)])+body

def check_definitions(raw):
    end=len(raw)
    pos=items=0
    while pos<end:
        if items==32:return 'excess'
        stop=pos+1+raw[pos]
        if stop>end or stop-pos<6:return 'short'
        if raw[pos+2]&128 or raw[pos+3]!=stop-pos-4 or raw[pos+4]!=2:return 'branch'
        k=raw[pos+5]
        pos+=6
        if k==0:return 'empty'
        for _ in range(k):
            if pos>=stop or raw[pos] not in (1,4):return 'child'
            pos+=raw[pos]+1
        if pos!=stop:return 'mismatch'
        items+=1
    return 'exact'

blob=b''.join(definition(i) for i in range(32))
assert len(blob)==8192 and check_definitions(blob)=='exact'
assert check_definitions(blob+bytes.fromhex('0700000402010101'))=='excess'
assert check_definitions(blob[:-1])=='short'
assert check_definitions(blob[:5]+bytes([51])+blob[6:])=='child'
assert all(check_definitions(blob[:end])==('exact' if end%256==0 else 'short') for end in range(8193))
print('T-definitions',len(blob),8320-len(blob),8193)
# TS 23.003 9.1/9.1.1. One label has a length and at least one character.
assert 5+83*3<=255<5+84*3
assert 2+2+min(t)==11
print('T-DNN','APN conditional pair ceiling',83,'LADN first nonempty',11)

# Joint physical and logical count limits. Charge the outer indicator only
# once. Keep the full cross product of attainable window totals up to 251.
assert int(types['SnssaiTimeValidityInformation']['S_Vmax'])==255
assert fields['SnssaiTimeValidityEntry','length']['lower']=='20'
assert fields['SnssaiTimeValidityWindow','length_of_time_window']['lower']=='16'
assert int(types['SnssaiLocationValidityInformation']['S_Vmax'])==38608
assert int(types['PartialNssai']['S_Vmax'])==805
assert int(types['OperatorDefinedAccessCategoryDefinitions']['S_Vmax'])==8320
assert fields['Non3gppDevice','length_of_non_3gpp_device_identifier']['bit_width']=='6'
def bounded(label,items,n,limit):
    row={0}
    union=set()
    for k in range(1,n+1):
        row={x+y for x in row for y in items if x+y<=limit}
        union.update(row)
        sizes.append([label,k,min(row,default=''),max(row,default=''),len(row),'|'.join(map(str,sorted(set(range(min(row),max(row)+1))-row))) if row else ''])
    return union
windows=bounded('windows',{17,18,26},15,251)
entry={2+x+w for x in ss for w in windows if 2+x+w<=255}
times=bounded('time-entries',entry,16,255)
assert min(times)==21 and max(times)==255
assert [r[1] for r in sizes if r[0]=='time-entries' and not r[4]]==[13,14,15,16]
assert [r[1] for r in sizes if r[0]=='windows' and not r[4]]==[15]
def time_entry(i,sd):
    sid=bytes([4,1,0,0,i]) if sd else bytes([1,i])
    window=bytes([16])+(1<<32).to_bytes(8,'big')+(2<<32).to_bytes(8,'big')
    body=sid+bytes([len(window)])+window
    return bytes([len(body)])+body
assert len(b''.join(time_entry(i,i==12) for i in range(1,13)))==255
assert len(b''.join(time_entry(i,False) for i in range(1,14)))==273
partial_tai=set.union(*tai[1:16])
assert max(sums('partial',{s+1+v for s in ss for v in partial_tai},7,True))==805
assert max(sums('extended-ladn',{x+y for x in ladn for y in ss},8,True))==1784
assert max(sums('on-demand',{1+x+y for x in ss for y in (0,3)},16,False))==208
assert max(sums('snpn',{9},15,False))==135
assert max(sums('ladn-indication',set(range(2,102)),8,True))==808
cells=b''.join((i<<4).to_bytes(5,'big')+bytes.fromhex('00f110') for i in range(1,301))
body=bytes.fromhex('080100000101000002012c')+cells
assert len(body)==2411 and 16*(len(body)+2)==38608
print('T-time',len(times),max(times),'location',len(body),'partial-tai',max(partial_tai))
write('domains','projection count min max cardinality gaps',sizes)

# Directional model, independent of the reference engine. An allowed
# NSSAI retains a bounded prefix. Requested has no implicit skip here.
def receive_list(frame,limit):
    if len(frame)<2 or frame[1]>len(frame)-2:return 'truncated'
    end=2+frame[1]
    if not 2<=frame[1]<=144:return 'length'
    items=[]
    cursor=2
    while cursor<end and len(items)<limit:
        n=frame[cursor]
        if n+1 not in ss or n>=end-cursor:return 'invalid-item'
        items.append(frame[cursor+1:cursor+1+n])
        cursor+=n+1
    return (items,frame[cursor:end],frame[end:])

def send_list(items,limit):
    if not 1<=len(items)<=limit or any(len(v)+1 not in ss for v in items):return None
    return b''.join(bytes([len(v)])+v for v in items)

checks=0
for tag,limit in [(21,8),(49,16)]:
    for n in sorted(ss):
        entries=[bytes([k])* (n-1) for k in range(1,limit+1)]
        raw=send_list(entries,limit)
        assert len(raw)==limit*n
        assert send_list(entries+[entries[0]],limit) is None
        suffix=b'\x64\x01\x00'
        for tail_len in range(145-len(raw)):
            tail=b'\xff'*tail_len
            frame=bytes([tag,len(raw)+tail_len])+raw+tail+suffix
            assert receive_list(frame,limit)==(entries,tail,suffix)
            assert receive_list(frame[:2+len(raw)+tail_len-1],limit)=='truncated'
            bad=bytearray(frame)
            bad[2+(limit-1)*n]=255
            assert receive_list(bytes(bad),limit)=='invalid-item'
            checks+=1
print('T-prefix',checks)
# Presence from the independent end, with an explicit empty value.
def optional_octet(region):
    if not region:return ()
    if len(region)==1:return (region[0],)
    raise ValueError
assert optional_octet(b'')==() and optional_octet(b'\x00')==(0,)
try:optional_octet(b'\x00\x00')
except ValueError:pass
else:raise AssertionError

assert len(details)==1660 and all(paths[k] for k in [*refs,*listed])
assert sum(bool(r[15]) for r in lists)==55 and sum(bool(r[14]) for r in lists)==37
assert len({r[0] for r in delegates if r[8]})==48
assert sum(r[13]!='' for r in lists)==93
assert check_definitions(bytes.fromhex('0700000402010101')*33)=='excess'
assert checks==850
