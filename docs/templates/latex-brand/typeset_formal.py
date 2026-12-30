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
    add(front)
    add(inline(lines[0][2:])+r'\par')
    for s in lines[2:]:add(r'{\small '+inline(s)+r'\par}')
    add(r'\JSfrontblock{'+t('版本与阅读说明','Edition and reading guide')+'}')
    add(t('正文保留原稿全部 16 节。摘要与本页导航为编排所加。原稿中的状态、PR 和审计结论按其日期理解。第 2 节中的 $c$ 为原文记号，勿据此推断当前公共 API。','All 16 sections follow the source. This abstract and navigation were added for this edition. Status, PRs and audits refer to the source date. The symbol $c$ in section 2 belongs to that revision and should not be used to infer the current public API.'))
    add(r'\par\smallskip{\small\JSlink{'+base+directory+name+'}{'+t('查看固定版本原稿','Open the source revision')+r'}\quad\texttt{'+rev+r'}\par}')
    add(r'\JSfrontblock{'+t('阅读路径','Reading paths')+'}')
    for topic,refs in [(t('规格与证明','Specification and proof'),[2,3,4]),(t('构造器与精化','Composition and refinement'),[5,6,7]),(t('审计与证据','Audits and evidence'),[11,14,16])]:
        add(r'{\small\textbf{'+topic+r'}\hfill '+r'\qquad '.join(r'\hyperref[sec:'+str(i)+r']{\JSlabel{\S\,'+str(i)+r'}\enspace '+t('第 ','p. ')+r'\pageref*{sec:'+str(i)+'}'+t(' 页','')+'}' for i in refs)+r'\par}')
    add(r'\JScontents\JSmainmatter')
    for n,title,block in zip(sections[::3],sections[1::3],sections[2::3]):
        add(r'\JSspecsection{'+n+'}{'+esc(title)+'}')
        a=[x.strip() for x in block.strip().splitlines() if x.strip()]
        while a:
            x=a.pop(0)
            if x.startswith('|'):
                head=[s.strip() for s in x.strip('|').split('|')]
                assert a.pop(0)=='|---|---|'
                add(r'\begingroup\JStablefont\ifJSregular\else\JSfont{9.5}{12.5}\tabcolsep=4pt\fi\setlength{\LTleft}{0pt}\setlength{\LTright}{0pt}')
                add(r'\begin{longtable}{P{\dimexpr9mm-2\tabcolsep\relax}P{44mm}P{\dimexpr\linewidth-53mm-4\tabcolsep\relax}}')
                h=r'\hline\rowcolor{jssuzhi}\JSth{ID}&\JSth{'+head[0]+r'}&\JSth{'+head[1]+r'}\\\hline'
                add(h+r'\endfirsthead')
                add(r'\multicolumn{3}{@{}l}{\JSth{T0–T8 '+t('证明义务（续）','continued')+r'}}\\'+h+r'\endhead')
                add(r'\multicolumn{3}{r@{}}{\JSminor '+t('下页续表','Continued on next page')+r'}\\\endfoot\endlastfoot')
                ids=[]
                while a and a[0].startswith('|'):
                    lab,val=[s.strip() for s in a.pop(0).strip('|').split('|')]
                    ti,desc=lab.split(' — ',1);ids.append(ti)
                    add(r'\JSrowpad\JSlabel{'+ti+r'}&\textbf{'+inline(desc)+'}&'+inline(val)+r'\strut\\[2pt]\hline')
                assert ids==['T'+str(i) for i in range(9)]
                add(r'\end{longtable}\endgroup')
            elif re.match(r'^\d+\. ',x) or x.startswith('- '):
                numbered=not x.startswith('- ')
                items=[x]
                while a and (re.match(r'^\d+\. ',a[0]) if numbered else a[0].startswith('- ')):items.append(a.pop(0))
                if len(items)==12:add(r'\begin{multicols}{2}')
                env='enumerate' if numbered else 'itemize'
                add(r'\begin{'+env+'}'+(r'[label=\textcolor{jschenzhe}{\arabic*.}]' if numbered else ''))
                for i,row in enumerate(items):
                    if numbered:assert int(row.split('.')[0])==i+1
                    add(r'\item '+inline(row.split(' ',1)[1]))
                add(r'\end{'+env+'}')
                if len(items)==12:add(r'\end{multicols}')
            else:add(inline(x)+(r'\par\nopagebreak[4]' if x.endswith(('：',':')) and a else r'\par'))
    add(r'\end{document}')
    tex='\n'.join(out)+'\n'
    assert tex.count(r'\href{')==len(re.findall(r'\[.+?\]\(.+?\)',src))
    (build/('formal.'+lang+'.tex')).write_text(tex)
    (build/('regular.'+lang+'.tex')).write_text(tex.replace(']{jiesheng-spec}',',regular]{jiesheng-spec}'))
    print(name,len(src),hashlib.sha256(src.encode()).hexdigest(),len(out))
for lang in ['zh-CN','en']:convert(lang)
