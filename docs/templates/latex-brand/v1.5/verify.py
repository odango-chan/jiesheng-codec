"""Regression checks for the published v1.5 example only."""
from pathlib import Path
import re
import subprocess

out = Path(__file__).resolve().parent / 'build'

def check(ok, detail):
    if not ok:
        raise ValueError(detail)

def read(file):
    return (out / file).read_text(encoding='utf8')

def run(*args):
    return subprocess.check_output(args, cwd=out).decode('utf8')

labels = []
for job, n in [('guide',36), ('atlas',9), ('atlas.en',9), ('atlas.gray',9), ('report',20), ('report.en',21), ('review-note',1), ('compare',21)]:
    pages = run('pdftotext', '-layout', job+'.pdf', '-').split('\f')
    if not pages[-1].strip():
        pages.pop()
    check(len(pages) == n and all(p.strip() for p in pages), (job,'pagination',len(pages)))
    check('??' not in ''.join(pages), (job,'unresolved reference'))
    fontlist = run('pdffonts', job+'.pdf').splitlines()
    check(len(fontlist)>2 and all(row.split()[-5]=='yes' for row in fontlist[2:] if row.strip()), (job,'font embedding'))
    if job == 'guide' or job.startswith('atlas'):
        aux = read(job+'.aux')
        figures = re.findall(r'\\newlabel\{fig:([^}]+)\}\{\{([0-9i]+)\}\{([0-9i]+)\}',aux)
        full = job == 'guide'
        check([int(n) for k,n,p in figures] == list(range(1,44 if full else 11)), (job,'figures'))
        plates = figures[32:42] if full else figures
        expected = 'components dataflow sequence alternative windows states lanes premises tones strokes'.split()
        check([k for k,n,p in plates] == expected, (job,'diagram order'))
        check([int(p) for k,n,p in plates] == [n + 21*full for n in (1,2,3,4,4,5,6,7,8,8)],(job,'diagram pages'))
        if job == 'atlas.en':
            check(not re.search(r'[\u4e00-\u9fff]', ''.join(pages)), 'Chinese text in English diagrams')
        if full:
            check(read('guide.toc').count(r'\contentsline {section}') == 26,'Guide sections')
        print(job,'PASS',len(pages),'pages',len(figures),'figures')
    if job == 'compare':
        check(all(re.search(r'[\u4e00-\u9fff]',p) and 'Formal Model' in p for p in pages), 'Missing side in comparison')
    if not job.startswith('report'):
        continue
    en = job.endswith('.en')
    if en:
        check(not re.search(r'[\u4e00-\u9fff]', ''.join(pages)), 'Chinese text in English edition')
    check(all('T'+str(i) in pages[4] for i in range(9)), (job,'obligations'))
    aux = read(job+'.aux')
    toc = re.findall(r'\\numberline\s*\{(\d+|A|B)\}.*?\}\{(\d+)\}\{',read(job+'.toc'))
    check([x for x,p in toc]==[str(i) for i in range(1,17)]+['A','B'], (job,'sections'))
    check([int(p) for x,p in toc]==[1,1,2,3,4,4,5,6,6,7,7,8,8+en,9,9+en,9+en,10+en,12+en], (job,'section pages',toc))
    figures = re.findall(r'\\newlabel\{fig:([^}]+)\}\{\{(\d+)\}\{(\d+)\}',aux)
    check([int(num) for key,num,p in figures]==list(range(1,21)), (job,'figures'))
    check([int(p) for key,num,p in figures]==[1,2,3,4,5,5,6,7,8+en,9]+[j+en for j in [9,10,12,13,13,14,15,16,17,17]],(job,'figure pages'))
    check(aux.count(r'\contentsline {table}')==5,(job,'tables'))
    check(sum(read(file+('.en' if en else '')+'.tex').count(r'\begin{equation}') for file in ('sections','example','bounded'))==8,(job,'equations'))
    labels.append(re.findall(r'\\newlabel\{([^}]+)\}\{\{([^}]+)\}',aux))
check(labels[0]==labels[1], 'Cross-reference labels differ between languages')
print('PASS | matching labels, 16 sections, 2 appendices, 20 figures, 5 tables, 8 equations')
