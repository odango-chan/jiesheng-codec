"""Read the same 20 sRGB values as XeLaTeX. Also accepts custom pairs."""
import re,sys,csv
from pathlib import Path
s=Path(__file__).with_name('brand-palette.tex').read_text()
colours=dict(re.findall(r'\\definecolor\{(\w+)\}\{HTML\}\{([A-F0-9]{6})\}',s))
def lum(code):
    rgb=bytes.fromhex(colours.get(code,code).lstrip('#'))
    assert len(rgb)==3
    def lin(channel):
        t=channel/255
        return t/12.92 if t<=.04045 else ((t+.055)/1.055)**2.4
    return sum(w*lin(c) for c,w in zip(rgb,[.2126,.7152,.0722]))
def ratio(a,b='jswhite'):
    low,high=sorted([lum(a),lum(b)])
    return (high+.05)/(low+.05)
if __name__=='__main__':
    assert len(set(colours.values()))==20
    if len(sys.argv)==3:
        r=ratio(*sys.argv[1:])
        print('ratio',r,'normal text',r>=4.5,'graphics',r>=3)
    else:
        w=csv.writer(sys.stdout)
        w.writerow(['foreground','hex','background','ratio','normal_text','essential_graphic'])
        for a,col in colours.items():
            for b in colours:
                r=ratio(a,b)
                w.writerow([a,col,b,round(r,6),r>=4.5,r>=3])
