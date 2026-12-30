"""Finite authoring checks only. Run in a fresh process per build."""
from collections import Counter
from hashlib import sha256
from importlib import import_module
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
import sys

from build import (BASE, CORE, FILES, INCLUDE, LIB, HERE, bindings, dp, expand, protoc,
                   read, send_sites, types, write)


def predicate(row, msg):
    for key in row.present:
        if not msg.HasField(key):
            return False
    for key in row.absent:
        if msg.HasField(key):
            return False
    if row.selector and getattr(msg, row.selector) != row.code:
        return False
    if row.clear and getattr(msg, row.clear):
        return False
    if row.member:
        value = getattr(msg, row.member)
        if row.HasField('min_size') and len(value) < row.min_size:
            return False
        if row.HasField('max_size') and len(value) > row.max_size:
            return False
        if row.HasField('first_octet') and (not value or value[0] != row.first_octet):
            return False
    return True


def check_rows(files, lib, messages):
    sites = {}
    for f in files.values():
        for m in f.message_type:
            for d in m.field:
                rows = d.options.Extensions[lib.SEND]
                if not rows:
                    continue
                fields = messages[d.type_name].fields_by_name
                sites[m.name+'.'+d.name] = rows
                for r in rows:
                    assert r.ListFields() and r.HasField('selector') == r.HasField('code')
                    for name in [*r.present, *r.absent]:
                        assert fields[name].has_presence
                    if r.selector:
                        assert r.code in fields[r.selector].enum_type.values_by_number
                    if r.clear:
                        assert fields[r.clear].type == dp.FieldDescriptorProto.TYPE_BOOL
                    if r.member:
                        k = fields[r.member]
                        assert k.is_repeated or k.type == dp.FieldDescriptorProto.TYPE_BYTES
                        if r.HasField('first_octet'):
                            assert not k.is_repeated and r.first_octet <= 255
    assert set(sites) == set(send_sites()) and len(sites) == 19
    return sites


def generated(home, files, lib):
    messages = {}
    for file in sorted((home/'python').rglob('*_pb2.py')):
        mod = import_module('.'.join(file.relative_to(home/'python').with_suffix('').parts))
        messages.update({'.'+m.full_name:m for m in mod.DESCRIPTOR.message_types_by_name.values()})
    sites = check_rows(files, lib, messages)
    import nas_5gmm_pb2 as mm
    import nas_5gmm_ies_pb2 as ies
    import nas_common_ies_pb2 as shared

    req = mm.AuthenticationRequest()
    req.ng_ksi.nas_key_set_identifier = 3
    req.abba.value = b'\x00\x00'
    req.authentication_parameter_rand.value = bytes(range(16))
    assert req.HasField('authentication_parameter_rand') and not req.HasField('eap_message')
    root = mm.AuthenticationRequest.DESCRIPTOR
    spec = root.GetOptions().Extensions[lib.MESSAGE]
    def header(field, supplied):
        role = field.GetOptions().Extensions[lib.M].wire_role
        value = {lib.EPD: spec.extended_protocol_discriminator, lib.MESSAGE_CODE: spec.message_type_code,
                 lib.PLAIN: 0, lib.SPARE: 0}[role]
        if supplied and value != supplied:
            raise ValueError('conflicting header')
        return value
    assert [header(root.fields_by_name[d], getattr(req,d)) for d in
            ('extended_protocol_discriminator','security_header_type','spare_half_octet','message_type')] == [126,0,0,86]
    reject(lambda: header(root.fields_by_name['message_type'], 87))
    assert req.message_type == 0  # PB does not run the codec.
    a = ies.FiveGsMobileIdentity(type_of_identity=5)
    a.imei_or_imeisv.identity_digits = bytes(8)
    b = ies.FiveGsMobileIdentity(type_of_identity=7)
    b.eui64.eui64 = bytes(8)
    assert a.WhichOneof('identity') == 'imei_or_imeisv'
    assert b.WhichOneof('identity') == 'eui64'
    def accepts(key, msg):
        return any(predicate(row, msg) for row in sites[key])
    for key, expected in [('imeisv', [True, False]), ('non_imeisv_pei', [False, True])]:
        assert [accepts('SecurityModeComplete.'+key, msg) for msg in (a, b)] == expected
    b.type_of_identity = 5
    assert not accepts('SecurityModeComplete.imeisv', b)
    a.identity_digit_1 = 0
    assert a.HasField('identity_digit_1')
    a.ClearField('identity_digit_1')
    assert not a.HasField('identity_digit_1')
    sor = ies.SorUpdateData()
    key = 'plmn_id_and_access_technology_list'
    assert not sor.HasField(key)
    getattr(sor, key).SetInParent()
    assert sor.HasField(key) and not getattr(sor, key).ListFields()
    sor.ClearField(key)
    assert not sor.HasField(key)
    group = ies.PartialTrackingAreaIdentityList()
    for tac in [7, 0, 7]:
        group.non_consecutive_tac_list.tacs.add(tac=tac)
    again = type(group).FromString(group.SerializeToString())
    again.non_consecutive_tac_list.tacs[1].tac = 4
    assert [i.tac for i in again.non_consecutive_tac_list.tacs] == [7, 4, 7]
    eap = shared.EapMessage(value=b'\x01\x02\x00\x05\x01')
    assert accepts('RelayAuthenticationRequest.eap_message', eap)
    eap.value = b'\x02'+eap.value[1:]
    assert not accepts('RelayAuthenticationRequest.eap_message', eap)
    print('Generated imports, presence, empty, order, edits, 19 SEND sites and equal-size counterexample OK')


