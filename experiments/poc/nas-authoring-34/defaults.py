"""Counterfactuals in fresh in-memory pools only. No edits to the source files."""
from collections import Counter
from pathlib import Path
import sys
from google.protobuf import descriptor_pool, message_factory
from google.protobuf.descriptor_pb2 import FileDescriptorSet, FeatureSet

root = Path(sys.argv[1])
original = (root/'gen/all.pb').read_bytes()
domain = 'ca.protocol.nas.v1.'
sample = domain + 'RegistrationRequest'
spare = 'spare_half_octet'


def test(mode):
    pool = descriptor_pool.DescriptorPool()
    inputs = FileDescriptorSet.FromString(original).file
    counts = Counter()
    for fd in inputs:
        if fd.name in ('nas_5gmm.proto', 'nas_5gsm.proto'):
            for m in fd.message_type:
                for f in m.field:
                    if f.type == f.TYPE_MESSAGE or f.label == f.LABEL_REPEATED or f.HasField('oneof_index'):
                        continue
                    implicit = f.options.features.field_presence == FeatureSet.IMPLICIT
                    counts[fd.name, implicit] += 1
                    if mode == 'file':
                        if implicit:
                            f.options.features.ClearField('field_presence')
                        else:
                            f.options.features.field_presence = FeatureSet.EXPLICIT
                    if mode == 'drop' and m.name == 'RegistrationRequest' and f.name == spare:
                        f.options.features.ClearField('field_presence')
            if mode == 'file':
                fd.options.features.field_presence = FeatureSet.IMPLICIT
        pool.AddSerializedFile(fd.SerializeToString())
    cls = message_factory.GetMessageClass(pool.FindMessageTypeByName(sample))
    obj = cls()
    setattr(obj, spare, 0)
    print('zero', mode, obj.DESCRIPTOR.fields_by_name[spare].has_presence,
          obj.SerializeToString().hex() or 'empty', flush=True)
    assert obj.SerializeToString() == (bytes.fromhex('1800') if mode == 'drop' else b'')
    if mode == 'drop':
        assert obj.HasField(spare)
    else:
        assert not obj.DESCRIPTOR.fields_by_name[spare].has_presence
    print('ordinary scalar overrides', counts)
    return {m.name+'.'+f.name: pool.FindMessageTypeByName(domain+m.name).fields_by_name[f.name].has_presence
            for fd in inputs if fd.package + "." == domain and fd.name.startswith(('nas_5g','nas_common'))
            for m in fd.message_type for f in m.field}


ref = test('current')
assert len(ref) == 1930
drop = test('drop')
assert [k for k in ref if ref[k] != drop[k]] == ['RegistrationRequest.spare_half_octet']
assert ref == test('file')
print('file defaults with explicit exceptions: no presence delta')
