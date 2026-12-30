"""Check the published examples and stress a proof that spans several pages."""
from pathlib import Path
import re
import inspect
import subprocess as sp
import check_model
root = Path(__file__).resolve().parent
folder=root/'build'/'specimen'
def run(*args):
    return sp.check_output(args, cwd=folder, text=True)
palette=dict(re.findall(r'\\definecolor\{(\w+)\}\{HTML\}\{(\w+)\}', (root/'brand-palette.tex').read_text()))
for lang in ['zh-CN','en']:
    base='publication.'+lang
    pdf=base+'.pdf'
    src=(folder/('chapters.'+lang+'.tex')).read_text()
    assert inspect.getsource(check_model.step).strip() in src
    assert len(palette)==20 and dict(re.findall(r'\\tone\{(\w+)\}\{[^}]+\}\{(\w+)\}',src))==palette
    assert re.search(r'Page size:\s+595\.\d+ x 841\.\d+ pts',run('pdfinfo',pdf))
    pages=run('pdftotext','-layout',pdf,'-').strip('\n\f').split('\f')
    for n,page in enumerate(pages,1):
        assert '??' not in page and re.search(rf'\b{n}\s*/\s*{len(pages)}\s*$',page), (base,n)
    fonts=run('pdffonts',pdf).splitlines()[2:]
    assert all(re.search(r'\byes\s+(?:yes|no)\s+(?:yes|no)\s+\d+\s+\d+\s*$',line) for line in fonts)
    for name in ['LatinModernMath','Inter','JetBrainsMono']+(['NotoSansCJKsc'] if lang=='zh-CN' else []):
        assert any(name in line for line in fonts)
    assert len(re.findall(r'\\begin\{JSproof\}',src))==6
    assert len(re.findall(r'\\begin\{equation\}',src))==7
    print(base,len(pages),'pages. Fonts, colour register, code, equations and proofs OK')
s=r"""\documentclass[11pt]{article}
\usepackage[en]{jiesheng-paper}
\begin{document}
\section{Pagination}
\begin{JStheorem}\label{thm:sum}For $n\ge 1$, $\sum_{k=1}^n 1=n$.\end{JStheorem}
\begin{JSproof}By induction. We list the first hundred partial sums.
"""
s+=''.join(r'\par P%03d\quad $S_{%d}=%d$.'%(i,i,i)+'\n' for i in range(1,101))
s+=r""" \par The base value is one. Each new term increases the sum by one.
\end{JSproof}
See \JSref{Theorem}{thm:sum}.
\end{document}"""
(folder/'proof-stress.tex').write_text(s)
for _ in range(2):
    run('xelatex','-halt-on-error','-no-shell-escape','-interaction=nonstopmode','proof-stress.tex')
assert not re.search('Overfull|Missing character:|undefined references',(folder/'proof-stress.log').read_text())
out=run('pdftotext','-layout','proof-stress.pdf','-')
assert out.count('\f')>=2 and re.findall(r'P(\d{3})',out)==[f'{i:03}' for i in range(1,101)]
assert out.count('□')==1 and '??' not in out
print('Proof stress test:',out.count('\f'),'pages, 100 ordered markers and a single QED')
