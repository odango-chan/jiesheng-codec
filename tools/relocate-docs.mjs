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

function move(path) {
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
    s = s.replace(/├── docs\/\n[^]*?\n├── experiments\//, [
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
  if (!historical)
    s = s.replaceAll('the pinned local NAS and NEWNAS Schema snapshots under `examples/`', 'the Jiesheng sources under `examples/` and the pinned inputs under `tests/fixtures/upstream/`')
         .replaceAll('../generic-codec/semantic-contracts.md', '../language/semantic-contracts.md')
         .replaceAll('[examples/]', '[upstream fixtures]').replaceAll('[examples/README.md]', '[upstream register]');
  const restore = str => str.replace(/\x01(\d+)\x02/g, (_, i) => tokens[i]);
  return restore(restore(s));
}

import { readFileSync } from "node:fs";
const input = JSON.parse(readFileSync(0, "utf8"));
for (const [p, body] of Object.entries(input)) {
  input[p] = [move(p), body === null ? null : render(p, body)];
}
process.stdout.write(JSON.stringify(input));
