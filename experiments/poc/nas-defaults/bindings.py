"""W -> X (ID), Y (symbol), Z (compound binding). Run after orthogonal.py."""
import ast,csv,json,re,shutil,subprocess,sys
from pathlib import Path
from collections import Counter,defaultdict
from google.protobuf import descriptor_pb2 as dp
import compare as base
import packed
from relations import Linked,infer

def symbol(rid,layout):
    assert re.fullmatch(r'R-[A-Z0-9_-]+',rid)
    return ('L_' if layout else 'D_')+rid[2:].removeprefix('DELEGATED-').replace('-','_')

def index(entries):
    table={}
    for rid,layout in entries:
        name=symbol(rid,layout)
        if name in table: raise ValueError('ambiguous key')
        table[name]=rid
    return table

def numbering(root):
    # The full pinned v8 registry defines a version-local rank. The emitted subset never defines rank.
    rows=re.findall(r'^    id: "([^"]+)"\n    kind: NAS_RULE_KIND_(DELEGATED_STRUCTURE|ELEMENT_LAYOUT)
    enum=''
    if kind!='X':
        enum='message Rules {\n  enum Key {\n    NO_RULE = 0;\n'
        enum+=''.join('    '+key+' = '+str(i)+';\n' for key in sorted(keys) for i in [rank[key]])
        enum+='  }\n}\n'
    typ='string' if kind=='X' else 'Rules.Key'
    fields='  optional '+typ+' BIND = 58202;\n  optional Slot.Source SOURCE = 58203;\n'
    if kind=='Z':
        enum+='message Binding {\n  optional Rules.Key key = 1;\n  optional Slot.Source source = 2;\n}\n'
        fields='  optional Binding BIND = 58204;\n'
    return '\n'+enum+'''message Defaults {
  optional '''+typ+''' bind = 1;
  optional Slot.Source source = 2;
  optional Slot.Multiplicity prefix_repetition = 3;
}
extend google.protobuf.MessageOptions {
  optional Defaults DEFAULTS = 58201;
}
extend google.protobuf.FieldOptions {
'''+fields+'}\n'

def transform(tree,kind):
    root=tree/'schema'
    keys=set()
    def key(rid,layout=False):
        val=symbol(rid,layout)
        keys.add(val)
        return '"'+rid+'"' if kind=='X' else val
    def decl(src):
        if kind=='K' and re.search(r'\b(delegate|layout): "',src):
            def bind(m): return 'bind: '+key(m[2],m[1]=='layout')
            src=re.sub(r'\b(delegate|layout): "([^"]+)"',bind,src)
            return src.replace(' multiplicity: REQUIRED_LIST }];',' }, (SIZE).min = 1];')
        if ' [' not in src: return src
        prefix,options=src[:-2].split(' [',1)
        if not re.search(r'\(NAS\.(BIND|SOURCE|LAYOUT|LOCAL_COUNTER|ORDER|MIN_ITEMS|VALUE_BITS|DECODE_ONLY)\)',options):
            return src
        args=[]
        bind=source=None
        for item in options.split(', '):
            prop,value=item.split(' = ',1)
            if prop in ('(NAS.BIND)','(NAS.LAYOUT)'):
                bind=key(value.strip('"'),prop=='(NAS.LAYOUT)')
            elif prop=='(NAS.SOURCE)': source=value
            elif prop=='(NAS.MIN_ITEMS)': args.append('(SIZE).min = '+value)
            elif prop=='(NAS.LOCAL_COUNTER)': args.append('(WIRE).counter_alias = '+value)
            elif prop=='(NAS.DECODE_ONLY)': args.append('(WIRE).decode_only = '+value)
            elif prop=='(NAS.VALUE_BITS)':
                assert args[0].startswith('(WIRE)')
                args[0]=args[0][:-2]+' value_bits: '+value+' }'
            elif prop!='(NAS.ORDER)': args.append(item)
        if kind=='Z':
            if bind and source: args.append('(NAS.BIND) = { key: '+bind+' source: '+source+' }')
            elif bind: args.append('(NAS.BIND).key = '+bind)
            elif source: args.append('(NAS.BIND).source = '+source)
        else:
            if bind: args.append('(NAS.BIND) = '+bind)
            if source: args.append('(NAS.SOURCE) = '+source)
        return prefix+(' ['+', '.join(args)+']' if args else '')+';'
    with (tree/'decl.csv').open() as fp: rows=list(csv.DictReader(fp))
    lookup={}
    for r in rows:
        old=r['decl']
        new=decl(old)
        if old!=new:
            lookup[r['owner'],r['field']]=(old,new)
            r['decl']=new
    print('REWRITE',kind,len(lookup))
    with (tree/'decl.csv').open('w') as fp:
        w=csv.DictWriter(fp,fieldnames=rows[0])
        w.writeheader()
        w.writerows(rows)
    defaults=[]
    for filename in base.files:
        file=root/filename
        def block(m):
            body=m[0]
            for site in list(lookup):
                if site[0]!=m[1]: continue
                old,new=lookup.pop(site)
                assert body.count(old)==1
                body=body.replace(old,new)
            def default(d):
                prop=d[1].removeprefix('DEFAULT_').lower()
                v=key(d[2].strip('"')) if prop=='bind' else d[2]
                statement='option (NAS.DEFAULTS).'+prop+' = '+v+';'
                defaults.append(statement)
                print('OWNER',kind,m[1],statement)
                return statement
            return re.sub(r'option \(NAS\.(DEFAULT_BIND|DEFAULT_SOURCE|PREFIX_REPETITION)\) = ([^;]+);',default,body)
        text=re.sub(r'^message (\w+) \{[\s\S]*?^\}',block,file.read_text(),flags=re.M)
        if re.search(r'\((WIRE|SIZE)\)',text) and 'import "nas_scalar.proto";' not in text:
            text=text.replace('import "nas_compact.proto";','import "nas_compact.proto";\nimport "nas_scalar.proto";')
        file.write_text(text)
    assert len(defaults)==4 and len(keys)==(117 if kind=='K' else 101) and not lookup
    lib=root/'nas_compact.proto'
    w=(base.HERE/'orthogonal.inc').read_text()
    assert lib.read_text().endswith(w)
    lib.write_text(lib.read_text()[:-len(w)]+options(kind,keys,numbering(root)))
    if kind=='K':
        lib.write_text(lib.read_text().replace('optional string layout = 13;','reserved 13;')
            .replace('optional string delegate = 19;','reserved 19;\n  optional Rules.Key bind = 31;'))
    lib=root/'nas_scalar.proto'
    lib.write_text(lib.read_text().replace('optional uint64 hi = 5;', '''optional uint64 hi = 5;
  optional bool counter_alias = 6;
  optional bool decode_only = 7;
  optional uint32 value_bits = 8;''')+'''
message Size {
  optional uint32 min = 1;
  optional uint32 max = 2;
}
extend google.protobuf.FieldOptions {
  optional Size SIZE = 58205;
}
''')
    lens=sorted(len(r['decl']) for r in rows)
    print('COSTS',kind,sum(lens),sum(map(len,defaults)),sum(lens)+sum(map(len,defaults))+2674,
          sum(p.stat().st_size for p in root.glob('*.proto')),lens[(95*len(rows)+99)//100-1],
          sum(n>120 for n in lens),sum(' [' not in r['decl'] for r in rows),
          sum(len(re.findall(r'\([\w.]+\)',r['decl'])) for r in rows))
    for r in rows:
        if any(t in r['decl'] for t in ['BIND','SIZE','D_','L_','counter_alias','decode_only','value_bits','SOURCE']) or r['field']=='ipv6_port_ranges':
            print(kind+'FIELD',r['owner']+'.'+r['field'],r['decl'])

def intersect(a,b):
    lo,hi=max(a[0],b[0]),min(a[1],b[1])
    if lo<0 or lo>hi: raise ValueError('empty size')
    return lo,hi

class Resolve(Linked):
    def __init__(self,out,k):
        super().__init__(out,k)
        from nascodec.v1 import nas_options_pb2 as n
        import nas_rules_pb2, nas_compact_pb2 as c
        self.k=k
        rules=nas_rules_pb2.DESCRIPTOR.GetOptions().Extensions[n.nas_file].rules
        self.catalog={r.id:r for r in rules if r.HasField('delegated') or r.HasField('element_layout')}
        self.table=index((rid,r.HasField('element_layout')) for rid,r in self.catalog.items())
        assert len(self.table)==320
        if k!='X':
            assert len(c.Rules.Key.keys())==(118 if k=='K' else 102)
            assert all(s in self.table for s in c.Rules.Key.keys()[1:])
            check_numbers(self.table,c.Rules.Key.items()[1:])
        self.singular=defaultdict(list)
        self.listlinks=defaultdict(list)
        def descend(owner,steps):
            for st in steps:
                if st.kind==n.NAS_LAYOUT_STEP_KIND_FIELD and st.element_layout_rule_id:
                    self.singular[owner,st.field].append(st.element_layout_rule_id)
                if st.kind==n.NAS_LAYOUT_STEP_KIND_REPEATED_ELEMENT and st.count_rule_id:
                    self.listlinks[owner,st.field].append(st.count_rule_id)
                descend(owner,st.steps)
        for r in rules:
            if r.HasField('element_layout'):
                descend(r.element_layout.element_message,r.element_layout.steps)
        assert sum(map(len,self.singular.values()))==48
        self.audit=Counter()

    def __call__(self,opts,c,f):
        key=f.containing_type.full_name,f.name
        mo=f.containing_type.GetOptions()
        defaults=mo.Extensions[c.DEFAULTS] if mo.HasExtension(c.DEFAULTS) else c.Defaults()
        g=f.containing_oneof
        select=g is not None and g.GetOptions().HasExtension(c.SELECT)
        ext={d:v for d,v in opts.ListFields() if d.is_extension}
        if any(d in ext for d in (c.M,c.C,c.O)):
            extra=None
            if self.k=='K' and self.common.SIZE in ext:
                extra=ext.pop(self.common.SIZE)
                assert f.label==f.LABEL_REPEATED and extra.HasField('min') and extra.min==1 and not extra.HasField('max')
                self.audit['size']+=1
            assert len(ext)==1 and not select
            ordinary=dp.FieldOptions()
            ordinary.CopyFrom(opts)
            if extra is not None: ordinary.ClearExtension(self.common.SIZE)
            role,u=packed.Resolve.__call__(self,ordinary,c,f)
            if extra is not None:
                assert 'multiplicity' not in u
                u['multiplicity']=c.Slot.REQUIRED_LIST
            if 'bind' in u:
                rid=self.table[c.Rules.Key.Name(u.pop('bind'))]
                if self.catalog[rid].HasField('delegated'):
                    assert f.type in (f.TYPE_BYTES,f.TYPE_UINT32,f.TYPE_UINT64)
                    u['delegate']=rid
                    self.audit['domain']+=1
                else:
                    assert f.message_type and self.layouts[f.message_type.full_name]==rid
                    u['layout']=rid
                    self.audit['layout']+=1
            return role,u
        u={}
        role=''
        repeated=f.label==f.LABEL_REPEATED
        if key in self.optional:
            assert not ext
            role=infer({f.TYPE_BOOL:'bool',f.TYPE_MESSAGE:'message'}[f.type],
                       mo.HasExtension(c.PACK) and mo.Extensions[c.PACK]!=c.OFF,self.links.get(key,[]))
        if self.common.WIRE in ext:
            assert self.common.BITS not in ext
            u.update({d.name:v for d,v in ext.pop(self.common.WIRE).ListFields()})
            assert u
            if 'counter_alias' in u:
                assert repeated and key in self.same and u['counter_alias'] is False
                u['local_counter']=u.pop('counter_alias')
                self.audit['off']+=1
            if 'decode_only' in u:
                assert repeated and u['decode_only'] and key not in self.same
            if 'value_bits' in u: assert f.type==f.TYPE_BOOL and u['value_bits']>=1
        if self.common.BITS in ext: u['bits']=ext.pop(self.common.BITS)
        prefix=mo.HasExtension(c.PREFIX) and f.index<(5 if mo.Extensions[c.PREFIX]==c.PROTECTED else 4)
        if prefix and defaults.HasField('prefix_repetition'):
            assert mo.Extensions[c.PREFIX]==c.SM and defaults.prefix_repetition==c.Slot.UNSET
            u['multiplicity']=c.Slot.UNSET
        if self.common.SIZE in ext:
            d=ext.pop(self.common.SIZE)
            assert repeated and d.HasField('min') and d.min==1 and not d.HasField('max')
            u['multiplicity']=c.Slot.REQUIRED_LIST
            self.audit['size']+=1
        if c.CASE in ext:
            assert select
            u['code']=ext.pop(c.CASE)
        if repeated and key in self.same and f.index:
            prev=f.containing_type.fields[f.index-1]
            po=prev.GetOptions()
            if prev.name==self.same[key] and po.HasExtension(c.C):
                cond=po.Extensions[c.C]
                if cond.HasField('order'):
                    ck=(key[0],prev.name)
                    assert cond.count and cond.count==self.idx[ck]['count']
                    assert self.listlinks[key]==[cond.count] and 0<cond.order<0xffffffff
                    u['order']=cond.order+1
                    self.audit['anchor']+=1
        binding=defaults.bind if defaults.HasField('bind') else None
        source=None
        if self.k=='Z':
            if c.BIND in ext:
                b=ext.pop(c.BIND)
                assert b.ListFields()
                if b.HasField('key'): binding=b.key
                if b.HasField('source'): source=b.source
        else:
            if c.BIND in ext: binding=ext.pop(c.BIND)
            if c.SOURCE in ext: source=ext.pop(c.SOURCE)
        if binding is not None:
            rid=binding if self.k=='X' else self.table[c.Rules.Key.Name(binding)]
            rule=self.catalog[rid]
            assert not repeated and not prefix
            if rule.HasField('element_layout'):
                assert f.message_type and rule.element_layout.element_message==f.message_type.full_name
                assert self.singular[key]==[rid] and source is None
                u['layout']=rid
                self.audit['layout']+=1
            else:
                assert f.type in (f.TYPE_UINT32,f.TYPE_UINT64,f.TYPE_BYTES)
                u['delegate']=rid
                u['source']=c.Slot.DELEGATED if f.type==f.TYPE_BYTES else c.Slot.WIRE
                self.audit['domain']+=1
        elif (not prefix and not role and not repeated and not g and not mo.HasExtension(c.PACK)
              and not set(u).intersection(('bits','at','layout')) and
              not set(self.idx.get(key,{})).intersection(('length','count'))):
            u['source']=defaults.source if defaults.HasField('source') else c.Slot.WIRE
        if source is not None:
            assert source in (c.Slot.WIRE,c.Slot.DELEGATED,c.Slot.ABSENT)
            u['source']=source
            self.audit['source']+=1
        assert not ext,(key,ext)
        role,u=self.resolve(f,c,role,u)
        return self.join(c,f,key,g,select,role,u)

def inspect(out,k):
    sys.path.insert(0,str(out))
    import nas_compact_pb2 as c
    import nas_scalar_pb2 as common
    from nascodec.v1 import nas_options_pb2 as n
    res=Resolve(out,k)
    packed.inspect(out,k,res)
    assert res.audit==Counter(domain=123 if k=="K" else 106,layout=2 if k=="K" else 1,off=5,size=34 if k=="K" else 33,source=20,anchor=2),res.audit
    assert len(res.keys)==57
    ds=dp.FileDescriptorSet.FromString((out/'all.pb').read_bytes())
    print('JOINED',k,dict(res.audit),sum(len(p.extension) for p in ds.file if p.name in ('nas_compact.proto','nas_scalar.proto')))
    if k=='X': return
    pairs=c.Rules.Key.items()[1:]
    (out/'keymap.json').write_text(json.dumps(dict(pairs),sort_keys=True))
    for name,i in pairs:
        try: check_numbers(res.table,[(name,i+1)])
        except ValueError: pass
        else: raise AssertionError(name)
    print('NUMBER-CHECKS',k,len(pairs))
    if k=='Z': return
    import importlib
    fields={m.name+'.'+f.name:f for fn in base.files
            for m in importlib.import_module(fn[:-6]+'_pb2').DESCRIPTOR.message_types_by_name.values() for f in m.fields}
    neg=Counter()
    def reject(action,reason):
        try: action()
        except (AssertionError,ValueError,KeyError): neg[reason]+=1
        else: raise RuntimeError(reason)
    reject(lambda:index([('R-A_B',False),('R-A-B',False)]),'collision')
    def try_option(key,ext,value):
        f=fields[key]
        opts=dp.FieldOptions()
        opts.CopyFrom(f.GetOptions())
        if ext==common.SIZE: opts.Extensions[ext].CopyFrom(value)
        else: opts.Extensions[ext]=value
        res(opts,c,f)
    for value in (0,c.Rules.L_MBS_TMGI_SESSION_ID_LAYOUT,9999):
        reject(lambda:try_option('Abba.value',c.BIND,value),'invalid-key')
    reject(lambda:try_option('ReceivedMbsInformation.tmgi',c.BIND,c.Rules.D_ABBA),'kind')
    for d in (common.Size(),common.Size(min=0),common.Size(min=1,max=0),common.Size(min=2)):
        reject(lambda:try_option('OperatorDefinedDnnCriteria.dnn_pairs',common.SIZE,d),'size')
    reject(lambda:try_option('Abba.value',common.SIZE,common.Size(min=1)),'unit')
    outputs=json.loads((out/'norm.json').read_text())
    observations=Counter()
    for name,f in fields.items():
        o=f.GetOptions()
        meta=n.NasFieldMetadata.FromString(bytes.fromhex(outputs[f.full_name]))
        if o.HasExtension(c.SOURCE):
            opt=dp.FieldOptions()
            opt.CopyFrom(o)
            opt.ClearExtension(c.SOURCE)
            _,u=Resolve(out,k)(opt,c,f)
            origin=c.Slot.Source.Name(u['source']).lower() if 'source' in u else (
                'derived' if 'length' in u or 'count' in u else 'wire' if 'bits' in u else '')
            assert origin!=meta.value_source
            neg['source']+=1
        if o.HasExtension(common.WIRE) and o.Extensions[common.WIRE].HasField('counter_alias'):
            opt=dp.FieldOptions()
            opt.CopyFrom(o)
            opt.ClearExtension(common.WIRE)
            _,u=Resolve(out,k)(opt,c,f)
            assert u['counted_by'] and not meta.count_source_field
            neg['alias']+=1
        if f.label==f.LABEL_REPEATED:
            observations['repeated']+=1
            if o.HasExtension(common.SIZE):
                observations['size']+=1
                assert meta.repetition==n.NAS_IE_REPETITION_REPEATED_REQUIRED
                for length in (0,1,2,255,256,300,301):
                    for cap in (0,1,length,max(0,length-1),length+1):
                        assert (length!=0 and length<=cap)==(o.Extensions[common.SIZE].min<=length<=cap)
                        observations['local']+=1
        if o.HasExtension(c.BIND):
            rid=res.table[c.Rules.Key.Name(o.Extensions[c.BIND])]
            assert rid in (meta.delegation_rule_id,meta.element_layout_rule_id)
            observations['bind']+=1
    assert neg['source']==20 and neg['alias']==5
    assert observations==Counter(repeated=94,size=34 if k=="K" else 33,local=1190 if k=="K" else 1155,bind=99)
    for name in ('Ipv6ConnectionInformation.ipv6_port_ranges','Ipv4v6ConnectionInformation.ipv6_port_ranges'):
        f=fields[name]
        key=f.containing_type.full_name,f.name
        for broken in ([],['wrong'],res.listlinks[key]*2):
            tmp=Resolve(out,k)
            tmp.listlinks[key]=broken
            reject(lambda:tmp(f.GetOptions(),c,f),'count-link')
    f=fields['ReceivedMbsInformation.tmgi']
    for broken in ([],['wrong'],['R-MBS-TMGI-SESSION-ID-LAYOUT']*2):
        tmp=Resolve(out,k)
        tmp.singular[f.containing_type.full_name,f.name]=broken
        reject(lambda:tmp(f.GetOptions(),c,f),'layout-link')
    print('PROBES',k,dict(neg),dict(observations))
    ok=bad=0
    for a in range(5):
        for b in range(a,6):
            for p in range(5):
                for q in range(p,6):
                    truth={n for n in range(6) if a<=n<=b and p<=n<=q}
                    if not truth:
                        reject(lambda:intersect((a,b),(p,q)),'empty')
                        bad+=1
                    else:
                        lo,hi=intersect((a,b),(p,q))
                        assert truth==set(range(lo,hi+1))
                        ok+=1
    print('INTERSECTION',ok,bad)

def main(path):
    def data(k,file): return json.loads((path/k/'gen'/file).read_text())
    def stubs(k):
        return {(n,node.name):ast.dump(node) for n in base.files
                for node in ast.parse((path/k/'gen'/(n[:-6]+'_pb2.pyi')).read_text()).body
                if isinstance(node,ast.ClassDef)}
    for k in 'XYZK':
        tree=path/k
        tree.mkdir()
        for name in ('schema','nascodec'): shutil.copytree(path/'W'/name,tree/name)
        shutil.copy(path/'W/decl.csv',tree)
        transform(tree,k)
        out=tree/'gen'
        out.mkdir()
        root=tree/'schema'
        inputs=['nascodec/v1/nas_options.proto']+sorted(p.name for p in root.glob('nas_*.proto'))
        subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),'--pyi_out='+str(out),
                        '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',*inputs],cwd=root,check=True)
        subprocess.run([sys.executable,'-u',__file__,str(out),k],check=True)
        raw=data(k,'result.json')
        ref=data('W','result.json')
        for i,label in enumerate(['classes','python','shape','raw','sites']):
            if raw[i]!=ref[i] and isinstance(ref[i],dict):
                print(label,[(j,ref[i][j],raw[i].get(j)) for j in ref[i] if ref[i][j]!=raw[i].get(j)][:6])
            assert raw[i]==ref[i],label
        assert data('R','norm.json')==data(k,'norm.json')
        assert data('P','bits.json')==data(k,'bits.json')
        assert stubs('R')==stubs(k)
        print('EQUAL',k,len(stubs(k)),(out/'all.pb').stat().st_size)
        base.boundaries(data('R','result.json')[4],raw[4])
    small,compound,full=(data(k,'keymap.json') for k in 'YZK')
    assert small==compound and small.items()<=full.items()
    flips=sum(a!=b for a,b in zip(sorted(small),sorted(full)))
    assert flips==98
    print('KEYS',len(small),len(full),flips,'ABBA',sorted(small).index('D_ABBA')+1,sorted(full).index('D_ABBA')+1,full['D_ABBA'])
    with (path/'W/decl.csv').open() as fp: old=list(csv.DictReader(fp))
    with (path/'K/decl.csv').open() as fp: new=list(csv.DictReader(fp))
    for x,y in zip(old,new,strict=True):
        assert (x['owner'],x['field'])==(y['owner'],y['field'])
        if x['decl']!=y['decl']: print('DELTA',x['owner']+'.'+x['field'],y['decl'])

