"""Generate W from V, compile without F and reconstruct from W descriptors only."""
import ast, csv, json, re, shutil, subprocess, sys
from pathlib import Path
from collections import Counter
from google.protobuf import descriptor_pb2 as dp
import compare as base
import packed
from relations import Linked, infer

# Source migration only. DEFAULT_BIND distributes a domain reference, never a width.
def migrate(rows):
    groups={}
    for r in rows:
        groups.setdefault(r['owner'],[]).append(r)
    defaults={}
    for name,group in groups.items():
        ids=[re.search(r'delegate: ("[^"]+")',r['decl']) for r in group]
        if len(ids)>1 and all(ids) and len({m[1] for m in ids})==1 and all('(NAS.F)' in r['decl'] for r in group):
            defaults[name]='option (NAS.DEFAULT_BIND) = '+ids[0][1]+';'
        if sum('multiplicity: UNSET' in r['decl'] for r in group)==4:
            assert all(r['header']=='SM' for r in group[:4])
            defaults[name]='option (NAS.PREFIX_REPETITION) = UNSET;'
    # Preserve missing source for the two plain children. Do not propagate to bit fields.
    defaults['RemoteUeContext']='option (NAS.DEFAULT_SOURCE) = ABSENT;'
    assert len(defaults)==4
    for r in rows:
        src=r['decl']
        if '(NAS.F)' not in src: continue
        start,body=src.split(' [(NAS.F) = { ')
        p=dict(re.findall(r'(\w+): ("[^"]*"|\w+)',body))
        assert ' '.join(k+': '+v for k,v in p.items())+' }];'==body
        args=[]
        wire=['%s: %s'%(k,p.pop(k)) for k in ('at','msb','bits','lo','hi') if k in p]
        if wire: args.append('(WIRE) = { '+' '.join(wire)+' }')
        if 'delegate' in p:
            rid=p.pop('delegate')
            if r['owner'] not in defaults: args.append('(NAS.BIND) = '+rid)
            else: assert rid in defaults[r['owner']]
            if src.startswith('bytes '):
                if p.get('source')=='DELEGATED': del p['source']
                elif 'source' not in p and wire: p['source']='WIRE'
        elif 'source' in p and 'code' not in p and not any('bits:' in w for w in wire):
            assert p.pop('source')=='WIRE'
        if 'multiplicity' in p:
            rep=p.pop('multiplicity')
            if rep=='REQUIRED_LIST': args.append('(NAS.MIN_ITEMS) = 1')
            else: assert rep=='UNSET' and 'PREFIX_REPETITION' in defaults[r['owner']]
        for k,v in p.items(): args.append('(NAS.'+('CASE' if k=='code' else k.upper())+') = '+v)
        r['decl']=start+(' ['+', '.join(args)+']' if args else '')+';'
    return defaults

class NoF(Linked):
    def __init__(self,out):
        super().__init__(out,'W')
        from nascodec.v1 import nas_options_pb2 as n
        import nas_rules_pb2
        rules=nas_rules_pb2.DESCRIPTOR.GetOptions().Extensions[n.nas_file].rules
        self.domains={r.id for r in rules if r.HasField('delegated')}
        assert len(self.domains)==115

    def __call__(self,opts,c,f):
        assert not hasattr(c,'F')
        key=f.containing_type.full_name,f.name
        mo=f.containing_type.GetOptions()
        g=f.containing_oneof
        select=g is not None and g.GetOptions().HasExtension(c.SELECT)
        ext={d:v for d,v in opts.ListFields() if d.is_extension}
        if any(d in ext for d in (c.M,c.C,c.O)):
            assert len(ext)==1 and not select
            return packed.Resolve.__call__(self,opts,c,f)
        u={}
        role=''
        repeated=f.label==f.LABEL_REPEATED
        if key in self.optional:
            assert not ext
            kind={f.TYPE_BOOL:'bool',f.TYPE_MESSAGE:'message'}[f.type]
            role=infer(kind,mo.HasExtension(c.PACK) and mo.Extensions[c.PACK]!=c.OFF,self.links.get(key,[]))
        if self.common.WIRE in ext:
            assert self.common.BITS not in ext
            u.update({d.name:v for d,v in ext.pop(self.common.WIRE).ListFields()})
            assert u
        if self.common.BITS in ext: u['bits']=ext.pop(self.common.BITS)
        prefix=mo.HasExtension(c.PREFIX) and f.index<(5 if mo.Extensions[c.PREFIX]==c.PROTECTED else 4)
        if prefix and mo.HasExtension(c.PREFIX_REPETITION):
            assert mo.Extensions[c.PREFIX]==c.SM and mo.Extensions[c.PREFIX_REPETITION]==c.Slot.UNSET
            u['multiplicity']=c.Slot.UNSET
        if c.MIN_ITEMS in ext:
            assert repeated and ext.pop(c.MIN_ITEMS)==1
            u['multiplicity']=c.Slot.REQUIRED_LIST
        for opt,name in [(c.CASE,'code'),(c.ORDER,'order'),(c.LOCAL_COUNTER,'local_counter'),
                         (c.VALUE_BITS,'value_bits'),(c.DECODE_ONLY,'decode_only'),(c.LAYOUT,'layout')]:
            if opt in ext: u[name]=ext.pop(opt)
        if 'code' in u: assert select
        if 'local_counter' in u: assert repeated and key in self.same
        if c.BIND in ext or mo.HasExtension(c.DEFAULT_BIND):
            rid=ext.pop(c.BIND) if c.BIND in ext else mo.Extensions[c.DEFAULT_BIND]
            assert rid in self.domains and not repeated and not prefix
            u['delegate']=rid
            u['source']=c.Slot.DELEGATED if f.type==f.TYPE_BYTES else c.Slot.WIRE
        elif (not prefix and not role and not repeated and not g and not mo.HasExtension(c.PACK)
              and not set(u).intersection(('bits','at','layout')) and
              not set(self.idx.get(key,{})).intersection(('length','count'))):
            u['source']=mo.Extensions[c.DEFAULT_SOURCE] if mo.HasExtension(c.DEFAULT_SOURCE) else c.Slot.WIRE
        if c.SOURCE in ext: u['source']=ext.pop(c.SOURCE)
        assert not ext,(key,ext)
        role,u=self.resolve(f,c,role,u)
        return self.join(c,f,key,g,select,role,u)

