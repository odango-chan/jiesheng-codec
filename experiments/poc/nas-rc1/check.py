"""Finite authoring checks only. Run in a fresh process per build."""
from collections import Counter
from hashlib import sha256
from importlib import import_module
from pathlib import Path
from tempfile import TemporaryDirectory
import subprocess
import sys

from build import (BASE, CORE, FILES, INCLUDE, LIB, HERE, bindings, check_prefixes, dp, expand, protoc,
                   read, send_sites, shape_binding, types, write)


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


def cuts(files, lib, sites, ies):
    reg = {r.id:r for r in files['nas_rules.proto'].options.Extensions[lib.MODULE].rules}
    delay = reg['R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT'].element_layout
    assert [s.id for s in delay.steps][:5] == [
        'delay-budget-value','packet-filter-present','qfi-present','qfi-block','packet-filter-block']
    assert delay.steps[3].steps[0].id == 'number-of-qfis'
    # Restricted trace controls for a prefix ending immediately after the flags.
    def first_event(data):
        assert len(data) == 3
        for s in delay.steps[3:5]:
            if s.id == 'qfi-block' and data[2] & 2:
                return ('truncated', s.steps[0].id)
            if s.id == 'packet-filter-block' and data[2] & 1:
                return ('unsupported', s.id)
        return ('continue', None)
    assert first_event(bytes.fromhex('000103')) == ('truncated','number-of-qfis')
    assert first_event(bytes.fromhex('000101')) == ('unsupported','packet-filter-block')
    assert first_event(bytes.fromhex('000100')) == ('continue',None)
    comp = reg['R-PACKET-FILTER-COMPONENT-ELEMENT'].element_layout
    assert (comp.steps[0].id, comp.steps[0].octets) == ('type',1)
    # Unit-cost restriction of ComponentsTest. Arm two succeeds after arm one misses.
    obj = ies.FiveGsMobileIdentity(type_of_identity=7)
    obj.eui64.eui64 = bytes(8)
    def visits():
        for i,r in enumerate(sites['SecurityModeComplete.non_imeisv_pei'],1):
            yield i,'row'
            yield i,'present'
            key, = r.present
            if not obj.HasField(key):
                continue
            yield i,'selector'
            if getattr(obj,r.selector) == r.code:
                return
    order = list(visits())
    assert order == [(1,'row'),(1,'present'),(2,'row'),(2,'present'),(2,'selector')]
    assert order[2] == (2,'row')
    print('Conditional cuts and distinct SEND row identities OK')


