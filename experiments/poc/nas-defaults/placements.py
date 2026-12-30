"""Static coverage per Registry rule. Candidate warnings are scoped, not reachability claims."""
import sys,csv
from pathlib import Path
from collections import defaultdict,Counter
from google.protobuf.descriptor_pb2 import FileDescriptorSet
out=Path(sys.argv[1]).resolve()/'J/gen'
sys.path.insert(0,str(out))
from nascodec.v1 import nas_options_pb2 as n
ds=FileDescriptorSet.FromString((out/'go.pb').read_bytes())
rules={r.id:r for fd in ds.file if fd.options.HasExtension(n.nas_file) for r in fd.options.Extensions[n.nas_file].rules}
msgs={fd.package+'.'+m.name:m for fd in ds.file for m in fd.message_type}
meta=lambda f:f.options.Extensions[n.nas]
short=lambda s:s.split('.')[-1]
def dump(name,rows):
    with (out/(name+'.csv')).open('w',newline='') as fp:csv.writer(fp,lineterminator='\n').writerows(rows)
    with (out/(name+'.csv')).open() as fp:
        for line in fp:print('J-'+name,line.rstrip())
def flatten(steps,guards=()):
    for s in steps:
        yield s,guards
        yield from flatten(s.steps,guards+(s.condition_rule_id,))
def byname(owner):
    return {f.name:f for f in msgs[owner].field}
def group(m,f):
    return m.oneof_decl[f.oneof_index].name if f.HasField('oneof_index') and not f.proto3_optional else ''
def kind(s):return n.NasLayoutStepKind.Name(s.kind).split('_KIND_')[-1]
def measure(members,wire):
    coords=set();issues=[];fixed=[];stride=0
    for f in members:
        a=meta(f)
        steps=[s for s,g in wire if s.field==f.name]
        width=next((n.NasLengthIndicator.Name(s.length_width) for s in steps if s.length_width),'')
        if a.bit_octet and a.bit_width and a.bit_msb:
            start=8*(a.bit_octet-1)+8-a.bit_msb
            mask=set(range(start,start+a.bit_width))
            if coords & mask:issues.append('overlap')
            coords.update(mask);fixed.append(f.name)
        elif width:issues.append('L2' if 'TWO' in width else 'L1')
        elif a.delegation_rule_id:issues.append('delegate')
        elif f.label==f.LABEL_REPEATED:issues.append('list')
        elif f.type==f.TYPE_MESSAGE:issues.append('child')
        elif f.type==f.TYPE_BYTES:issues.append('bytes')
        else:issues.append('scalar-unlocated')
    if coords:
        stride=(max(coords)+8)//8
        if len(coords)!=8*stride:issues.append('gap')
    return '|'.join(issues) or 'fixed',len(coords),stride
layouts=defaultdict(list)
result=[['id','owner','readiness','steps','blocks','max_depth','length','repeat','end_repeat','nonterminal_end','oneof','delegated','links','scalar_no_width','local_coordinate_overlap']]
summary=Counter()
for r in rules.values():
    if not r.HasField('element_layout'):continue
    owner=r.element_layout.element_message
    wire=list(flatten(r.element_layout.steps))
    layouts[owner].append((r.id,wire))
    kinds=Counter(kind(s) for s,g in wire)
    summary.update(kinds)
    fs=byname(owner) if owner in msgs else {}
    unlocated=[];hazards=[];ends=[];links=[];over=[];taken={}
    for i,(s,g) in enumerate(wire):
        for rid in (s.element_layout_rule_id,s.condition_rule_id,s.count_rule_id,s.length_derivation_rule_id,s.delegation_rule_id):
            if rid:assert rid in rules;links.append(rid)
        if s.termination==n.NAS_LAYOUT_TERMINATION_CONTAINER_END:
            ends.append(s.field)
            if any(kind(t) not in ('END','CONDITIONAL_BLOCK') for t,h in wire[i+1:]):hazards.append(s.field)
        if s.field not in fs or kind(s)!='FIELD':continue
        f=fs[s.field];a=meta(f)
        if a.placement_rule_id:continue
        if not a.bit_width and f.type not in (f.TYPE_BYTES,f.TYPE_MESSAGE,f.TYPE_STRING) and not s.octets:
            unlocated.append(f.name)
        if a.bit_octet and a.bit_msb and a.bit_width and not group(msgs[owner],f):
            start=(a.bit_octet-1)*8+8-a.bit_msb
            for bit in range(start,start+a.bit_width):
                if bit in taken:over.append(f.name)
                taken[bit]=f.name
    join=lambda l:'|'.join(sorted(set(l)))
    result.append([r.id,short(owner),n.NasRuleReadiness.Name(r.readiness).split('READINESS_')[-1],len(wire),
                   kinds['CONDITIONAL_BLOCK'],max([len(g) for s,g in wire] or [0]),kinds['LENGTH_FIELD'],kinds['REPEATED_ELEMENT'],len(ends),
                   join(hazards),kinds['ONE_OF_VARIANT'],kinds['DELEGATED_PAYLOAD'],len(links),join(unlocated),join(over)])
