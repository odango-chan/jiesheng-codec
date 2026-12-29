"""Run with /usr/bin/python3 experiments/poc/nas-defaults/compare.py from the checkout.
A failed assertion is a descriptor, API or fixture difference, not a NAS codec verdict.
"""
import csv
import importlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import google.protobuf
from google.protobuf import descriptor_pb2 as dp

HERE = Path(__file__).resolve().parent
with (HERE / 'fields.csv').open() as f:
    fields = list(csv.DictReader(f))
lookup = {(r['owner'], r['field']): r for r in fields}
files = sorted(set(r['source'] for r in fields))
assert len(lookup) == len(fields) == 1930

def prepare(root):
    shutil.copy(HERE / 'nas_compact.proto', root)
    matches = set()
    for source in files:
        p = root / source
        def block(m):
            owner, body = m[1], m[2]
            def replace(x):
                field = x[2]
                r = lookup[owner, field]
                assert r['source'] == source and r['tag'] == x[3]
                matches.add((owner, field))
                return x[1] + r['decl']
            fixed = re.sub(r'^([ \t]+)(?:(?:optional|repeated) )?[\w.]+ (\w+) = (\d+) \[\(nascodec\.v1\.nas\) = \{(?:[^"]|"(?:\\.|[^"\\])*")*?\}\];', replace, body, flags=re.M)
            family = next((r['header'] for r in fields if r['owner']==owner and r['header']), '')
            link = '\n  option (NAS.PREFIX) = '+family+';' if family else ''
            return 'message '+owner+' {'+link+fixed+'}'
        s = re.sub(r'^message (\w+) \{([\s\S]*?)^\}', block, p.read_text(), flags=re.M)
        ref = 'import "nascodec/v1/nas_options.proto";'
        assert ref in s
        p.write_text(s.replace(ref, ref+'\nimport "nas_compact.proto";', 1))
    assert len(matches) == 1930, len(matches)

def generate(root, out, candidate):
    out.mkdir()
    if candidate:
        prepare(root)
    inputs = sorted(p.name for p in root.glob('nas_*.proto'))
    subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(out),
        '--descriptor_set_out='+str(out/'all.pb'),'--include_imports',
        'nascodec/v1/nas_options.proto',*inputs], cwd=root, check=True)

def inspect(out, candidate):
    sys.path.insert(0,str(out))
    api, classes, seen, bytes_cases = [], [], 0, 0
    if candidate:
        compact = importlib.import_module('nas_compact_pb2')
    for source in files:
        mod = importlib.import_module(source[:-6]+'_pb2')
        for name, desc in mod.DESCRIPTOR.message_types_by_name.items():
            cls = getattr(mod, name)
            assert cls.DESCRIPTOR.full_name == 'ca.protocol.nas.v1.'+name
            assert cls().SerializeToString() == b''
            classes.append((cls.__module__, cls.__qualname__, desc.full_name))
            if candidate:
                opt = desc.GetOptions()
                family = compact.Prefix.Name(opt.Extensions[compact.PREFIX]) if opt.HasExtension(compact.PREFIX) else ''
                assert family == next((r['header'] for r in fields if r['owner']==name and r['header']), '')
            for f in desc.fields:
                row = lookup[name,f.name]
                assert f.number == int(row['tag'])
                if candidate:
                    exts = [d.name for d,v in f.GetOptions().ListFields() if d.is_extension]
                    assert exts == re.findall(r'\(NAS\.([MCOF])\)', row['decl']), (name, f.name, exts)
                obj = cls()
                val = getattr(obj, f.name)
                try:
                    has = obj.HasField(f.name)
                except ValueError:
                    has = 'implicit-or-list'
                rep = f.label == f.LABEL_REPEATED
                if f.message_type is not None:
                    if rep: val.add().SetInParent()
                    else: val.SetInParent()
                else:
                    sample = {f.TYPE_BOOL: True, f.TYPE_STRING:'x', f.TYPE_BYTES:b'\x01'}.get(f.type,1)
                    if f.enum_type is not None: sample = f.enum_type.values[-1].number
                    if rep: val.append(sample)
                    else: setattr(obj, f.name, sample)
                payload = obj.SerializeToString(deterministic=True)
                assert cls.FromString(payload) == obj
                bytes_cases += 1
                group = f.containing_oneof
                arm = obj.WhichOneof(group.name) if group else None
                if group: assert arm == f.name
                obj.ClearField(f.name)
                assert obj == cls()
                api.append([name,f.name,f.number,f.type,f.label,f.json_name,has,arm,payload.hex()])
                seen += 1
    assert (len(classes),seen)==(461,1930)
    raw = dp.FileDescriptorSet.FromString((out/'all.pb').read_bytes())
    shape = {}
    for fd in raw.file:
        if fd.name not in files: continue
        for msg in fd.message_type:
            for field in msg.field:
                field.ClearField('options')
            msg.ClearField('options')
            shape[msg.name] = msg.SerializeToString(deterministic=True).hex()
    assert len(shape)==461
    (out/'result.json').write_text(json.dumps([classes,api,shape]))
    print('PYTHON',candidate,sys.version.split()[0],google.protobuf.__version__,len(classes),seen,bytes_cases,flush=True)

if __name__ == '__main__':
    if len(sys.argv)>1:
        inspect(Path(sys.argv[1]),sys.argv[2]=='1')
    else:
        with tempfile.TemporaryDirectory() as tmp:
            tmp=Path(tmp)
            results=[]
            for i in range(2):
                root=tmp/str(i)
                shutil.copytree('examples/NAS',root)
                out=root/'gen'
                generate(root/'schema',out,i)
                subprocess.run([sys.executable,__file__,str(out),str(i)],check=True)
                results.append(json.loads((out/'result.json').read_text()))
            for k, label in enumerate(['classes','api','shapes']):
                assert results[0][k]==results[1][k],label
            print('PASS 461 generated classes, 1930 field probes, option-stripped message shapes and PB payloads')
