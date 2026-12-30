"""Poppler-only regression tests. Verify the actual horizontal rules and folios."""
from pathlib import Path
import re
import subprocess as sp
import xml.etree.ElementTree as ET

folder=Path(__file__).resolve().parent/'build'/'specimen'
def run(*args):
    return sp.check_output(args,cwd=folder)
for lang in ['zh-CN','en']:
    for mode in ['formal','regular']:
        name=mode+'.'+lang
        pdf=name+'.pdf'
        pages=run('pdftotext','-layout',pdf,'-').decode().rstrip().split('\f')
        assert '??' not in ''.join(pages)
        toc=(folder/(name+'.toc')).read_text()
        assert toc.count('contentsline')==16
        assert [int(k) for k in re.findall(r'section\.(\d+)\}',toc)]==list(range(1,17))
        text='\n'.join(pages[2:])
        assert all(re.search(rf'(?m)^ *T{i}\s+',text) for i in range(9))
        assert all(k in ''.join(text.split()) for k in ['375','357','NOT_IMPLEMENTED','NOTREADY','CHANGESREQUIRED'])
        for i,page in enumerate(pages[2:],1):
            assert re.search(rf'\b{i}\s*/\s*{len(pages)-2}\s*$',page)
        # 144 dpi, 0.75 pt rule at y=56.3 PDF points. Include the lighter antialias pixels.
        # A 440 TeX pt measure, or 170 mm in the regular control.
        right = 516.8 if mode=='formal' else 538.58
        left = 595.28-right
        for i in range(2,len(pages)+1):
            data=run('pdftoppm','-f',str(i),'-l',str(i),'-singlefile','-r','144','-gray','-y','111','-H','5',pdf)
            magic,wh,maximum,data=data.split(b'\n',3)
            w,h=map(int,wh.split())
            assert magic==b'P5' and len(data)==w*h and maximum==b'255'
            lit=[k%w for k,x in enumerate(data) if x<250]
            assert lit and abs(min(lit)-2*left)<3 and abs(max(lit)-2*right)<3,(name,i,lit[:3],lit[-3:])
        b=ET.fromstring(run('pdftotext','-bbox',pdf,'-'))
        for pg in b.findall('.//{*}page')[1:]:
            words=pg.findall('.//{*}word')
            foot=[float(k.attrib['xMax']) for k in words if float(k.attrib['yMin'])>790]
            assert foot and abs(max(foot)-right)<1.2
        print(name,len(pages),'pages. 16 sections, T0-T8, header and footer OK')

        if mode=='formal':
            ends=[]
            for pg in b.findall('.//{*}page')[2:]:
                words=pg.findall('.//{*}word')
                low=max(float(w.attrib['yMin']) for w in words if 62<float(w.attrib['yMin'])<790)
                ends.append(round(297-low*25.4/72,1))
            # Track the final page separately: its length depends on the manuscript.
            assert max(ends[:-1])<60,(name,ends)
            print(name,'mm from bottom to last line top',ends)
wide=run('pdftotext','-layout','wide.pdf','-').decode().rstrip().split('\f')
assert len(wide)==2
for page in wide:
    assert all(label in page for label in ['Protobuf','Rust','0xAC','0xA3'])
print('Wide specimen: diagram, listings and test vectors on two pages.')
