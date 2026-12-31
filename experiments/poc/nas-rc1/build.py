"""Reconstruct the NAS author edition from the repository snapshot. No runtime."""
import argparse
from collections import Counter
from hashlib import sha256
from importlib import import_module
from pathlib import Path
import json
import re
import sys

import profile_delta
import grpc_tools
from grpc_tools import protoc
from google.protobuf import descriptor_pb2 as dp, text_format as tf

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
BASE = ROOT / 'tests/fixtures/upstream/NAS'
CORE = ROOT / 'docs/design/generic-codec/fixtures/layered/core/options.proto'
LIB = Path('nascodec/v1/nas_options.proto')
FILES = sorted((BASE/'schema').glob('*.proto'))
INCLUDE = Path(grpc_tools.__file__).parent / '_proto'
PRESENCE = ('COMPONENT', 'M', 'O', 'C')
NAMES = dict(nas_file='MODULE', nas_message='MESSAGE', nas_ie='IE',
             nas_wire='STRUCTURE', nas_envelope='ENVELOPE')
# Descriptive only. Preserve in a source index keyed by the original descriptor path.
DOC = ('spec_clause', 'spec_table', 'notes', 'condition_spec_ref', 'spec_delegation')
LIMIT = ('value_min_octets', 'value_max_octets')
SCOPE = 'ca.protocol.nas'
SHAPE = profile_delta.SHAPE
SIZES = {0: 6, 1: 7, 3: 10, 8: 8, 9: 13, 10: 12, 11: 12, 12: 17, 13: 12, 14: 17}


# Explicit migration decisions at reviewed U1 sites. Output carries all predicates.
# This table is never consulted on application data.
def send_sites():
    guti = 'present:"five_g_guti" selector:"type_of_identity" code:2'
    home = 'absent:["mapped_hplmn_sst","mapped_hplmn_sd"]'
    restriction = 'member:"value" min_size:2'
    slices = 'member:"snssai_values" min_size:1 max_size:8'
    return {
        'ConfigurationUpdateCommand.five_g_guti': guti,
        'RegistrationAccept.five_g_guti': guti,
        'RegistrationRequest.additional_guti': guti,
        'ServiceRequest.five_g_s_tmsi': 'present:"five_g_s_tmsi" selector:"type_of_identity" code:4',
        'SecurityModeComplete.imeisv': 'present:"imei_or_imeisv" selector:"type_of_identity" code:5',
        'SecurityModeComplete.non_imeisv_pei': [
            'present:"mac_address" selector:"type_of_identity" code:6',
            'present:"eui64" selector:"type_of_identity" code:7'],
        'PduSessionEstablishmentRequest.suggested_interface_identifier':
            'present:"pdu_address_ipv6" absent:"smf_ipv6_link_local_address" selector:"pdu_session_type_value" code:2 clear:"si6lla"',
        'RegistrationComplete.sor_transparent_container':
            'present:"acknowledgement_data" selector:"sor_data_type" code:1',
        'RelayAuthenticationRequest.eap_message': 'member:"value" first_octet:1',
        **{m+'.s_nssai': home for m in ('NetworkSliceSpecificAuthenticationCommand',
                                        'NetworkSliceSpecificAuthenticationComplete',
                                        'NetworkSliceSpecificAuthenticationResult')},
        **{m+'.access_technology_utilization_control': restriction for m in
           ('DeregistrationRequestUeTerminated', 'RegistrationAccept', 'RegistrationReject', 'ServiceReject')},
        'RegistrationAccept.allowed_nssai': slices,
        'ConfigurationUpdateCommand.allowed_nssai': slices,
        'RegistrationRequest.requested_nssai': slices,
    }


def send_text(path):
    rows = send_sites().get(path, [])
    if isinstance(rows, str):
        rows = [rows]
    return ''.join(', (SEND) = {'+r+'}' for r in rows)


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(data, encoding='utf-8', newline='\n')


def compile_set(roots, names, out, stem):
    gen = out / stem
    gen.mkdir()
    target = out / (stem + '.pb')
    flags = ['-I'+str(p) for p in [*roots, INCLUDE]]
    rc = protoc.main(['protoc', *flags, '--include_imports', '--python_out='+str(gen),
                      '--descriptor_set_out='+str(target), *names])
    if rc:
        raise ValueError('protoc failed: '+stem)
    sys.path.insert(0, str(gen))
    return target


