"""Run after typesetting report.tex and guide.tex. PyMuPDF and preview are required."""
import fitz,re,subprocess
from pathlib import Path
d=Path(__file__).resolve().parent / 'build'
for main in ('report','report.en','guide'):
    aux=(d/(main+'.aux')).read_text(encoding='utf-8')
    src=r'''\documentclass[fontset=none]{ctexart}
\usepackage{book}
\usepackage[active,tightpage,xetex]{preview}
\setlength\PreviewBorder{5bp}
\begin{document}
'''
    if main == 'report.en':
        src=src.replace(r'\usepackage{book}',r'\usepackage[en]{book}')
    if main.startswith('report'):
        src+=r'\renewcommand{\JSplatesequence}{\JSnasTimeline}'+'\n'
    for cmd,lab in (('ProofLemma','lem:step'),('ProofInv','inv:cover'),('ProofTotal','thm:total')):
        num=re.search(r'\\newlabel\{'+lab+r'\}\{\{([^}]+)\}',aux)[1]
        src+=r'\renewcommand{\%s}{%s}'%(cmd,num)+'\n'
    plates=re.findall(r'\\newlabel\{fig:([a-z]+)\}\{\{(\d+)\}\{([a-z0-9]+)\}',aux)
    assert len(plates)==(43 if main=='guide' else 28)
    for slug,n,page in plates:
        src+=r'\begin{preview}\color{jsmose}\useplate{'+slug+r'}\end{preview}'+'\n'
    src+=r'\end{document}'
    (d/'gallery.tex').write_text(src,encoding='utf-8')
    subprocess.run(['xelatex','-halt-on-error','-no-shell-escape','-interaction=nonstopmode','gallery.tex'],cwd=d,check=True,stdout=subprocess.DEVNULL)
    doc=fitz.open(d/'gallery.pdf')
    assert len(doc)==len(plates)
    dest=d/'figures'/main
    dest.mkdir(exist_ok=True,parents=True)
    for slug,n,page in plates:
        f=fitz.open()
        f.insert_pdf(doc,from_page=int(n)-1,to_page=int(n)-1)
        assert f[0].get_text() and not f[0].get_images()
        f.save(dest/('%02d-%s.pdf'%(int(n),slug)),deflate=True,garbage=4)
        f.close()
    doc.close()
    print(main,len(plates))
