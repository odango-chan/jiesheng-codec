"""Compile-time checks for the specimen. Needs Python 3 and Poppler."""
from pathlib import Path
import re
import subprocess
import sys

root = Path(__file__).resolve().parent
build = root / "build" / "specimen"
swatches = dict(re.findall(r'\\definecolor\{(\w+)\}\{HTML\}\{(\w+)\}', (root / "brand-palette.tex").read_text()))
assert len(set(swatches.values())) == 20

def cmd(*args):
    return subprocess.check_output(args, text=True)

def luminance(rgb):
    def linear(c):
        x = c / 255
        return x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4
    r, g, b = map(linear, rgb)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b

for bg, fg, minimum in [
    ('jswhite','jscangdai jsmose jssmoke jshaiqing jsshenzhu jschenzhe jssonglv jsqiuzong jszhusha',4.5),
    ('jswhite','jszhuqing jszheshi jsshilan',3),
    ('jssuzhi','jsmose jscangdai jshaiqing jschenzhe jssmoke',4.5),
    ('jsmose','jssuzhi jsqianyu jstianqing jsxingse jsqingci',4.5)]:
    for name in fg.split():
        a,b=sorted(luminance(bytes.fromhex(swatches[n])) for n in [bg,name])
        assert (b+.05)/(a+.05)>=minimum,(name,bg)
for lang in ("zh-CN","en"):
    path=build/("theme."+lang)
    source=path.with_suffix("."+lang+".tex").read_text()
    pdf=str(path)+".pdf"
    rows=re.findall(r'\\tone\{(\w+)\}\{[^}]+\}\{(\w+)\}',source)
    assert len(rows)==20 and dict(rows)==swatches
    assert re.search(r'Page size:\s+595\.\d+ x 841\.\d+ pts',cmd('pdfinfo',pdf))
    pages=cmd('pdftotext','-layout',pdf,'-').strip('\n\f').split('\f')
    assert len(pages)>=7
    for n,page in enumerate(pages,1):
        assert re.search(rf'\b{n}\s*/\s*{len(pages)}\s*$',page), (lang,n)
    fonts=cmd('pdffonts',pdf).splitlines()[2:]
    assert fonts and all(re.search(r'\byes\s+(?:yes|no)\s+(?:yes|no)\s+\d+\s+\d+\s*$',line) for line in fonts)
    assert all(any(font in line for line in fonts) for font in ('Inter','JetBrainsMono'))
    if lang=='zh-CN':
        assert any("NotoSansCJKsc" in line for line in fonts),fonts
    assert ('续' if lang=='zh-CN' else 'continued') in ''.join(pages)
    assert len(re.findall(r'\\begin\{JS(?:Code|Night)\}',source))==2
    for code in re.findall(r'\\begin\{JS(?:Code|Night)\}.*?\n(.*?)\\end\{JS(?:Code|Night)\}',source,re.S):
        import ast
        import inspect
        assert ast.dump(ast.parse(code))==ast.dump(ast.parse(inspect.getsource(luminance)))
    print(lang, len(pages), 'pages, embedded fonts, continued table, colour register and listings OK')