def library():
    # Reuse v8 payload types, including structured conflicts, without importing v8.
    src = (BASE/LIB).read_text(encoding='utf8').split('extend google.protobuf.FileOptions')[0]
    src = re.sub(r'(?m)^\s*//[^\n]*', '', src)
    src = re.sub(r'\n{3,}', '\n\n', src).strip()
    src = src.replace('package nascodec.v1;', 'package ca.protocol.nas;')
    src = re.sub(r'NAS_IE_FORMAT_(?!UNSPECIFIED)([A-Z_]+)', r'\1', src)
    a, tail = src.split('message NasFieldMetadata {')
    b, c = tail.split('}', 1)
    b = re.sub(r'(?m)^  NasIePresence presence = 5;', '  reserved 5;', b)
    b = re.sub(r'(?m)^  (Nas\w+ \w+ = \d+;)', r'  optional \1', b)
    src = a + '''message Component {
  optional bool utf8 = 41;
  // NAS occurrence refinements. Lengths count V only, after list measurement.
  optional uint32 send_min_octets = 42;
  optional uint32 send_max_octets = 43;
  optional uint32 receive_prefix_octets = 44;
  optional string list_member = 45;
  optional uint32 send_max_items = 46;
  optional uint32 receive_keep_items = 47;''' + b + '}' + c
    src = src.replace(
        'NAS_WIRE_ROLE_OPTIONAL_IE = 4;', 'NAS_WIRE_ROLE_OPTIONAL_IE = 4;\n  EPD = 5;\n  MESSAGE_CODE = 6;\n  PLAIN = 7;')
    src = src.replace('uint32 message_type_code = 5;', 'optional uint32 message_type_code = 5;')
    src = src.replace('NAS_WIRE_ROLE_HEADER', 'HEADER').replace('NAS_WIRE_ROLE_SPARE_HALF_OCTET', 'SPARE')
    src = src.replace('NAS_DISCRIMINATOR_SOURCE_KIND_SIBLING_FIELD', 'SIBLING')
    return profile_delta.profile_types(src) + '''
// Source v8 payloads. Boundary refinements are scoped to the indicated rule.
message ShapeSize {
  optional uint32 code = 1;
  oneof length { uint32 fixed = 2; uint32 per_point = 3; }
}
message Boundary {
  string rule = 1;
  string source = 2;
  repeated ShapeSize rows = 3;
  optional uint32 min_points = 4;
  optional uint32 max_points = 5;
}
extend google.protobuf.FileOptions {
  NasFileMetadata MODULE = 53210;
  Boundary BOUNDARY = 53219;
}
extend google.protobuf.MessageOptions {
  NasIeMetadata IE = 53211;
  NasMessageMetadata MESSAGE = 53212;
  NasMessageWireMetadata STRUCTURE = 53214;
  NasEnvelopeMetadata ENVELOPE = 53215;
}
message Components {
  repeated string present = 1;
  repeated string absent = 2;
  optional string selector = 3;
  optional uint32 code = 4;
  optional string clear = 5;
  optional string member = 6;
  optional uint32 min_size = 7;
  optional uint32 max_size = 8;
  optional uint32 first_octet = 9;
}
extend google.protobuf.FieldOptions {
  repeated Components SEND = 53220;
  Component COMPONENT = 53213;
  Component M = 53216;
  Component O = 53217;
  Component C = 53218;
}
'''


def boundary():
    rows = [f'  rows {{ code:{k} fixed:{v} }}' for k, v in SIZES.items()]
    return '\noption (BOUNDARY) = {\n  rule:"'+SHAPE+'"\n' + (
        '  source:"TS 23.032 V19.0.0 7.3 table 2a"\n' +
        '\n'.join(rows) + '\n  rows { code:5 per_point:6 }\n  min_points:3 max_points:15\n};\n')


def bindings(files, module):
    index, seen = {}, {}
    projected = module.full_name == 'ca.protocol.nas.MODULE'
    for r in files['nas_rules.proto'].options.Extensions[module].rules:
        for b in r.condition.bindings:
            key = b.field.message+'.'+b.field.field
            if projected:
                # ENCODE=1, DECODE=2 and BOTH=3. Each direction has one owner.
                if b.scope not in (1, 2, 3) or seen.get(key, 0) & b.scope:
                    raise ValueError('ambiguous scope on '+key)
                seen[key] = seen.get(key, 0) | b.scope
            if index.setdefault(key, r.id) != r.id:
                raise ValueError('ambiguous condition on '+key)
    if projected:
        for path in ("SuciIdentity.suci_imsi", "EcsAddress.information_indicators",
                     "IpHeaderCompressionConfiguration.additional_context_parameters_type",
                     "IpHeaderCompressionConfiguration.additional_context_parameters_container"):
            if seen.get("ca.protocol.nas.v1."+path) != 3:
                raise ValueError("missing directional binding: "+path)
    return index


def defaults(x, pos, ie, key, index):
    # Derived only from the compact declaration and the imported IE definition.
    values = {'encoding_order': pos}
    if key in index:
        values['condition_rule_id'] = index[key]
    if x.discriminator_source_kind == 2:
        values['discriminator_source_message'] = key.rsplit('.', 1)[0]
    if not x.format:
        values['value_source'] = 'delegated' if x.HasField('delegation_rule_id') else 'wire'
    if x.format:
        if x.format == 1 and x.HasField('bit_width'):
            values['value_bits'] = x.bit_width
        if x.format in (1, 3):
            category = 1 if (x.value_bits or x.bit_width) == 4 else 3
        else:
            category = {2: 2, 4: 4, 5: 4, 6: 6, 7: 6}[x.format]
        values.update(category=category, repetition=1,
                      length_indicator={4: 1, 5: 1, 6: 2, 7: 2}.get(x.format, 0),
                      wire_role=4 if x.format in (2, 3, 5, 7) else 3)
        if x.format in (2, 3, 5, 7):
            values['iei_width_bits'] = 4 if category == 1 else 8
        if ie:
            for key in LIMIT:
                if ie.HasField(key):
                    values[key] = getattr(ie, key)
        elif x.wire_role in (1, 2, 5, 6, 7):
            values.update(value_min_octets=1, value_max_octets=1, value_source='wire')
    return values


