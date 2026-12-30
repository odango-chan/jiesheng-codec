"""Temporary S authoring input. Compile and re-read without a supplement."""
from pathlib import Path
from collections import Counter
import sys,re,shutil,subprocess,ast,csv
from google.protobuf import descriptor_pb2 as dp
from compare import files
trial=Path(sys.argv[1]).resolve()
src,dst=trial/'typed-p',trial/'typed-s'
sys.path.insert(0,str(src/'gen'))
import nas_compact_pb2 as c,nas_scalar_pb2 as scalar,nas_links_pb2 as links,wire_p_pb2 as w
from nascodec.v1 import nas_options_pb2 as n
datasets={}
def read(d):
    ds=dp.FileDescriptorSet.FromString((d/'gen/all.pb').read_bytes())
    datasets[d]=ds
    return {m.name:m for f in ds.file if f.name in files for m in f.message_type}
def cover(m):
    # A closed, octet-aligned product of mandatory scalar regions.
    # Never read nas_ie endpoints to compute its width.
    if not m.field or m.oneof_decl or m.options.HasExtension(w.support):return
    occupied=set()
    def put(start,width):
        if width<=0 or start<0 or width>524280:return False
        span=range(start,start+width)
        if not occupied.isdisjoint(span):return False
        occupied.update(span)
        return True
    for f in m.field:
        if f.label==f.LABEL_REPEATED or f.type in (f.TYPE_MESSAGE,f.TYPE_STRING,f.TYPE_BYTES):return
        if not f.options.HasExtension(scalar.WIRE):return
        if len(f.options.ListFields())!=1:return
        r=f.options.Extensions[scalar.WIRE]
        if not r.at or not r.msb or r.msb>8:return
        if not put((r.at-1)*8+8-r.msb,r.bits):return
    if m.options.HasExtension(n.nas_wire):
        for r in m.options.Extensions[n.nas_wire].fixed_bit_regions:
            if not put((r.bit_octet-1)*8+8-r.bit_msb,r.bit_width):return
    if len(occupied)%8 or max(occupied)+1!=len(occupied):return
    return len(occupied)//8

old=read(src)
drop=set()
for k,m in old.items():
    if not m.options.HasExtension(n.nas_ie):continue
    width=cover(m)
    if width is not None:
        t=m.options.Extensions[n.nas_ie]
        if t.value_min_octets==t.value_max_octets==width:drop.add(k)
        else:print('S-open-tail',k,width,t.value_min_octets,t.value_max_octets)
print('S-fixed',len(drop),sorted(drop))
for sub in ('schema','nascodec'):shutil.copytree(src/sub,dst/sub)
def edit(match):
    name,s=match[1],match[0]
    if name in drop:
        s,num=re.subn(r'(?m)^    value_(?:min|max)_octets: [0-9]+[ \t]*\n','',s)
        assert num==2,(name,num)
    if name=='RelayKeyRequestParameters':
        s=s.replace('value_max_octets: 65536','value_max_octets: 65535',1)
    if name=='RelayKeyRequest':
        s,num=re.subn(r'(relay_key_request_parameters = 6 .*form: )LV\b',r'\1LV_E',s)
        assert num==1
    if name in ('PduSessionEstablishmentAccept','ServiceLevelAuthenticationCommand','ServiceLevelAuthenticationComplete'):
        s,num=re.subn(r' max_octets: 65536\b','',s)
        assert num==1,(name,num)
    return s
root=dst/'schema'
for f in files:
    a=root/f
    a.write_text(re.sub(r'^message (\w+) \{[\s\S]*?^\}',edit,a.read_text(),flags=re.M))
gen=dst/'gen';gen.mkdir()
subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(gen),'--pyi_out='+str(gen),
                '--descriptor_set_out='+str(gen/'all.pb'),'--include_imports','nascodec/v1/nas_options.proto',
                *sorted(p.name for p in root.glob('*.proto'))],cwd=root,check=True)
new=read(dst)
assert len(new)==len(old)==461 and sum(len(m.field) for m in new.values())==1930
def costs(home):
    return sum((home/'schema'/f).stat().st_size for f in files),(home/'gen/all.pb').stat().st_size
def counts(msgs):
    type_fields=site_fields=0
    for m in msgs.values():
        if m.options.HasExtension(n.nas_ie):
            t=m.options.Extensions[n.nas_ie]
            type_fields+=sum(t.HasField('value_'+x+'_octets') for x in ('min','max'))
        if m.options.HasExtension(n.nas_message):
            for f in m.field:
                for ext in (c.M,c.C,c.O):
                    if f.options.HasExtension(ext):
                        site_fields+=sum(f.options.Extensions[ext].HasField(x+'_octets') for x in ('min','max'))
    return type_fields,site_fields
print('S-author',counts(old),counts(new),'schema and descriptor bytes',costs(src),costs(dst))
for f in files:
    stub=f[:-6]+'_pb2.pyi'
    assert ast.dump(ast.parse((gen/stub).read_text()))==ast.dump(ast.parse((src/'gen'/stub).read_text()))
print('S-stubs identical')

for name,m in new.items():
    if not m.options.HasExtension(n.nas_ie):continue
    t=m.options.Extensions[n.nas_ie]
    if name in drop:
        assert not t.HasField('value_min_octets') and not t.HasField('value_max_octets')
        width=cover(m)
        assert width
        t.value_min_octets=t.value_max_octets=width
    previous=old[name].options.Extensions[n.nas_ie]
    if name=='RelayKeyRequestParameters':
        assert t.value_max_octets==65535 and previous.value_max_octets==65536
        previous.value_max_octets=65535
    assert previous==t,name
(gen/'restored.pb').write_bytes(datasets[dst].SerializeToString())
from relation_lsp import py,buf
py(dst,'M')
buf(dst,'M')

subprocess.run([sys.executable, str(Path(__file__).with_name('source_t.py')), str(trial)], check=True)
