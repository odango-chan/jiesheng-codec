// Mapping at 9db1eaff. Also used to replay each paused review on its own.
const routes = [
  ['docs/design/generic-codec/fixtures', 'tests/fixtures/language'],
  ['docs/design/generic-codec/reviews', 'docs/archive/design-reviews'],
  ['docs/design/generic-codec/rust-runtime', 'docs/engineering/runtime/rust-runtime'],
  ['docs/design/generic-codec/semantic-contracts', 'docs/archive/redirects/semantic-contracts'],
  ['docs/design/generic-codec', 'docs/engineering/architecture'],
  ['docs/design/schema', 'docs/engineering/language'],
  ['docs/design/repository', 'docs/engineering/repository'],
  ['docs/validation', 'docs/engineering/profiles'],
  ['docs/protocol-roadmap', 'docs/engineering/profiles/roadmap'],
  ['docs/verification/formal/report', 'docs/verification/formal/report'],
  ['docs/verification/formal/history', 'docs/archive/proof-history'],
  ['docs/verification/formal', 'docs/engineering/verification'],
  ['docs/verification/README', 'docs/engineering/verification/scope'],
  ['docs/verification', 'docs/engineering/verification'],
  ['docs/engineering/validation/runtime', 'docs/engineering/runtime'],
  ['docs/engineering/validation/poc', 'docs/archive/poc'],
  ['docs/experiments/poc', 'docs/archive/poc'],
  ['docs/engineering/archive', 'docs/archive'],
  ['examples', 'tests/fixtures/upstream']
];

// Keep later draft translations separate from the 9db1eaff manuscripts.
const draftCopies = new Map();

function move(path) {
  if (draftCopies.has(path)) return draftCopies.get(path);
  if (path.startsWith('docs/templates/')) return path;
  if (/^docs\/(?!engineering\/archive\/|assets\/).*\.zh-CN\.md$/.test(path)
      && !path.startsWith('docs/verification/formal/report/'))
    return 'docs/archive/zh-CN/' + path.slice(5);
  const route = routes.find(([prefix]) => path.startsWith(prefix));
  return route ? route[1] + path.slice(route[0].length) : path;
}