def slots(m):
    seen = {}
    for d in m.field:
        key = ('group', d.oneof_index) if d.HasField('oneof_index') and not d.proto3_optional else ('field', d.number)
        yield d, seen.setdefault(key, len(seen)+1)


def plain(x):
    return tf.MessageToString(x, as_one_line=True, as_utf8=True).strip()


# The only reviewed prefix overflows in the pinned input. A different source
# or a different width must be reviewed, never repaired by an automatic clamp.
PREFIX_SITES = {
    "RelayKeyRequest.relay_key_request_parameters":
        (4, "C-9.11.3.89-RELAY-KEY-REQUEST-FORMAT"),
    "PduSessionEstablishmentAccept.authorized_qos_rules":
        (6, "C-8.3.2-AUTHORIZED-QOS-RULES-LV-E-MAX"),
    "ServiceLevelAuthenticationCommand.service_level_aa_container":
        (6, "C-8.3.17-SERVICE-LEVEL-AA-CONTAINER-LV-E-MAX"),
    "ServiceLevelAuthenticationComplete.service_level_aa_container":
        (6, "C-8.3.18-SERVICE-LEVEL-AA-CONTAINER-LV-E-MAX"),
}


AA_SITES = {key for key in PREFIX_SITES if key.endswith(".service_level_aa_container")}


def prefix_binding(key, ie, fmt):
    expected, conflict = PREFIX_SITES[key]
    if fmt != expected or ie is None:
        raise ValueError("unreviewed prefix format: "+key)
    marks = [c for c in ie.spec_conflicts if c.id == conflict]
    if len(marks) != 1 or marks[0].validator_treatment != 2:
        raise ValueError("missing prefix provenance: "+key)
    width = {4: 1, 6: 2}[fmt]
    return width, min(ie.value_max_octets, 256**width-1), conflict


CKD = "RegistrationAccept.ciphering_key_data"
DELAY = "PduSessionModificationRequest.non_3gpp_delay_budget"
DIRECTIONAL = {
    CKD: dict(send_min_octets=31, send_max_octets=2672, receive_prefix_octets=2672,
              list_member="ciphering_data_sets", send_max_items=16, receive_keep_items=16),
    DELAY: dict(send_min_octets=5),
}
# Original values are restored only for the snapshot comparison.
TYPE_CHANGES = {
    "RelayKeyRequestParameters": ("value_max_octets", 65536, 65535),
    "CipheringKeyData": ("value_min_octets", 31, 30),
    "UnavailabilityConfiguration": ("value_max_octets", 4, 7),
}


def check_directional(files, lib, ies):
    seen = set()
    for file in files.values():
        for m in file.message_type:
            for d in m.field:
                path = m.name+"."+d.name
                for tag in PRESENCE:
                    ext = getattr(lib, tag)
                    if not d.options.HasExtension(ext):
                        continue
                    use = d.options.Extensions[ext]
                    values = {k.name:v for k,v in use.ListFields() if k.name in DIRECTIONAL[CKD]}
                    if not values:
                        continue
                    if tag != "O" or path in seen or values != DIRECTIONAL.get(path):
                        raise ValueError("unexpected length policy: "+path)
                    seen.add(path)
                    ie = ies.get(d.type_name)
                    owner, code, low, conflicts = (
                        ("CipheringKeyData", 116, 30,
                         {"C-9.11.3.18C-CIPHERING-KEY-DATA-"+k+"-LENGTH" for k in ("MIN", "MAX")})
                        if path == CKD else
                        ("Non3gppDelayBudget", 115, 3, {"C-NON-3GPP-DELAY-BUDGET-MIN-LENGTH"}))
                    if (not d.type_name == ".ca.protocol.nas.v1."+owner or ie is None
                            or (use.format, use.iei) != (7, code)
                            or (use.HasField("length_indicator") and use.length_indicator != 2)
                            or (ie.value_min_octets, ie.value_max_octets) != (low, 65535)
                            or any(use.HasField(k) for k in LIMIT)
                            or not conflicts <= {c.id for c in ie.spec_conflicts if c.validator_treatment == 2}):
                        raise ValueError("unreviewed length binding: "+path)
    if seen != DIRECTIONAL.keys():
        raise ValueError("missing directional bounds")


def check_prefixes(files, lib):
    # Read only generated declarations. The source index is never a runtime input.
    ies = types(files, lib.IE)
    messages = {m.name:m for f in files.values() for m in f.message_type
                if m.options.HasExtension(lib.MESSAGE)}
    check_directional(files, lib, ies)
    for key in PREFIX_SITES:
        owner, name = key.split(".")
        if owner not in messages:
            raise ValueError("missing prefix owner: "+key)
        d, = [d for d in messages[owner].field if d.name == name]
        if d.type_name not in ies:
            raise ValueError("missing prefix IE: "+key)
        ie = ies[d.type_name]
        if not d.options.HasExtension(lib.M):
            raise ValueError("missing mandatory site: "+key)
        use = d.options.Extensions[lib.M]
        width, cap, _ = prefix_binding(key, ie, use.format)
        high = use.value_max_octets if use.HasField("value_max_octets") else ie.value_max_octets
        low = use.value_min_octets if use.HasField("value_min_octets") else ie.value_min_octets
        if key == "RelayKeyRequest.relay_key_request_parameters":
            if (d.type_name != ".ca.protocol.nas.v1.RelayKeyRequestParameters"
                    or (ie.value_min_octets, ie.value_max_octets, low, high) != (21, 65535, 21, 255)):
                raise ValueError("inconsistent relay bounds")
        if key in AA_SITES and (low != 1 or ie.value_min_octets != 1):
            raise ValueError("inconsistent AA structural minimum: "+key)
        if (high != cap or use.HasField("iei")
                or (use.HasField("length_indicator") and use.length_indicator != width)
                or (use.HasField("category") and use.category != use.format)):
            raise ValueError("inconsistent prefix binding: "+key)


