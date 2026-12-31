"""Regression checks for the published v1.5 example only."""
from pathlib import Path
import re
import subprocess
from xml.etree import ElementTree as ET

out = Path(__file__).resolve().parent / 'build'

def check(ok, detail):
    if not ok:
        raise ValueError(detail)

def read(file):
    return (out / file).read_text(encoding='utf8')

def run(*args):
    return subprocess.check_output(args, cwd=out).decode('utf8')

def check_left_edge(job, samples):
    doc=ET.fromstring(run('pdftotext','-bbox',job+'.pdf','-'))
    pages=doc.findall('.//{*}page')
    for page_no,word in samples:
        matches=[float(w.get('xMin')) for w in pages[page_no-1].iterfind('.//{*}word')
                 if w.text==word and 70<float(w.get('yMin'))<775]
        # 420 bp text block centred on A4. Compare section numbers and subsection starts.
        x=(float(pages[page_no-1].get('width'))-420)/2
        check(any(abs(a-x)<0.2 for a in matches),(job,page_no,word,'left edge',matches))

labels = []
for job, n in [('guide',36), ('atlas',9), ('atlas.en',9), ('atlas.gray',9), ('report',28), ('report.en',28), ('review-note',1), ('compare',28)]:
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
            check_left_edge(job,[(6,'2'),(6,'2.1'),(6,'2.1.1')])
            check(read('guide.toc').count(r'\contentsline {section}') == 26,'Guide sections')
        print(job,'PASS',len(pages),'pages',len(figures),'figures')
    if job == 'compare':
        check(all(re.search(r'[\u4e00-\u9fff]',p) and 'Formal Model' in p for p in pages), 'Missing side in comparison')
    if not job.startswith('report'):
        continue
    en = job.endswith('.en')
    if en:
        check(not re.search(r'[\u4e00-\u9fff]', ''.join(pages)), 'Chinese text in English edition')
    check(all('T'+str(i) in pages[5] for i in range(9)), (job,'obligations'))
    aux = read(job+'.aux')
    toc = re.findall(r'\\numberline\s*\{(\d+|A|B)\}.*?\}\{(\d+)\}\{',read(job+'.toc'))
    check([x for x,p in toc]==[str(i) for i in range(1,17)]+['A','B'], (job,'sections'))
    check([int(p) for x,p in toc]==[1,1,2,3,4,4,6,8,8,10,10,11,12,12,13,13,14,16], (job,'section pages',toc))
    figures = re.findall(r'\\newlabel\{fig:([^}]+)\}\{\{(\d+)\}\{(\d+)\}',aux)
    check([int(num) for key,num,p in figures]==list(range(1,29)), (job,'figures'))
    check([int(p) for key,num,p in figures]==[1,2,3,4,5,5,6,6,7,8,9,9,11,12,13,13,14,16,17,18,18,20,21,21,22,23,24,24],(job,'figure pages'))
    check_left_edge(job,[(int(p)+4,k) for k,p in toc]+[(20,'Input' if en else '输入与可见状态')])
    check([key for key,num,p in figures]==re.findall(r'\\entryof\{([^}]+)\}',read('index.tex')), (job,'index order'))
    check(aux.count(r'\contentsline {table}')==5,(job,'tables'))
    check(sum(read(file+('.en' if en else '')+'.tex').count(r'\begin{equation}') for file in ('sections','example','bounded'))==8,(job,'equations'))
    labels.append(re.findall(r'\\newlabel\{([^}]+)\}\{\{([^}]+)\}',aux))
check(labels[0]==labels[1], 'Cross-reference labels differ between languages')
print('PASS | matching labels, 16 sections, 2 appendices, 28 figures, 5 tables, 8 equations')

# Check both print editions against the pinned bilingual manuscript, independently of pagination.
def check_manuscript():
    import hashlib
    baseline = '7571f84ce755e4ef913ff89332dc7cd06dcecf6a'
    targets = []
    for language, suffix, blob in [
        ('', '.zh-CN.md', 'be933a66c1ec0c507e4c9f9a45e457e5c83b737b'),
        ('.en', '.md', '734c8dcb03ea026f4e96842f5c38d1d86f88d1c6'),
    ]:
        name = 'formal-verification' + suffix
        manuscript = (out.parent / 'original' / name).read_text(encoding='utf8')
        data = manuscript.encode('utf8')
        header = ('blob %d\0' % len(data)).encode('ascii')
        check(hashlib.sha1(header + data).hexdigest() == blob, (name, 'pinned Git blob'))
        source = read('report' + language + '.tex')
        check(baseline + '/docs/verification/formal/' + name in source, (name, 'source link'))
        check(re.findall(r'^## (\d+)\. ', manuscript, re.M) == [str(i) for i in range(1,17)], (name, 'sections'))
        targets.append({s.replace('.zh-CN.md','.md') for s in re.findall(r'\]\(([^)]+)\)', manuscript)})
        body = read('sections' + language + '.tex').replace(r'\_', '_')
        for token in ['CoreSyntax IR','ProfilePlan','SEMANTIC_ONLY','PROTOTYPE — NOT CONTRACT','NOT_IMPLEMENTED']:
            check(token in manuscript and token in body, (name, token))
    check(targets[0] == targets[1], 'Different bilingual manuscript link targets')
    print('PASS | source revision, 16 manuscript sections and bilingual reference targets')

check_manuscript()