function link(source, target) {
  if (/^(?:[a-z]+:|\/|#)/i.test(target)) return target;
  const [path, suffix] = target.split(/(?=[#?])/, 2);
  const pieces = source.split('/').slice(0, -1);
  for (const part of path.split('/')) {
    if (part === '..') pieces.pop();
    else if (part && part !== '.') pieces.push(part);
  }
  const original = pieces.join('/');
  // Both language editions cite the same #33 sources. A live English
  // contract and an archived Chinese translation are different revisions.
  if (/^docs\/verification\/formal\/report\/README(?:\.zh-CN)?\.md$/.test(source)
      && /^(docs\/design\/schema\/semantic-contracts|docs\/verification\/formal\/(formal-verification|reviews\/PROOF-OUTLINE-2026-12-30|traceability\/TRACEABILITY))(\.zh-CN)?\.md$/.test(original))
    return 'https://github.com/odango-chan/jiesheng-codec/blob/9b60882eb8e0475085da7514f666e724c1bd5b1a/' + original + (suffix || '');
  const to = move(original.replace(/^docs\/design\/generic-codec\/semantic-contracts\.md$/,
                                   'docs/design/schema/semantic-contracts.md')).split('/');
  const from = move(source).split('/').slice(0, -1);
  while (from.length && from[0] === to[0]) {
    from.shift();
    to.shift();
  }
  const route = '../'.repeat(from.length) + to.join('/');
  return (route || '.') + (path.endsWith('/') && !route.endsWith('/') ? '/' : '') + (suffix || '');
}

function literals(s) {
  for (const [old, dest] of routes.slice(0,-1)) {
    if (old === 'docs/verification') continue;
    s = s.replaceAll(old, dest);
  }
  return s;
}

function render(p, s) {
  if (p.startsWith('docs/templates/')) return s;
  const historical = move(p).startsWith('docs/archive/') && !p.endsWith('/archive/README.md');
  const tokens = [];
  const mask = str => '\x01' + (tokens.push(str)-1) + '\x02';
  s = s.replace(/(\]\(|^\[[^\]\n]+\]:\s+)([^\s)]+)/gm, (_, a, t) => a + mask(link(p,t)))
       .replace(/https?:\/\/[^\s)]+/g, mask);
  // Dated ledger entries use the names that existed at the time.
  if (p.endsWith('/traceability/TRACEABILITY.md'))
    s = s.replace(/^## Archive at 8cccdf15[^]*/m, mask);
  if (!historical && !p.startsWith('docs/verification/formal/report/')) {
    s = literals(s).replace(/(?<![\w/])examples\/(NAS|NEWNAS|README\.md)/g, 'tests/fixtures/upstream/$1');
  }
  if (p === 'docs/design/generic-codec/README.md')
    s = s.replace('IN PROGRESS · NOT ACCEPTED · NOT FROZEN.', 'Overall design in progress. Language V1 is frozen within #10 A. See the [scope register](../README.md#status).')
         .replace('This directory owns', 'This register identifies the owners of');
  if (p === 'docs/design/generic-codec/architecture.md')
    s = s.replace('bilingual documents,', 'reviewed English engineering records and bilingual LaTeX sources for accepted editions,');
  if (p === 'docs/design/repository/repository-architecture.md')
    s = s.replace('bilingual document parity', 'engineering source integrity and bilingual parity for publication editions');
  if (p === 'docs/design/repository/repository-architecture.md')
  {
    const prior = [
      '├── docs/',
      '│   ├── design/',
      '│   │   ├── generic-codec/          # Normative generic Codec engineering design',
      '│   │   └── repository/             # This repository/package/tooling design',
      '│   ├── experiments/poc/            # POC reports and benchmark records',
      '│   ├── validation/                 # NAS, NEWNAS, PFCP and runtime validation',
      '│   └── verification/formal/        # Formal proof plan and proof instructions',
      '├── examples/',
      '│   ├── NAS/                        # Pinned NAS Schema snapshot',
      '│   └── NEWNAS/                     # Pinned NEWNAS Schema snapshot',
      '├── experiments/'].join('\n');
    if (!s.includes(prior)) throw new Error('Review the changed repository plan before relocation');
    s = s.replace('changes to `examples/**`, generator', 'changes to `examples/**`, `tests/fixtures/upstream/**`, `tests/fixtures/language/**`, generator')
         .replace(prior, [
      '├── docs/',
      '│   ├── engineering/                # Contracts, decisions, profiles and assurance',
      '│   ├── publications/               # Bilingual LaTeX editions',
      '│   ├── assets/                     # Shared figures',
      '│   └── archive/                    # Research and historical sources',
      '├── examples/',
      '│   ├── NAS/                        # Reviewed Jiesheng source',
      '│   └── NEWNAS/                     # Separate import root',
      '├── experiments/'].join('\n'))
      .replace('├── tests/\n', '├── tests/\n│   ├── fixtures/                   # Upstream snapshots and language witnesses\n');
  }
  if (!historical)
    s = s.replaceAll('the pinned local NAS and NEWNAS Schema snapshots under `examples/`', 'the Jiesheng sources under `examples/` and the pinned inputs under `tests/fixtures/upstream/`')
         .replaceAll('../generic-codec/semantic-contracts.md', '../language/semantic-contracts.md')
         .replaceAll('[examples/]', '[upstream fixtures]').replaceAll('[examples/README.md]', '[upstream register]');
  const restore = str => str.replace(/\x01(\d+)\x02/g, (_, i) => tokens[i]);
  return restore(restore(s));
}

import { readFileSync } from "node:fs";
const input = JSON.parse(readFileSync(0, "utf8"));
const edition = process.argv[2];
if (edition) {
  if (!/^(38|44)-[a-f0-9]{40}$/.test(edition)) throw new Error('Invalid review revision');
  for (const p of Object.keys(input)) {
    if (move(p).startsWith('docs/archive/zh-CN/') && p.endsWith('.zh-CN.md'))
      draftCopies.set(p, 'docs/archive/zh-CN/reviews/' + edition + '/' + p.slice(5));
  }
}
for (const [p, body] of Object.entries(input)) {
  input[p] = [move(p), body === null ? null : render(p, body)];
}
process.stdout.write(JSON.stringify(input));
