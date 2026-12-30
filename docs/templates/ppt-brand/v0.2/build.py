"""Generate the Office theme colors, Beamer package and reference page.
Python 3.9+. Only the PDF step needs XeLaTeX.
"""
from pathlib import Path
import json, csv, subprocess, sys
from xml.etree import ElementTree as ET

root = Path(__file__).resolve().parent
d = json.loads((root/'theme.json').read_text(encoding='utf-8'))
p = d['palette']
r = d['roles']
s = d['sample']
def out(name, text):
    (root/name).write_text(text+'\n',encoding='utf-8')
def hexval(k):
    return p[r.get(k,k)]['hex']
def colorname(k):
    return p[r.get(k,k)]['name']
def lum(k):
    rgb=[int(hexval(k)[i:i+2],16)/255 for i in (0,2,4)]
    return .05+sum(w*(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4)
                   for w,v in zip([.2126,.7152,.0722],rgb))
def contrast(a,b):
    x,y=lum(a),lum(b)
    return max(x,y)/min(x,y)
ns='http://schemas.openxmlformats.org/drawingml/2006/main'
ET.register_namespace('a',ns)
scheme=ET.Element(f'{{{ns}}}clrScheme',name='Jiesheng v'+d['version'])
for slot,k in d['office'].items():
    ET.SubElement(ET.SubElement(scheme,f'{{{ns}}}'+slot),f'{{{ns}}}srgbClr',val=hexval(k))
ET.ElementTree(scheme).write(root/'Jiesheng.xml',encoding='utf-8',xml_declaration=True)
with (root/'contrast.csv').open('w',encoding='utf-8-sig',newline='') as f:
    w=csv.writer(f)
    w.writerow(['名称','色值','对白色','对墨色','Office 主题槽位'])
    for k in p:
        w.writerow([colorname(k),'#'+hexval(k),round(contrast(k,'white'),2),round(contrast(k,'mose'),2),
                    ', '.join(slot for slot,v in d['office'].items() if v==k)])
theme=[r'\ProvidesPackage{beamercolorthemeJiesheng}']
theme += ['\\definecolor{js'+k+'}{HTML}{'+hexval(k)+'}' for k in p]
theme += ['\\colorlet{jsrole'+k+'}{js'+v+'}' for k,v in r.items()]
theme += [r'\setbeamercolor{'+name+'}{fg=jsrole'+fg+',bg=js'+bg+'}' for name,fg,bg in [
    ('normal text','body','white'),('background canvas','body','white'),('title','title','white'),
    ('frametitle','title','white'),('structure','title','white'),('subtitle','caption','white'),
    ('alerted text','error','white'),('example text','success','white'),('footnote','caption','white'),
    ('block title','title','yuebai'),('block body','body','suzhi')]]
theme += [r'\hypersetup{colorlinks=true,urlcolor=jsroleinfo,linkcolor=jsroletitle}',r'\endinput']
out('beamercolorthemeJiesheng.sty','\n'.join(theme))
# Only the swatch sheet has fixed positions. No body layout is set in the theme.
scene=[]
def rect(x,y,w,h,c):
    scene.append(['R',x,y,w,h,c])
def text(x,y,size,c,t,bold=0,align='l'):
    assert contrast(c,'codebg' if y>618 else 'white')>=4.5,(c,t)
    scene.append(['T',x,y,size,c,t,bold,align])
def heading(y,a,b):
    text(44,y,22,'title',a,1)
    text(44,y+31,16,'caption',b)
text(44,50,36,'title',s['title'],1)
text(1236,49,20,'title',s['stamp'],1,'r')
text(44,92,19,'caption',s['subtitle'])
heading(157,'图表系列','优先用前两色')
for i,k in enumerate(s['series']):
    x=222+i*254
    rect(x,130,252,72,k)
    text(x,227,19,'body',colorname(k),1)
    text(x+235,227,17,'caption','#'+hexval(k),0,'r')
for y,head,reason,rows in [(294,'文字层级','白底小字用深色',s['text']),(402,'状态提示','颜色与文字成对',s['states'])]:
    rect(44,y-45,1192,1.3,'grid')
    heading(y,head,reason)
    for i,(label,k) in enumerate(rows):
        x=222+round(1016*i/len(rows))
        text(x,y,23,k,label,1)
        text(x,y+32,16,'caption',colorname(k)+'  #'+hexval(k))
rect(44,465,1192,1.3,'grid')
heading(507,'底色与分隔','整页保持纯白')
for i,(label,k) in enumerate(s['surfaces']):
    x=222+203*i
    if i==0:
        rect(x,488,195,39,'grid')
        rect(x+1.5,489.5,192,36,k)
    else:
        rect(x,488,195,39,k)
    text(x,551,18,'body',label,1)
    text(x,579,16,'caption',colorname(k)+'  #'+hexval(k))
rect(44,610,1192,85,'codebg')
text(62,638,20,'white','深底代码',1)
text(62,670,16,'white','#'+hexval('codebg'))
for i,(label,k) in enumerate(s['dark']):
    x=222+203*i
    text(x,638,20,k,label,1)
    text(x,670,16,k,colorname(k)+'  #'+hexval(k))
for x,k,t in [(837,'keyword','let'),(873,'white','len:'),(916,'typename','u16'),(966,'white','='),(992,'literal','4'),(1006,'white',';')]:
    text(x,653,21,k,t,1)
out('swatches.json',json.dumps(scene,ensure_ascii=False,indent=1))
lines=[]
for a in scene:
    if a[0]=='R':
        _,x,y,w,h,c=a
        lines.append(f'\\JSrect{{{x}}}{{{720-y-h:.2f}}}{{{w}}}{{{h}}}{{js{r.get(c,c)}}}')
    else:
        _,x,y,size,c,t,bold,align=a
        cmd='\\bfseries ' if bold else '\\mdseries '
        t=t.replace('#','\\#')
        lines.append(f'\\JStext{{{x}}}{{{720-y}}}{{{size}}}{{js{r.get(c,c)}}}{{{align}}}{{{cmd}{t}}}')
out('swatches.tex','\n'.join(lines))
if '--no-pdf' not in sys.argv:
    subprocess.run(['xelatex','-no-shell-escape','-halt-on-error','-interaction=nonstopmode',
                    'Jiesheng-Colors.tex'],cwd=root,check=True)