print('J-LAYOUT',len(rules),len(result)-1,len(layouts),summary)
assert len(rules)==833 and len(result)==206
dump('layout',result)
rows=[['rule','owner','anchor','anchor_type','anchor_guards','segment','members','evidence','bits','span_octets','tail_guards','linked_layouts']]
for r in rules.values():
    if not r.HasField('placement'):continue
    p=r.placement;owner,={f.message for seg in p.segments for f in seg.fields}
    fs=byname(owner);m=msgs[owner];anchor=p.after_block
    wire=[v for _,items in layouts[owner] for v in items]
    members=[f.name for f in fs.values() if group(m,f)==anchor]
    if members:shape='choice'
    else:
        f=fs[anchor]
        shape='repeated' if f.label==f.LABEL_REPEATED else n.NasIePresence.Name(meta(f).presence).split('_')[-1]
        members=[anchor]
    def guards(names):
        return join([g for s,gs in wire if s.field in names for g in gs]+[meta(fs[name]).condition_rule_id for name in names if meta(fs[name]).condition_rule_id])
    for i,seg in enumerate(p.segments,1):
        assert i==seg.segment
        names=[q.field for q in seg.fields]
        fields=[fs[k] for k in names]
        for f in fields:assert meta(f).placement_rule_id==r.id
        rows.append([r.id,short(owner),anchor,shape,guards(members),i,'|'.join(names),*measure(fields,wire),guards(names),join([k for k,w in layouts[owner]])])
assert len(rows)==25 and len({r[0] for r in rows[1:]})==10
dump('placements',rows)

B=bytes.fromhex
def sized(data):return len(data).to_bytes(2,'big')+data
def frame(tag,data):return bytes([tag])+sized(data)
tests=[['family','case','wire','expect']]
def add(f,k,raw,expect):tests.append([f,k,raw.hex(),expect])
for tp in [1,2]:
    for flag in [0,16,32,48]:
        head=bytes([1,flag|tp])
        ext=B('0101') if flag&16 else b''
        units=sized(B('010160')) if flag&32 else b''
        body=head+ext+units
        def rtp(k,data,e):add('rtp',str(tp)+'-'+str(flag)+'-'+k,B('2e0100cb')+frame(115,data),e)
        rtp('plain',sized(body),'valid')
        rtp('sibling',sized(body)+sized(B('02')),'valid')
        if flag&32:
            rtp('double',sized(head+ext+sized(B('010160020161'))),'size')
            rtp('short',sized(body[:-1])+sized(B('02')),'boundary')
        if flag&16:rtp('missing-ext',sized(head),'boundary')
