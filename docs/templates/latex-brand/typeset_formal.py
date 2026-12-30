"""Offline renderer for the pinned formal-verification Markdown pair."""
from pathlib import Path
import sys,re,posixpath,hashlib
root=Path(__file__).resolve().parent
srcdir=Path(sys.argv[1])
build=root/'build'/'specimen'
rev='9b825fa3c61c2a7cc7b39a11663bb8852c2178a5'
base='https://github.com/odango-chan/jiesheng-codec/blob/'+rev+'/'
directory='docs/verification/formal/'
def esc(s):
    if any(c in s for c in '\\{}$~^'):raise ValueError(s)
    return re.sub(r'([%#_&])',r'\\\1',s).replace(r'\_',r'\_\allowbreak{}').replace('⟦S⟧src',r'$⟦S⟧_{\rm src}$').replace('⟦D⟧plan',r'$⟦D⟧_{\rm plan}$').replace('→',r'$\rightarrow$').replace('↔',r'$\leftrightarrow$').replace('/',r'/\allowbreak{}')
def inline(s):
    def sub(k):
        if k.startswith('**'):return r'\textbf{'+esc(k[2:-2])+'}'
        if k.startswith('['):
            name,target=k[1:-1].split('](')
            ref=base+posixpath.normpath(directory+target)
            return r'\href{'+ref+r'}{\textcolor{jshaiqing}{'+esc(name)+'}}'
        return r'{\ttfamily\small '+esc(k[1:-1])+'}'
    last=0;out=''
    for m in re.finditer(r'\*\*.+?\*\*|\[.+?\]\(.+?\)|\x60[^\x60]*\x60',s):
        out+=esc(s[last:m.start()])+sub(m.group());last=m.end()
    return out+esc(s[last:])
def convert(lang):
    def t(a,b):return a if lang=='zh-CN' else b
    name='formal-verification'+t('.zh-CN','')+'.md'
    src=(srcdir/name).read_text()
    expected=t('14c7e4fb6d22bcb2cb2ba8f28e0649252809a8330d50abbcf5479fa5b05e0295',
               '890d784eb87493ed5bf9182d41f82df934eefe1f6c95740e97f4a8569f712ba7')
    if hashlib.sha256(src.rstrip().encode()).hexdigest()!=expected:
        raise ValueError('Source changed. Review date, summary, structure and revision before regenerating.')
    intro,*sections=re.split(r'(?m)^## (\d+)\. (.+?)\n',src)
    assert [int(a) for a in sections[::3]]==list(range(1,17))
    lines=[x.strip() for x in intro.splitlines() if x.strip()]
    assert len(lines)==6 and lines[0].startswith('> ') and lines[1].startswith('# ')
    front=(root/('formal-front.'+lang+'.tex')).read_text()
    assert lines[1][2:] in front
    out=[];add=out.append
    add(r'\documentclass[11pt]{article}')
    add(r'\usepackage['+t('zh','en')+']{jiesheng-spec}')
    add(front.replace(r'\begin{JSabstract}', r'\begin{JSabstract}'+t(r'\JSfont{11}{17}\parskip=5pt\settowidth{\parindent}{汉字}',r'\JSfont{10.5}{14.5}\parskip=3pt')))
    add(r'\begingroup\ifJSzh\JSfont{10.5}{16}\parskip=5pt\else\JSfont{10}{14}\parskip=3pt\fi')
    add(inline(lines[0][2:])+r'\par')
    for line in lines[2:]:
        add(r'{\small '+inline(line)+r'\par}')
    add(t('本报告保留原稿全部 16 节。审计与证明状态以原稿日期为准。第 2 节中的 $c$ 沿用该版记号，不代表当前公共接口。','All 16 sections preserve the source revision. The symbol $c$ in section 2 belongs to that revision.'))
    add(r'\par{\small\JSlink{'+base+directory+name+'}{'+t('查看原稿','View source')+r'}\quad\texttt{'+rev+r'}\par}\endgroup')
    add(r'\JSinlinecontents\JSmainmatter')
    for n,title,block in zip(sections[::3],sections[1::3],sections[2::3]):
        add(r'\JSspecsection{'+n+'}{'+esc(title)+'}')
        a=[x.strip() for x in block.strip().splitlines() if x.strip()]
        while a:
            x=a.pop(0)
            if x.startswith('|'):
                head=[s.strip() for s in x.strip('|').split('|')]
                assert a.pop(0)=='|---|---|'
                add(r'\begingroup\JStablefont\ifJSregular\else\ifJSzh\JSfont{9.25}{12}\else\JSfont{9}{11.8}\fi\tabcolsep=4pt\fi\JSwideLT')
                add(r'\begin{longtable}{P{\dimexpr9mm-2\tabcolsep\relax}P{44mm}P{\dimexpr\JSwidewidth-53mm-4\tabcolsep\relax}}')
                h=r'\hline\rowcolor{jssuzhi}\JSth{ID}&\JSth{'+head[0]+r'}&\JSth{'+head[1]+r'}\\\hline'
                add(h+r'\endfirsthead')
                add(r'\multicolumn{3}{@{}l}{\JSth{T0–T8 '+t('证明义务（续）','continued')+r'}}\\'+h+r'\endhead')
                add(r'\multicolumn{3}{r@{}}{\JSminor '+t('下页续表','Continued on next page')+r'}\\\endfoot\endlastfoot')
                ids=[]
                while a and a[0].startswith('|'):
                    lab,val=[s.strip() for s in a.pop(0).strip('|').split('|')]
                    ti,desc=lab.split(' — ',1);ids.append(ti)
                    add(r'\JSrowpad\JSlabel{'+ti+r'}&\textbf{'+inline(desc)+'}&'+inline(val)+r'\strut\\[1.5pt]\hline')
                assert ids==['T'+str(i) for i in range(9)]
                add(r'\end{longtable}\endgroup')
                if lang=='en':add(r'\Needspace{4\baselineskip}')
                add('')
            elif re.match(r'^\d+\. ',x) or x.startswith('- '):
                numbered=not x.startswith('- ')
                items=[x]
                while a and (re.match(r'^\d+\. ',a[0]) if numbered else a[0].startswith('- ')):items.append(a.pop(0))
                add(r'\begingroup\JSlistfont')
                symbols=(lang=='zh-CN' and n=='2' and len(items)==6)
                if symbols:add(r'\begin{JSwide}')
                if symbols or len(items)==12:add(r'\begin{multicols}{2}')
                env='enumerate' if numbered else 'itemize'
                add(r'\begin{'+env+'}'+(r'[label=\textcolor{jschenzhe}{\arabic*.}]' if numbered else ''))
                for i,row in enumerate(items):
                    if numbered:assert int(row.split('.')[0])==i+1
                    add(r'\item '+inline(row.split(' ',1)[1]))
                add(r'\end{'+env+'}')
                if symbols or len(items)==12:add(r'\end{multicols}')
                if symbols:add(r'\end{JSwide}')
                add(r'\endgroup')
                add('')
            else:add(inline(x)+(r'\par\nopagebreak[4]' if x.endswith(('：',':')) and a else r'\par'))
    add(r'\end{document}')
    tex='\n'.join(out)+'\n'
    assert tex.count(r'\href{')==len(re.findall(r'\[.+?\]\(.+?\)',src))
    (build/('formal.'+lang+'.tex')).write_text(tex)
    (build/('regular.'+lang+'.tex')).write_text(tex.replace(']{jiesheng-spec}',',regular]{jiesheng-spec}'))
    print(name,len(src),hashlib.sha256(src.encode()).hexdigest(),len(out))
for lang in ['zh-CN','en']:convert(lang)
