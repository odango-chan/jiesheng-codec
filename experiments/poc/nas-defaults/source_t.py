"""Compile the T length projection from S. Keep policy experiments separate."""
from pathlib import Path
import ast
import re
import shutil
import subprocess
import sys

from compare import files
from relation_lsp import py, buf
from google.protobuf import descriptor_pb2 as dp

trial = Path(sys.argv[1]).resolve()
src, dst = trial/'typed-s', trial/'typed-t'
sys.path.insert(0, str(trial/'typed-p/gen'))
from nascodec.v1 import nas_options_pb2 as n
import nas_compact_pb2 as c
import nas_scalar_pb2, nas_links_pb2, wire_p_pb2

for sub in ('schema', 'nascodec'):
    shutil.copytree(src/sub, dst/sub)
root, gen = dst/'schema', dst/'gen'
gen.mkdir()

def edit(match):
    owner, body = match[1], match[0]
    if owner == 'EapMessage':
        assert body.count('value_max_octets: 1501') == 1
        body = body.replace('value_max_octets: 1501', 'value_max_octets: 1500')
    def simplify(line):
        field = line[1]
        remove = {
            'eap_message': ' max_octets: 1500',
            'service_level_aa_container': ' min_octets: 3',
            'requested_lp_wusps_assistance_information': ' min_octets: 1',
            'negotiated_lp_wusps_assistance_information': ' min_octets: 1',
        }.get(field)
        if owner == 'RegistrationAccept' and field == 'ladn_information':
            remove = ' min_octets: 10'
        if not remove or '(NAS.' not in line[0]:
            return line[0]
        return re.sub(re.escape(remove)+r'\b', '', line[0])
    return re.sub(r'^[ \t]+(?:optional )?[\w.]+ (\w+) = \d+ .*$', simplify, body, flags=re.M)

for f in files:
    (root/f).write_text(re.sub(r'^message (\w+) \{[\s\S]*?^\}', edit,
                               (root/f).read_text(), flags=re.M))
subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(gen),
                '--pyi_out='+str(gen),'--descriptor_set_out='+str(gen/'all.pb'),
                '--include_imports','nascodec/v1/nas_options.proto',
                *sorted(p.name for p in root.glob('*.proto'))],cwd=root,check=True)

def data(home):
    ds = dp.FileDescriptorSet.FromString((home/'gen/all.pb').read_bytes())
    return {m.name:m for f in ds.file if f.name in files for m in f.message_type}

def cost(home):
    return sum((home/'schema'/f).stat().st_size for f in files), (home/'gen/all.pb').stat().st_size

def counts(messages):
    types, slots = 0, 0
    for m in messages.values():
        if m.options.HasExtension(n.nas_ie):
            t = m.options.Extensions[n.nas_ie]
            types += sum(t.HasField('value_'+k+'_octets') for k in ('min','max'))
        if m.options.HasExtension(n.nas_message):
            for f in m.field:
                for ext in (c.M,c.C,c.O):
                    if f.options.HasExtension(ext):
                        slots += sum(f.options.Extensions[ext].HasField(k+'_octets') for k in ('min','max'))
    return types, slots

old, new = data(src), data(dst)
print('T-author', counts(old), counts(new), cost(src), cost(dst))
assert counts(new) == (344,46)
assert len(new) == len(old) == 461
# Compare complete descriptors after independently applying the intended delta.
for name,m in old.items():
    if name=='EapMessage':
        m.options.Extensions[n.nas_ie].value_max_octets=1500
    for f in m.field:
        for ext in (c.M,c.C,c.O):
            if not f.options.HasExtension(ext):
                continue
            a=f.options.Extensions[ext]
            if f.type_name.endswith('.EapMessage'):
                a.ClearField('max_octets')
            if f.type_name.endswith(('.LpWuspsAssistanceInformation','.ServiceLevelAaContainer')) or (
                name=='RegistrationAccept' and f.name=='ladn_information'):
                a.ClearField('min_octets')
    assert m==new[name],name
for f in files:
    stub=f[:-6]+'_pb2.pyi'
    def syntax(path):
        return ast.dump(ast.parse((path/'gen'/stub).read_text()))
    assert syntax(src)==syntax(dst)
print('T-stubs identical')
py(dst,'M')
buf(dst,'M')

subprocess.run([sys.executable, str(Path(__file__).with_name('figure_t.py'))],check=True)