if __name__=='__main__':
    path=Path(sys.argv[1]).resolve()
    if len(sys.argv)>2: inspect(path,sys.argv[2])
    else: main(path)
,
                    (root/'nas_rules.proto').read_text(),flags=re.M)
    catalog=index((rid,label=='ELEMENT_LAYOUT') for rid,label in rows)
    assert len(catalog)==320
    return {key:i for i,key in enumerate(sorted(catalog),1)}

def check_numbers(table,pairs):
    ranked=sorted(table)
    seen=set()
    for key,number in pairs:
        if not 1<=number<=len(ranked) or ranked[number-1]!=key or number in seen:
            raise ValueError('wrong v8 rule number')
        seen.add(number)

def options(kind,keys,rank):
    enum=''
    if kind!='X':
        enum='message Rules {\n  enum Key {\n    NO_RULE = 0;\n'
        enum+=''.join('    '+key+' = '+str(i)+';\n' for i,key in enumerate(sorted(keys),1))
        enum+='  }\n}\n'
    typ='string' if kind=='X' else 'Rules.Key'
    fields='  optional '+typ+' BIND = 58202;\n  optional Slot.Source SOURCE = 58203;\n'
    if kind=='Z':
        enum+='message Binding {\n  optional Rules.Key key = 1;\n  optional Slot.Source source = 2;\n}\n'
        fields='  optional Binding BIND = 58204;\n'
    return '\n'+enum+'''message Defaults {
  optional '''+typ+''' bind = 1;
  optional Slot.Source source = 2;
  optional Slot.Multiplicity prefix_repetition = 3;
}
extend google.protobuf.MessageOptions {
  optional Defaults DEFAULTS = 58201;
}
extend google.protobuf.FieldOptions {
'''+fields+'}\n'

