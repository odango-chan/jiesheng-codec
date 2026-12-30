"""U1. Compile selected components, retaining explicit unproved minima."""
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
src, dst = trial/'typed-t', trial/'typed-u1'
sys.path.insert(0,str(dst/'gen'))

for sub in ('schema', 'nascodec'):
    shutil.copytree(src/sub, dst/sub)
root, gen = dst/'schema', dst/'gen'
gen.mkdir()

# Assignment of roles is explicit in the candidate. The compiler below
# has no access to these field names when it resolves the role vocabulary.
roles={
    "ConfigurationUpdateCommand.allowed_nssai": "ALLOWED",
    "ConfigurationUpdateCommand.five_g_guti": "GUTI",
    "DeregistrationRequestUeTerminated.access_technology_utilization_control": "RESTRICTION",
    "NetworkSliceSpecificAuthenticationCommand.s_nssai": "HOME",
    "NetworkSliceSpecificAuthenticationComplete.s_nssai": "HOME",
    "NetworkSliceSpecificAuthenticationResult.s_nssai": "HOME",
    "PduSessionEstablishmentRequest.suggested_interface_identifier": "IID",
    "RegistrationAccept.access_technology_utilization_control": "RESTRICTION",
    "RegistrationAccept.allowed_nssai": "ALLOWED",
    "RegistrationAccept.five_g_guti": "GUTI",
    "RegistrationComplete.sor_transparent_container": "ACK",
    "RegistrationReject.access_technology_utilization_control": "RESTRICTION",
    "RegistrationRequest.additional_guti": "GUTI",
    "RegistrationRequest.requested_nssai": "REQUESTED",
    "RelayAuthenticationRequest.eap_message": "EAP_REQ",
    "SecurityModeComplete.imeisv": "IMEISV",
    "SecurityModeComplete.non_imeisv_pei": "PEI",
    "ServiceReject.access_technology_utilization_control": "RESTRICTION",
    "ServiceRequest.five_g_s_tmsi": "STMSI"
}
lib=root/'wire_p.proto'
lib.write_text(lib.read_text()+"""
enum Use {
  GUTI = 1; STMSI = 2; IMEISV = 3; HOME = 4; IID = 5;
  ACK = 6; ALLOWED = 7; REQUESTED = 8; RESTRICTION = 9;
  EAP_REQ = 10; PEI = 11;
}
extend google.protobuf.FieldOptions { optional Use use = 58308; }
""")
# Migration candidates. Re-establish each proof independently after parsing.
sole=set([
    "PduSessionReactivationResultErrorCause",
    "RejectedNssai",
    "ServiceAreaList",
    "ExtendedRejectedNssai",
    "NssrgInformation",
    "NsagInformation",
    "SnpnList",
    "Type6IeContainer",
    "SnssaiLocationValidityInformation",
    "SnssaiTimeValidityInformation",
    "OnDemandNssai"
])
clear={'SorCmci','AlternativeNssai'}
def edit(match):
    owner,body=match[1],match[0]
    if owner in sole|clear:
        body,num=re.subn(r' \[\(SIZE\)\.min = 1\];',';',body)
        assert num==1,owner
    def change(line):
        role=roles.pop(owner+'.'+line[1],None)
        if not role:return line[0]
        new,num=re.subn(r' (?:min|max)_octets: \d+','',line[0])
        assert num in (1,2) and new.endswith('];'),line[0]
        return new[:-2]+', (wirep.use) = '+role+'];'
    return re.sub(r'^[ \t]+(?:optional )?[\w.]+ (\w+) = \d+ .*$',change,body,flags=re.M)

for f in files:
    body=re.sub(r'^message (\w+) \{[\s\S]*?^\}',edit,(root/f).read_text(),flags=re.M)
    if '(wirep.use)' in body and 'import "wire_p.proto";' not in body:
        pos=body.index('import ')
        body=body[:pos]+'import "wire_p.proto";\n'+body[pos:]
    (root/f).write_text(body)
assert not roles,roles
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

from nascodec.v1 import nas_options_pb2 as n
import nas_compact_pb2 as c
import nas_scalar_pb2 as scalar, nas_links_pb2, wire_p_pb2 as w

old,new=data(src),data(dst)
original=data(src)
print('U1-cost',counts(old),counts(new),cost(src),cost(dst))
def total(home):
    return sum(f.stat().st_size for f in (home/'schema').glob('*.proto'))
print('U1-all-source',total(src),total(dst))
assert counts(new)==(344,21) and len(new)==461
bound=0
for name,m in new.items():
    for f in m.field:
        if not f.options.HasExtension(w.use):continue
        bound+=1
        prev=next(g for g in old[name].field if g.name==f.name)
        ext=next(e for e in (c.M,c.C,c.O) if f.options.HasExtension(e))
        a=prev.options.Extensions[ext]
        for k in ['min_octets','max_octets']:a.ClearField(k)
        f.options.ClearExtension(w.use)
    if name in sole|clear:
        prev=old[name]
        item,=[f for f in prev.field if f.label==f.LABEL_REPEATED]
        assert item.options.Extensions[scalar.SIZE].min==1
        if name in sole:
            assert len(prev.field)==1 and prev.options.Extensions[n.nas_ie].value_min_octets>0
        item.options.ClearExtension(scalar.SIZE)
        if not item.options.ListFields():item.ClearField('options')
    assert m==old[name],(name,str(m)[-600:],str(old[name])[-600:])
def sizes(view):
    return sum(f.options.HasExtension(scalar.SIZE) for m in view.values() for f in m.field if f.label==f.LABEL_REPEATED)
print('U1-size',sizes(original),sizes(new),len(sole),len(clear))
assert bound==19
for f in files:
    stub=f[:-6]+'_pb2.pyi'
    def syntax(path):
        tree=ast.parse((path/'gen'/stub).read_text())
        for node in tree.body[:]:
            if isinstance(node,ast.Import) and len(node.names)==1 and node.names[0].name=='wire_p_pb2':
                tree.body.remove(node)
        return ast.dump(tree)
    assert syntax(src)==syntax(dst),stub
print('U1-stubs identical excluding wire_p_pb2 import')
py(dst,'M')
buf(dst,'M')
