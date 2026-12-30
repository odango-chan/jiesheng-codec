"""Generate a throwaway long listing. Prove the paginator preserves line order."""
from pathlib import Path
import re
import subprocess

folder = Path(__file__).resolve().parent / "build" / "specimen"
src = r"""\documentclass{article}
\usepackage{jiesheng}
\begin{document}
\section{Listing pagination}
\begin{JSCode}[language=Python]{Python}
"""
src += ''.join(f'print("marker{i:03d}")\n' for i in range(120))
src += r"""\end{JSCode}
\end{document}
"""
(folder / "pagination.tex").write_text(src,encoding="utf-8")
for _ in range(2):
    subprocess.run(["xelatex","-no-shell-escape","-halt-on-error","-interaction=nonstopmode",
                    "pagination.tex"],check=True,cwd=folder,stdout=subprocess.DEVNULL)
log=(folder/"pagination.log").read_text()
assert not re.search(r"Overfull|Missing character:|undefined references",log)
pages=subprocess.check_output(["pdftotext","-layout","pagination.pdf","-"],cwd=folder,text=True).split("\f")
markers=[re.findall(r"marker(\d{3})",page) for page in pages if page.strip()]
assert len(markers)>1 and all(markers)
assert sum(markers,[])==[f'{i:03d}' for i in range(120)]
print(f"Listing: 120 ordered lines on {len(markers)} pages")