def transform(tree,kind):
    root=tree/'schema'
    keys=set()
    def key(rid,layout=False):
        val=symbol(rid,layout)
        keys.add(val)
        return '"'+rid+'"' if kind=='X' else val
    def decl(src):
        if kind=='K' and re.search(r'\b(delegate|layout): "',src):
            def bind(m): return 'bind: '+key(m[2],m[1]=='layout')
            src=re.sub(r'\b(delegate|layout): "([^"]+)"',bind,src)
            return src.replace(' multiplicity: REQUIRED_LIST }];',' }, (SIZE).min = 1];')
        if ' [' not in src: return src
        prefix,options=src[:-2].split(' [',1)
        if not re.search(r'\(NAS\.(BIND|SOURCE|LAYOUT|LOCAL_COUNTER|ORDER|MIN_ITEMS|VALUE_BITS|DECODE_ONLY)\)',options):
            return src
        args=[]
        bind=source=None
        for item in options.split(', '):
            prop,value=item.split(' = ',1)
            if prop in ('(NAS.BIND)','(NAS.LAYOUT)'):
                bind=key(value.strip('"'),prop=='(NAS.LAYOUT)')
            elif prop=='(NAS.SOURCE)': source=value
            elif prop=='(NAS.MIN_ITEMS)': args.append('(SIZE).min = '+value)
            elif prop=='(NAS.LOCAL_COUNTER)': args.append('(WIRE).counter_alias = '+value)
            elif prop=='(NAS.DECODE_ONLY)': args.append('(WIRE).decode_only = '+value)
            elif prop=='(NAS.VALUE_BITS)':
                assert args[0].startswith('(WIRE)')
                args[0]=args[0][:-2]+' value_bits: '+value+' }'
            elif prop!='(NAS.ORDER)': args.append(item)
        if kind=='Z':
            if bind and source: args.append('(NAS.BIND) = { key: '+bind+' source: '+source+' }')
            elif bind: args.append('(NAS.BIND).key = '+bind)
            elif source: args.append('(NAS.BIND).source = '+source)
        else:
            if bind: args.append('(NAS.BIND) = '+bind)
            if source: args.append('(NAS.SOURCE) = '+source)
        return prefix+(' ['+', '.join(args)+']' if args else '')+';'
    with (tree/'decl.csv').open() as fp: rows=list(csv.DictReader(fp))
    lookup={}
    for r in rows:
        old=r['decl']
        new=decl(old)
        if old!=new:
            lookup[r['owner'],r['field']]=(old,new)
            r['decl']=new
    print('REWRITE',kind,len(lookup))
    with (tree/'decl.csv').open('w') as fp:
        w=csv.DictWriter(fp,fieldnames=rows[0])
        w.writeheader()
        w.writerows(rows)
    defaults=[]
    for filename in base.files:
        file=root/filename
        def block(m):
            body=m[0]
            for site in list(lookup):
                if site[0]!=m[1]: continue
                old,new=lookup.pop(site)
                assert body.count(old)==1
                body=body.replace(old,new)
            def default(d):
                prop=d[1].removeprefix('DEFAULT_').lower()
                v=key(d[2].strip('"')) if prop=='bind' else d[2]
                statement='option (NAS.DEFAULTS).'+prop+' = '+v+';'
                defaults.append(statement)
                print('OWNER',kind,m[1],statement)
                return statement
            return re.sub(r'option \(NAS\.(DEFAULT_BIND|DEFAULT_SOURCE|PREFIX_REPETITION)\) = ([^;]+);',default,body)
        text=re.sub(r'^message (\w+) \{[\s\S]*?^\}',block,file.read_text(),flags=re.M)
        if re.search(r'\((WIRE|SIZE)\)',text) and 'import "nas_scalar.proto";' not in text:
            text=text.replace('import "nas_compact.proto";','import "nas_compact.proto";\nimport "nas_scalar.proto";')
        file.write_text(text)
    assert len(defaults)==4 and len(keys)==(117 if kind=='K' else 101) and not lookup
    lib=root/'nas_compact.proto'
    w=(base.HERE/'orthogonal.inc').read_text()
    assert lib.read_text().endswith(w)
    lib.write_text(lib.read_text()[:-len(w)]+options(kind,keys))
    if kind=='K':
        lib.write_text(lib.read_text().replace('optional string layout = 13;','reserved 13;')
            .replace('optional string delegate = 19;','reserved 19;\n  optional Rules.Key bind = 31;'))
    lib=root/'nas_scalar.proto'
    lib.write_text(lib.read_text().replace('optional uint64 hi = 5;', '''optional uint64 hi = 5;
  optional bool counter_alias = 6;
  optional bool decode_only = 7;
  optional uint32 value_bits = 8;''')+'''
message Size {
  optional uint32 min = 1;
  optional uint32 max = 2;
}
extend google.protobuf.FieldOptions {
  optional Size SIZE = 58205;
}
''')
    lens=sorted(len(r['decl']) for r in rows)
    print('COSTS',kind,sum(lens),sum(map(len,defaults)),sum(lens)+sum(map(len,defaults))+2674,
          sum(p.stat().st_size for p in root.glob('*.proto')),lens[(95*len(rows)+99)//100-1],
          sum(n>120 for n in lens),sum(' [' not in r['decl'] for r in rows),
          sum(len(re.findall(r'\([\w.]+\)',r['decl'])) for r in rows))
    for r in rows:
        if kind in 'XYZK': print(kind+'FIELD',r['owner']+'.'+r['field'],r['decl'])

def intersect(a,b):
    lo,hi=max(a[0],b[0]),min(a[1],b[1])
    if lo<0 or lo>hi: raise ValueError('empty size')
    return lo,hi

class Resolve(Linked):
    def __init__(self,out,k):
        super().__init__(out,k)
        from nascodec.v1 import nas_options_pb2 as n
        import nas_rules_pb2, nas_compact_pb2 as c
        self.k=k
        rules=nas_rules_pb2.DESCRIPTOR.GetOptions().Extensions[n.nas_file].rules
        self.catalog={r.id:r for r in rules if r.HasField('delegated') or r.HasField('element_layout')}
        self.table=index((rid,r.HasField('element_layout')) for rid,r in self.catalog.items())
        assert len(self.table)==320
        if k!='X':
            assert len(c.Rules.Key.keys())==(118 if k=='K' else 102)
            assert all(s in self.table for s in c.Rules.Key.keys()[1:])
        self.singular=defaultdict(list)
        self.listlinks=defaultdict(list)
        def descend(owner,steps):
            for st in steps:
                if st.kind==n.NAS_LAYOUT_STEP_KIND_FIELD and st.element_layout_rule_id:
                    self.singular[owner,st.field].append(st.element_layout_rule_id)
                if st.kind==n.NAS_LAYOUT_STEP_KIND_REPEATED_ELEMENT and st.count_rule_id:
                    self.listlinks[owner,st.field].append(st.count_rule_id)
                descend(owner,st.steps)
        for r in rules:
            if r.HasField('element_layout'):
                descend(r.element_layout.element_message,r.element_layout.steps)
        assert sum(map(len,self.singular.values()))==48
        self.audit=Counter()

    def __call__(self,opts,c,f):
        key=f.containing_type.full_name,f.name
        mo=f.containing_type.GetOptions()
        defaults=mo.Extensions[c.DEFAULTS] if mo.HasExtension(c.DEFAULTS) else c.Defaults()
        g=f.containing_oneof
        select=g is not None and g.GetOptions().HasExtension(c.SELECT)
        ext={d:v for d,v in opts.ListFields() if d.is_extension}
        if any(d in ext for d in (c.M,c.C,c.O)):
            extra=None
            if self.k=='K' and self.common.SIZE in ext:
                extra=ext.pop(self.common.SIZE)
                assert f.label==f.LABEL_REPEATED and extra.HasField('min') and extra.min==1 and not extra.HasField('max')
                self.audit['size']+=1
            assert len(ext)==1 and not select
            ordinary=dp.FieldOptions()
            ordinary.CopyFrom(opts)
            if extra is not None: ordinary.ClearExtension(self.common.SIZE)
            role,u=packed.Resolve.__call__(self,ordinary,c,f)
            if extra is not None:
                assert 'multiplicity' not in u
                u['multiplicity']=c.Slot.REQUIRED_LIST
            if 'bind' in u:
                rid=self.table[c.Rules.Key.Name(u.pop('bind'))]
                if self.catalog[rid].HasField('delegated'):
                    assert f.type in (f.TYPE_BYTES,f.TYPE_UINT32,f.TYPE_UINT64)
                    u['delegate']=rid
                    self.audit['domain']+=1
                else:
                    assert f.message_type and self.layouts[f.message_type.full_name]==rid
                    u['layout']=rid
                    self.audit['layout']+=1
            return role,u
        u={}
        role=''
        repeated=f.label==f.LABEL_REPEATED
        if key in self.optional:
            assert not ext
            role=infer({f.TYPE_BOOL:'bool',f.TYPE_MESSAGE:'message'}[f.type],
                       mo.HasExtension(c.PACK) and mo.Extensions[c.PACK]!=c.OFF,self.links.get(key,[]))
        if self.common.WIRE in ext:
            assert self.common.BITS not in ext
            u.update({d.name:v for d,v in ext.pop(self.common.WIRE).ListFields()})
            assert u
            if 'counter_alias' in u:
                assert repeated and key in self.same and u['counter_alias'] is False
                u['local_counter']=u.pop('counter_alias')
                self.audit['off']+=1
            if 'decode_only' in u:
                assert repeated and u['decode_only'] and key not in self.same
            if 'value_bits' in u: assert f.type==f.TYPE_BOOL and u['value_bits']>=1
        if self.common.BITS in ext: u['bits']=ext.pop(self.common.BITS)
        prefix=mo.HasExtension(c.PREFIX) and f.index<(5 if mo.Extensions[c.PREFIX]==c.PROTECTED else 4)
        if prefix and defaults.HasField('prefix_repetition'):
            assert mo.Extensions[c.PREFIX]==c.SM and defaults.prefix_repetition==c.Slot.UNSET
            u['multiplicity']=c.Slot.UNSET
        if self.common.SIZE in ext:
            d=ext.pop(self.common.SIZE)
            assert repeated and d.HasField('min') and d.min==1 and not d.HasField('max')
            u['multiplicity']=c.Slot.REQUIRED_LIST
            self.audit['size']+=1
        if c.CASE in ext:
            assert select
            u['code']=ext.pop(c.CASE)
        if repeated and key in self.same and f.index:
            prev=f.containing_type.fields[f.index-1]
            po=prev.GetOptions()
            if prev.name==self.same[key] and po.HasExtension(c.C):
                cond=po.Extensions[c.C]
                if cond.HasField('order'):
                    ck=(key[0],prev.name)
                    assert cond.count and cond.count==self.idx[ck]['count']
                    assert self.listlinks[key]==[cond.count] and 0<cond.order<0xffffffff
                    u['order']=cond.order+1
                    self.audit['anchor']+=1
        binding=defaults.bind if defaults.HasField('bind') else None
        source=None
        if self.k=='Z':
            if c.BIND in ext:
                b=ext.pop(c.BIND)
                assert b.ListFields()
                if b.HasField('key'): binding=b.key
                if b.HasField('source'): source=b.source
        else:
            if c.BIND in ext: binding=ext.pop(c.BIND)
            if c.SOURCE in ext: source=ext.pop(c.SOURCE)
        if binding is not None:
            rid=binding if self.k=='X' else self.table[c.Rules.Key.Name(binding)]
            rule=self.catalog[rid]
            assert not repeated and not prefix
            if rule.HasField('element_layout'):
                assert f.message_type and rule.element_layout.element_message==f.message_type.full_name
                assert self.singular[key]==[rid] and source is None
                u['layout']=rid
                self.audit['layout']+=1
            else:
                assert f.type in (f.TYPE_UINT32,f.TYPE_UINT64,f.TYPE_BYTES)
                u['delegate']=rid
                u['source']=c.Slot.DELEGATED if f.type==f.TYPE_BYTES else c.Slot.WIRE
                self.audit['domain']+=1
        elif (not prefix and not role and not repeated and not g and not mo.HasExtension(c.PACK)
              and not set(u).intersection(('bits','at','layout')) and
              not set(self.idx.get(key,{})).intersection(('length','count'))):
            u['source']=defaults.source if defaults.HasField('source') else c.Slot.WIRE
        if source is not None:
            assert source in (c.Slot.WIRE,c.Slot.DELEGATED,c.Slot.ABSENT)
            u['source']=source
            self.audit['source']+=1
        assert not ext,(key,ext)
        role,u=self.resolve(f,c,role,u)
        return self.join(c,f,key,g,select,role,u)

def inspect(out,k):
    sys.path.insert(0,str(out))
    import nas_compact_pb2 as c
    import nas_scalar_pb2 as common
    from nascodec.v1 import nas_options_pb2 as n
    res=Resolve(out,k)
    packed.inspect(out,k,res)
    assert res.audit==Counter(domain=123 if k=="K" else 106,layout=2 if k=="K" else 1,off=5,size=34 if k=="K" else 33,source=20,anchor=2),res.audit
    assert len(res.keys)==57
    ds=dp.FileDescriptorSet.FromString((out/'all.pb').read_bytes())
    print('JOINED',k,dict(res.audit),sum(len(p.extension) for p in ds.file if p.name in ('nas_compact.proto','nas_scalar.proto')))
    if k not in 'YK': return
    import importlib
    fields={m.name+'.'+f.name:f for fn in base.files
            for m in importlib.import_module(fn[:-6]+'_pb2').DESCRIPTOR.message_types_by_name.values() for f in m.fields}
    neg=Counter()
    def reject(action,reason):
        try: action()
        except (AssertionError,ValueError,KeyError): neg[reason]+=1
        else: raise RuntimeError(reason)
    reject(lambda:index([('R-A_B',False),('R-A-B',False)]),'collision')
    def try_option(key,ext,value):
        f=fields[key]
        opts=dp.FieldOptions()
        opts.CopyFrom(f.GetOptions())
        if ext==common.SIZE: opts.Extensions[ext].CopyFrom(value)
        else: opts.Extensions[ext]=value
        res(opts,c,f)
    for value in (0,c.Rules.L_MBS_TMGI_SESSION_ID_LAYOUT,9999):
        reject(lambda:try_option('Abba.value',c.BIND,value),'invalid-key')
    reject(lambda:try_option('ReceivedMbsInformation.tmgi',c.BIND,c.Rules.D_ABBA),'kind')
    for d in (common.Size(),common.Size(min=0),common.Size(min=1,max=0),common.Size(min=2)):
        reject(lambda:try_option('OperatorDefinedDnnCriteria.dnn_pairs',common.SIZE,d),'size')
    reject(lambda:try_option('Abba.value',common.SIZE,common.Size(min=1)),'unit')
    outputs=json.loads((out/'norm.json').read_text())
    observations=Counter()
    for name,f in fields.items():
        o=f.GetOptions()
        meta=n.NasFieldMetadata.FromString(bytes.fromhex(outputs[f.full_name]))
        if o.HasExtension(c.SOURCE):
            opt=dp.FieldOptions()
            opt.CopyFrom(o)
            opt.ClearExtension(c.SOURCE)
            _,u=Resolve(out,k)(opt,c,f)
            origin=c.Slot.Source.Name(u['source']).lower() if 'source' in u else (
                'derived' if 'length' in u or 'count' in u else 'wire' if 'bits' in u else '')
            assert origin!=meta.value_source
            neg['source']+=1
        if o.HasExtension(common.WIRE) and o.Extensions[common.WIRE].HasField('counter_alias'):
            opt=dp.FieldOptions()
            opt.CopyFrom(o)
            opt.ClearExtension(common.WIRE)
            _,u=Resolve(out,k)(opt,c,f)
            assert u['counted_by'] and not meta.count_source_field
            neg['alias']+=1
        if f.label==f.LABEL_REPEATED:
            observations['repeated']+=1
            if o.HasExtension(common.SIZE):
                observations['size']+=1
                assert meta.repetition==n.NAS_IE_REPETITION_REPEATED_REQUIRED
                for length in (0,1,2,255,256,300,301):
                    for cap in (0,1,length,max(0,length-1),length+1):
                        assert (length!=0 and length<=cap)==(o.Extensions[common.SIZE].min<=length<=cap)
                        observations['local']+=1
        if o.HasExtension(c.BIND):
            rid=res.table[c.Rules.Key.Name(o.Extensions[c.BIND])]
            assert rid in (meta.delegation_rule_id,meta.element_layout_rule_id)
            observations['bind']+=1
    assert neg['source']==20 and neg['alias']==5
    assert observations==Counter(repeated=94,size=34 if k=="K" else 33,local=1190 if k=="K" else 1155,bind=99)
    print('PROBES',k,dict(neg),dict(observations))
    ok=bad=0
    for a in range(5):
        for b in range(a,6):
            for p in range(5):
                for q in range(p,6):
                    truth={n for n in range(6) if a<=n<=b and p<=n<=q}
                    if not truth:
                        reject(lambda:intersect((a,b),(p,q)),'empty')
                        bad+=1
                    else:
                        lo,hi=intersect((a,b),(p,q))
                        assert truth==set(range(lo,hi+1))
                        ok+=1
    print('INTERSECTION',ok,bad)

def main(path):
    def data(k,file): return json.loads((path/k/'gen'/file).read_text())
    def stubs(k):
        return {(n,node.name):ast.dump(node) for n in base.files
                for node in ast.parse((path/k/'gen'/(n[:-6]+'_pb2.pyi')).read_text()).body
                if isinstance(node,ast.ClassDef)}
    for k in 'XYZK':
        tree=path/k
        tree.mkdir()
        for name in ('schema','nascodec'): shutil.copytree(path/'W'/name,tree/name)
        shutil.copy(path/'W/decl.csv',tree)
        transform(tree,k)
        out=tree/'gen'
        out.mkdir()
        root=tree/'schema'
        inputs=['nascodec/v1/nas_options.proto']+sorted(p.name for p in root.glob('nas_*.proto'))
        subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),'--pyi_out='+str(out),
                        '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',*inputs],cwd=root,check=True)
        subprocess.run([sys.executable,'-u',__file__,str(out),k],check=True)
        raw=data(k,'result.json')
        ref=data('W','result.json')
        for i,label in enumerate(['classes','python','shape','raw','sites']):
            if raw[i]!=ref[i] and isinstance(ref[i],dict):
                print(label,[(j,ref[i][j],raw[i].get(j)) for j in ref[i] if ref[i][j]!=raw[i].get(j)][:6])
            assert raw[i]==ref[i],label
        assert data('R','norm.json')==data(k,'norm.json')
        assert data('P','bits.json')==data(k,'bits.json')
        assert stubs('R')==stubs(k)
        print('EQUAL',k,len(stubs(k)),(out/'all.pb').stat().st_size)
        base.boundaries(data('R','result.json')[4],raw[4])

if __name__=='__main__':
    path=Path(sys.argv[1]).resolve()
    if len(sys.argv)>2: inspect(path,sys.argv[2])
    else: main(path)
