"""Rebuild from authors' sources in a scratch directory, keeping the archive clean."""
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parent
BRAND = ROOT.parent / 'latex-brand' / 'v1.5' / 'brand-palette.tex'
DECKS = {
    'v0.3': 14, 'v0.4': 14, 'v0.5': 11, 'v0.6': 6,
    'v0.7': 1, 'v0.8': 3, 'v0.9': 3,
}
def run(*args):
    subprocess.run(args, cwd=work, check=True)

def text(path):
    return path.read_text(encoding='utf-8-sig')

def colours(path):
    return dict(re.findall(r'\\definecolor\{js(\w+)\}\{HTML\}\{([0-9A-Fa-f]{6})\}', text(path)))

def verify(version, count):
    run('node', '--check', 'paint.mjs')
    run('node', 'author.cjs')
    pages = json.loads(text(work / 'pages.json'))
    assert len(pages) == count, version
    for page in pages:
        assert page['title'] and page['notes']
        for e in page['e']:
            if e[0] == 't':
                assert e[4] >= 8 and 0 <= e[1] <= 960 and 0 <= e[2] <= 540, e
    run(sys.executable, 'build.py', '--tex-only')
    for script in ['extract.py', 'export_svg.py', 'verify.py']:
        if (work / script).exists():
            run(sys.executable, script)
    if version == 'v0.5':
        assert all((src / (s + '.tex')).exists() for s in 'ABCDEFGHI')
    if version >= 'v0.6':
        assert len(list(work.rglob('*.svg'))) == count
    if version >= 'v0.7':
        expected = '7E 00 58 78 00 04 04 01 00 04'.split()
        for page in pages[1:] if version == 'v0.9' else pages:
            tokens = [e[3] for e in page['e'] if e[0] == 't']
            octets = [v for v in tokens if re.fullmatch(r'[A-F0-9]{2}', v)]
            assert any(octets[i:i+10] == expected for i in range(len(octets)-9)), octets
            assert any('AuthenticationReject' in t for t in tokens)
            assert any('AuthenticationResult' in t for t in tokens)
    office = ET.parse(work / 'Jiesheng.xml').getroot()
    assert ET.tostring(office) == ET.tostring(ET.parse(src / 'Jiesheng.xml').getroot())
    for target in [*src.glob('*.tex'), *src.glob('speaker-notes*.md'), *src.rglob('*.svg')]:
        assert text(work / target.relative_to(src)) == text(target), target.name
    print(version, count, 'pages checked', flush=True)

if __name__ == '__main__':
    assert __debug__, 'Run without -O'
    palette = colours(BRAND)
    assert len(palette) == 20
    for version in ['v0.1', 'v0.2', 'ppt-slides', *DECKS]:
        src = ROOT / version
        assert (src / 'README.md').is_file()
        for svg in src.rglob('*.svg'):
            assert ET.parse(svg).getroot().tag.endswith('svg')
        if (src / 'theme.json').exists():
            theme = json.loads(text(src / 'theme.json'))
            assert {k: v['hex'] for k, v in theme['palette'].items()} == palette, version
            assert ET.parse(src / 'Jiesheng.xml').getroot().tag.endswith('clrScheme')
        if (src / 'ppt-schemes').exists():
            assert colours(src / 'ppt-schemes/ppt-jiesheng.tex') == palette, version
            assert (src / 'ppt-templates/ppt-jiesheng.tex').is_file()
        if version in DECKS:
            with tempfile.TemporaryDirectory() as tmp:
                work = Path(tmp) / version
                shutil.copytree(src, work)
                for generated in [*work.glob('Jiesheng-*.tex'), *work.glob('speaker-notes*.md')]:
                    generated.unlink()
                if version >= 'v0.6':
                    for generated in work.rglob('*.svg'):
                        generated.unlink()
                verify(version, DECKS[version])
    print('PASS:', sum(DECKS.values()), 'pages from v0.3 to v0.9, 20 shared colours')
