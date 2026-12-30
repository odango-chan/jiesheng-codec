"""Run /usr/bin/python3 experiments/poc/nas-defaults/relations.py trial at the repo root.
Generate U and V from P. Compare each independently with R. No side list is
consulted by the resolver. P, U and V have distinct compile/import environments.
"""
import ast,csv,json,re,shutil,subprocess,sys
from collections import Counter,defaultdict
from pathlib import Path
from google.protobuf import descriptor_pb2 as dp
import compare as base
import packed

def translate(src,k):
    if k=='P': return src
    if src.endswith((' [(NAS.O) = {}];',' [(NAS.C) = {}];')):
        return src.split(' [')[0]+';'
    if '(NAS.F)' not in src: return src
    keys=set(re.findall(r' (\w+): ',src))
    if not keys<=set('at msb bits lo hi'.split()): return src
    d=src.replace('(NAS.F)','(WIRE)')
    d=re.sub(r'\(WIRE\) = \{ bits: (\d+) \}',r'(BITS) = \1',d)
    if k=='S' and d.startswith('bytes '):
        assert keys=={'at','bits'}
        width=int(re.search(r'bits: (\d+)',d)[1])
        assert width%8==0
        d=d.replace('bits: '+str(width),'size: '+str(width//8))
    return d

def infer(kind,packed_slot,links):
    if kind=='bool' and packed_slot and not links: return 'O'
    if kind=='message' and not packed_slot and links==[(True,True,True)]: return 'C'
    raise ValueError('unresolved bare optional')

def width(kind,params):
    p=dict(params)
    if 'size' in p:
        size=p.pop('size')
        if kind!='bytes' or 'bits' in p or not 0<size<=0xffffffff//8 or p.get('msb',8)!=8:
            raise ValueError('size contract')
        p['bits']=size*8
    if 'bits' in p and p['bits']==0: raise ValueError('zero width')
    return p

def negative():
    good=(True,True,True)
    assert infer('bool',True,[])=='O' and infer('message',False,[good])=='C'
    cases=[('bool',False,[]),('bool',True,[good]),('message',False,[]),('message',True,[good]),
           ('message',False,[good,good]),('message',False,[(False,True,True)]),
           ('message',False,[(True,False,True)]),('message',False,[(True,True,False)])]
    for args in cases:
        try: infer(*args)
        except ValueError: continue
        raise AssertionError(args)
    for k,u in [('enum',dict(size=4)),('bytes',dict(size=0)),('bytes',dict(size=1,msb=3)),
                ('bytes',dict(size=1,bits=8)),('bytes',dict(size=1<<29)),('uint32',dict(bits=0))]:
        try: width(k,u)
        except ValueError: continue
        raise AssertionError(u)
    print('NEGATIVE 8 role, 6 size/width')

class Public(packed.Resolve):
    def __init__(self,out,k):
        super().__init__()
        from nascodec.v1 import nas_options_pb2 as n
        import nas_rules_pb2, nas_scalar_pb2 as common
        self.common=common
        self.flag=k
        self.tally=Counter()
        self.links=defaultdict(list)
        for r in nas_rules_pb2.DESCRIPTOR.GetOptions().Extensions[n.nas_file].rules:
            for b in r.condition.bindings:
                key=(b.field.message,b.field.field)
                self.links[key].append((r.readiness==n.NAS_RULE_READINESS_EXECUTABLE,
                    b.scope==n.NAS_CONDITION_SCOPE_BOTH,
                    b.presence_relation==n.NAS_CONDITION_PRESENCE_RELATION_BICONDITIONAL))
        parsed=dp.FileDescriptorSet.FromString((out/'all.pb').read_bytes())
        self.optional={(file.package+'.'+m.name,f.name) for file in parsed.file if file.name in base.files
                       for m in file.message_type for f in m.field if f.proto3_optional}
    def __call__(self,opts,c,f):
        key=f.containing_type.full_name,f.name
        po=f.containing_type.GetOptions()
        packing=po.HasExtension(c.PACK) and po.Extensions[c.PACK]!=c.OFF
        kind={f.TYPE_BOOL:'bool',f.TYPE_MESSAGE:'message',f.TYPE_BYTES:'bytes',
              f.TYPE_UINT32:'uint32',f.TYPE_UINT64:'uint64',f.TYPE_ENUM:'enum'}.get(f.type,'other')
        found=[(d,v) for d,v in opts.ListFields() if d.is_extension]
        if len(found)>1: raise ValueError('multiple field authorities')
        canon=dp.FieldOptions()
        if not found and key in self.optional:
            role=infer(kind,packing,self.links.get(key,[]))
            self.tally[role]+=1
            canon.Extensions[getattr(c,role)].SetInParent()
        elif found and found[0][0] in (self.common.BITS,self.common.WIRE):
            d,v=found[0]
            self.tally[d.name]+=1
            if d==self.common.BITS:
                assert kind in ('uint32','uint64','enum') and packing
                p={'bits':v}
            else:
                p={n.name:a for n,a in v.ListFields()}
                assert p
                if 'size' in p:
                    assert self.flag=='S'
                    self.tally['size']+=1
            for name,value in width(kind,p).items(): setattr(canon.Extensions[c.F],name,value)
        else:
            if found: assert found[0][0] in (c.M,c.C,c.O,c.F)
            canon.CopyFrom(opts)
        return super().__call__(canon,c,f)


def convert_v(root):
    with (base.HERE/'v-choices.csv').open() as stream:
        specs={(r['owner'],r['group']):r['SELECT'] for r in csv.DictReader(stream) if r['SELECT']}
    p=root/'nas_compact.proto'
    p.write_text(p.read_text().replace('optional bool omit_li = 29;', 'optional bool omit_li = 29;\n  optional bool local_counter = 30;')+(base.HERE/'select.inc').read_text())
    for name in base.files:
        p=root/name
        def owner(m):
            def choice(g):
                opt=specs.pop((m[1],g[1]),None)
                return g[0]+('\n    '+opt if opt else '')
            return re.sub(r'^  oneof (\w+) \{',choice,m[0],flags=re.M)
        p.write_text(re.sub(r'^message (\w+) \{[\s\S]*?^\}',owner,p.read_text(),flags=re.M))
        if re.search(r'\((WIRE|BITS)\)',p.read_text()) and 'import "nas_scalar.proto";' not in p.read_text():
            p.write_text(p.read_text().replace('import "nas_compact.proto";','import "nas_compact.proto";\nimport "nas_scalar.proto";'))
    assert not specs

class Linked(Public):
    # Resolve only from the candidate descriptors. No migration rows here.
    def __init__(self,out,k):
        super().__init__(out,k)
        from nascodec.v1 import nas_options_pb2 as n
        import nas_rules_pb2
        self.idx=defaultdict(dict)
        self.layouts={}
        self.same={}
        self.associations=Counter()
        self.keys=set()
        rules=nas_rules_pb2.DESCRIPTOR.GetOptions().Extensions[n.nas_file].rules
        def ref(x): return x.message,x.field
        def put(x,prop,rid):
            assert rid and prop not in self.idx[ref(x)]
            self.idx[ref(x)][prop]=rid
        for r in rules:
            if r.HasField('length_derivation'):
                m=r.length_derivation
                put(m.length_field,'length',r.id)
                if m.length_width_rule_id: put(m.length_field,'width',m.length_width_rule_id)
            if r.HasField('count'):
                m=r.count
                put(m.count_field,'count',r.id)
                if m.count_field.message==m.list_field.message:
                    assert ref(m.list_field) not in self.same
                    self.same[ref(m.list_field)]=m.count_field.field
            if r.HasField('element_layout'):
                name=r.element_layout.element_message
                assert name not in self.layouts
                self.layouts[name]=r.id
            for seg in r.placement.segments:
                for field in seg.fields: put(field,'tail',r.id)
            for field in r.consistency.fields: put(field,'check',r.id)
        print('INDEX',len(self.layouts),len(self.same),Counter(p for v in self.idx.values() for p in v))
        assert len(self.layouts)==(218 if out.parent.name=='T' else 205) and len(self.same)==27

    def __call__(self,opts,c,f):
        key=f.containing_type.full_name,f.name
        g=f.containing_oneof
        select=g is not None and g.GetOptions().HasExtension(c.SELECT)
        if opts.HasExtension(c.CASE):
            assert select and len(opts.ListFields())==1
            tmp=dp.FieldOptions()
            tmp.Extensions[c.F].code=opts.Extensions[c.CASE]
            opts=tmp
        role,u=super().__call__(opts,c,f)
        return self.join(c,f,key,g,select,role,u)

    def join(self,c,f,key,g,select,role,u):
        if role in ('M','C','O'):
            assert not select
            return role,u
        def bind(k,v):
            assert k not in u,(key,k)
            u[k]=v
            self.associations[k]+=1
        for prop,val in self.idx.get(key,{}).items(): bind(prop,val)
        if f.label==f.LABEL_REPEATED and f.message_type and not u.get('decode_only'):
            bind('layout',self.layouts[f.message_type.full_name])
        if key in self.same:
            if u.pop('local_counter',True): bind('counted_by',self.same[key])
            else: self.associations['exception']+=1
        assert 'local_counter' not in u
        if 'delegate' in u and f.type==f.TYPE_BYTES and 'bits' not in u and 'source' not in u:
            bind('source',c.Slot.DELEGATED)
        if select:
            s=g.GetOptions().Extensions[c.SELECT]
            assert key not in self.optional
            for p in ['selector','ancestor','origin']:
                if s.HasField(p): bind(p,getattr(s,p))
            if f.number==s.otherwise:
                assert 'code' not in u and not self.links.get(key)
            elif s.guarded:
                assert 'code' not in u and len(self.links[key])==1
            else:
                assert 'code' in u and s.HasField('code_kind')
                bind('code_kind',s.code_kind)
                pair=(g.full_name,u['code'])
                assert pair not in self.keys
                self.keys.add(pair)
        return role,u


def inspect(out,k):
    sys.path.insert(0,str(out))
    if k=='V':
        resolve=Linked(out,k)
        packed.inspect(out,k,resolve)
        print('RELATION',dict(resolve.associations),dict(resolve.tally))
        assert len(resolve.keys)==57 and resolve.tally['WIRE']==408
    elif k in 'US':
        resolve=Public(out,k)
        packed.inspect(out,k,resolve)
        print('PUBLIC',k,dict(resolve.tally))
        assert resolve.tally==Counter(O=108,C=10,BITS=38,WIRE=306,size=32 if k=='S' else 0)
    else: packed.inspect(out,k)

def main(path):
    path.mkdir()
    negative()
    with (base.HERE/'packed.csv').open() as stream: original=list(csv.DictReader(stream))
    inputs=[]
    with (base.HERE/'v-fields.csv').open() as stream:
        mapping={(v['owner'],v['field']):v for v in csv.DictReader(stream)}
    for k in 'RPUV':
        tree=path/k
        shutil.copytree('examples/NAS',tree)
        root=tree/'schema'
        out=tree/'gen'
        out.mkdir()
        if k!='R':
            base.fields=[dict(r,decl=translate(r['decl'],k)) for r in original]
            if k=='V':
                for r in base.fields:
                    row=mapping.pop((r['owner'],r['field']),None)
                    if row:
                        assert r['decl']==row['U']
                        r['decl']=row['V']
                assert not mapping
            with (tree/'decl.csv').open('w') as stream:
                writer=csv.DictWriter(stream,fieldnames=base.fields[0].keys())
                writer.writeheader()
                writer.writerows(base.fields)
            base.lookup={(r['owner'],r['field']):r for r in base.fields}
        if k!='R':
            base.prepare(root)
            markers={r['owner']:r['pack'] for r in base.fields if r.get('pack')}
            if k!='R':
                with (root/'nas_compact.proto').open('a') as stream: stream.write(packed.PACK)
                for name in base.files:
                    p=root/name
                    p.write_text(re.sub(r'^message (\w+) \{',lambda m:m[0]+('\n  option (NAS.PACK) = '+markers[m[1]]+';' if m[1] in markers else ''),p.read_text(),flags=re.M))
            if k=='V': convert_v(root)
            if k in 'UV':
                lib=(base.HERE/'nas_scalar.proto').read_text()
                if k=='S': lib=lib.replace('optional uint64 hi = 5;','optional uint64 hi = 5;\n  optional uint32 size = 6;')
                (root/'nas_scalar.proto').write_text(lib)
                for name in base.files:
                    f=root/name
                    if re.search(r'\((WIRE|BITS)\)',f.read_text()) and 'import "nas_scalar.proto";' not in f.read_text():
                        f.write_text(f.read_text().replace('import "nas_compact.proto";','import "nas_compact.proto";\nimport "nas_scalar.proto";'))
            lens=[len(r['decl']) for r in base.fields]
            print('COST',k,len(markers),sum(lens),sum(len('option (NAS.PACK) = '+v+';') for v in markers.values()),sum(p.stat().st_size for p in root.glob('*.proto')))
        names=['nascodec/v1/nas_options.proto']+sorted(p.name for p in root.glob('nas_*.proto'))
        subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),'--pyi_out='+str(out),
            '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',*names],cwd=root,check=True)
        subprocess.run([sys.executable,__file__,str(out),k],check=True)
        raw=json.loads((out/'result.json').read_text())
        if k=='R': baseline=raw[3]
        if k=='V':
            # compare.py strips field and message options, not the new OneofOptions.
            # Remove exactly SELECT after proving there are no other bytes in each changed option.
            import importlib
            sys.path.insert(0,str(out))
            c=importlib.import_module('nas_compact_pb2')
            names=[]
            for owner,h in raw[2].items():
                msg=dp.DescriptorProto.FromString(bytes.fromhex(h))
                for group in msg.oneof_decl:
                    if group.options.HasExtension(c.SELECT):
                        names.append((owner,group.name))
                        group.options.ClearExtension(c.SELECT)
                        assert not group.options.SerializeToString()
                        group.ClearField('options')
                raw[2][owner]=msg.SerializeToString(deterministic=True).hex()
            print('CHECK oneof options',names)
            assert len(names)==10
        changed=[key for key,x in raw[3].items() if baseline[key]!=x]
        print('RAW',k,len(changed))
        assert len(changed)==(28 if k!='R' else 0)
        raw[3]=json.loads((out/'norm.json').read_text())
        stub={}
        for n in base.files:
            for node in ast.parse((out/(n[:-6]+'_pb2.pyi')).read_text()).body:
                if isinstance(node,ast.ClassDef): stub[n,node.name]=ast.dump(node)
        raw.append(stub)
        print('STUB',k,len(stub),(out/'all.pb').stat().st_size)
        inputs.append(raw)
        for label,a,b in zip(['classes','api','shapes','effective','sites','stubs'],inputs[0],raw):
            if a!=b and isinstance(a,dict): print('DIFF',label,[key for key in a if a[key]!=b.get(key)][:10])
            assert a==b,(label,k)
    for k,r in zip('UV',inputs[2:]):
        base.boundaries(inputs[0][4],r[4])
        assert (path/k/'gen/bits.json').read_bytes()==(path/'P/gen/bits.json').read_bytes()
    print('PASS relations')
if __name__=='__main__':
    if len(sys.argv)>2: inspect(Path(sys.argv[1]),sys.argv[2])
    else: main(Path(sys.argv[1]).resolve())
