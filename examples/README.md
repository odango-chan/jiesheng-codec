# Jiesheng Schema examples

Start with a profile, then follow its imports. Each folder is its own include root. Use one descriptor pool per profile family. Do not compile NAS and NEWNAS together.

| Example | Entry | Accepted scope |
|---|---|---|
| [NAS](NAS/README.md) | [Authentication Request](NAS/entry/AuthenticationRequest.proto) or one of 57 other message roots | Restricted structural mapping and delegated boundaries |
| [NEWNAS](NEWNAS/README.md) | [UL and DL dispatch](NEWNAS/nas_newnas.proto) | Single-message structure and bounded AP entries only |

The NAS example evaluates [Edition 2023](https://github.com/odango-chan/jiesheng-codec/issues/53). NEWNAS remains a separate proto3 control. Both derive from the [dev build at 9db1eaff](https://github.com/odango-chan/jiesheng-codec/actions/runs/52931762160). The Language V1 [freeze](https://github.com/odango-chan/jiesheng-codec/issues/10) retains the RC1 identifier. The [instance review](https://github.com/odango-chan/jiesheng-codec/issues/7) covers the stated subset. Neither establishes production runtime correctness, interoperability or publication rights.

## Original source artifacts and reproduction

| Artifact | Files selected | ZIP SHA-256 |
|---|---|---|
| nas-rc1 · 18316201084 | All 69 proto files below src/ | 910a9840bdf8a2957fc29671f3a62ef7019317bb3b18af980ad37538755c1a2b |
| newnas-rc1 · 18316176681 | All 6 proto files at their import paths | cb6c45b27051c178cb1a74fb19ccdd556389e38115303850c645394bdac6c1d3 |

The [input register](../tests/fixtures/upstream/README.md) preserves source identity, notices, the NEWNAS import repair and the refresh policy. Keep the upstream files and [pins](../experiments/poc/phase3/pins.json) separate from the author examples. Retain licenses and notices. External redistribution remains subject to rights review.

The [layered workflow](../.github/workflows/layered-schema-fixture.yml) regenerates both original trees from those inputs. For NAS it then [rebuilds the Edition 2023 candidate](../experiments/poc/editions-53/nas.py) from the proto3 control in a temporary directory. The ZIP hashes above identify the original inputs. The [carrier comparison](../.github/workflows/editions-53.yml) checks all 58 NAS roots and delivers separate generated outputs. [Check the examples](../tools/check_examples.py) against each rebuild, including the complete import list, descriptors and generated Python. Keep binaries and generated bindings out of Git. A refresh needs the source revision, regeneration decision, changed domains, negative cases and comparison results. Never copy a newer upstream tree over these examples.

### Which NAS fields need a presence annotation?

In these Edition 2023 files the default is explicit. Leave a singular editable scalar bare. A caller can then distinguish an unset field from a supplied zero. In a file inheriting implicit presence, override that field with `[features.field_presence = EXPLICIT]`. A singular message already has presence. Keep the NAS M/C/O annotation for its wire obligation. A bare repeated field cannot represent an absent list separately from an active empty list.

The [first comparison](https://github.com/odango-chan/jiesheng-codec/pull/54/commits/958c227508b334f03b7b58dea9462158871d76f1) promoted 638 scalars. The revised candidate preserves all 53 [previously held positions](../experiments/poc/editions-53/exceptions.csv) explicitly too. The file records review categories, independent of the conversion. This leaves 691 newly observable defaults and 406 retained implicit slots (198 headers or spares, 98 derived, 7 receive-only and 103 support fields). These counts describe this experiment. Resolve caller obligations separately. For example, a guarded constant of 30 can still receive an invalid zero.

Run the [carrier study](../.github/workflows/editions-53.yml) with its pinned tools. From the repository root run `python -B experiments/poc/nas-rc1/build.py /tmp/rc1` then `python -B experiments/poc/editions-53/nas.py /tmp/rc1 /tmp/nas` with fresh directories after building the probe. A key or role digest mismatch requires independent reconciliation against the field ledger and the previous candidate. A presence mismatch identifies a change in generated behavior. Neither test executes the NAS Codec.
