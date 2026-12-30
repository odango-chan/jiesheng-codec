"""Verify local fonts. Fetch missing Source Han subsets from pinned Adobe trees."""
from pathlib import Path
import hashlib
import re
import time
import urllib.request

root = Path(__file__).resolve().parent / 'fonts'
rows = [line.split('|') for line in (root/'MANIFEST.md').read_text(encoding='utf8').splitlines() if '.otf' in line]
if len(rows) != 17:
    raise ValueError("Incomplete font manifest")
for row in rows:
    name = row[1].strip().lstrip('[').split(']')[0]
    dest = root / name
    if not dest.exists() and name.startswith('SourceHan'):
        url = row[1].split('](')[1].split(')')[0]
        if not re.fullmatch(r'https://raw\.githubusercontent\.com/adobe-fonts/source-han-(sans|serif)/[0-9a-f]{40}/SubsetOTF/CN/' + re.escape(name), url):
            raise ValueError(url)
        for attempt in range(3):
            try:
                with urllib.request.urlopen(url, timeout=90) as response:
                    data = response.read()
                break
            except OSError:
                if attempt == 2:
                    raise
                time.sleep(2**attempt)
    else:
        data = dest.read_bytes()
    if hashlib.sha256(data).hexdigest() != row[4].strip():
        raise ValueError(f'Font checksum mismatch for {name}')
    if not dest.exists():
        tmp = dest.with_suffix('.part')
        tmp.write_bytes(data)
        tmp.replace(dest)
print('Verified all 17 font files')
