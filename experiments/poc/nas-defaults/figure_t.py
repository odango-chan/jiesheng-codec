"""Read table geometry from the pinned publication. Retain only observations."""
import hashlib
import shutil
if shutil.which("pdftotext") is None or shutil.which("pdftoppm") is None:
    import subprocess
    subprocess.run(["sudo","apt-get","-o","Acquire::Retries=2","install","-y","poppler-utils"],check=True)
from pathlib import Path
import re
import subprocess
import tempfile
import xml.etree.ElementTree as ET

url='https://www.etsi.org/deliver/etsi_ts/124500_124599/124501/19.06.02_60/ts_124501v190602p.pdf'
def output(*args):
    return subprocess.check_output(args)
with tempfile.TemporaryDirectory() as tmp:
    pdf=Path(tmp)/'spec.pdf'
    subprocess.run(['curl','-fsSL','--max-time','75','--retry','2',url,'-o',pdf],check=True)
    assert hashlib.sha256(pdf.read_bytes()).hexdigest()=='7ecc04ee5d129aaed34748bbe117d64b5bf60c45547c4f6ea7f5a3d0026c543a'
    pages=output('pdftotext','-layout',pdf,'-').decode().split('\f')
    num,=[i for i,p in enumerate(pages,1) if re.search(r'Figure\s+9\.11\.4\.41\.2\s*:',p,re.I) and 'octet 6' in p.lower()]
    page=['-f',str(num),'-l',str(num)]
    words=ET.fromstring(output('pdftotext','-bbox',*page,pdf,'-'))
    pts=[(w.text,round((float(w.get('xMin'))+float(w.get('xMax')))/2,1),
          round((float(w.get('yMin'))+float(w.get('yMax')))/2,1)) for w in words.iter() if w.tag.endswith('word')]
    for word,x,y in pts:
        if (word or '').lower()=='spare':
            print('T-spare',num,x,y,[(t,u,v) for t,u,v in pts if abs(v-y)<46 and t in list('012345678')+['Spare','Length','identifier']])
    image=output('pdftoppm',*page,'-singlefile','-gray','-r','144',pdf)
    _,size,limit,raw=image.split(b'\n',3)
    width,height=map(int,size.split())
    assert limit==b'255' and len(raw)==width*height
    # Long vertical strokes through the centre of the spare cell.
    for word,x,y in pts:
        if (word or '').lower()!='spare':continue
        for offset in [0,-3]:
            mid=int((y+offset)*2)
            hits=[i for i in range(width) if all(raw[row*width+i]<160 for row in range(mid-4,mid+5))]
            print('T-grid',num,x,y,offset,[i/2 for i in hits if i-1 not in hits])
