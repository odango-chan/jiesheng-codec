"""Re-run U1 probes with the existing GAD ancestor preflight isolation."""
import csv
import json
import os
from pathlib import Path
import subprocess

base=json.loads(Path('../T/gen/u1.json').read_text())
scope=json.loads(Path('../overlay.json').read_text())
assert not (base['Replace'].keys() & scope['Replace'].keys())
base['Replace'].update(scope['Replace'])
Path('../u1-scope.json').write_text(json.dumps(base))
subprocess.run(['go','build','-overlay=../u1-scope.json','-o','../u1-scope','./cmd/q'],check=True)
for label,path in [('clear-t','../u1-directional.pb'),('clear-u','../u1-clear.pb')]:
    original=Path('../s-'+label+'.csv')
    prior=original.read_bytes()
    try:
        subprocess.run(['../u1-scope',path,path],env=dict(os.environ,RX_S=label),check=True)
        original.with_name('u1-scoped-'+label+'.csv').write_bytes(original.read_bytes())
        with original.open() as f:
            rows={r['case']:r['status'] for r in csv.DictReader(f)}
    finally:
        original.write_bytes(prior)
    for key,value in rows.items():
        if key.startswith('cmci-'):print('U1-scoped',label,key,value[:110])
    assert rows['cmci-00']=='exact'
    assert rows['cmci-010000'].startswith('D-MISSING_MANDATORY' if label=='clear-t' else 'exact')
    assert rows['cmci-01000100'].startswith('D-')
