"""Export each page as standalone XeLaTeX; run after build.py."""
from pathlib import Path
import os
os.chdir(Path(__file__).parent)
s=Path('Jiesheng-NAS-Review-v0.6.tex').read_text(encoding='utf8')
head,*slides=s.split(r'\pdfbookmark[1]')
for name,page in zip(['01-qos','02-first-error','03-epco','04-relay','05-budget','06-lengths'],slides):
    main=page[page.index(r'\null'):].split(r'\clearpage')[0].split(r'\end{document}')[0]
    Path(name+'.tex').write_text(head+main+r'\end{document}',encoding='utf8')
