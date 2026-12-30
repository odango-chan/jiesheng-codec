# One 960 x 540 bp page per source record.
import json, pathlib, csv, re, itertools, sys, os, subprocess
from xml.etree import ElementTree as ET
from pathlib import Path
os.chdir(Path(__file__).resolve().parent)
source=json.loads(Path("pages.json").read_text(encoding="utf8"))
theme=json.loads(Path("theme.json").read_text(encoding="utf8"))
colors=theme['palette']
def rgb(k): return colors[k]['hex']
def lum(k):
    x=[int(rgb(k)[i:i+2],16)/255 for i in (0,2,4)]
    return .05+sum(w*(s/12.92 if s<=.04045 else ((s+.055)/1.055)**2.4) for s,w in zip(x,(.2126,.7152,.0722)))
with open('contrast.csv','w',encoding='utf-8-sig',newline='') as f:
    out=csv.writer(f)
    out.writerow(['前景','背景','比值','文字 4.5','信息图形 3.0'])
    for a,b in itertools.product(colors,repeat=2):
        z=max(lum(a),lum(b))/min(lum(a),lum(b))
        out.writerow([colors[a]['name'],colors[b]['name'],round(z,4),int(z>=4.5),int(z>=3)])
root=ET.Element("a:clrScheme",{"xmlns:a":"http://schemas.openxmlformats.org/drawingml/2006/main","name":"Jiesheng v0.5"})
for k,v in theme["office"].items():
    ET.SubElement(ET.SubElement(root,"a:"+k),"a:srgbClr",val=rgb(v))
ET.ElementTree(root).write('Jiesheng.xml',encoding='utf-8',xml_declaration=True)
def escape(s):
    return ''.join({'#':r'\#','%':r'\%','&':r'\&','_':r'\_','{':r'\{','}':r'\}','~':r'\textasciitilde{}','\\':r'\textbackslash{}','$':r'\$','^':r'\textasciicircum{}'}.get(c,c) for c in s)
def pt(x,y):return f'({x:.3f},{y:.3f})'
def write(t):lines.append(t)
def box(x,y,w,h,fill,border='',lw=.6):
    fill='js'+fill if fill else 'none'
    border='js'+border if border else 'none'
    write(r'\path[fill=%s,draw=%s,line width=%.3fbp] %s rectangle %s;'%(fill,border,lw,pt(x,y),pt(x+w,y+h)))
def path(points,col,sw,end,dash):
    opt='draw=js%s,line width=%.3fbp'%(col,sw)
    if end: opt+=',-{Stealth['+('open,' if end=='open' else '')+'length=5bp,width=4.4bp]}'
    if dash:opt+=',dash pattern=on 4bp off 3bp'
    write(r'\draw[%s] %s;'%(opt,' -- '.join(pt(*p) for p in points)))
def text(x,y,z,size,c,b,a,face='',width=0):
    assert size>=8
    anchor=dict(l='west',c='center',r='east')[a]
    fmt=(r'\ttfamily ' if face in ('m','code') else '')+(r'\bfseries ' if b else '')+r'\fontsize{%sbp}{%sbp}\selectfont '%(size,1.25*size)
    msg=escape(z)
    if face!='m':msg=re.sub(r' {2,}',lambda m:r'\hspace{0.62em}',msg)
    if face in ('m','code'):msg=msg.replace(' ',r'\space{}')
    write(r'\node[anchor=%s,text=js%s] at %s {%s%s};'%(anchor,c,pt(x,y),fmt,msg))
def table(x,y,widths,heights,vals,al,fs,styles):
    for i,row in enumerate(vals):
        l=x;h=heights[i]
        for j,v in enumerate(row):
            st=styles.get(f'{i},{j}',[])+[None]*4
            color,bold,fill,size=st[:4];align=al[j] if j<len(al) else 'l'
            w=widths[j]
            if fill or i==0:box(l,y,w,h,fill or 'yuebai')
            pos={'l':l+5,'c':l+w/2,'r':l+w-5}[align]
            text(pos,y+h/2,v,size or fs,color or ('mose' if i else 'cangdai'),(not i) if bold==None else bold,align)
            l+=w
        y+=h
        path([[x,y],[l,y]],'qinghui',.5,'',False)
def plot(x,y,w,h,counts):
    x+=42;w-=54
    floor=y+h-23; height=h-52
    for k in range(5):
        y0=floor-height*k/4
        text(x-10,y0,str(25*k)+'%',9,'smoke',False,'r')
        path([[x,y0],[x+w,y0]],'qinghui',.55,'',False)
    step=w/8
    for i,u in enumerate(counts):
        v=u/3**i;cx=x+(i+.5)*step;top=floor-height*v
        if v:box(cx-step*.31,top,step*.62,height*v,'cangdai')
        text(cx,top-11,f'{v:.1%}',10,'mose',False,'c')
        text(cx,floor+15,str(i),10,'mose',False,'c')
def ribbon(points,color):
    write(r'\path[fill=js%s,draw=none] %s -- cycle;'%(color,' -- '.join(pt(*p) for p in points)))
folds=[e for e in source[0]['e'] if e[0]=='ribbon'][-5:]
svg=ET.Element("svg",{"xmlns":"http://www.w3.org/2000/svg","width":"512","height":"512","viewBox":"550 101 340 340"})
for _,pts,col in folds:
    ET.SubElement(svg,'polygon',fill='#'+rgb(col),points=' '.join('%s,%s'%tuple(p) for p in pts))
ET.ElementTree(svg).write('Jiesheng-Knot.svg',encoding='utf-8',xml_declaration=True)
notes=['# 结绳技术汇报版式样册 v0.5','每节对应同号幻灯片。分段时间供试讲参考。']
lines=[r"""\documentclass{article}
\usepackage[template=jiesheng,scheme=jiesheng]{ppt-slides}
\usetikzlibrary{arrows.meta}
\IfFontExistsTF{Consolas}{\setmonofont{Consolas}}{}

\hypersetup{pdftitle={结绳技术汇报版式样册},pdfauthor={Jiesheng Codec}}
\begin{document}"""]
for n,s in enumerate(source,1):
    notes.extend(['',f"## {n:02}  {s['title']}",'']+['- '+k for k in s['notes']]+['',s['src'],''])
    notes.extend(['['+f+'](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/'+f+')' for f in s['files']])
    if 'use' in s:
        notes.extend(['',s['use'],'','[参考布局原页]('+s['ref']+')'])
    write(r'\pdfbookmark[1]{%s}{pg%s}'%(escape(s['title']),n))
    write(r'\null\begin{textblock*}{960bp}(0bp,0bp)\noindent\begin{tikzpicture}[x=1bp,y=-1bp,inner sep=0pt,outer sep=0pt,line join=round]')
    write(r'\path[use as bounding box] (0,0) rectangle (960,540);')
    for kind,*args in s['e']:
        {'p':path,'t':text,'r':box,'tb':table,'ribbon':ribbon,'plot':plot}[kind](*args)
    write(r'\end{tikzpicture}\end{textblock*}')
    if n<len(source):write(r'\clearpage')
write(r'\end{document}')
Path('Jiesheng-Layouts-v0.5.tex').write_text('\n'.join(lines),encoding='utf8')
Path('speaker-notes-v0.5.md').write_text('\n'.join(notes),encoding='utf8')
if '--tex-only' not in sys.argv:
    for _ in range(2):
        subprocess.run(['xelatex','-no-shell-escape','-halt-on-error','-interaction=nonstopmode','Jiesheng-Layouts-v0.5.tex'],check=True)
