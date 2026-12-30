"""Check front matter, citations and pagination with Python, Poppler and XeLaTeX."""
from pathlib import Path
import re
import subprocess as sp

folder = Path(__file__).resolve().parent / 'build' / 'specimen'

def run(*args):
    return sp.check_output(args, cwd=folder, text=True)

def read_pages(name):
    txt = run('pdftotext', '-layout', name+'.pdf', '-')
    assert '??' not in txt and '[?]' not in txt
    return [page.strip() for page in txt.split('\f') if page.strip()]

for lang in ('zh-CN', 'en'):
    name = 'report.' + lang
    zh = lang == 'zh-CN'
    pages = read_pages(name)
    assert (('技术报告' if zh else 'Technical report') in pages[0])
    assert ('关键词' if zh else 'Keywords') in pages[1]
    assert pages[1].endswith('\ni') or re.search(r'\s+i$', pages[1])
    assert ('目录' if zh else 'Contents') in pages[2]
    assert re.search(r'\s+ii$', pages[2])
    for n, page in enumerate(pages[3:],1):
        assert re.search(rf'\b{n}\s*/\s*{len(pages)-3}$',page)
    toc=(folder/(name+'.toc')).read_text()
    assert len(re.findall(r'\\contentsline\s*\{(?:section|subsection)\}',toc))==25
    assert 'appendix.A' in toc and ('参考文献' if zh else 'References') in toc
    assert 'a5c907d' in pages[-1]
    assert all(('\\bibcite{'+k+'}') in (folder/(name+'.aux')).read_text() for k in ['previous','modelcheck'])
    for base in [name, 'article.'+lang]:
        fonts=run('pdffonts',base+'.pdf').splitlines()[2:]
        assert fonts and all(re.search(r'\byes\s+(?:yes|no)\s+(?:yes|no)\s+\d+\s+\d+\s*$',x) for x in fonts)
    article=read_pages('article.'+lang)
    assert len(article)==1 and ('摘要' if zh else 'Abstract') in article[0]
    print(lang,len(pages),'report pages, 25 entries, 2 citations, 1 article page')

# Exercise the transition to Arabic page numbers after a long table of contents.
s=r"""\documentclass[11pt]{article}
\usepackage[en]{jiesheng-report}
\JSsetup{Navigation test}{0.8}
\JSmetadata{Contents test}{Numbering}{Jiesheng Codec}{2026}{navigation}
\begin{document}
\JSreportcover
\begin{JSabstract}Page labels and contents.\end{JSabstract}
\JScontents
\JSmainmatter
"""
for i in range(1,13):
    s+=r'\section{Part '+str(i)+'}\n'
    for j in range(1,7):
        s+=r'\subsection{Unit '+str(i)+'-'+str(j)+'}\nCheck.\n'
s+=r'\end{document}'
(folder/'toc-test.tex').write_text(s)
for _ in range(3):
    run('xelatex','-halt-on-error','-no-shell-escape','-interaction=nonstopmode','toc-test.tex')
pages=read_pages('toc-test')
start=next(i for i,p in enumerate(pages) if re.search(r'\s1\s*/\s*\d+$',p))
assert start>=4 and re.search(r'\siii$',pages[3])
assert re.findall(r'Unit\s+(\d+-\d+)','\n'.join(pages[2:start]))==[f'{i}-{j}' for i in range(1,13) for j in range(1,7)]
assert not re.search('Overfull|Missing character:|undefined references|Rerun to get',(folder/'toc-test.log').read_text())
print('Contents stress:',start-2,'pages, 12 sections and 72 subsections')
