# NEWNAS · v0.5 restricted example

Start at [nas_newnas.proto](nas_newnas.proto). The profile dispatches UL and DL. It uses [core options](core/options.proto) and its own [v6 options](nascodec/v1/nas_options.proto). Keep its common types and [registry](nas_rules.proto) isolated from NAS. The checked candidate corrects capability lengths and AP selection relative to the v6 control.

From the repository root with the [pinned tools](../../experiments/poc/nas-rc1/requirements.txt) installed, run this command. Its output is a local build product. The message does not import the rule registry. Pass the registry explicitly to include the 496 v6 rules.

```sh
python -m grpc_tools.protoc -Iexamples/NEWNAS --include_imports --descriptor_set_out=NewNas.pb nas_newnas.proto core/options.proto nascodec/v1/nas_options.proto nas_5gmm_common.proto nas_5gsm_common.proto nas_rules.proto
```

[Scope and source revision](../README.md) · [Reviewed boundaries](../../docs/engineering/profiles/newnas/newnas-schema-mapping.md#phase3-exit) · [Original v6 test input](../../tests/fixtures/upstream/NEWNAS/README.md)

The seven draft issues remain open at the protocol level. Fragment reassembly and live end-to-end behavior are outside this example.
