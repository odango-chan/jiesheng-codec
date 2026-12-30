"""Extract the cover and a single-page example from the generated document."""
from pathlib import Path
s=Path('Jiesheng-Guide-v0.4.tex').read_text(encoding='utf8')
head,*pages=s.split(r'\pdfbookmark[1]')
for i,name in [(0,'cover'),(6,'example')]:
    main=pages[i].split(r'\clearpage')[0]
    main=main[main.index(r'\null'):]
    Path(name+'.tex').write_text(head+main+r'\end{document}',encoding='utf8')