def component(a, pos, ie, new, trace, key, index):
    x = new.Component.FromString(a.SerializeToString())
    x.DiscardUnknownFields()  # v8 presence moves to the extension identity
    for name in DOC:
        if x.HasField(name):
            trace[name] = getattr(x, name)
            x.ClearField(name)
    site = key.removeprefix("ca.protocol.nas.v1.")
    if site == "Type6IeContainerEntry.extended_ladn_information":
        # Table 8.2.7.54.1.1 bounds embedded 01, not Configuration Update 78.
        assert a.discriminator == 1 and not any(a.HasField(k) for k in LIMIT)
        assert (ie.value_min_octets, ie.value_max_octets) == (0, 1784)
        x.value_min_octets, x.value_max_octets = 15-3, 1787-3
    if site == "IpHeaderCompressionConfiguration.additional_context_parameters_container":
        assert not any(a.HasField(k) for k in LIMIT)
        # A present value must consume at least one octet. Zero would
        # serialize identically to absence in the receive-only length-4 case.
        x.value_min_octets, x.value_max_octets = 1, 251
    if site == "RegistrationAccept.unavailability_configuration":
        assert (a.iei, a.value_min_octets, a.value_max_octets) == (60, 1, 4)
        trace["owner_source"] = dict(value_max_octets=4)
        x.value_max_octets = 7
    if site == "PduSessionIdentity2.pdu_session_identity_2_value":
        assert a.bit_width == 8 and not a.HasField("value_max") and not a.HasField("value_min")
        x.value_min, x.value_max = 0, 15
    if site in DIRECTIONAL:
        if (a.presence, a.format, a.value_min_octets, a.value_max_octets) != (
                2, 7, 31 if site == CKD else 3, 65535):
            raise ValueError("unexpected length source: "+site)
        for name, value in DIRECTIONAL[site].items():
            setattr(x, name, value)
        if site == CKD:
            trace["figure_source"] = dict(value_min_octets=a.value_min_octets)
            x.value_min_octets = 30
    if site in PREFIX_SITES:
        width, cap, conflict = prefix_binding(site, ie, a.format)
        if a.length_indicator != width or a.value_max_octets != 65536 or a.presence != 1:
            raise ValueError("unexpected prefix source: "+site)
        trace["prefix_source"] = dict(conflict=conflict, value_max_octets=a.value_max_octets)
        x.value_max_octets = cap
        if site in AA_SITES:
            if (a.value_min_octets, ie.value_min_octets) != (3, 1):
                raise ValueError("unexpected AA lower bound: "+site)
            trace["prefix_source"]["value_min_octets"] = a.value_min_octets
            x.value_min_octets = ie.value_min_octets
    if not x.format and not x.HasField('value_source'):
        x.value_source = 'inherit'
    if x.wire_role == 1:
        owner, name = key.split('.')[-2:]
        if name == 'extended_protocol_discriminator':
            x.wire_role = new.EPD
        elif name == 'message_type':
            x.wire_role = new.MESSAGE_CODE
        elif name == 'security_header_type' and owner != 'SecurityProtected5gsNasMessage':
            x.wire_role = new.PLAIN
    for fact, value in defaults(x, pos, ie, key, index).items():
        if x.HasField(fact) and getattr(x, fact) == value:
            x.ClearField(fact)
        elif fact == 'repetition' and not x.HasField(fact):
            x.repetition = 0
    if key == 'ca.protocol.nas.v1.ServiceLevelDeviceId.device_id':
        x.utf8 = True
    text = plain(x)
    if not text and not a.presence:
        return ''
    text = re.sub(r'\biei: (\d+)', lambda m: 'iei: 0x%02X' % int(m[1]), text)
    return '[('+PRESENCE[a.presence]+') = {' + text + '}]'


