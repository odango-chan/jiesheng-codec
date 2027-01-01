"""Probe one generated pool per process. Check presence through actual PB bytes."""
from collections import Counter
from importlib import import_module
import json
from pathlib import Path
import sys

root = Path(sys.argv[1]).resolve()
sys.path[:0] = [str(root/'gen'), str(Path(__file__).resolve().parents[1]/'nas-rc1')]
import nas_rc1_pb2 as lib
from core import options_pb2 as core
from google.protobuf.descriptor_pb2 import FileDescriptorSet
import check


def catalog(path):
    return {f.name: f for f in FileDescriptorSet.FromString(path.read_bytes()).file}


files = catalog(root/'gen/all.pb')
candidate = root.name == 'candidate'
native = root.name in ('native', 'candidate')
if native:
    assert 'nas_rules.proto' not in files
    assert len(list((root/'src').rglob('*.proto'))) == 69
    for fd in files.values():
        if fd.options.HasExtension(lib.MODULE):
            module = fd.options.Extensions[lib.MODULE]
            assert not module.rules and not module.rules_registry_version
            assert module.schema_version == '2.4.0-authoring.34-sequence'
else:
    rules = files['nas_rules.proto'].options.Extensions[lib.MODULE].rules
    assert len(rules) == 833
    check.closed(list(files.values()), lib, rules)
entries = sorted((root/'entries').glob('*.pb'))
assert len(entries) == 58
for path in entries:
    unit = catalog(path)
    profile, = [f.options.Extensions[core.PROFILE] for f in unit.values()
                if f.options.HasExtension(core.PROFILE)]
    assert profile.RESTRICTED and profile.VERSION == 'RC1'
    assert profile.ROOT == '.ca.protocol.nas.v1.' + path.stem
    assert all(f == files[k] for k, f in unit.items())
    if native:
        assert 'nas_rules.proto' not in unit
        assert {n for n in files if not n.startswith('entry/')} <= set(unit)
        assert sum(len(f.message_type) for f in unit.values() if f.options.HasExtension(lib.MODULE)) == (474 if candidate else 461)
    else:
        check.closed(list(unit.values()), lib, rules)
print(root.name, '58 entry closures;', 0 if native else len(rules), 'registry rows', flush=True)

stats = Counter()
result = {}
defaults = {}
for path, f in files.items():
    if path.startswith('google/'):
        continue
    mod = import_module(path[:-6].replace('/', '.') + '_pb2')
    if f.package != 'ca.protocol.nas.v1' or not f.options.HasExtension(lib.MODULE):
        continue
    counts = Counter()
    for m in f.message_type:
        cls = getattr(mod, m.name)
        stats['classes'] += 1
        for field in m.field:
            name = field.name
            key = m.name + '.' + name
            d = cls.DESCRIPTOR.fields_by_name[name]
            obj = cls()
            kind = 'repeated' if d.is_repeated else 'explicit' if d.has_presence else 'implicit'
            stats[kind] += 1
            result[key] = kind
            if d.has_presence:
                assert not obj.HasField(name)
            else:
                try:
                    obj.HasField(name)
                except ValueError:
                    pass
                else:
                    raise AssertionError(key)
            if d.containing_oneof:
                stats['arms'] += 1
            elif not d.message_type and not d.is_repeated:
                counts[kind] += 1
            if d.is_repeated:
                getattr(obj, name).add()
            elif d.message_type:
                child = getattr(obj, name)
                child.SetInParent()
                if d.message_type.file.name == 'common/types.proto':
                    stats[d.message_type.name] += 1
                    empty = obj.SerializeToString()
                    assert obj.HasField(name) and not child.HasField('value')
                    child.value = False if d.message_type.name == 'Boolean' else 0
                    assert child.HasField('value') and obj.SerializeToString() != empty
            else:
                setattr(obj, name, d.default_value)
            wire = obj.SerializeToString()
            other = cls.FromString(wire)
            assert other == obj and bool(wire) == (kind != 'implicit'), key
            assert bool(other.ListFields()) == bool(wire), key
            if d.has_presence:
                assert other.HasField(name)
            if d.containing_oneof:
                assert other.WhichOneof(d.containing_oneof.name) == name
            if name == 'spare_half_octet':
                stats['spare_half_octet'] += 1
                assert kind == 'implicit' and not wire
                setattr(obj, name, 1)
                assert getattr(cls.FromString(obj.SerializeToString()), name) == 1
            other.ClearField(name)
            assert not other.ListFields(), key
    if counts:
        defaults[path] = dict(counts)
print(root.name, stats, defaults, flush=True)
expected = (474, 1973, 309, 100) if candidate else (461, 1930, 303, 94)
assert (stats['classes'], len(result), stats['implicit'], stats['repeated']) == expected
if candidate:
    assert [stats[x] for x in ('Boolean', 'UInt3', 'UInt4', 'UInt8')] == [360, 7, 58, 38]
elif native:
    assert [stats[x] for x in ('Boolean', 'UInt3', 'UInt4', 'UInt8')] == [362, 7, 58, 37]
    assert json.loads((root.parent/'base/presence.json').read_text()) == result
(root/'presence.json').write_text(json.dumps(result, indent=2, sort_keys=True))
(root/'metrics.json').write_text(json.dumps(dict(stats=stats, ordinary_scalars=defaults), indent=2))
