# Pinned Protocol Schema Examples

These are repository-local snapshots of protocol Schema inputs. They are not floating submodules or references to another repository's branch.

## NAS

- Source: `odango-chan/ca-schemas`
- Exact source commit: `73b5a7cba27c92217933cec87d414cf408812888`
- Source directory: `packages/ca/protocol/nas/v1`
- Custom options: `contracts/nascodec/v1/nas_options.proto` from the same commit
- Schema version: `2.4.0`
- Protocol baseline: 3GPP TS 24.501 V19.6.2
- Registry generation: v8
- Included files: complete 5GMM/5GSM messages, common types, IE structures, and embedded rule registry.

## NEWNAS

- Source: `odango-chan/ca-schemas`
- Exact source commit: `b29c833f08218cb7d8f8616739a103a0f014f582`
- Source directory: `packages/ca/protocol/nas/v1`
- Custom options, shared 5GMM types, and shared rule registry are copied from the same commit.
- Schema version: `2.2.0`
- Protocol baseline: NewNAS 6G UL/DL Cooperation Protocol v0.5
- Registry generation: v6, 496 rules in the shared registry, including eight NewNAS-specific rules. This is not NAS Registry v8.
- Included files: `nas_newnas.proto`, its exact common-type dependency, the matching custom options, and the complete v6 rule registry.

## Isolation

NAS and NEWNAS are separate snapshots. Do not mix their `nas_options.proto`, common definitions, or rule registries. Their package names overlap, so compile each example with its own include roots and never compile both in one descriptor invocation.

## Refresh policy

1. Never refresh from a branch name or current default branch.
2. Any refresh must pin a new source commit and update this file in the same change.
3. Record old/new file hashes, schema version, registry generation, and compatibility impact.
4. Do not change copied protocol semantics to accommodate a Codec implementation.
5. These examples establish source availability and provenance. They do not establish complete runtime support or Codec correctness.
6. The upstream rights/licensing status recorded by the source project remains subject to its own review. Vendoring these snapshots does not grant additional rights or change that status; preserve the original notices and resolve rights before external redistribution.

## Include roots

- NAS: `examples/NAS` and `examples/NAS/schema`
- NEWNAS: `examples/NEWNAS` and `examples/NEWNAS/schema`

Both import the options contract at `nascodec/v1/nas_options.proto`.