def compact(file, path, old, new, ies, trace, index):
    data = path.read_text(encoding='utf8')
    data = data.replace('import "nascodec/v1/nas_options.proto";', 'import "nas_rc1.proto";')
    data = data.replace('nascodec/v1 custom options', 'RC1 protocol options')
    for before, after in NAMES.items():
        data = data.replace('(nascodec.v1.'+before+')', '('+after+')')
    data = data.replace('(nascodec.v1.nas).iei', 'the occurrence option').replace('(nascodec.v1.nas) metadata', 'RC1 metadata')
    if 'nascodec.v1.NasIeFormat' in data:
        data = data.replace('import "nas_rc1.proto";', 'import "nas_rc1.proto";\nimport "nas_format.proto";')
    if path.stem == 'nas_rules':
        return profile_delta.apply(data, file.options.Extensions[old.nas_file].rules, new) + boundary()
    options = []
    for m in file.message_type:
        if m.name == "TimeDuration":
            start = data.index("message TimeDuration {")
            end = data.index("\n}", start)
            block = data[start:end]
            assert block.count('    table: "9.11.2.19.1"') == 1 and "value_min_octets:" not in block
            data = data[:start]+block.replace('    table: "9.11.2.19.1"',
                '    table: "9.11.2.19.1"\n    value_min_octets: 3\n    value_max_octets: 3')+data[end:]
        if m.name in TYPE_CHANGES:
            name, before, after = TYPE_CHANGES[m.name]
            # Anchor in this IE only. Never modify text in source conflict records.
            start = data.index("message "+m.name+" {")
            end = data.index("\n}", start)
            old_line = "\n    "+name+": "+str(before)+"\n"
            if data[start:end].count(old_line) != 1:
                raise ValueError("unreviewed type source: "+m.name)
            data = data[:start]+data[start:end].replace(old_line, old_line.replace(
                str(before), str(after)))+data[end:]
        for d, pos in slots(m):
            key = '.'.join((file.package, m.name, d.name))
            value = component(d.options.Extensions[old.nas], pos, ies.get(d.type_name),
                              new, trace.setdefault(key, {}), key, index)
            if suffix := send_text(m.name+'.'+d.name):
                assert value
                value = value[:-1]+suffix+']'
            options.append(value)
    it = iter(options)
    data, count = re.subn(r'\[\(nascodec\.v1\.nas\) = \{.*?\}\](?=;)', lambda _: next(it), data, flags=re.S)
    assert count == len(options)
    # Repeated policy prose and counts are reconstructed from the module and its rows.
    data = re.sub(r'(?m)^    (?:schema_version|specification|field_number_policy|mandatory_header_presence_policy|mandatory_ie_count|optional_ie_count): .*\n(?=[^}]*?^  \};)', '', data)
    data = re.sub(r'(?m)^    repetition: NAS_IE_REPETITION_NOT_REPEATED\n', '', data)
    return re.sub(r';\n\n(?=  (?:optional |repeated )?\w+ \w+ = )', ';\n', data.replace(' ;', ';'))

def expand(options, pos, ie, new, old, trace, key, index):
    hits = [(i, options.Extensions[getattr(new, name)]) for i, name in enumerate(PRESENCE)
            if options.HasExtension(getattr(new, name))]
    if not hits:
        hits = [(0, new.Component())]
    if len(hits) != 1:
        raise ValueError('exactly one component or classification required')
    tag, x = hits[0]
    if x.HasField('format') and (not tag or not x.format):
        raise ValueError('unclassified or empty format')
    payload = new.Component()
    payload.CopyFrom(x)
    payload.ClearField('utf8')
    for name in DIRECTIONAL[CKD]:
        payload.ClearField(name)
    a = old.NasFieldMetadata.FromString(payload.SerializeToString())
    a.presence = tag
    for key, value in defaults(x, pos, ie, key, index).items():
        if not x.HasField(key):
            setattr(a, key, value)
        elif key in ('category', 'length_indicator', 'iei_width_bits', 'condition_rule_id', 'discriminator_source_message', 'value_bits') and getattr(x, key) != value:
            raise ValueError('format conflict')
    if a.wire_role in (new.EPD, new.MESSAGE_CODE, new.PLAIN):
        a.wire_role = 1
    if a.value_source == 'inherit' and not a.format:
        a.ClearField('value_source')
    if a.HasField('value_source') and a.value_source not in ('wire', 'derived', 'delegated'):
        raise ValueError('unrecognized value source')
    if not a.encoding_order:
        raise ValueError('invalid slot')
    if a.format:
        tagged = a.format in (2, 3, 5, 7)
        if tagged != a.HasField('iei') or tagged != (tag in (2, 3)):
            raise ValueError('tag domain')
        if (not tagged and a.HasField('iei_width_bits')) or a.iei_width_bits not in (0, 4, 8):
            raise ValueError('tag width')
        if tagged != (a.wire_role == 4):
            raise ValueError('role conflict')
        if a.iei >= 1 << a.iei_width_bits:
            raise ValueError('tag or position out of range')
        if not all(a.HasField(k) for k in LIMIT) or a.value_min_octets > a.value_max_octets:
            raise ValueError('empty or missing bounds')
    for key, value in trace.items():
        if key in ("prefix_source", "figure_source", "owner_source"):
            continue
        assert key in DOC
        setattr(a, key, value)
    return a


def types(files, extension):
    return {'.'+f.package+'.'+m.name: m.options.Extensions[extension]
            for f in files.values() for m in f.message_type if m.options.HasExtension(extension)}


def read(path):
    result = dp.FileDescriptorSet.FromString(path.read_bytes())
    return {f.name: f for f in result.file if f.name in {p.name for p in FILES}}


def shape_length(table, octet):
    rows = {r.code: r for r in table.rows}
    assert len(rows) == len(table.rows) and all(r.HasField('code') for r in table.rows)
    kind, points = divmod(octet, 16)
    if kind not in rows:
        return None
    row = rows[kind]
    if row.HasField('fixed'):
        return row.fixed
    if table.min_points <= points <= table.max_points:
        return points * row.per_point


