"""Make facing pages with vector artwork and clickable references."""
from pathlib import Path
import fitz
root=Path(__file__).resolve().parent/'build'
left,right=[fitz.open(root/file) for file in ('report.pdf','report.en.pdf')]
out=fitz.open()
w,h=left[0].rect.width,left[0].rect.height
assert len(left)==len(right)
for i in range(len(left)):
    page=out.new_page(width=2*w,height=h)
    for j,doc in enumerate((left,right)):
        page.show_pdf_page(fitz.Rect(j*w,0,(j+1)*w,h),doc,i)
    page.draw_line((w,0),(w,h),width=0.6,color=(0.73,0.81,0.78))
for i in range(len(out)):
    page=out[i]
    for j,doc in enumerate((left,right)):
        dx=j*w
        for link in doc[i].get_links():
            r=link['from']+ (dx,0,dx,0)
            if 'uri' in link:
                action=dict(kind=fitz.LINK_URI,uri=link['uri'])
            else:
                target=link['page']
                assert 0<=target<len(out)
                if 'nameddest' in link:
                    y=doc.resolve_link('#'+link['nameddest'])[2]
                else:
                    y=link['to'].y
                if link.get('nameddest','').startswith('figure.'):
                    y=0
                action=dict(kind=fitz.LINK_GOTO,page=target,to=fitz.Point(dx,max(0,y-24)))
            page.insert_link({'from':r,**action})
toc=[]
for (lv,a,m),(_,b,n) in zip(left.get_toc(),right.get_toc()):
    assert m==n
    if m>=5:
        b=b.partition(' ')[2]
    toc.append([lv,a+'  /  '+b,m])
out.set_toc(toc)
out.set_metadata({'title':'形式化模型与证明义务  /  Formal Model and Proof Obligations','author':'Jiesheng Codec','subject':'v1.5 · 中英对照 · Bilingual edition'})
out.save(root/'compare.pdf',garbage=4,deflate=True)