def generated(home, files, lib):
    messages = {}
    for file in sorted((home/'python').rglob('*_pb2.py')):
        mod = import_module('.'.join(file.relative_to(home/'python').with_suffix('').parts))
        messages.update({'.'+m.full_name:m for m in mod.DESCRIPTOR.message_types_by_name.values()})
    sites = check_rows(files, lib, messages)
    import nas_5gmm_pb2 as mm
    import nas_5gmm_ies_pb2 as ies
    import nas_common_ies_pb2 as shared

    cuts(files, lib, sites, ies)
    for raw in range(8):
        identity = ies.FiveGsMobileIdentity()
        assert not identity.HasField("supi_format")
        identity.supi_format = raw
        copy = ies.FiveGsMobileIdentity.FromString(identity.SerializeToString())
        assert copy.HasField("supi_format") and copy.supi_format == raw
    print("Python PB: all eight explicit SUPI codes preserved, including zero and RX aliases.")
    reg = mm.RegistrationRequest()
    setattr(reg.five_gs_registration_type, 'for', True)
    assert getattr(reg.five_gs_registration_type, 'for')
    req = mm.AuthenticationRequest()
    req.ng_ksi.nas_key_set_identifier = 3
    req.abba.value = b'\x00\x00'
    req.authentication_parameter_rand.value = bytes(range(16))
    assert req.HasField('authentication_parameter_rand') and not req.HasField('eap_message')
    root = mm.AuthenticationRequest.DESCRIPTOR
    spec = root.GetOptions().Extensions[lib.MESSAGE]
    def assert_implicit(field, supplied, actual, error):
        if supplied and supplied != actual:
            raise ValueError(error, field.full_name)
        return actual

    def diagnostic(call, category, path):
        try:
            call()
        except ValueError as exc:
            assert exc.args == (category, 'ca.protocol.nas.v1.'+path)
            return
        raise AssertionError('missing failure at '+path)

    def header(field, supplied):
        role = field.GetOptions().Extensions[lib.M].wire_role
        value = {lib.EPD: spec.extended_protocol_discriminator, lib.MESSAGE_CODE: spec.message_type_code,
                 lib.PLAIN: 0, lib.SPARE: 0}[role]
        return assert_implicit(field, supplied, value, 'InvalidStructuredValue')
    assert [header(root.fields_by_name[d], getattr(req,d)) for d in
            ('extended_protocol_discriminator','security_header_type','spare_half_octet','message_type')] == [126,0,0,86]
    diagnostic(lambda: header(root.fields_by_name['message_type'], 87),
               'InvalidStructuredValue', 'AuthenticationRequest.message_type')
    data = ies.OperatorDefinedDnnCriteria(number_of_dnn_pairs=2)
    data.dnn_pairs.add()
    count = data.DESCRIPTOR.fields_by_name['number_of_dnn_pairs']
    diagnostic(lambda: assert_implicit(count, data.number_of_dnn_pairs, len(data.dnn_pairs), 'InvalidCount'),
               'InvalidCount', 'OperatorDefinedDnnCriteria.number_of_dnn_pairs')
    data.ClearField('number_of_dnn_pairs')
    assert assert_implicit(count, data.number_of_dnn_pairs, len(data.dnn_pairs), 'InvalidCount') == 1
    assert header(root.fields_by_name['message_type'], 86) == 86
    from nas_5gsm_ies_pb2 import ServiceLevelDeviceId, IpHeaderCompressionConfiguration, EcsAddress
    # Explicit zero enum and present empty submessage must survive PB even
    # though neither receive-only shape is a permitted restricted send.
    ip = IpHeaderCompressionConfiguration(max_cid=1)
    ecs = EcsAddress()
    ecs.ipv4_address.ipv4_address = bytes.fromhex("c0000201")
    for obj, name in ((ip, "additional_context_parameters_type"), (ecs, "information_indicators")):
        absent = obj.SerializeToString()
        assert not obj.HasField(name)
        if obj is ip:
            setattr(obj, name, 0)
        else:
            getattr(obj, name).SetInParent()
        present = obj.SerializeToString()
        assert absent != present
        recovered = type(obj).FromString(present)
        assert recovered.HasField(name) and not type(obj).FromString(absent).HasField(name)
        if obj is ip:
            assert not recovered.HasField("additional_context_parameters_container")
            recovered.additional_context_parameters_container = b""
            assert recovered.HasField("additional_context_parameters_container")
            assert recovered.SerializeToString() != present
        else:
            assert not recovered.HasField("ecs_authentication_methods")
            assert not recovered.HasField("ecs_supported_plmns_information_list")
    print("Tail PB: absent, explicit enum 0, empty bytes and present zero indicators are distinct")
    device = ServiceLevelDeviceId.DESCRIPTOR.fields_by_name['device_id']
    assert device.GetOptions().Extensions[lib.COMPONENT].utf8
    limits = ServiceLevelDeviceId.DESCRIPTOR.GetOptions().Extensions[lib.IE]
    def text_octets(raw):
        if not limits.value_min_octets <= len(raw) <= limits.value_max_octets:
            raise ValueError('text width')
        return raw.decode('utf8', errors='strict')
    assert text_octets(b'\xc3\xa9') == 'é'
    assert len(text_octets(b'a'*255)) == 255
    for raw in (b'', b'\xc0\x80', b'\xed\xa0\x80', b'a'*256, b'\xc3'):
        reject(lambda: text_octets(raw))
    from google.protobuf.message_factory import GetMessageClass
    total = Counter()
    for name, m in messages.items():
        if not name.startswith('.ca.protocol.nas.v1.'):
            continue
        for d in m.fields:
            for k, opt in d.GetOptions().ListFields():
                if k.is_extension and getattr(opt, 'value_source', None) == 'derived':
                    cls = GetMessageClass(m)
                    obj = cls()
                    setattr(obj, d.name, 0)
                    assert bool(obj.ListFields()) == d.has_presence
                    assert bool(opt.count_rule_id) != bool(opt.length_derivation_rule_id)
                    total[d.has_presence] += 1
    assert total == {False:98, True:11}
    def agree(present, implicit, supplied, actual):
        h = None if (implicit and supplied == 0) or (not implicit and not present) else supplied
        return h is None or h == actual
    assert agree(True, True, 0, 3) and not agree(True, False, 0, 3)
    assert agree(True, True, 3, 3) and not agree(True, True, 4, 3)
    print('Header, explicit UTF-8 and 98 implicit / 11 optional derivations OK')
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