def tv_bits(a, rule, lib):
    # Check both independently supplied declarations before handing off a value.
    d = rule.delegated
    if (not d.boundary_known or not d.value_domain_delegated or d.variant_octets
            or rule.readiness != lib.NAS_RULE_READINESS_DELEGATED
            or a.format != 3 or a.length_indicator
            or not a.HasField("iei") or a.value_min_octets != a.value_max_octets):
        raise ValueError("TV framing mismatch")
    if d.boundary == lib.NAS_DELEGATION_BOUNDARY_TV_NIBBLE:
        if (a.category, a.iei_width_bits, a.value_bits, a.value_min_octets, d.fixed_octets) == (1, 4, 4, 1, 0):
            return 4
    elif d.boundary == lib.NAS_DELEGATION_BOUNDARY_FIXED_OCTETS:
        if (a.category == 3 and a.iei_width_bits == 8 and not a.HasField("value_bits")
                and d.fixed_octets == a.value_min_octets > 0):
            return 8*d.fixed_octets
    raise ValueError("TV value width mismatch")


def shape_binding(files, lib):
    options = files['nas_rules.proto'].options
    if not options.HasExtension(lib.BOUNDARY):
        raise ValueError('missing shape table')
    table = options.Extensions[lib.BOUNDARY]
    rows = [(row.code, row.WhichOneof('length'), row.fixed or row.per_point)
            for row in table.rows if row.HasField('code')]
    expected = [(code, 'fixed', width) for code, width in SIZES.items()] + [(5, 'per_point', 6)]
    if (table.rule != SHAPE or table.source != 'TS 23.032 V19.0.0 7.3 table 2a'
            or (table.min_points, table.max_points) != (3, 15)
            or len(rows) != len(table.rows) or sorted(rows) != sorted(expected)):
        raise ValueError('invalid shape table')
    rule, = [r for r in options.Extensions[lib.MODULE].rules if r.id == table.rule]
    d = rule.delegated
    if (rule.readiness != lib.NAS_RULE_READINESS_DELEGATED or not d.boundary_known
            or d.boundary != lib.NAS_DELEGATION_BOUNDARY_SHAPE_TABLE
            or not d.value_domain_delegated or d.fixed_octets or d.variant_octets
            or d.specification != '3GPP TS 23.032 V19.0.0'):
        raise ValueError('invalid shape binding')
    return table


def graph(x, rules, refs):
    kinds = {'condition': 1, 'element_layout': 2, 'layout': 2, 'value_layout': 2,
             'placement': 3, 'length_width': 4, 'count': 6, 'length_derivation': 7,
             'consistency': 8, 'delegation': 9}
    for key, value in x.ListFields():
        for item in value if key.is_repeated else [value]:
            if key.message_type:
                graph(item, rules, refs)
            elif key.name.endswith('_rule_id') or key.name == 'rule_ids':
                assert item in rules, (key.full_name, item)
                if key.name != 'rule_ids':
                    want = 5 if x.DESCRIPTOR.name == 'NasAlternateIei' else kinds[key.name[:-8]]
                    assert rules[item].kind == want, (key.name, item, rules[item].kind)
                refs[item] += 1