def inspect(out):
    sys.path.insert(0,str(out))
    obj=NoF(out)
    packed.inspect(out,'W',obj)
    assert len(obj.keys)==57
    print('W JOINS',dict(obj.associations))

def main(path):
    tree=path/'W'
    tree.mkdir()
    root=tree/'schema'
    out=tree/'gen'
    out.mkdir()
    shutil.copytree(path/'V/schema',root)
    shutil.copytree(path/'V/nascodec',tree/'nascodec')
    with (path/'V/decl.csv').open() as stream: rows=list(csv.DictReader(stream))
    old=[r['decl'] for r in rows]
    defaults=migrate(rows)
    print('DEFAULTS',defaults)
    mapping={(r['owner'],r['field']):(s,r['decl']) for s,r in zip(old,rows) if s!=r['decl']}
    assert len(mapping)==230
    with (tree/'decl.csv').open('w') as stream:
        writer=csv.DictWriter(stream,fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)
    lib=root/'nas_compact.proto'
    lib.write_text(lib.read_text().replace('  optional Slot F = 58004;\n','')+(base.HERE/'orthogonal.inc').read_text())
    for file in base.files:
        target=root/file
        def update(block):
            text=block[0]
            name=block[1]
            if name in defaults: text=text.replace('{','{\n  '+defaults[name],1)
            for key in list(mapping):
                if key[0]!=name: continue
                src,dst=mapping.pop(key)
                assert text.count(src)==1
                text=text.replace(src,dst)
            return text
        text=re.sub(r'^message (\w+) \{[\s\S]*?^\}',update,target.read_text(),flags=re.M)
        if '(WIRE)' in text and 'import "nas_scalar.proto";' not in text:
            text=text.replace('import "nas_compact.proto";','import "nas_compact.proto";\nimport "nas_scalar.proto";')
        assert '(NAS.F)' not in text
        target.write_text(text)
    assert not mapping
    lens=sorted(len(r['decl']) for r in rows)
    print('W COST',sum(lens),sum(map(len,defaults.values())),sum(p.stat().st_size for p in root.glob('*.proto')),
          lens[(95*len(rows)+99)//100-1],sum(n>120 for n in lens),sum(' [' not in r['decl'] for r in rows))
    inputs=['nascodec/v1/nas_options.proto']+sorted(p.name for p in root.glob('nas_*.proto'))
    subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),'--pyi_out='+str(out),
                    '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',*inputs],cwd=root,check=True)
    subprocess.run([sys.executable,__file__,str(out),'inspect'],check=True)
    def data(k,file): return json.loads((path/k/'gen'/file).read_text())
    raw=data('W','result.json')
    v=data('V','result.json')
    for i,label in enumerate(['classes','python','shape','raw','sites']):
        if raw[i]!=v[i] and isinstance(v[i],dict):
            print(label,[(k,v[i][k],raw[i].get(k)) for k in v[i] if v[i][k]!=raw[i].get(k)][:6])
        assert raw[i]==v[i],label
    assert data('R','norm.json')==data('W','norm.json')
    assert data('P','bits.json')==data('W','bits.json')
    def stubs(k):
        return {(n,node.name):ast.dump(node) for n in base.files
                for node in ast.parse((path/k/'gen'/(n[:-6]+'_pb2.pyi')).read_text()).body
                if isinstance(node,ast.ClassDef)}
    assert stubs('R')==stubs('W')
    print('W PASS',len(stubs('W')),(out/'all.pb').stat().st_size)
    base.boundaries(data('R','result.json')[4],raw[4])

if __name__=='__main__':
    (inspect if len(sys.argv)>2 else main)(Path(sys.argv[1]).resolve())
