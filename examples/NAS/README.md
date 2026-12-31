# NAS · one entry per message

Choose one of the [58 entry files](entry/). For [Authentication Request](entry/AuthenticationRequest.proto), follow [the 5GMM message](nas_5gmm.proto), [IE definitions](nas_5gmm_ies.proto), [NAS options](nas_rc1.proto) and [rules](nas_rules.proto). See also [5GSM](nas_5gsm.proto). The direction and message type select a profile. A combined descriptor inventory has multiple roots.

From the repository root with the [pinned tools](../../experiments/poc/nas-rc1/requirements.txt) installed, run the command below. Keep the resulting descriptor outside version control.

```sh
python -m grpc_tools.protoc -Iexamples/NAS --include_imports --descriptor_set_out=AuthenticationRequest.pb entry/AuthenticationRequest.proto
```

[Scope and source revision](../README.md) · [Reviewed mappings and exclusions](../../docs/engineering/profiles/nas/nas-schema-mapping.md#phase3-exit) · [Original v8 test input](../../tests/fixtures/upstream/NAS/README.md)
