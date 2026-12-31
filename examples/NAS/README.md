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

A singular field normally has explicit presence. Test it before reading its value. In RegistrationRequest, field 13 can be absent or a present empty child. The O option still describes the optional NAS TV occurrence. M and C keep their original obligations. A bare repeated field cannot express an absent list separately from an empty one.

The candidate makes 638 previously implicit business scalars explicit. It leaves 296 header and derivation slots, 7 receive-only scalars, [53 additional business slots](../../experiments/poc/editions-53/exceptions.csv) and 103 helper scalars implicit. The 53 are held at their old API behavior pending review. They are not authorized for deletion. The [rebuild](../../experiments/poc/editions-53/nas.py) emits the full changed-key list. Old classes cannot reconstruct an explicit zero once it has been discarded.

Use the [carrier workflow](../../.github/workflows/editions-53.yml) for all 69 module and stub pairs. Compile every source in the include root for Python. Use a single entry descriptor for each profile. The generated inventory alone has multiple roots. These checks cover the PB carrier only. The isolated Rust reader is a test probe.

[Scope and source revision](../README.md) · [Reviewed mappings and exclusions](../../docs/engineering/profiles/nas/nas-schema-mapping.md#phase3-exit) · [Original v8 test input](../../tests/fixtures/upstream/NAS/README.md)
