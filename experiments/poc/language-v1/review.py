"""PROTOTYPE — NOT CONTRACT. Finite author review of the Language V1 proposal. Run from repository root."""
from collections import Counter
from itertools import product
from pathlib import Path
import re
import subprocess
import sys

BASE = '76a9f9b9bbd022b528088ba7f5369ac64c55f6f9'
FORMAL = Path('docs/verification/formal')
GENERIC = Path('docs/design/generic-codec')
SCHEMA = Path('docs/design/schema')
LAYERS = {'A1': 'independent domain', 'A2': 'A1', 'A3': 'A1', 'A4': 'A1 + A3'}


def previous(path):
    return subprocess.check_output(['git', 'show', f'{BASE}:{path.as_posix()}']).decode()


def claims(source):
    result = {}
    for line in source.splitlines():
        heading = re.match(r'^#{3,4} (12\.\d+(?:\.\d+)?) ', line)
        if heading:
            section = heading[1]
        row = re.match(r'^(?:\| |\*\*)([A-Z]+-P?\d+)(?: ·| \|)', line)
        if row:
            key = ('J', section, row[1])
            assert key not in result, key
            result[key] = line
    return result


def evidence():
    ledger = FORMAL / 'traceability/TRACEABILITY.md'
    table = ledger.read_text()
    assert table.count('id="v1-claims"') == 1
    assignment = {}
    for line in table.splitlines():
        if not re.match(r'^\| [HJN] \|', line):
            continue
        pin, section, name, layer, needs, focus = line.strip('| ').split(' | ')
        key = pin, section, name
        assert key not in assignment and needs == LAYERS[layer] and focus, line
        assignment[key] = layer
    # Keep all historical finding outcomes and proof statuses even where the
    # wording of T0/T8 has been reconciled with the new proof plan.
    for line in previous(ledger).splitlines():
        hit = re.match(r'^\| (T[0-8] \||F0[1-8] —|FV-AUD-\d{3} —)', line)
        if hit:
            matches = [s for s in table.splitlines() if s.startswith(hit[0])]
            assert len(matches) == 1 and matches[0].split('|')[-2] == line.split('|')[-2], hit[0]
    expected = {('H', '§2', f'T{i}') for i in range(9)}
    expected.update(('H', '§6.1', f'F{i:02}') for i in range(1, 9))
    expected.update(('H', '§3', f'FV-AUD-{i:03}') for i in range(1, 11))
    expected.update(('N', 'NI', f'NI-P{i}') for i in range(1, 32))
    for suffix in ['.md', '.zh-CN.md']:
        plan = FORMAL / ('formal-verification' + suffix)
        rows = claims(plan.read_text())
        assert rows == claims(previous(plan)) and len(rows) == 271
        assert list(rows) == list(k for k in assignment if k[0] == 'J')
        expected.update(rows)
        anchors = [
            (plan, 'assurance-layers'), (plan, 'assurance-join'),
            (GENERIC / ('rust-runtime' + suffix), 'v1-source'),
            (GENERIC / ('grammar-coverage' + suffix), 'v1-checks'),
            (SCHEMA / ('semantic-contracts' + suffix), 'v1-active'),
            (SCHEMA / ('language-design' + suffix), 'language-v1-convergence'),
            (SCHEMA / ('compilation-design' + suffix), 'v1-closure'),
            (SCHEMA / ('language-implementation-proof' + suffix), 'v1-review'),
        ]
        for path, anchor in anchors:
            doc = path.read_text()
            marker = f'id="{anchor}"'
            assert doc.count(marker) == 1, path
            if anchor == 'v1-checks':
                section = doc.split(marker)[1].split('\n## ')[0]
                assert len(re.findall(r'^\| C\d+', section, re.M)) == 8
                assert set(re.findall(r'\bC\d+\b', section)) == {f'C{i}' for i in range(1, 12)}
        for path in {p for p, _ in anchors} | {FORMAL / ('README' + suffix), ledger}:
            new = set(path.read_text().splitlines()) - set(previous(path).splitlines())
            for line in new:
                for target in re.findall(r'\]\(([^) ]+)\)', line):
                    if '://' in target:
                        continue
                    rel, _, anchor = target.partition('#')
                    other = path.parent / rel if rel else path
                    assert other.is_file(), (path, target)
                    if anchor:
                        assert f'id="{anchor}"' in other.read_text(), (path, target)
    assert expected == set(assignment), expected ^ set(assignment)
    counts = Counter(key[2] for key in expected)
    assert {k for k in counts if counts[k] > 1} == {f'OC-P{i}' for i in range(1, 6)}
    print('ledger', len(expected), 'feature assignments',
          sorted(Counter(v for k, v in assignment.items() if k[0] != 'H').items()))


def regions():
    count = 0
    for cursor, end, size in product(range(8, 49), range(8, 49), range(256)):
        if cursor > end:
            continue
        # Reference first inaccessible bit vs a checked remaining-space test.
        stop = cursor + 8 + size * 8
        expected = ('success', stop) if stop <= end else ('failure', end)
        remaining = end - cursor
        fits = remaining >= 8 and size <= (remaining - 8) // 8
        actual = ('success', cursor + 8 + size * 8) if fits else ('failure', end)
        assert actual == expected
        count += 1
    print('bounded spans', count)


def ownership():
    pairs = 0
    for a, b in product(range(256), repeat=2):
        unique = all(bool(a & (1 << bit)) != bool(b & (1 << bit)) for bit in range(8))
        assert unique == (not (a & b) and (a | b) == 255)
        pairs += unique
    assert pairs == 256
    for original, v in product(range(256), repeat=2):
        pending = (original & 31) | ((v >> 5) << 5)
        emitted = (pending & 224) | (v & 31)
        assert emitted == v
        restored = (pending & 31) | (original & 224)
        assert restored == original
    print('ownership pairs', 256**2, 'complete', pairs, 'write and rollback', 256**2)