def closures(home, lib):
    from core import options_pb2 as core
    src = home/'src'
    roots = set()
    target = home/'profiles'
    target.mkdir()
    for path in sorted((src/'entry').glob('*.proto')):
        dst = target/(path.stem+'.pb')
        flags = ['protoc', '-I'+str(src), '-I'+str(INCLUDE), '--include_imports',
                 '--descriptor_set_out='+str(dst), 'entry/'+path.name]
        assert not protoc.main(flags)
        files = dp.FileDescriptorSet.FromString(dst.read_bytes()).file
        profiles = [f.options.Extensions[core.PROFILE] for f in files if f.options.HasExtension(core.PROFILE)]
        profile, = profiles
        assert profile.RESTRICTED and profile.VERSION == 'RC1'
        assert profile.ROOT == '.ca.protocol.nas.v1.'+path.stem
        assert profile.ROOT in types({f.name:f for f in files}, lib.MESSAGE)
        assert sum(len(f.options.Extensions[lib.MODULE].rules) for f in files) == 833
        roots.add(profile.ROOT)
    assert len(roots) == 58
    print('58 independent entry closures OK')


def reject(call):
    try:
        call()
    except ValueError:
        return
    raise AssertionError('expected rejection')


def edits(home, files, lib, old):
    index = bindings(files, lib.MODULE)
    ies = types(files, lib.IE)
    key = '.ca.protocol.nas.v1.EapMessage'
    uses = [(m.name,d) for f in files.values() for m in f.message_type for d in m.field if d.type_name == key]
    def observe():
        result = {}
        for name,d in uses:
            path = 'ca.protocol.nas.v1.'+name+'.'+d.name
            x = expand(d.options, 1, ies[key], lib, old, {}, path, index)
            result[path] = (x.value_min_octets, x.value_max_octets, x.format, x.length_indicator)
        return result
    baseline = observe()
    ies[key].value_max_octets = 1500
    changed = observe()
    assert baseline != changed
    ies[key].value_max_octets = 1501
    assert observe() == baseline
    d = next(d for name,d in uses if name == 'AuthenticationRequest')
    opt = d.options.Extensions[lib.O]
    opt.format = lib.TLV
    alternate = observe()
    assert sum(v != alternate[k] for k,v in baseline.items()) == 1
    assert alternate['ca.protocol.nas.v1.AuthenticationRequest.eap_message'][-1] == 1
    def fits(n, octets):
        return 0 <= n < 1 << (octets*8)
    assert fits(255, 1) and not fits(256, 1) and fits(65535, 2) and not fits(65536, 2)
    opt.format = lib.TLV_E
    assert baseline == observe()
    print('EAP maintenance:', len(uses), 'uses, changed inherited maxima:',
          sum(v != changed[k] for k,v in baseline.items()), 'local TLV substitution: 1 (reject 256)')
    d.options.Extensions[lib.M].CopyFrom(opt)
    reject(observe)
    d.options.ClearExtension(lib.M)
    opt.iei_width_bits = 4
    reject(observe)
    opt.ClearField('iei_width_bits')
    opt.iei = 0
    observe()
    opt.ClearField('iei')
    reject(observe)
    rules = files['nas_rules.proto'].options.Extensions[lib.MODULE].rules
    conflict = next(r for r in rules if r.condition.bindings)
    extra = rules.add()
    extra.CopyFrom(conflict)
    extra.id += '-duplicate-target'
    reject(lambda: bindings(files, lib.MODULE))

def cross(home, lib, old):
    pkg = home/'src'
    dest = home/'cross.pb'
    write(home/'sibling.proto', '''syntax="proto3";
package competitor;
import "google/protobuf/descriptor.proto";
extend google.protobuf.FieldOptions { bool M = 54111; }
''')
    write(home/'cross.proto', '''syntax="proto3";
package ca.protocol.nas.v1;
import "nas_rc1.proto";
import "sibling.proto";
message Bad {
  bytes a=1 [(M)={format:V}, (O)={format:TV iei:1}, (competitor.M)=true];
  bytes b=2 [(.ca.protocol.nas.M)={format:LV}];
}
''')
    write(home/'same.proto', '''syntax="proto3";
package ca.protocol.nas;
import "nas_rc1.proto";
message Local { bytes a=1 [(M)={format:V}]; }
''')
    assert not protoc.main(['protoc','-I'+str(home),'-I'+str(pkg),'-I'+str(INCLUDE),
                            '--descriptor_set_out='+str(dest),'cross.proto','same.proto'])
    cross_file, same = dp.FileDescriptorSet.FromString(dest.read_bytes()).file
    a, b = cross_file.message_type[0].field
    assert all(x.options.HasExtension(lib.M) for x in (a,b,same.message_type[0].field[0]))
    reject(lambda: expand(a.options, 1, None, lib, old, {}, 'bad', {}))
    print('Parent, peer, fully qualified names and protoc-legal M+O rejection OK')


