"""Read table geometry from the pinned publication. Retain only observations."""
import hashlib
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
    assert num==1118
    header=sorted((x,t) for t,x,y in pts if 323<y<326 and x<420 and t in '12345678')
    assert ''.join(t for x,t in header)=='87654321'
    spare,=[x for t,x,y in pts if t=='Spare' and 354<y<359]
    assert abs(spare-header[0][0])<2
    image=output('pdftoppm',*page,'-singlefile','-gray','-r','144',pdf)
    _,size,limit,raw=image.split(b'\n',3)
    width,height=map(int,size.split())
    assert limit==b'255' and len(raw)==width*height
    # Sample between the zero and its label, avoiding strokes of the text.
    mid=round(353.4*2)
    hits=[i for i in range(width) if all(raw[row*width+i]<160 for row in range(mid-4,mid+5))]
    lines=[i/2 for i in hits if i-1 not in hits]
    left,split,right=lines
    assert left<header[0][0]<split<header[1][0]<header[-1][0]<right
    print('T-figure',num,header,lines,'one spare bit, seven length bits')