def admission():
    # Each enabled operation has one local success plus a feasible delegated
    # arm per caller. A cut is site-specific. A late cut needs the missing
    # capability before any decision, so cannot provide isolation.
    n = 0
    for ops, full, known, bound, cuts, late in product(
            (1, 2, 3), (False, True), (False, True), range(4), range(16), range(16)):
        active = (3 if ops & 1 else 0) | (12 if ops & 2 else 0)
        missing = (0 if bound & 1 else 3) | (0 if bound & 2 else 12)
        allowed = 0 if full else cuts & ~late
        reference = known and not (active & missing & ~allowed)
        # Traverse both callers. Cache a dependency only after visiting the site.
        required = set()
        for op in range(2):
            if ops & (1 << op):
                for caller in range(2):
                    site = 1 << (2 * op + caller)
                    if full or not cuts & site or late & site:
                        required.add(op)
        assert reference == (known and all(bound & (1 << op) for op in required))
        n += 1
    print('operation and site closures', n)


def lists():
    splits = [(n, t) for n in (1, 2) for t in (0, 1) if n + t == 2]
    assert splits == [(1, 1), (2, 0)]
    assert [x for x in splits if x[0] == 1] == [(1, 1)]
    count = 0
    for n in range(6):
        for widths, discard, cap in product(product((0, 1), repeat=n), range(1 << n), range(6)):
            # Explicit zero-width items are permitted in this counted fixture.
            pending, charged, cursor = [], 0, 0
            for i, width in enumerate(widths):
                if charged == cap:
                    pending.clear()
                    cursor = 0
                    break
                charged += 1
                cursor += width
                if not discard & (1 << i):
                    pending.append(i)
            assert charged == min(n, cap)
            assert cursor == (sum(widths) if cap >= n else 0)
            assert len(pending) == (n - discard.bit_count() if cap >= n else 0)
            count += 1
    print('candidate partitions', splits, 'count, discard, quota cases', count)


def expected_observation(items, send, cap):
    """Mathematical fixture. Select the earliest event by index and precedence."""
    failures = []
    if cap < len(items):
        failures.append((cap, 0, 'quota', cap))
    for i, (key, _) in enumerate(items):
        if key == 'E':
            failures.append((i, 1, 'unknown', i + 1))
        if send and key == 'B' and any(k == 'B' for k, _ in items[:i]):
            failures.append((i, 1, 'duplicate', i + 1))
    if failures:
        i, _, kind, used = min(failures)
        return kind, 8 * i, used, (), ()
    if send:
        data = tuple((160 if k == 'A' else 176) + v for k, v in items)
        return 'ok', 8 * len(items), len(items), data, ()
    positions = [i for i, (k, _) in enumerate(items) if k == 'B']
    ignored = tuple(positions[1:])
    kept = tuple(item for i, item in enumerate(items) if i not in ignored)
    return 'ok', 8 * len(items), len(items), kept, ignored


def indexed_observation(inputs, send, cap, index):
    output, ignored = [], []
    seen, used = set(), 0
    for i, item in enumerate(inputs):
        if used == cap:
            return 'quota', i * 8, used, (), ()
        used += 1
        key, value = item if send else divmod(item, 16)
        row = index.get(key)
        if row is None:
            return 'unknown', i * 8, used, (), ()
        target, repeat, recover = row
        if not repeat and key in seen:
            if not recover:
                return 'duplicate', i * 8, used, (), ()
            ignored.append(i)
            continue
        seen.add(key)
        output.append(target * 16 + value if send else (target, value))
    return 'ok', len(inputs) * 8, used, tuple(output), tuple(ignored)


def directional():
    # Synthetic C1/C2/C4/C6 example. The third symbol has no object row.
    source = [('A', 10, True, False), ('B', 11, False, True)]
    decode = {tag: (name, many, first) for name, tag, many, first in source}
    encode = {name: (tag, many, False) for name, tag, many, _ in source}
    assert len(source) == len(decode) == len(encode)
    alphabet = [(('A', 0), 0xA0), (('A', 1), 0xA1), (('B', 0), 0xB0),
                (('B', 1), 0xB1), (('E', 0), 0xE0)]
    counts = Counter()
    for n in range(5):
        for sample in product(alphabet, repeat=n):
            typed = tuple(p[0] for p in sample)
            raw = tuple(p[1] for p in sample)
            for cap in range(5):
                for send in (False, True):
                    obs = indexed_observation(typed if send else raw, send, cap,
                                              encode if send else decode)
                    assert obs == expected_observation(typed, send, cap), (typed, send, cap)
                    counts[send, obs[0]] += 1
    received = indexed_observation((0xB0, 0xB1), False, 2, decode)
    assert received == ('ok', 16, 2, (('B', 0),), (1,))
    duplicate = (('B', 0), ('B', 1))
    assert indexed_observation(duplicate, True, 2, encode) == ('duplicate', 8, 2, (), ())
    # Mutating the send index to reuse the receive policy must be detectable.
    wrong = dict(encode, B=(11, False, True))
    assert indexed_observation(duplicate, True, 2, wrong) != expected_observation(duplicate, True, 2)
    assert indexed_observation((0xB0, 0xE0), False, 1, decode) == ('quota', 8, 1, (), ())
    for send in (False, True):
        print('encode' if send else 'decode', {k: n for (s, k), n in counts.items() if s == send})


if __name__ == '__main__':
    if not __debug__:
        sys.exit('Run without Python optimization')
    evidence()
    regions()
    ownership()
    admission()
    lists()
    directional()