def verify(src, dst, old, new, trace):
    index = bindings(dst, new.MODULE)
    ies = types(dst, new.IE)
    roots = types(dst, new.MESSAGE)
    rules = dst['nas_rules.proto'].options.Extensions[new.MODULE].rules
    assert len(rules) == 833
    profile_delta.verify(src['nas_rules.proto'].options.Extensions[old.nas_file].rules, rules, new)
    registry = {r.id: r for r in rules}
    assert len(registry) == 833 and '' not in registry
    assert {r.id for r in rules if r.readiness == 4} == {
        'R-NON-3GPP-DELAY-BUDGET-ENTRY-LAYOUT', 'R-DELEGATED-UNKNOWN-PACKET-FILTER-COMPONENT'}
    assert sum(r.readiness == 5 and r.kind == 1 for r in rules) == 258
    check_prefixes(dst, new)
    table = shape_binding(dst, new)
    for b in range(256):
        expected = (6*(b % 16) if 0x53 <= b <= 0x5f else SIZES.get(b//16))
        assert shape_length(table, b) == expected
    refs = Counter()
    for r in rules:
        graph(r, registry, refs)
    counts, metrics, edges, conflicts = Counter(), {}, {}, []
    tags, roles = Counter(), Counter()
    valid_targets = set()
    for name, f in src.items():
        g = dst[name]
        assert f.package == g.package and f.enum_type == g.enum_type
        mod = g.options.Extensions[new.MODULE]
        assert mod.schema_version == '2.4.0' and mod.specification == '3GPP TS 24.501 V19.6.2'
        for m, n in zip(f.message_type, g.message_type, strict=True):
            owner = '.'+f.package+'.'+m.name
            edges[owner] = set()
            before = dp.DescriptorProto.FromString(m.SerializeToString())
            after = dp.DescriptorProto.FromString(n.SerializeToString())
            for source, target in list(NAMES.items())[1:]:
                e, h = getattr(old, source), getattr(new, target)
                assert m.options.HasExtension(e) == n.options.HasExtension(h)
                if not m.options.HasExtension(e):
                    continue
                y = n.options.Extensions[h]
                graph(y, registry, refs)
                z = type(m.options.Extensions[e]).FromString(y.SerializeToString())
                if target in ('IE', 'MESSAGE'):
                    z.specification = mod.specification
                if target == 'IE' and m.name == "TimeDuration":
                    assert (z.value_min_octets, z.value_max_octets) == (3, 3)
                    for bound in LIMIT:
                        z.ClearField(bound)
                if target == 'IE' and m.name in TYPE_CHANGES:
                    member, original, corrected = TYPE_CHANGES[m.name]
                    assert getattr(z, member) == corrected
                    setattr(z, member, original)
                if target == 'IE' and not z.repetition:
                    z.repetition = 1
                if target == 'MESSAGE':
                    q = m.options.Extensions[e]
                    z.schema_version = mod.schema_version
                    for k in ('mandatory_header_presence_policy', 'field_number_policy'):
                        setattr(z, k, getattr(q, k))
                    z.mandatory_ie_count = sum(d.options.HasExtension(new.M) for d in n.field)
                    z.optional_ie_count = sum(d.options.HasExtension(new.O)
                                              and not d.options.Extensions[new.O].decoder_only for d in n.field)
                assert z == m.options.Extensions[e], (owner, target, z)
                before.options.ClearExtension(e)
                after.options.ClearExtension(h)
            metrics[m.name] = [0, 0]
            for (d, pos), (dd, j) in zip(slots(before), slots(after), strict=True):
                assert j == pos
                key = '.'.join((f.package, m.name, d.name))
                valid_targets.add(key)
                a = d.options.Extensions[old.nas]
                x = expand(dd.options, j, ies.get(dd.type_name), new, old, trace[key], key, index)
                restored = type(x).FromString(x.SerializeToString())
                provenance = trace[key].get("prefix_source")
                if provenance:
                    site = m.name+"."+d.name
                    assert provenance["conflict"] == PREFIX_SITES[site][1]
                    assert x.value_max_octets == 256**x.length_indicator-1
                    restored.value_max_octets = provenance["value_max_octets"]
                    if site in AA_SITES:
                        assert x.value_min_octets == 1
                        restored.value_min_octets = provenance["value_min_octets"]
                if "figure_source" in trace[key]:
                    assert m.name+"."+d.name == CKD and x.value_min_octets == 30
                    restored.value_min_octets = trace[key]["figure_source"]["value_min_octets"]
                if "owner_source" in trace[key]:
                    assert key == "ca.protocol.nas.v1.RegistrationAccept.unavailability_configuration"
                    assert x.value_max_octets == 7
                    restored.value_max_octets = trace[key]["owner_source"]["value_max_octets"]
                if key == "ca.protocol.nas.v1.Type6IeContainerEntry.extended_ladn_information":
                    assert (x.value_min_octets, x.value_max_octets) == (12, 1784)
                    for attr in LIMIT:
                        restored.ClearField(attr)
                if key == "ca.protocol.nas.v1.IpHeaderCompressionConfiguration.additional_context_parameters_container":
                    assert (x.value_min_octets, x.value_max_octets) == (1,251)
                    for attr in LIMIT:
                        restored.ClearField(attr)
                if key == "ca.protocol.nas.v1.PduSessionIdentity2.pdu_session_identity_2_value":
                    assert (x.value_min, x.value_max) == (0, 15) and x.bit_width == 8
                    restored.ClearField("value_min")
                    restored.ClearField("value_max")
                assert a == restored, (key, a, restored)
                graph(x, registry, refs)
                if dd.type == dd.TYPE_MESSAGE:
                    edges[owner].add(dd.type_name)
                rows = dd.options.Extensions[new.SEND]
                metrics[m.name][1] += sum(len(row.ListFields()) for row in rows)
                dd.options.ClearExtension(new.SEND)
                ext, short = next(((k,v) for k,v in dd.options.ListFields() if k.is_extension), (None, new.Component()))
                assert short.utf8 == (d.type == d.TYPE_STRING)
                assert not short.HasField('utf8') or short.utf8
                tags[ext.name if ext else 'bare'] += 1
                if owner in roots:
                    assert short.HasField('format') or short.decoder_only
                else:
                    assert not short.HasField('format')
                if short.wire_role in (new.EPD, new.MESSAGE_CODE, new.PLAIN):
                    roles[short.wire_role] += 1
                    assert owner in roots and dd.type == dd.TYPE_ENUM and not dd.proto3_optional
                    assert roots[owner].HasField('message_type_code') or short.wire_role == new.EPD
                if owner in roots:
                    counts['rows'] += bool(x.format)
                    counts['uses'] += x.wire_role in (3, 4) and d.type_name in ies
                    if x.length_indicator and x.value_max_octets >= 1 << (8*x.length_indicator):
                        conflicts.append(key)
                metrics[m.name][0] += sum(k.name not in DOC for k, _ in a.ListFields())
                metrics[m.name][1] += len(short.ListFields()) + bool(a.presence)
                d.options.ClearExtension(old.nas)
                if ext:
                    dd.options.ClearExtension(ext)
                if not dd.HasField("options"):
                    d.ClearField("options")
            assert before == after, m.name
    assert roles == {new.EPD:58, new.MESSAGE_CODE:57, new.PLAIN:37}
    assert index.keys() <= valid_targets
    reached, todo = set(), list(roots)
    while todo:
        m = todo.pop()
        if m not in reached:
            reached.add(m)
            todo.extend(edges[m])
    assert not conflicts
    assert {k.removeprefix("ca.protocol.nas.v1.") for k,v in trace.items()
            if "prefix_source" in v} == PREFIX_SITES.keys()
    print("Prefix capacities: 4 pinned overflows, 4 source IDs retained, 0 generated overflows")
    assert len(ies.keys() - reached) <= 26
    print('IE definitions outside root graph:', len(ies.keys() - reached))
    assert (len(roots), len(ies), counts['rows'], counts['uses'], sum(tags.values())) == (58,177,669,427,1930)
    assert (len(reached), len(edges), len(refs), len(index)) == (435,461,833,489)
    print('Reachable types:', len(reached), 'of', len(edges), 'isolated:', len(set(edges)-reached))
    print('Rules:', len(registry), 'references:', sum(refs.values()), 'unique targets:', len(refs))
    print('Field extensions:', tags, 'rows/uses:', counts, 'prefix conflicts:', conflicts)
    print('Field facts:', list(map(sum, zip(*metrics.values()))),
          {k:metrics[k] for k in ['AuthenticationRequest','RegistrationRequest','FiveGsMobileIdentity','NasKeySetIdentifier']})
    return metrics, sorted(set(edges)-reached)


def main(out):
    if not __debug__:
        raise RuntimeError('run without -O')
    snapshot = b''.join(f.relative_to(BASE).as_posix().encode()+b'\0'+
                        f.read_bytes().replace(b'\r\n', b'\n')+b'\0' for f in sorted(BASE.rglob('*.proto')))
    assert sha256(snapshot).hexdigest() == '68c763db074b57060224bdaebacf8c63036fba5aaba5089da415dab928c4774d'
    out.mkdir(parents=True, exist_ok=False)
    pkg = out/'src'
    enum = re.search(r'enum NasIeFormat \{[^}]+\}', (BASE/LIB).read_text(encoding='utf8'))[0]
    write(pkg/'nas_format.proto', 'syntax = "proto3";\npackage nascodec.v1;\n'+enum+'\n')
    write(pkg/'nas_rc1.proto', library())
    write(pkg/'core/options.proto', CORE.read_text(encoding='utf8'))
    base = compile_set([BASE/'schema', BASE], [str(LIB.as_posix()), *[f.name for f in FILES]], out, 'original')
    old = import_module('nascodec.v1.nas_options_pb2')
    src = read(base)
    compile_set([pkg], ['nas_rc1.proto'], out, 'bootstrap')
    new = import_module('nas_rc1_pb2')
    ies = {k:type(v).FromString(v.SerializeToString()) for k,v in types(src, old.nas_ie).items()}
    for owner, (member, before, after) in TYPE_CHANGES.items():
        ie = ies[".ca.protocol.nas.v1."+owner]
        assert getattr(ie, member) == before
        setattr(ie, member, after)
    trace = {}
    for p in FILES:
        write(pkg/p.name, compact(src[p.name], p, old, new, ies, trace, bindings(src, old.nas_file)))
    write(out/'sources.json', json.dumps(trace, indent=2, ensure_ascii=False)+'\n')
    for f in src.values():
        for m in f.message_type:
            if m.options.HasExtension(old.nas_message):
                write(pkg/'entry'/(m.name+'.proto'), 'syntax = "proto3";\npackage '+f.package+';\n'
                      'import "core/options.proto";\nimport public "nas_5gmm.proto";\n'
                      'import public "nas_5gsm.proto";\nimport public "nas_rules.proto";\n'
                      'option (codec.PROFILE) = {VERSION:"RC1" ROOT:".'+f.package+'.'+m.name+'" RESTRICTED:true};\n')
    names = sorted(p.relative_to(pkg).as_posix() for p in pkg.rglob('*.proto'))
    target = compile_set([pkg], names, out, 'python')
    dst = read(target)
    metrics, isolated = verify(src, dst, old, new, trace)
    before = {r.id:r for r in src["nas_rules.proto"].options.Extensions[old.nas_file].rules}
    after = {r.id:r for r in dst["nas_rules.proto"].options.Extensions[new.MODULE].rules}
    refs = [(m.name+"."+f.name, value.delegation_rule_id)
            for file in dst.values() for m in file.message_type for f in m.field
            for name in PRESENCE if f.options.HasExtension(getattr(new, name))
            if (value := f.options.Extensions[getattr(new, name)]).delegation_rule_id]
    ledger = profile_delta.editions.inventory(before, after, refs)
    write(out/'delegates.json', json.dumps(ledger, indent=2, sort_keys=True)+'\n')
    write(out/'library-only.json', json.dumps(isolated, indent=2)+'\n')
    write(out/'metrics.json', json.dumps(metrics, indent=2)+'\n')
    print('Compiled', len(names), 'files', sha256(target.read_bytes()).hexdigest())


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('output', type=Path)
    main(parser.parse_args().output.resolve())
