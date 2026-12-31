# Jiesheng Schema examples

Start with a profile, then follow its imports. Each folder is its own include root. Use one descriptor pool per profile family. Do not compile NAS and NEWNAS together.

| Example | Entry | Accepted scope |
|---|---|---|
| [NAS](NAS/README.md) | [Authentication Request](NAS/entry/AuthenticationRequest.proto) or one of 57 other message roots | Restricted structural mapping and delegated boundaries |
| [NEWNAS](NEWNAS/README.md) | [UL and DL dispatch](NEWNAS/nas_newnas.proto) | Single-message structure and bounded AP entries only |

These sources reproduce the [dev build at 9db1eaff](https://github.com/odango-chan/jiesheng-codec/actions/runs/52931762160). The Language V1 [freeze](https://github.com/odango-chan/jiesheng-codec/issues/10) retains the RC1 identifier. The [instance review](https://github.com/odango-chan/jiesheng-codec/issues/7) covers the stated subset. Neither establishes production runtime correctness, interoperability or publication rights.

## Source and reproduction

| Artifact | Files selected | ZIP SHA-256 |
|---|---|---|
| nas-rc1 · 18316201084 | All 69 proto files below src/ | 910a9840bdf8a2957fc29671f3a62ef7019317bb3b18af980ad37538755c1a2b |
| newnas-rc1 · 18316176681 | All 6 proto files at their import paths | cb6c45b27051c178cb1a74fb19ccdd556389e38115303850c645394bdac6c1d3 |

The [input register](../tests/fixtures/upstream/README.md) preserves source identity, notices, the NEWNAS import repair and the refresh policy. Keep the upstream files and [pins](../experiments/poc/phase3/pins.json) separate from the author examples. Retain licenses and notices. External redistribution remains subject to rights review.

The [layered workflow](../.github/workflows/layered-schema-fixture.yml) regenerates both source trees in temporary directories from those inputs. [Check the examples](../tools/check_examples.py) against each rebuild, including the complete import list, descriptors and generated Python. Keep binaries and generated bindings out of Git. A refresh needs the source revision, regeneration decision, changed domains, negative cases and comparison results. Never copy a newer upstream tree over these examples.