def aggregate(home):
    parts = ['src', 'python', 'profiles']
    paths = [p for key in parts for p in (home/key).rglob('*') if p.suffix in ('.proto','.py','.pb')]
    paths += [home/key for key in ('sources.json','library-only.json','metrics.json','python.pb')]
    return {str(p.relative_to(home).as_posix()):sha256(p.read_bytes()).hexdigest() for p in sorted(paths)}


def costs(home):
    def size(p):
        return len(p.read_bytes().replace(b'\r\n', b'\n'))
    def summary(seq):
        return [sum(size(p) for p in seq if p.stem != 'nas_rules'),
                sum(size(p) for p in seq if p.stem == 'nas_rules')]
    src = home/'src'
    print('Bytes LF [business,registry]',summary(FILES),summary([src/p.name for p in FILES]))
    print('Options before/after, entries, index, descriptors before/bundle:',
          size(BASE/LIB), sum(size(src/p) for p in ('nas_rc1.proto','nas_format.proto','core/options.proto')),
          sum(map(size,(src/'entry').glob('*.proto'))), size(home/'sources.json'),
          (home/'original.pb').stat().st_size, (home/'python.pb').stat().st_size)
    print('Generator and checks:', sum(size(p) for p in HERE.glob('*.py')))


def study(home):
    from core import options_pb2 as core
    library, = [f for f in dp.FileDescriptorSet.FromString((home/'python.pb').read_bytes()).file
                if f.name == 'core/options.proto']
    assert [(e.name, e.number) for e in sorted(library.extension, key=lambda e:e.number)] == list(
        zip('SEQUENCE BITS OCTET_STRING BOOLEAN INTEGER BIT_STRING SEQUENCE_OF CASE ENUMERATED WIRE_VALUE CHOICE PROFILE FRAME WHEN DERIVE LAYOUT DELEGATE CHECK'.split(), range(51001,51019)))
    dest = home/'study.pb'
    assert not protoc.main(['protoc','-I'+str(HERE),'-I'+str(CORE.parents[1]),'-I'+str(INCLUDE),
                            '--descriptor_set_out='+str(dest),'study.proto'])
    f, = dp.FileDescriptorSet.FromString(dest.read_bytes()).file
    tokens, words = f.message_type[0].field
    def valid(d, seq):
        o = d.options
        ls = o.Extensions[core.SEQUENCE_OF]
        bits = o.HasExtension(core.BIT_STRING)
        size = o.Extensions[core.BIT_STRING if bits else core.OCTET_STRING].SIZE.FIXED
        return (ls.SIZE.RANGE.MIN <= len(seq) <= min(ls.SIZE.RANGE.MAX, ls.MAX_PHYSICAL)
                and all(len(v)*(8 if bits else 1) == size for v in seq))
    for d,n in ((tokens,16),(words,2)):
        assert valid(d, [bytes(n)]*8) and valid(d, [bytes(n)])
        assert not valid(d, []) and not valid(d, [bytes(n)]*9) and not valid(d, [bytes(n+1)])
    # Grouped IE control: the parent counts complete children, including their headers.
    def exact(limit, spans):
        cursor = 0
        for span in spans:
            if span <= 0 or span > limit-cursor:
                return False
            cursor += span
        return cursor == limit
    assert exact(13, [6,7]) and not exact(13,[6,8]) and not exact(13,[6,6])
    assert not exact(13,[6,0,7])
    print('18 extension IDs, typed lists and grouped extent controls OK')


def main(home):
    if not __debug__:
        raise RuntimeError('run without -O')
    subprocess.run([sys.executable, str(HERE/'build.py'), str(home)], check=True)
    sys.path[:0] = [str(home/'python'),str(home/'original')]
    lib = import_module('nas_rc1_pb2')
    generated(home, read(home/'python.pb'), lib)
    closures(home, lib)
    # The source schema package overlaps the output. Only use the v8 option descriptors
    # in a separate interpreter to avoid sharing its public enum with the candidate.
    subprocess.run([sys.executable, str(HERE/'edits.py'), str(home)], check=True)
    study(home)
    costs(home)
    with TemporaryDirectory() as tmp:
        other = Path(tmp)/'rebuild'
        subprocess.run([sys.executable, str(HERE/'build.py'), str(other)], check=True, stdout=subprocess.DEVNULL)
        closures(other, lib)
        manifest = aggregate(home)
        assert manifest == aggregate(other)
        write(home/'SHA256SUMS', ''.join(f'{v}  {k}\n' for k,v in manifest.items()))
        print('Two builds identical:', len(manifest), 'artifacts')


if __name__ == '__main__':
    main(Path(sys.argv[1]).resolve())
