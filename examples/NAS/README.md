# NAS · Edition 2023 candidate

[Study #53](https://github.com/odango-chan/jiesheng-codec/issues/53) evaluates a new Protobuf carrier for RC1. Language V1 remains frozen. Keep each generation in its own process. A Python descriptor pool may already contain incompatible definitions under the same file and symbol names.

Choose one of the [58 entry files](entry/). For [Authentication Request](entry/AuthenticationRequest.proto), follow [the 5GMM message](nas_5gmm.proto), [IE definitions](nas_5gmm_ies.proto), [NAS options](nas_rc1.proto) and [rules](nas_rules.proto). See also [5GSM](nas_5gsm.proto). The direction and message type select a profile. A combined descriptor inventory has multiple roots.

## Build one entry

Use [protoc 37.1](https://github.com/protocolbuffers/protobuf/releases/tag/v37.1) with its matching include tree and Python protobuf 7.37.1. Run from the repository root. Keep descriptors, generated modules and stubs outside version control.

```sh
protoc -Iexamples/NAS --include_imports --descriptor_set_out=AuthenticationRequest.pb entry/AuthenticationRequest.proto
```

The [compatibility job](../../.github/workflows/layered-schema-fixture.yml) independently checks this command with [grpcio-tools 1.86.1](../../experiments/poc/nas-rc1/requirements.txt) and its embedded protoc 35.1.

```sh
python -m grpc_tools.protoc -Iexamples/NAS --include_imports --descriptor_set_out=AuthenticationRequest.pb entry/AuthenticationRequest.proto
```

## Presence and wire roles

Keep three questions separate. Does the protocol require the field on this branch? Can a caller omit a value? Can the generated class tell that the caller assigned zero? The NAS M/C/O option answers the first question. The input contract answers the second. The effective Protobuf presence setting answers the third.

| Shape | What to write | What to observe |
|---|---|---|
| Singular editable scalar in these Edition 2023 files | Use a bare declaration such as `bool pcp_present = 1;` with its existing NAS options. | The inherited default is explicit. Check `HasField` before reading a default. |
| Same scalar in a file inheriting IMPLICIT | Add `[features.field_presence = EXPLICIT]` if omission matters. In proto3 use `optional` for that scalar. | Otherwise assignment of false collapses into omission. An implicit scalar has no usable `HasField` test. |
| Singular message | Keep `(O)` on RegistrationRequest tag 13. The message itself carries presence. | Distinguish a present empty child from absence. NAS content validation is separate. |
| Real oneof or repeated list | Select a real arm directly. Use a wrapper or independent flag for a list if active-empty matters. | Check `WhichOneof` even for a selected zero. Bare repeated lists have no container presence. |

With the candidate's generated modules on the Python path, observe a supplied false and an omitted flag. Both getters return false. These are PB observations only.

```python
from nas_5gsm_ies_pb2 import ExtendedVlanPcpDeiComponent

v = ExtendedVlanPcpDeiComponent(pcp=0)
assert v.HasField("pcp") and not v.HasField("pcp_present")
assert v.pcp_present is False
v.pcp_present = False
copy = type(v).FromString(v.SerializeToString())
assert copy.HasField("pcp_present") and copy.pcp_present is False
copy.ClearField("pcp_present")
assert not copy.HasField("pcp_present") and copy.HasField("pcp")
```

The original 638 and [53 previously held scalars](../../experiments/poc/editions-53/exceptions.csv) now all carry explicit presence, giving 691 changes from proto3. The CSV keeps the historical reasons for review. The [rebuild](../../experiments/poc/editions-53/nas.py) emits all changed keys. The remaining 406 implicit overrides comprise 198 header or spare slots, 98 derived values, 7 receive-only scalars and 103 support fields. Use an implicit override only with a contract permitting the same observations and errors for omission and the default. An old object cannot recover a discarded assignment.

Use the [carrier workflow](../../.github/workflows/editions-53.yml) for all 69 module and stub pairs. Compile every source in the include root for Python. Use a single entry descriptor for each profile. The generated inventory alone has multiple roots. These checks cover the PB carrier only. The isolated Rust reader is a test probe.

[Scope and source revision](../README.md) · [Reviewed mappings and exclusions](../../docs/engineering/profiles/nas/nas-schema-mapping.md#phase3-exit) · [Original v8 test input](../../tests/fixtures/upstream/NAS/README.md)
