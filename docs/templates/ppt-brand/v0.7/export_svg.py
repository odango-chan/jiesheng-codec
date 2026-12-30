"""Export from the same scene as the XeLaTeX renderer. Keep text as SVG text."""
import json, os, pathlib, math
import xml.etree.ElementTree as ET
from pathlib import Path
os.chdir(Path(__file__).parent)
theme=json.loads(Path('theme.json').read_text(encoding='utf8'))['palette']
def color(k):return '#'+theme[k]['hex'] if k else 'none'
def put(t,**kw):return ET.SubElement(root,t,{k.replace('_','-'):str(v) for k,v in kw.items()})
def text(x,y,z,f,c,b,a,face='',width=0):
    font='Consolas, monospace' if face in ('m','code') else 'Microsoft YaHei, Noto Sans CJK SC, sans-serif'
    q=put('text',x=x,y=y+.35*f,font_size=f,font_family=font,font_weight=700 if b else 400,text_anchor=dict(l='start',c='middle',r='end')[a],fill=color(c))
    q.text=z
def box(x,y,w,h,fill,stroke='',v=.65):
    put('rect',x=x,y=y,width=w,height=h,fill=color(fill),stroke=color(stroke),stroke_width=v)
def ribbon(points,c):
    put('polygon',points=' '.join('%g,%g'%tuple(pt) for pt in points),fill=color(c))
def path(points,c,v,end,dash):
    put('polyline',points=' '.join('%g,%g'%tuple(pt) for pt in points),stroke=color(c),stroke_width=v,stroke_dasharray='4 3' if dash else 'none',fill='none')
    if end:
        (x,y),(a,b)=points[-1],points[-2]
        angle=math.atan2(y-b,x-a)
        u,w=math.cos(angle),math.sin(angle)
        coords=[[x-5*u-2.4*w,y-5*w+2.4*u],[x,y],[x-5*u+2.4*w,y-5*w-2.4*u]]
        if end=='full': ribbon(coords,c)
        else:path(coords,c,1,'',False)
def plot(x,y,w,h,counts):
    x+=42;w-=54
    floor=y+h-23; height=h-52
    for k in range(6):
        y0=floor-height*k/5
        text(x-10,y0,str(5*k),9,'smoke',False,'r')
        path([[x,y0],[x+w,y0]],'qinghui',.55,'',False)
    step=w/5
    for i,u in enumerate(counts):
        v=u/25;cx=x+(i+.5)*step;top=floor-height*v
        if v:box(cx-step*.31,top,step*.62,height*v,'cangdai')
        text(cx,top-11,str(u),10,'mose',False,'c')
        text(cx,floor+15,['继承','角色','方向','暂留','放宽'][i],10,'mose',False,'c')

Path('svg').mkdir(exist_ok=True)
for n,s in enumerate(json.loads(Path('pages.json').read_text(encoding='utf8')),1):
    root=ET.Element('svg',xmlns='http://www.w3.org/2000/svg',viewBox='0 0 960 540',width='960pt',height='540pt')
    root.set('{http://www.w3.org/XML/1998/namespace}space','preserve')
    box(0,0,960,540,'white')
    for k,*args in s['e']:dict(r=box,ribbon=ribbon,t=text,p=path,plot=plot)[k](*args)
    target='Jiesheng-ProfilePlan-v0.7.svg'
    ET.ElementTree(root).write(target,encoding='utf-8',xml_declaration=True)
    assert len(ET.parse(target).findall('.//{*}text'))>30
    print(target)
