"""Reconcile both inventories with fresh P results, including exact diagnostics."""
import csv
import sys
from collections import Counter
from pathlib import Path

def read(name):
    with open(name, newline='') as f:
        return list(csv.DictReader(f))

rows = read(sys.argv[1])
assert len(rows) == len({r['id'] for r in rows}) == 338
actual = set()
for line in Path('../p-deltas').read_text().splitlines():
    _, name, kind, wire, old, new = line.split()
    if kind == 'D' and old != 'old=' and new != 'new=':
        actual.add((name, wire, old[4:], new[4:]))
assert len(actual) == 306, len(actual)
want = {(r['id'],r['wire'],r['L'],r['P']) for r in rows if r['family'] != 'epco'}
assert want == actual, (sorted(want-actual)[:1],sorted(actual-want)[:1])
cases = {r['id']:r['wire'] for r in read('../T/gen/p.csv') if r['family']=='epco'}
rejects = []
for line in Path('../p-bound-p.log').read_text().splitlines():
    if line.startswith('OBS epco ') and ' D-' in line:
        _, _, name, err = line.split()
        rejects.append((name,cases[name],err[2:]))
assert len(rejects) == 32
assert sorted(rejects)==sorted((r['id'],r['wire'],r['P']) for r in rows if r['family']=='epco')
assert all(r['source'] and r['fact'] and r['basis'] and r['procedure'] for r in rows)
print('Q-identities',len(actual),len(rejects),Counter(r['code'] for r in rows),Counter(r['view'] for r in rows))