def reference_targets(x, refs, layouts):
    if x.DESCRIPTOR.name == 'NasFieldReference' and x.message:
        refs.append(x.message+'.'+x.field)
    if x.DESCRIPTOR.name == 'NasElementLayoutRule':
        layouts.append(x.element_message)
    for key, value in x.ListFields():
        if key.message_type:
            for item in value if key.is_repeated else [value]:
                reference_targets(item, refs, layouts)


def delegate_contracts(catalog, lib, rules):
    from profile_delta import DURATION, UNKNOWN6, editions
    by_id = {r.id:r.delegated for r in rules if r.HasField("delegated")}
    if by_id.keys() != editions.OWNERS.keys():
        raise ValueError("delegate owner set")
    for key, owner in editions.PIN.items():
        if by_id[key].specification != owner or not by_id[key].value_domain_delegated:
            raise ValueError("owner mismatch")
    if [r.id for r in rules if r.HasField("delegated") and
            (r.delegated.comprehension_required_iei or r.delegated.unknown_receive_only)] != [UNKNOWN6]:
        raise ValueError("unknown policy leakage")
    arm = by_id[UNKNOWN6]
    if not arm.unknown_receive_only or list(arm.comprehension_required_iei) != [126, 127]:
        raise ValueError("bad comprehension exception")
    ies = types(catalog, lib.IE)
    for name, bounds in (("TimeDuration", (3,3)), ("UnavailabilityConfiguration", (1,7))):
        ie = ies[".ca.protocol.nas.v1."+name]
        if (ie.value_min_octets, ie.value_max_octets) != bounds:
            raise ValueError("delegate IE extent")
    if (by_id[DURATION].boundary, by_id[DURATION].fixed_octets) != (
            lib.NAS_DELEGATION_BOUNDARY_FIXED_OCTETS, 3):
        raise ValueError("duration handoff")


def closed(files, lib, canonical):
    catalog = {f.name:f for f in files}
    modules = [f.options.Extensions[lib.MODULE] for f in files if f.options.HasExtension(lib.MODULE)]
    reg, = [m for m in modules if m.rules]
    assert reg.rules_registry_version == 8 and reg.rules == canonical
    shape_binding(catalog, lib)
    index = bindings(catalog, lib.MODULE)
    owners = {f.package+'.'+m.name:m for f in files if f.options.HasExtension(lib.MODULE)
              for m in f.message_type}
    targets = {name+'.'+d.name for name,m in owners.items() for d in m.field}
    missing = index.keys() - targets
    if missing:
        raise ValueError('missing condition target '+min(missing))
    check_prefixes(catalog, lib)
    delegate_contracts(catalog, lib, reg.rules)
    refs, layouts = [], []
    reference_targets(reg, refs, layouts)
    # SUCI adds a target and an ancestor read. CP guards and the timerless arm add two references each.
    # Three direction-specific tail targets. Relative tests do not add absolute references.
    assert (len(index),len(refs),len(layouts)) == (489,784,205), (len(index),len(refs),len(layouts))
    assert refs.count('ca.protocol.nas.v1.SuciIdentity.suci_imsi') >= 2
    assert set(refs) <= targets and set(layouts) <= owners.keys()
    assert len(owners) == 461 and len(targets) == 1930


