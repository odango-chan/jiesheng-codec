"""Finite author review of the Language V1 proposal. Run from repository root."""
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


if __name__ == '__main__':
    if not __debug__:
        sys.exit('Run without Python optimization')
    evidence()
    regions()
    ownership()
    admission()
    lists()