rtp('delete',sized(B('01')),'valid')
for fl in [0,4,8,12]:
    for num in [0,1,2]:
        ids=b''.join(x.to_bytes(4,'big') for x in range(1,num+1))
        value=B('00f110')+bytes([fl])+(sized(ids) if fl&4 else ids)
        if fl&8:value+=sized(sized(B('0000000300')))
        expected='illegal-flags' if fl==8 else 'review-zero' if fl&4 and not ids else 'valid'
        for adjacent in (0,1):
            data=sized(value)+(sized(B('00f12000')) if adjacent else b'')
            add('cag',f'{fl}-{num}-{adjacent}',B('7e00420101')+frame(113,data),expected)
ra=B('7e00420101');cmd=B('2e0100cb')
lv=lambda body:bytes([len(body)])+body
tai=B('070000f110000001')
for pri in (0,1,255):
    for tail in (b'',tai):
        unit=lv(B('01020101')+bytes([pri])+tail)
        for adjacent in (0,1):
            add('nsag',f'{pri}-{len(tail)}-{adjacent}',ra+frame(124,unit+adjacent*B('050202010202')),'structure')
for value in ('0101','0101000001','010100','01010000'):
    add('demand',value,ra+B('61')+lv(lv(B(value))),'structure' if len(value) in (4,10) else 'short')
for cnt in (0,1,2,16,17):
    add('nssrg',str(cnt),ra+frame(112,lv(B('0101')+bytes(range(1,cnt+1)))),'trim' if cnt>16 else 'structure' if cnt else 'short')
for adjacent in (0,1):
    for ext in (0,1):
        group='xladn' if ext else 'ladn'
        def ladn(ch):return lv(lv(ch))+(B('0101') if ext else b'')+tai
        add(group,str(adjacent),(B('7e0054') if ext else ra)+frame(120 if ext else 121,ladn(b'a')+adjacent*ladn(b'b')),'structure')
for size in (0,1,2,16):
    # Opaque synthetic octets exercise field boundaries only.
    add('c0',str(size),ra+frame(116,B('0001')+bytes(16)+lv(bytes(size))+B('00006210100000000100')),'structure')
for k in [1,2,3]:
    for flag in (0,8):
        # Synthetic deletion rule isolates the following address. No session-state claim.
        head=B('2e0101c2')+bytes([16+k])+sized(B('01000140'))+B('06010001010001')
        data=bytes([k+flag])+bytes({1:4,2:8,3:12}[k])+(B('fe80')+bytes(13)+B('01') if flag else b'')
        add('pdu',f'{k}-{flag}',head+B('29')+lv(data),'structure')
for k in (0,1,2,3):
    for npar in (0,1,2):
        add('n3',f'{k}-{npar}',cmd+frame(112,lv(bytes(range(1,k+1)))+bytes([npar])+B('0101090203000001')[:(0,3,8)[npar]]),'probe')
for tail in ['','01','0101']:
    add('qos6',tail or 'empty',B('2e0101c9')+frame(122,B('01')+sized(B('c0'+tail))),'structure')
# Compare size after parsing, separated from the raw value.
def take(s,n):
    if len(s)<n:raise ValueError('boundary')
    return s[:n],s[n:]
def cut(s):
    h,s=take(s,2)
    return take(s,int.from_bytes(h,'big'))
def classify(s):
    frame,rest=cut(s[5:])
    assert not rest
    while frame:
        item,frame=cut(frame)
        qri,item=take(item,1)
        if not item:continue
        flag,item=take(item,1)
        if flag[0]&16:ext,item=take(item,2)
        if flag[0]&32:
            body,item=cut(item)
            n=0
            while body:
                h,body=take(body,2);items,body=take(body,h[1]);n+=1
            if n!=1:raise ValueError('size')
        if item:raise ValueError('boundary')
    return 'valid'
for fam,name,data,expected in tests[1:]:
    if fam=='rtp':
        try:result=classify(B(data))
        except ValueError as e:result=str(e)
        assert result==expected,(name,result)
    if fam=='nssrg' and int(name)>0:
        b=B(data)[8:]
        assert b[0]==len(b)-1
        assert len(b[3:][:16])==min(16,int(name))
dump('frames',tests)