def closures(home, lib):
    from core import options_pb2 as core
    src = home/'src'
    roots = set()
    canonical = read(home/'python.pb')['nas_rules.proto'].options.Extensions[lib.MODULE].rules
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
        closed(files, lib, canonical)
        if path.stem == 'RelayKeyRequest':
            catalog = {f.name:f for f in files}
            edits = 0
            for name, member in (("RegistrationAccept", "ciphering_key_data"),
                                 ("PduSessionModificationRequest", "non_3gpp_delay_budget")):
                d, = [d for f in files for m in f.message_type if m.name == name
                      for d in m.field if d.name == member]
                use = d.options.Extensions[lib.O]
                saved = use.SerializeToString()
                for k, value in list(use.ListFields()):
                    if k.name in ("send_min_octets", "send_max_octets", "receive_prefix_octets",
                                  "list_member", "send_max_items", "receive_keep_items"):
                        for wrong in (None, value+1 if isinstance(value, int) else "other"):
                            if wrong is None:
                                use.ClearField(k.name)
                            else:
                                setattr(use, k.name, wrong)
                            reject(lambda: check_prefixes(catalog, lib))
                            use.ParseFromString(saved)
                            edits += 1
            assert edits == 14
            for owner, key, old in (("RelayKeyRequestParameters", "value_max_octets", 65536),
                                    ("CipheringKeyData", "value_min_octets", 31)):
                m, = [m for f in files for m in f.message_type if m.name == owner]
                ie = m.options.Extensions[lib.IE]
                value = getattr(ie, key)
                setattr(ie, key, old)
                reject(lambda: check_prefixes(catalog, lib))
                setattr(ie, key, value)
            print("14 directional mutations and 2 shared IE rollbacks rejected")
            for name, member in (("RelayKeyRequest", "relay_key_request_parameters"),
                                 ("PduSessionEstablishmentAccept", "authorized_qos_rules"),
                                 ("ServiceLevelAuthenticationCommand", "service_level_aa_container"),
                                 ("ServiceLevelAuthenticationComplete", "service_level_aa_container")):
                d, = [d for f in files for m in f.message_type if m.name == name
                      for d in m.field if d.name == member]
                use = d.options.Extensions[lib.M]
                saved = use.SerializeToString()
                if member == "service_level_aa_container":
                    use.value_min_octets = 3
                    reject(lambda: check_prefixes(catalog, lib))
                    use.ParseFromString(saved)
                for key, value in (("value_max_octets", 65536), ("format", 6 if use.format == 4 else 4),
                                   ("length_indicator", 2 if use.format == 4 else 1)):
                    setattr(use, key, value)
                    reject(lambda: check_prefixes(catalog, lib))
                    use.ParseFromString(saved)
            closed(files, lib, canonical)
            print('14 prefix mutations rejected: AA minimum, raw maximum, swapped format, wrong LI')
        if path.stem == 'RegistrationAccept':
            options = next(f.options for f in files if f.name == 'nas_rules.proto')
            table = options.Extensions[lib.BOUNDARY]
            original = table.SerializeToString()
            for mutation in ('missing', 'wrong_id', 'width', 'extra', 'version', 'points'):
                if mutation == 'missing':
                    options.ClearExtension(lib.BOUNDARY)
                elif mutation == 'wrong_id':
                    table.rule = 'R-DELEGATED-ABBA'
                elif mutation == 'width':
                    table.rows[0].fixed += 1
                elif mutation == 'extra':
                    table.rows.add().CopyFrom(table.rows[0])
                elif mutation == 'version':
                    table.source = ''
                else:
                    table.min_points = 2
                reject(lambda: closed(files, lib, canonical))
                table = options.Extensions[lib.BOUNDARY]
                table.ParseFromString(original)
            closed(files, lib, canonical)
            print('GAD admission: missing, wrong ID, width, duplicate, source and count controls rejected')
        if path.stem == 'AuthenticationRequest':
            reject(lambda: closed([f for f in files if f.name != 'nas_5gsm.proto'], lib, canonical))
        if path.stem == 'PduSessionEstablishmentRequest':
            reject(lambda: closed([f for f in files if f.name != 'nas_5gmm.proto'], lib, canonical))
        roots.add(profile.ROOT)
    assert len(roots) == 58
    print('58 independent entry closures OK, including four mandatory prefix bindings')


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
    suci = next(r for r in rules if r.id == "R-5GMM-MOBILE-IDENTITY-SUCI-VARIANT")
    rx, = [b for b in suci.condition.bindings if b.field.field == "suci_imsi" and b.scope == 2]
    for scope in (1, 3, 0):
        rx.scope = scope
        reject(lambda: bindings(files, lib.MODULE))
    rx.scope = 2
    bindings(files, lib.MODULE)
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
    paths += [home/key for key in ('sources.json','library-only.json','metrics.json','delegates.json','python.pb')]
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
    import re
    body = (home/'src/nas_5gmm.proto').read_text(encoding='utf8')
    for stem in ('design/schema/language-design', 'validation/nas/nas-schema-mapping'):
        for suffix in ('.md','.zh-CN.md'):
            doc = (HERE.parents[2]/'docs'/(stem+suffix)).read_text(encoding='utf8')
            blocks = re.findall(r'```proto\n(.*?)```', doc.split('<a id="joint-')[-1], re.S)
            assert blocks
            for block in blocks:
                assert '\n'.join('  '+line for line in block.strip().splitlines()) in body
    print('Bilingual joint examples match the compiled source')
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
