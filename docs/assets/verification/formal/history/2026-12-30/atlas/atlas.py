from pathlib import Path
from html import escape as esc
from PIL import ImageFont
import re,json,zipfile,os
D=Path("Atlas")
for p in [D,D/"svg",D/"tikz"]:p.mkdir(exist_ok=True)
logo=[["789581",[[784.269,39.587],[781.66,32.236],[779.098,31.327],[781.707,38.678]]],["789581",[[780.311,28.433],[780.33,28.486],[786.106,29.449],[786.234,29.462],[786.352,29.458],[786.458,29.436],[786.55,29.396],[786.627,29.34],[786.688,29.267],[786.732,29.179],[786.759,29.077],[786.768,28.963],[786.76,28.837],[786.733,28.701],[786.69,28.558],[786.336,27.561],[783.774,26.652],[783.755,26.599],[777.979,25.636],[777.85,25.622],[777.732,25.627],[777.627,25.649],[777.535,25.688],[777.458,25.745],[777.397,25.817],[777.353,25.905],[777.326,26.007],[777.317,26.122],[777.325,26.248],[777.351,26.383],[777.395,26.527],[777.749,27.524]]],["789581",[[784.986,23.758],[782.378,16.406],[779.816,15.497],[782.424,22.848]]],["344F4A",[[770.906,27.878],[783.058,32.19],[783.201,32.233],[783.337,32.26],[783.463,32.268],[783.577,32.259],[783.679,32.232],[783.767,32.188],[783.84,32.127],[783.896,32.05],[783.936,31.958],[783.958,31.852],[783.962,31.735],[783.949,31.606],[783.619,29.63],[781.091,29.208],[781.099,29.255],[769.997,25.316]]],["344F4A",[[782.994,25.876],[782.986,25.83],[794.087,29.769],[793.178,27.207],[781.027,22.895],[780.884,22.851],[780.748,22.825],[780.622,22.817],[780.507,22.826],[780.405,22.853],[780.318,22.897],[780.245,22.958],[780.189,23.035],[780.149,23.127],[780.127,23.232],[780.123,23.35],[780.136,23.479],[780.465,25.455]]]]
W='FFFFFF'; K='292E2B'; G='344F4A'; T='789581'; B='225D75'; S='5C6C65'; H='A5B9A5'; L='D5DCD3'; P='FAF9F3'; M='F3F1E8'; C='EAF1F4'; F='EDF2EE'; E='915531'
font=ImageFont.truetype(r'C:\Windows\Fonts\msyh.ttc',100)
pages=[];warnings=[]
def wide(t,s):return font.getlength(t)*s/100
def tex(t):
 return ''.join({'&':r'\&','%':r'\%','#':r'\#','_':r'\_','→':r'$\rightarrow$','⇒':r'$\Rightarrow$','∈':r'$\in$','∃':r'$\exists$','∀':r'$\forall$','∧':r'$\wedge$','⊆':r'$\subseteq$','≠':r'$\ne$','∅':r'$\varnothing$','⋂':r'$\bigcap$','∩':r'$\cap$','∪':r'$\cup$','∣':'|','≤':r'$\le$','≥':r'$\ge$','Γ':r'$\Gamma$','π':r'$\pi$','σ':r'$\sigma$','×':r'$\times$','¬':r'$\neg$','⇔':r'$\Leftrightarrow$'}.get(c,c) for c in t)
def point(x,y):return '(%g,%g)'%(x,y)
def pg(no,ax,tag,title,lead,res,why,risk):
 global n,sv,tz,hit
 n=no;sv=[];tz=[];hit=[]
 pages.append(dict(no=n,ax=ax,tag=tag,title=title,lead=lead,res=res,why=why,risk=risk,sv=sv,tz=tz,hit=hit))
 rect(0,0,960,480,W,None)
 for col,pts in logo:poly(pts,col)
 txt(26,27,title,20,G,'start',True,713)
 txt(934,27,f'结绳   /   {ax}    ·    {no:02}',10,G,'end',True,154)
 ln(26,51,934,51,H,.9)
 txt(26,70,lead,10.5,K,'start',False,905)
 rect(26,420,908,35,F,H)
 txt(40,437.5,'要证' if n not in [0,3,16] else '核验',10,G,'start',True)
 txt(88,437.5,res,10,G,'start',False,830)
 txt(26,468,'JIESHENG    /    Codec 验证方案     ·     讨论稿     ·     2026-12-30',7.5,S,'start')
 txt(934,468,'讨论中的证明目标，尚未完成机器证明',7.5,S,'end')
def txt(x,y,t,s=9,c=K,a='middle',bold=False,mw=None):
 if mw and wide(t,s)>mw-1:
  s=min(s,round((mw-2)*100/font.getlength(t),2))
  if s<7.45:warnings.append((n,t,s))
 anc={'middle':'center','start':'west','end':'east'}[a]
 sv.append(f'<text x="{x:g}" y="{y+s*.35:g}" text-anchor="{a}" fill="#{c}" font-size="{s}" font-weight="{700 if bold else 400}">{esc(t)}</text>')
 tz.append(r'\node[anchor=%s,text=jc%s] at %s {\fontsize{%gbp}{%gbp}\selectfont%s %s};'%(anc,c,point(x,y),s,1.3*s,r'\bfseries' if bold else '',tex(t)))
def rect(x,y,w,h,f=W,b=H,st=.7):
 sv.append(f'<rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}" fill="{("#"+f) if f else "none"}" stroke="{("#"+b) if b else "none"}" stroke-width="{st}"/>')
 tz.append(r'\path[fill=%s,draw=%s,line width=%gbp] %s rectangle %s;'%('jc'+f if f else 'none','jc'+b if b else 'none',st,point(x,y),point(x+w,y+h)))
def poly(pts,c):
 sv.append('<polygon points="'+' '.join('%g,%g'%(x,y) for x,y in pts)+f'" fill="#{c}"/>')
 tz.append('\\path[fill=jc'+c+'] '+' -- '.join(point(*p) for p in pts)+' -- cycle;')
def route(*pts,c=G,st=.9,arr=True):
 pts=list(pts);x,y=pts[-1];u,v=pts[-2]
 if arr:
  dx=(x>u)-(x<u);dy=(y>v)-(y<v)
  if dx*dy!=0 or dx==dy: warnings.append((n,'arrow',pts))
  pts[-1]=(x-dx*2.8,y-dy*2.8)
  poly([(x,y),(x-dx*5-dy*2.4,y-dy*5+dx*2.4),(x-dx*3.7,y-dy*3.7),(x-dx*5+dy*2.4,y-dy*5-dx*2.4)],c)
 sv.append('<polyline points="'+' '.join('%g,%g'%(xx,yy) for xx,yy in pts)+f'" fill="none" stroke="#{c}" stroke-width="{st}"/>')
 tz.append('\\draw[draw=jc'+c+',line width='+str(st)+'bp] '+' -- '.join(point(*p) for p in pts)+';')
def ln(x,y,r,b,c=H,st=.65):route((x,y),(r,b),c=c,st=st,arr=False)
def ar(x,y,r,b,c=G,st=.9):route((x,y),(r,b),c=c,st=st)
def node(x,y,w,h,t,f=W,b=T,s=9.4,c=G,idx=None):
 rect(x,y,w,h,f,b,.75)
 ls=t.split('|'); step=min(16,(h-2)/len(ls))
 for i,line in enumerate(ls):txt(x+w/2,y+h/2+(i-(len(ls)-1)/2)*step,line,s if i==0 else s-.5,c if i==0 else S,mw=w-9)
 if idx!=None:hit.append((x,y,w,h,idx))
def panel(x,y,w,h,t,blue=False):
 rect(x,y,w,h,C if blue else P,H)
 txt(x+12,y+15,t,10.1,B if blue else G,'start',True,w-24)
 ln(x+12,y+29,x+w-12,y+29,L)
def chain(x,y,w,h,labels,highlight=-1,sz=9.4,gap=22):
 if isinstance(labels,str):labels=labels.split('/')
 u=(w-gap*(len(labels)-1))/len(labels)
 for i,l in enumerate(labels):
  xx=x+i*(u+gap)
  node(xx,y,u,h,l,C if highlight==i else W,B if highlight==i else T,sz,B if highlight==i else G)
  if i:ar(xx-gap,y+h/2,xx,y+h/2)
def cap(x,y,t,c=S,s=8.4):txt(x,y,t,s,c)
def rows(x,y,w,h,labels,cols=None,sz=9.1):
 vals=[z.split('/') for z in labels];cols=cols or [1/len(vals[0])]*len(vals[0]);assert abs(sum(cols)-1)<1e-6
 for i,vs in enumerate(vals):
  xx=x;assert len(vs)==len(cols),(n,vs)
  for j,v in enumerate(vs):
   ww=cols[j]*w
   rect(xx,y+i*h,ww,h,(F if j==0 else C) if i==0 else W,L,.5)
   for k,t in enumerate(v.split('|')):txt(xx+ww/2,y+(i+.5)*h+(k-(len(v.split('|'))-1)/2)*13,t,sz if i else sz+.2,G if j==0 else (B if not i else K),mw=ww-9)
   xx+=ww
def lane(y,tag,items,mark=1):
 txt(28,y+21,tag,10,G,'start',True,104)
 chain(142,y,792,42,items,mark)
def merge(xs,y,tx,ty):
 m=(y+ty)/2
 for x in xs:ln(x,y,x,m,G,.8)
 ln(min(xs+[tx]),m,max(xs+[tx]),m,G,.8)
 ar(tx,m,tx,ty)
def fork(x,y,xs,ty):
 m=(y+ty)/2
 ln(x,y,x,m,G,.8);ln(min(xs+[x]),m,max(xs+[x]),m,G,.8)
 for t in xs:ar(t,m,t,ty)
def vstack(x,y,w,labels,h=38,gap=18):
 for i,l in enumerate(labels):
  yy=y+i*(h+gap)
  if i:ar(x+w/2,yy-gap,x+w/2,yy)
  node(x,yy,w,h,l)
def trio(titles,lists):
 for i,t in enumerate(titles):
  x=26+i*312
  panel(x,94,284,254,t,i==1)
  vstack(x+19,137,246,lists[i],45,27)
  if i==1:ar(x-28,303,x,303)
  if i==2:ar(x,303,x-28,303)
def strip(t,y=382,c=G):
 rect(26,y-17,908,34,W,H);txt(480,y,t,10,c,mw=887)

pg(0,'A0–A8','总图','结绳 Codec 的正确性如何逐层建立？','先独立确定协议要求和声明含义，再核验同一份声明与实际交付。箭头从前提指向结论，网页版可点击阶段进入详图。','A4 核验的声明必须与制品使用的声明一致。版本、方向、输入域、预算及委托假设也须一致。','总图只保留 #35 的 12 条依赖。A0、A1 提供独立规格，A2、A3 提供源模型及其组合语义。A4 聚合逻辑证明，A5 至 A8 追踪到运行时与具体制品。','图号是讨论稿目录。A0–A8 沿用定稿，T0–T8 继续表示定理族。人工假设、机器目标与实测证据要分别报告。')
for x,lab in [(26,'协议依据'),(287,'声明及符合性'),(646,'组合与交付')]:txt(x,100,lab,10,S,'start')
node(26,116,210,63,'A0   协议要求提取|逐节清点、引用闭包、人工裁决',P,T,10,G,3)
node(26,243,210,79,'A1   独立协议规格 Γ|收发输入、有效规则、允许结果|人工核对与机器检查',P,T,10,G,4)
ar(131,179,131,243);cap(175,210,'确认条款与边界')
node(287,116,291,63,'A2   声明解释|固定语言版本，独立解释源声明 S',W,T,10,G,5)
node(646,116,288,63,'A3   组合语义|子项合同与前提推出父项保证',W,T,10,G,6)
rect(287,243,291,102,C,B,1)
hit.append((287,243,291,32,9))
txt(432.5,260,'A4   同一份声明的全域符合性',11,B)
for j,(t,ix) in enumerate([('映射|07',7),('生成|08',8),('合成|09',9),('表达力|10',10)]):
 node(296+70*j,277,62,37,t,W,B,8.8,B,ix)
cap(432.5,330,'任意输入、每种表示、全部结果',B)
ar(236,282,287,282)
ar(369,179,369,243);cap(327,213,'声明含义')
route((670,179),(670,222),(505,222),(505,243));cap(557,234,'前提与保证')
ln(664,191,676,191,W,5)
route((553,179),(553,191),(730,191),(730,213));ar(834,179,834,213)
for i,(t,ix) in enumerate([('A5   解析、静态核验与准入',11),('A6   编译前后可观察等价',12),('A7   抽象执行与 Rust 精化',13),('A8   Python 绑定与交付验证',14)]):
 node(693,213+i*42,216,30,t,P if i==3 else W,T,9.6,G,ix)
 if i:ar(801,201+i*42,801,213+i*42)
route((925,179),(925,270),(909,270))
ar(433,345,433,382);route((801,369),(801,382))
node(26,382,908,25,'指定范围的交付结论     ·     A4 声明符合协议     ＋     A5–A8 交付满足声明合同     →     详见 15',F,T,10,G,15)
pg(1,'总目标','顶层定理','把“正确”拆成三个可独立核验的主张','固定协议范围 Γ、语言版本 L、实际源文件 s、独立解释 S 和交付版本。任何一项变化都要核对受影响的结论。','表达能力以实际合法声明为见证。交付保证另须证明该声明确实受支持，并贯通加载、执行及制品。','A4 首先验证指定的候选。存在性引入只能使用同一份已经通过核验的声明。A5–A8 不得反过来用运行成功决定协议域。','即使加载器忠实执行一个漏掉消息的 Schema，也无法推出协议符合性。反过来，一份可表达全部要求的 Schema 也可能暂时无法加载。')
node(284,95,392,34,'冻结 Γ、L、编码规则、表示约定及制品身份',F)
fork(480,129,[235,725],155)
node(36,155,398,48,'语义目标   A0–A4|实际源 s 良构，解释为 S，且 S 符合 Γ',C,B)
node(526,155,398,48,'交付目标   A5–A8|同一源可加载，计划等价，执行精化，绑定保持观察')
fork(235,203,[120,350],236)
node(26,236,188,55,'语言表达完备性|存在这样的合法源 s',P)
node(244,236,212,55,'实例符合性|核对每个入口和每个适用输入',C,B)
node(526,236,398,55,'支持范围与工程证据|制品身份、预算可达性、平台和委托假设')
ar(725,203,725,236)
merge([350,725],291,540,321)
node(244,321,590,40,'有条件的交付结论   ·   只产生允许的结果，在充足预算下履行全部必需行为',F)
strip('存在性结论只覆盖经评审的协议范围。它不能自动推广到其他版本、协议或工具链。',390)
pg(2,'公共','对象与边界','哪些定义可以共用，哪些结论必须独立得到？','两侧共用字节、结构值、区域、错误和观察单位。协议要求由条文决定，声明行为只由语言规则决定。','固定 Γ 后改错 S，协议侧的输入、条件和预期保持不变。改变比较方法需要重新核验映射。','记 s 为实际源文件及导入，S 为独立解释的源模型，P 为指定的运行时 Profile，D 为计划。实际 DescriptorSet 的读取与工件身份放在 A5 核验。','若复用同一段未经核验的转换程序来生成协议预期和候选声明，双方可能同时漏掉一个选择器。此时一致不代表忠实。')
trio(['协议侧   /   A0–A1','允许共用的数学对象','声明侧   /   A2–A3'],[['规范、引用与版本|确定责任和观察要求','Γ 与输入域|不读取候选 Schema','Allow   协议允许集|处理例外后取交集'],['有界字节串、值、方向|存在性、顺序、实例身份','输入关系 M 与结果投影 π|先绑定，再核验保真','A4 对照|按同一观察及单位核验'],['实际源及显式选项|按语言规则解释','源模型 S|不依赖实际加载器','Out   声明全部结果|不按协议预期预先筛选']])
strip('信任边界    人工负责原文解释；机器核验形式化后的命题；未验证的委托和工具链须逐项列明。'.replace('；','。'))
pg(3,'A0','协议输入','怎样从标准出发建立需求全集？','以 NAS 为例，固定版本、方向、入口和公共 Codec 职责。现有 Schema 的引用数量仅作交叉核对。','每项裁决有来源，每条相关原文有去向。未决项阻断受影响结论。自然语言提取完整、解释忠实仍是人工前提。','沿适用引用按版本、条款与条件去重。循环引用保留边，直到没有新增条款。独立评审目录、过程条款、表注、附录和跨规范依赖。','反查 Schema 已有引用只能发现已知来源。若标准新增一条尚未进入 Schema 的接收义务，反查无法发现它。')
for i,t in enumerate(['TS 24.501','TS 24.007']):
 x=26+141*i
 rect(x,100,120,43,P,T);rect(x,100,5,43,G,None);ln(x+9,138,x+114,138,T)
 txt(x+63,120,t,11,G)
merge([86,227],143,156,165)
node(26,165,260,40,'按目录逐节核对')
fork(156,205,[86,226],226)
node(26,226,120,43,'消息表与 IE|TV、TLV、共享位…')
node(166,226,120,43,'表注与例外|附录及相关过程')
merge([86,226],269,156,296)
node(26,296,260,43,'条款清单   ·   带版本与适用条件',F)
route((286,317),(308,317),(308,130),(332,130))
node(332,102,245,56,'沿条款追踪引用|同一 TS、其他 TS、RFC…',C,B)
ar(454,158,454,187)
node(332,187,245,42,'有新增的适用条款吗？')
route((577,208),(605,208),(605,130),(577,130));cap(615,168,'有')
ar(454,229,454,274);cap(467,251,'无')
node(332,274,245,65,'双向复核|条款查去向，需求查出处|另查断链、重复、矛盾',F)
for j,t in enumerate(['本层负责 → A1','外部委托 → 接口与假设','有依据排除 → 记录边界','待裁决 → 保留缺口']):
 node(673,98+j*66,261,42,t,P if j==3 else W,T)
 ar(647,119+66*j,673,119+66*j)
ln(647,119,647,317,G);ln(577,307,647,307,G)
strip('引用闭包解决“是否还有新引用”。独立评审解决“是否漏读条款、误判范围或遗漏例外”。')

pg(4,'A1','独立规格','多条协议要求怎样约束同一个结果？','从人工裁决提取适用条件和允许观察。每条约束保留来源，协议输入不依赖候选声明能否成功。','本层每个输入都有生效规则、共同允许的结果，以及只依赖可见事实的可行处置。每条必需规则核实可达性。','先将候选输入分成本层、外部、未规定、有据排除与待裁决。再把本层输入 I 中由源模型负责的部分固定为 J。其余接口处置在 A8 另证。','示例中首位为 0 必须接受，次位为 0 必须拒绝。00 暴露冲突，11 暴露无规则命中。命中一条规则也无法保证人工没有漏录另一条。')
chain(26,96,908,42,['条款及裁决|方向、角色、范围','独立输入域|正常、拒绝、恢复','生效规则集 E(u)|优先级、例外','允许结果 Allow(u)|同一观察满足所有生效规则'],2)
panel(26,160,413,196,'联合检查示例    /    两条条件均须考虑')
rows(39,201,387,27,['首两位/接受义务/拒绝义务/判定','00/生效/生效/交集为空','01/生效/未生效/必须接受','10/未生效/生效/必须拒绝','11/未生效/未生效/需要补充裁决'],[.18,.24,.24,.34])
panel(461,160,473,196,'A1 必须分别回答的三个问题',True)
for i,(lab,x,y) in enumerate([('覆盖','E(u) 非空','无命中时查归属，不能自动放行'),('一致','允许集合的交集非空','单项有解不保证联合有解'),('可实现','存在统一策略，按可见历史决策并能继续','不能靠未来信息或未提供的 Context')]):
 yy=202+i*50
 node(474,yy,60,36,lab);ar(534,yy+18,552,yy+18);node(552,yy,368,36,x+'|'+y)
strip('真正的核验对象是任意输入 u 的所有生效约束。分组可以简化推导，未用于分组的条件仍须保留。')
pg(5,'A2','声明解释','抽象结构能否写成真实的 Schema？','固定语言版本、导入闭包、类型和选项。独立解释源文件，检查每种承诺给作者的构造及其合法组合。','实际候选须有真实源 s 且解释为 S。抽象模型能表达某项行为，仍须证明它能由所声明的语言写出。','唯一解释允许多个等价拼写。反方向只对承诺开放给作者的构造及组合给出写法。内部优化节点不强求对应公开语法。','假设 BITS 是已导入的位宽选项。字段号 1 不代表位宽或线缆偏移。实际 DescriptorSet 若丢失 BITS，归 A5 的工件对应义务。')
lane(96,'正向解释',['源 s 与导入','解析名称、类型与选项','检查默认与覆盖顺序','唯一源模型 S'],3)
lane(158,'反向可写',['承诺的合法组合','构造源文件 s','按同一规则解释','恢复原组合的含义'],1)
panel(26,226,908,127,'同一字段分属三项不同的证明')
node(43,275,242,49,'uint32 code = 1 [(BITS) = 3];|假定 BITS 已正确导入',W,B)
ar(285,299,314,299)
node(314,275,157,49,'A2    声明含义|字段 1 为 3 位无符号数',C,B)
route((471,299),(490,299),(490,264),(815,264),(815,277))
ar(601,264,601,277)
node(506,277,190,45,'A3    源行为|区域充足时读 3 位，值为 0–7')
node(716,277,198,45,'A5    实际准入|核对实际选项是否保真')
strip('即使三项都成立，若协议要求这个位置占 4 位，A4 仍须指出声明与协议不符。')
pg(6,'A3','结构归纳','局部合同怎样推到完整消息？','对 A2 的源结构做归纳。每条规则同时说明适用前提、允许的全部出口和必须存在的处置。运行时检查传到后续层。','每个实际使用位置都能给出子项证明和连接前提时，才可用父项定理。产出根节点的行为关系及其明确假设。','归纳假设应量化合法入口状态、父区域、已知事实及使用参数。前驱的每个可继续出口须满足后继入口。失败可以传播或按规则恢复，不能默认后继总能继续。','结构高度解决有限嵌套。重复、递归及依赖环另需递减度量或有界决策证据。共享类型可以共用定理，不同位置的前提须逐处核验。')
node(26,177,143,85,'基本字段与子项|值、位序、精确边界|拒绝、恢复和代价',P)
rows(201,95,557,34,['组合规则/待证明的连接前提/父项获得的保证','SEQUENCE/出口对上下一入口，位归属兼容/顺序、环境和终点保持','CHOICE/选择依据已知，含未知或歧义处置/分支正确或按约定拒绝','SEQUENCE OF/初始不变量、归纳步、递减度量/次数正确、边界保持、终止','条件与跨项约束/先决事实可得，延迟断言在提交前完成/存在性和联合约束成立','嵌套、委托/子区、父作用域、委托合同与错误映射/不越界，退出后恢复父状态','分派等其他构造/逐种确认语义与所有出口/未覆盖的构造保留为缺口'],[.23,.42,.35],8.7)
node(788,177,146,85,'组合合同|成功、拒绝、恢复|保留信息与成本',C,B)
ar(169,219,201,219);ar(758,219,788,219)
route((861,262),(861,358),(98,358),(98,262),c=B)
cap(480,345,'已证子结构的合同可用于更大的父结构',B,9.4)
cap(480,393,'重复的归纳步还要覆盖零次、提前失败、非法尾部以及正常退出。',G,9.6)
pg(7,'A4','语义映射','协议与 Schema 用不同表示，如何避免漏项？','先固定输入对应 M 和结果投影 π。M 包括所有约定别名，π 保留要求区分的每项观察。加载成功不能缩小协议域。','每个协议必需请求都有表示，每个范围内的源请求有依据。比较覆盖全部表示的每个结果，不得在映射中代做编解码。','解码保持同一字节串、起点、上界和单位。编码保留缺席、显式零及调用者选择。若两个协议输入共用一种源表示，结果须同时满足两者要求。','若某入口在进入源模型前就应拒绝，须由 Γ 预先确定责任，A8 再核实真实接口。不能以预拒绝为由删除必需的可表示值。')
panel(26,98,213,237,'协议输入 J')
panel(293,98,181,237,'源输入 V',True)
panel(530,98,174,237,'源结果 Out')
panel(757,98,177,237,'允许结果 Allow',True)
for y,t in [(168,'u    同一个请求'),(254,'u′    另一项请求')]:node(44,y-17,177,34,t)
for y,v in [(150,'v₁    正式表示'),(201,'v₂    等价别名'),(254,'v₃    另一表示')]:
 node(307,y-13,153,26,v.replace('₁','1').replace('₂','2').replace('₃','3'))
 node(544,y-13,146,26,'全部成功、恢复或拒绝',W,T,8.5)
 ar(460,y,544,y);ar(690,y,770,y,B)
route((221,168),(262,168),(262,150),(307,150));route((262,168),(262,201),(307,201));ar(221,254,307,254)
node(770,137,151,77,'同一输入的允许集|两种表示均须满足|全部生效要求',W,B)
node(770,241,151,26,'u′ 的允许集',W,B)
for x,t in [(266,'M'),(502,'S'),(730,'π')]:cap(x,128,t,B,10)
ar(460,302,44,302);rect(127,290,252,23,P,None);txt(253,302,'反查所有范围内源请求的协议依据',9,G)
strip('须排除    无表示的协议请求    /    无结果的源表示    /    未获准的任一结果    /    无依据的额外入口')

pg(8,'A1–A4','义务生成','从顶层命题生成义务，怎样防止漏项？','先独立固定目标，再沿协议范围和源声明两侧展开。每次分解都保留一条“全部子命题推出父命题”的核验规则。','通过核验的子证明可以重新构造原始目标。若遗漏分支或条件且无等效证明，父命题必须保持未决。','建议让生成器交付目标、分解依据和可重建的证明。每项记录父目标、精确范围、方向、路径条件、实际参数、依赖与结论。生成器可不受信任，最终核验原命题及其前提。','只按 Schema 遍历会遗漏整条未声明的消息。只按协议清单遍历会漏查未授权的源端行为。两侧的根集合必须独立，不能用生成出的子清单反推原目标。')
node(246,95,468,34,'锁定原命题    Γ、语言版本、源 s 与 S、M、π、方向及假设',C,B)
fork(480,129,[163,480,797],154)
for x,t,ls in [(26,'协议侧   A1',['全部入口与方向|包括委托边界和异常处置','对任意协议输入 u|保留所有生效条件及例外','检查要求覆盖与联合一致性']),(343,'声明侧   A2–A3',['合法源的全部使用位置|共享类型按使用参数实例化','匹配构造定理，展开所有出口|成功、拒绝、恢复和依赖','反查额外路径与未解释限制']),(660,'跨域核对   A4',['对每个 u 展开全部对应 v|另查反向覆盖和投影保真','对每种表示推导非空性|对每种结果证明全部要求','条件无法化简时保留原义务'])]:
 panel(x,154,274,171,t,x==660)
 vstack(x+13,191,248,ls,32,14)
merge([163,480,797],325,480,346)
node(144,346,672,27,'逐个父目标核对分解规则    ·    归纳假设、分支覆盖、入口前提、所有出口均须有证据',F)
cap(480,396,'未匹配构造、无依据的剪枝、超时或缺失证明    →    返回未决，并列出受影响的根目标',E,9.6)
pg(9,'A4','充分性定理','局部证明如何严格推出整体符合性？','固定同一 Γ、S、M、π。在任一方向对任意源层负责的协议输入 u 推导。对任意表示和结果共用同一组条件，不能逐条更换见证。','对每个分解节点验证“子目标全成立 ⇒ 父目标成立”，沿有限证明树回到原目标。递归边必须引用有依据的归纳假设。','任取 u 后取任意对应表示 v，再取任意 y 属于 Out(v)。对每条生效规则证明同一个 π(y) 满足该规则，因此它属于所有允许集的交集。再解除任取量词，对两种方向和全部入口成立。','只证明结果包含会放过空集。只证明每条要求都能各找一个结果，会放过没有共同结果的矛盾。若用近似集合，上界可证无越权，非空还需要真实推导或有保证的下界。')
for i,(t,b) in enumerate([('A1    生效要求','按优先级和例外确定 E(u)|协议独立给出每条约束'),('A2–A3    实际行为','固定 S，核准每处前提|推导 Out(v) 的所有出口'),('A4    表示保障','M 保真且反向覆盖|π 对所有结果有定义')]):
 x=26+i*312;node(x,96,284,51,t+'|'+b,C if i==1 else P,B if i==1 else H,9.7)
merge([168,480,792],147,480,169)
node(259,169,442,30,'任意方向 d，任意 u ∈ J(d)，逐一验证三个条件',F)
fork(480,199,[168,480,792],220)
for i,(a,b,c) in enumerate([('存在表示','M(u) ≠ ∅','排除声明漏写了必需输入'),('每个表示都有结果','∀ v ∈ M(u)   Out(v) ≠ ∅','排除没有推导却声称安全'),('每个结果满足全部要求','∀ v ∈ M(u)  ∀ i ∈ E(u)  π[Out(v)] ⊆ Allowed(i,u)','同一 v 的所有结果都须通过')]):
 x=26+i*312;node(x,220,284,59,a+'|'+b+'|'+c,W,B,9.6)
merge([168,480,792],279,480,300)
node(150,300,660,39,'对任意 v 得到非空结果，且 π[Out(v)] 包含于全部生效规则允许集的交集|再对 u、方向与入口作全称推广',C,B)
ar(480,339,480,359)
node(150,359,660,40,'合并 MapOK、Reverse、接口责任与范围证据    →    Conforms(S, Γ)|编译、执行预算和具体制品另行证明')
pg(10,'A4','表达完备性','为什么同一份合法声明就足以证明语言够用？','先确定协议范围与可观察差异。给出一份能实际写出的合法源，再验证它满足整个范围的联合要求。','固定的合法源是存在性见证。结论限于已核验语言、编码规则及协议范围。某个候选失败只能排除该候选。','表达力由实例符合性直接推出。需另证 M 和 π 仅转换表示，不能让 Python 代做选择、编码或恢复。不得把所有责任推给接口，使源端主张空泛成立。','同名 ASN.1 构造不保证线上编码相同。对 PFCP 和 NGAP 必须重建协议输入与裁决，核对编码规则、语义映射及全部使用前提。')
panel(26,96,405,142,'只能说明各项可写')
panel(457,96,477,142,'可作为表达完备性的见证',True)
for j,z in enumerate(['长度与计数','选择与条件','拒绝与恢复']):
 yy=135+33*j;node(53,yy,110,23,'声明 S'+str(j+1));ar(163,yy+11.5,234,yy+11.5);node(234,yy,165,23,z)
 node(677,yy,174,23,z);ar(643,yy+11.5,677,yy+11.5)
node(484,148,122,60,'同一份源 s|同一表示约定',W,B)
ln(606,178,643,178,G);ln(643,146.5,643,212.5,G)
ln(866,146.5,866,212.5,B)
for y in [146.5,179.5,212.5]:ln(851,y,866,y,B)
ar(866,179.5,876,179.5,B);node(876,153,47,51,'同时|满足',F,T)
rows(26,254,908,37,['范围/可复用的通用性质/需要重新建立的证据','NAS/位域、顺序、选择、定界/共享字节、IE 外框、收发差异、异常恢复','PFCP/嵌套、重复、作用域/分组 IE 的长度、同类 IE 重数和父作用域恢复','NGAP/抽象值、选择、列表/APER 对齐、扩展位、对象集和开放类型映射'],[.16,.31,.53])


pg(11,'A5','解析与准入','声明经过工具链后，加载器实际读到了什么？','A2 提供独立解释，A3 提供静态前提。核对源码、导入、生成工件和实际读取，并把依赖报文的检查留到运行时。','受支持的良构声明在预算充足时必须通过。非法或不支持项按约定阶段拒绝，失败不发布部分计划。','源码工具、工件、加载器分别承担各自阶段能识别的错误。若只接收 DescriptorSet 且无来源证据，保证范围限于该工件。','若生成选项已丢失，剩余字节又恰好构成另一份合法工件，加载器无法凭空识别原意。必须在源码到工件的核对中发现偏差。')
lane(100,'独立依据',['源文件与导入','A2 解释','预期类型、选项与存在性','源模型 S'],3)
lane(190,'实际工具',['.proto','编译器与版本','DescriptorSet','解析得到的模型'],2)
for xx in [637,843]:ar(xx,142,xx,190,B)
cap(695,166,'选项保真',B);cap(883,166,'语义对应',B)
route((843,232),(843,255),(481,255),(481,270))
node(328,270,306,37,'A3 静态前提与语言支持范围',C,B)
fork(481,307,[163,480,797],335)
for i,t in enumerate(['合法且受支持|进入 A6，保留运行时检查','声明矛盾或引用无效|在可识别的阶段拒绝','缺少必需语义或能力|明确报告不支持']):
 node(26+317*i,335,274,57,t,P if i>0 else F)
pg(12,'A6','编译保持','从源模型到执行计划，哪些选择必须保留？','逐步比较允许的完整观察关系，分别核验编码与解码。相同的执行结果无法代替每一步双向保持的证明。','S、IR、计划和优化结果逐步等价。所有可观察错误、消费边界、恢复效果、必需元数据和约定成本均须按合同保持。','对每一步变换分别证明前向和反向包含。若使用中间表示之间的状态对应，另证可达状态和表示映射充分。局部等价经传递得到全链路等价。','假设同一请求允许编码甲或乙。若编译后只允许甲，计划依旧安全，但反向包含失败。A7 在获授权时决定具体选择。')
for j,t in enumerate(['独立源模型 S','CoreSyntax IR','ProfilePlan','优化后的计划']):
 x=26+237*j;node(x,113,197,68,t+'|成功、拒绝、恢复、代价',C if j in [1,2] else W,T)
 if j:ar(x-40,137,x,137);ar(x,158,x-40,158,B)
cap(480,199,'每条双向箭头都需要两条包含证明',B,9.5)
rows(26,220,908,35,['核验项目/必须保持/可发现的错误','允许选择/同一请求的全部允许结果/将可选的甲、乙提前收缩为甲','运行时检查/位置、条件、错误和首错次序/合并检查后换了首个错误','资源观察/合同定义的成本与预算前缀/提前扣费导致失败位置变化','结构与交接/值、存在性、重数、作用域和委托效果/共享子计划覆盖了某个使用位置的参数'],[.19,.4,.41])
pg(13,'A7','执行精化','Rust 如何在获准的选择中执行并终止？','先固定策略 σ、计划、环境和计费版本，再对每次调用证明。选择只能使用当时可见的信息，并保留合规的后续路径。','对所有支持预算保证安全和终止。预算充足时履行必需行为，耗尽时报告首个拒付点且不提交部分结果。','抽象执行须由转移规则推导。将实际 Rust 状态映射为抽象状态，对每条代码路径验证模拟关系、所有权和进展。每个承诺调用须有平台可达的充足预算。','调用方可指定乙时，请求乙与请求甲是两个输入。只有合同授权实现任选时，固定策略才可只产出甲。不能事后按测试结果选择策略。')
lane(95,'抽象步骤',['计划和状态 h','确定允许动作','策略 σ(h) 与预扣','后继状态或失败'],2)
lane(178,'实际代码',['Rust 入口状态','分支、循环和借用','执行与资源记账','可观察结果'],2)
for xx in [233,436,639,842]:ar(xx,178,xx,137,B)
for xx,lab in zip([233,436,639,842],['初始对应','逐步模拟','不可预知未来','观察保持']):cap(xx+44,157,lab,B)
fork(842,220,[163,480,797],262)
for i,t in enumerate(['预算充足且必须成功|返回获准结果，提交完整值','预算充足且必须拒绝|匹配阶段、类型、路径和偏移','预算先耗尽|在首个拒付点安全终止']):
 node(26+317*i,262,274,60,t,C if i==0 else P)
strip('进展证明    结构递归减少层级，循环减少剩余计数或剩余区域。所有失败路径均核对原子性。',373)
pg(14,'A8','接口与制品','哪一份 Python 包获得了哪些保证？','逐一绑定 Rust 版本、特性配置、PyO3、ABI、构建产物与安装平台。测试结果必须能回到具体制品。','显式区分已证的 Rust 性质、绑定层审查、工具假设和制品测试。证据到哪一层，结论就止于哪一层。','核对调用者能表达所有承诺输入。提前拒绝只能针对事先分配给接口的情况。逐个检查值、存在性、异常、二进制缓冲区寿命及返回对象。','即使 Rust 区分缺席和显式零，如果 Python 将两者都转换成零，相应输入就无法忠实传递。编译成功和 wheel 安装成功均不能修复该缺口。')
chain(26,99,908,43,['Python 请求','PyO3 输入映射','绑定的 Rust','PyO3 结果投影','Python 观察'],2)
for x,t in [(26,'调用入口'),(338,'双向保真'),(650,'制品身份')]:
 panel(x,180,284,169,t,x==338)
for i,data in enumerate([['load、encode、decode','正常传入与规定预拒绝','不得隐去调用方选择'],['缺席、零值与枚举分支','值、字节、错误和偏移','所有权、借用和生命周期'],['源码版本、ABI 和构建选项','Windows、macOS、Linux','每个受测 wheel 对应验收记录']]):
 x=26+i*312
 for j,t in enumerate(data):node(x+14,218+j*42,256,30,t)
 ar(x+142,142,x+142,180)
strip('报告明确列出受测平台、架构、包版本、用例及未验证路径。仅测试过的绑定不得标成机器已证。',385)
pg(15,'合成','交付结论','两条证明路径在什么条件下可以合并？','对固定版本和责任范围，从任意承诺的公开调用出发。分别证明结果没有越权，以及所有必需调用都得到规定处置。','只有两条路径的声明、版本、方向、观察、接口、委托与预算一致时，才可合并。实际主张受最弱证据限制。','从任一制品结果反查对应的执行、计划和源结果，再由 A4 得到协议许可。反向对每个必需调用证明表示存在、加载成功、执行进展与结果可达。','如果只证明结果包含，始终不返回的实现也会通过这一项。若两侧验证不同的 Schema，即便两个独立证明都通过，也不能合并。')
panel(26,96,432,163,'A0–A4   声明符合协议')
panel(502,96,432,163,'A5–A8   制品满足声明合同',True)
chain(40,143,404,44,['独立规格 Γ','对照 S 的行为','A4 符合性'],1)
chain(516,143,404,44,['准入与等价','执行与精化','接口及制品'],1)
cap(242,220,'覆盖、非空、全部结果允许、反向核验',G,9.2)
cap(718,220,'真实路径、制品身份、预算与保障边界',G,9.2)
merge([242,718],259,480,282)
node(250,282,460,35,'核对同一份声明和同一组公共假设',F,T,10)
fork(480,317,[242,718],339)
node(26,339,432,54,'任意公开结果   →   执行   →   源行为   →   协议允许|排除禁止行为')
node(502,339,432,54,'每项必需请求   →   表示、加载、终止、交付|排除遗漏、无结果或不当拒绝')
pg(16,'证据','追溯与验收','怎样判断证明已闭合，哪些证据必须重查？','以精确命题和依赖关系作为核验单位。旧 T0–T8、F01–F08 及审计编号保留来源，层次与编号变化不会自动迁移证明信用。','每个根目标都能追溯到已核验子证明、列明的可信假设与受限证据。未决项、超时或缺失依赖不能被计为通过。','记录目标、输入快照、前提、证明对象、使用位置、依赖和证据等级。按命题分配主层，保留旧编号。这些图不分配新的正式义务号。','修改规则优先级、共享类型或投影后，沿使用关系回到受影响的根目标。保留未受影响的通用定理，对新实参和旧假设逐一复核。')
chain(26,98,908,43,['锁定命题与版本','核查全部依赖','重建根证明','审核公理和假设','按范围出具结论'],2)
rows(26,165,908,37,['证据形式/可以支持/不能单独推出','条款及独立评审/协议提取与解释的人工前提/自然语言已被机器证明完整','台账与自动静态检查/发现断链、漏项、参数不匹配/所有子目标已足够','样例、反例与回放/复现特定结果，否定错误主张/任意输入的全称结论','内核检查通过的定理/在列明定义与假设下的准确命题/未连接的实现或其他平台','制品验收/受测包、平台和调用的行为/未经核验的其他制品'],[.24,.38,.38],9.3)
cap(480,402,'变更后重查    原始依据 → 使用位置 → 分解规则 → 受影响的根结论',E,9.4)

pg(17,'NAS','ABBA 实例','同一个 ABBA 类型，为什么要核对三个位置？','取 #33 的固定快照做结构核对。左侧共用类型，右侧每个使用位置分别代入外框、存在性与绑定。协议预期仍需独立确认。','值区边界可复用参数化定理。外框、使用条件、后继边界、异常处置及收发要求分别核对。内容委托不自动获得证明。','Authentication Request 的例子可核对 LV 位置的局部边界。按草案给出的前提，对任意长度为 n 的值区，须证明准确保留内容并从 1+n 处继续。父区域不足、截断、异常恢复和后继 IE 分别保留目标。','另两个绑定在该快照中标为 SEMANTIC_ONLY。公共 Codec 保留元数据，不据此决定过程适用性。TS 33.501 的具体内容解释和过程级发送限制仍需单独依据。')
node(26,145,170,116,'Abba   共用值定义|2–255 字节|值内容为委托边界|定理复用须匹配前提',C,B,10.4)
for i,(msg,bind,proof) in enumerate([('AuthenticationRequest','必选 LV   /   无 IEI','长度字节、值保留、局部终点和后继'),('AuthenticationResult','可选 TLV   /   IEI 0x38','R-AUTHRES-ABBA    ·    过程条件'),('SecurityModeCommand','可选 TLV   /   IEI 0x38','R-SECMODECMD-ABBA    ·    过程条件')]):
 y=97+i*76
 node(239,y,236,57,msg+'|'+bind)
 node(519,y,415,57,proof+'|核实该位置的发送、接收及异常处置依据',P)
 ar(218,y+28.5,239,y+28.5);ar(475,y+28.5,519,y+28.5)
ln(196,203,218,203,G);ln(218,125.5,218,277.5,G)
txt(26,334,'接收片段示例',10,G,'start',True)
for j,(bs,l) in enumerate([(['02','00','01'],'保留原值，终点 3'),(['03','00','00','00'],'保留原值，终点 4'),(['03','00','00'],'父区域到此结束，缺一字节')]):
 x=26+j*312
 for k,v in enumerate(bs):node(x+34*k,350,34,24,v,C if not k else W,B if not k else T)
 txt(x,391,l,9.1,E if j==2 else G,'start')
pg(18,'A4','分解核验','漏掉一个分支，为什么不能关闭父目标？','以一个可见条件 H 为例。父目标要求域 D 内所有输入都满足同一谓词 Q。Q 保留表示、结果非空和全部生效约束。','任取 u ∈ D，按 H 是否成立应用对应子证明。若省略一支，必须另证该支不可达或被其他已证情况完整覆盖。','分支不要求枚举协议的所有条件。设 K 是另一个独立要求的触发条件，未按 K 分组时，两个子目标仍须保留 K 对应的条件命题。若把它从 Q 删除，必须给出删除后仍能推出原目标的证明。','任取输入只使用已给前提。未证明的假设不得伪装成前提。外部程序漏发一支时，检查器应要求补足证明或保留原目标。可以直接验证完整证明项，无需预先信任生成逻辑。')
node(244,93,472,38,'父目标    对任意 u ∈ D，证明 Q(u)',C,B,10.4)
fork(480,131,[240,720],157)
for x,cond in [(26,'H(u)'),(506,'¬H(u)')]:
 node(x,157,428,49,'任意 u ∈ D 且 '+cond+'    ⇒    Q(u)|所有未用于分组的条件仍在 Q 中',W,T,10)
 ar(x+214,206,x+214,231)
 node(x,231,428,48,'左支证明    满足 Q 的所有分量' if x==26 else '右支证明    满足 Q 的所有分量|若右支不可达，提交不可达证明',F if x==26 else P,T,9.6)
merge([240,720],279,480,304)
node(163,304,634,37,'核验覆盖和两支证明，按原目标重建    ∀ u ∈ D，Q(u)',C,B,10.4)
strip('删除右支，且没有其他覆盖证据    →    “H 不成立”仍是开放目标    →    父目标不能通过',382,E)


colors=sorted(set([W,K,G,T,B,S,H,L,P,M,C,F,E]))
for p in pages:
 n=p['no']
 svg='<svg xmlns="http://www.w3.org/2000/svg" width="1440" height="720" viewBox="0 0 960 480" font-family="Microsoft YaHei,Noto Sans CJK SC,PingFang SC,Arial,sans-serif"><title>'+esc(p['title'])+'</title>'+''.join(p['sv'])+'</svg>'
 name='Jiesheng-'+str(n).zfill(2)
 (D/'svg'/(name+'.svg')).write_text(svg,encoding='utf8')
 code='\\begingroup%\n'+''.join('\\definecolor{jc'+c+'}{HTML}{'+c+'}%\n' for c in colors)+r'\begin{tikzpicture}[x=1bp,y=-1bp,inner sep=0pt,outer sep=0pt,line join=miter]'+'\n'+'\n'.join(p['tz'])+'\n'+r'\end{tikzpicture}\endgroup'
 (D/'tikz'/(name+'.tex')).write_text(code,encoding='utf8')
 if p['hit']:
  svg=svg[:-6]+''.join(f'<a href="#p{i}" aria-label="打开{pages[i]["tag"]}"><rect x="{x}" y="{y}" width="{w}" height="{h}" fill="transparent"><title>打开{pages[i]["tag"]}</title></rect></a>' for x,y,w,h,i in p['hit'])+'</svg>'
 p['html']=svg
wrapper=r"""\documentclass{article}
\usepackage[paperwidth=960bp,paperheight=480bp,margin=0pt]{geometry}
\usepackage{fontspec,xeCJK,tikz,amssymb,fix-cm}
\IfFontExistsTF{Microsoft YaHei}{\setmainfont{Microsoft YaHei}\setCJKmainfont{Microsoft YaHei}}{\setmainfont{TeX Gyre Heros}\setCJKmainfont{FandolHei-Regular.otf}[BoldFont=FandolHei-Bold.otf]}
\pagestyle{empty}
\begin{document}
""" + '\n'.join(r'\noindent\input{tikz/Jiesheng-%02d.tex}\par\newpage'%i for i in range(len(pages)))+r"""
\end{document}"""
(D/'Atlas.tex').write_text(wrapper,encoding='utf8')
print('PAGES',len(pages),'warnings',warnings)


from xml.etree import ElementTree as ET
out=Path('../outputs')
out.mkdir(exist_ok=True)
fn='Jiesheng-Codec-Proof-Atlas.html'
zn='Jiesheng-Codec-Proof-Atlas-Source.zip'
base='https://github.com/odango-chan/jiesheng-codec/blob/'
outline=base+'4baa4cb3113a393439c9baf6a839e8092ff7b0a4/docs/verification/formal/reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md'
draft=base+'727aa335165579c0a9ac661bba09ca1212dad959/'
formal=draft+'docs/verification/formal/formal-verification.zh-CN.md'
sem=draft+'docs/design/schema/semantic-contracts.zh-CN.md'
trace=draft+'docs/verification/formal/traceability/TRACEABILITY.md#assurance-map'
nas=draft+'examples/NAS/schema/nas_5gmm.proto#L'
rules=draft+'examples/NAS/schema/nas_rules.proto#L'
papers=[outline,formal+'#single-witness',sem+'#independent-domains',outline,sem+'#domain-coverage',outline,sem,sem+'#domain-coverage',formal+'#coverage-proof',formal+'#coverage-proof',formal+'#single-witness',outline,sem+'#compilation-equivalence',sem+'#execution-adequacy',formal+'#delivery-audit',formal+'#delivery-audit',trace,formal+'#abba-domain',formal+'#coverage-proof']
roles=[
('确认范围、原文和可信假设','复核分解规则、合成结论','绑定源码、实现与制品'),
('界定承诺与版本','区分符合性、存在性和交付保证','核对实际交付范围'),
('审定共用概念与观察约定','核验映射没有丢失差异','记录外部工具和委托'),
('逐节核对规范并裁决例外','检查既有条款清单的引用、去向和断链','保存版本与来源'),
('核对条件、优先级与职责','验证覆盖、联合一致性、策略可行性','保留未决输入'),
('确定合法写法与公开构造','验证合法源解释和承诺构造可写','锁定导入与语言版本'),
('审定组合合同及可观察效果','证明构造规则及其归纳步骤','记录前提及运行时检查'),
('解释别名、必需信息与责任边界','证明双向覆盖和观察保真','固定接口表示约定'),
('确认独立根命题与许可假设','核验每次分解可以还原父命题','追踪每项未决义务'),
('审查最终命题是否吻合需求','从局部证明重建同一根命题','保存证明与依赖'),
('核准所称“完整”的范围','用已核验合法源引入存在量词','保留实际源及导入'),
('审查外部工具信任边界','证明静态准入的正确性和充分性','实际生成并核对工件'),
('确认应保留的观察','逐步核验双向包含','固定编译链和优化版本'),
('核准策略授权和资源模型','证明状态模拟、进展及失败原子性','核对真实 Rust 代码路径'),
('审查 ABI、所有权与工具假设','对已建模的绑定证明输入与观察保持','分平台验证实际 wheel'),
('审查两条路径的共同假设','合成结果安全与必需行为','按最弱证据限制交付主张'),
('复核未决项和证据等级','检查证明项、公理、依赖与目标','保留版本及变更记录'),
('另行确认每个位置的条文依据','用不同参数实例化同一合同','从快照核对三处使用'),
('核对父目标保留了原要求','验证两支覆盖或不可达证明','拒绝无证明的剪枝')]
extras={
 6:'例如在 SEQUENCE 中，令第一项的任意可继续出口为 h。必须证明每个这样的 h 都满足下一项的入口前提。用一条成功路径拼接，无法排除另一条恢复路径把游标留在错误位置。',
 8:'可核验的分解应同时交出子命题 Q₁…Qₙ 和一条推导 (Q₁ ∧ … ∧ Qₙ) ⇒ Q。核验时重新读入原始 Q，并检查推导使用的假设。没有子目标时，仍需给出 Q 自身的证明。',
 9:'若某条规则只在 K(u) 生效，任一分支都保留 K(u) ⇒ π(y) ∈ Allowed(i,u)。只有已经证明 K 为假，或另一条已证规则蕴含该要求时，才可省去独立子证明。',
 10:'先固定合法源 s 和解释 S，再证明所有入口、方向和输入。成立后才能推出存在一份这样的源。逐个输入各找一份声明，无法得出同一份声明覆盖全部输入的结论。',
 18:'例如只按“IE 是否出现”分支，另有“标志置位时必须出现”的要求。在缺席分支里，仍要证明标志置位时执行规定处置。只证明缺席时不会消费字节，无法关闭这个分支。示例为假设规则。'}
nav='';body=''
for i,p in enumerate(pages):
 assert p['no']==i
 ET.fromstring(p["html"])
 if i in [0,1,3,7,11,15,17]:nav+='<div class="sub">'+{0:'全局',1:'证明对象',3:'协议与声明',7:'从映射到符合性',11:'从声明到交付',15:'合成与验收',17:'专题推演'}[i]+'</div>'
 nav+=f'<a href="#p{i}"><b>{i:02}</b>{p["tag"]}<small>{p["ax"]}</small></a>'
 info=''.join(f'<div><strong>{t}</strong>{esc(z)}</div>' for t,z in zip(['人工确认','机器核验目标','工程证据'],roles[i]))
 ext=('<div class="example">'+extras[i]+'</div>') if i in extras else ''
 src=f'<a href="{papers[i]}" target="_blank" rel="noopener">{"#35 定稿" if papers[i]==outline else "#33 参照快照"} ↗</a>'
 if i==17:
  src+=''.join(f'<a href="{k}" target="_blank" rel="noopener">{v} ↗</a>' for k,v in [(nas+'147-L158','Request'),(nas+'475-L488','Result'),(nas+'6973-L6986','Command'),(rules+'18309-L18315','规则一'),(rules+'23794-L23800','规则二')])
 nxt=(i+1)%len(pages)
 body+=f'''<article id="p{i}" aria-label="{p["title"]}"><figure>{p["html"]}</figure><div class="roles">{info}</div><div class="note"><div><strong>推导要点</strong>{esc(p["why"])}</div><div><strong>反例与边界</strong>{esc(p["risk"])}</div></div>{ext}
 <footer>{src}<i></i><a href="#p0">回总图 ↑</a><a href="#p{nxt}">{nxt:02}　{pages[nxt]["tag"]} →</a></footer></article>'''
html='''<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>结绳 Codec · 证明流程图集</title><style>
*{box-sizing:border-box}body{margin:0;background:#f4f6f3;color:#292e2b;font:14px/1.7 "Microsoft YaHei","PingFang SC","Noto Sans CJK SC",sans-serif}a{color:#225d75;text-decoration:none}a:hover{text-decoration:underline}svg a:hover rect,svg a:focus rect{fill:#225d7514;stroke:#225d75}
nav{background:#fff;position:fixed;inset:0 auto 0 0;width:224px;overflow:auto;border-right:1px solid #d5dcd3;padding:22px 14px}nav a{display:block;padding:5px 7px;color:#344f4a;font-size:13px}nav a:hover,nav a.active{background:#eaf1f4;text-decoration:none;color:#225d75}nav b{font:12px monospace;color:#63796b;margin-right:10px}small{float:right;color:#687a6c}nav .sub{font-size:11px;letter-spacing:1.4px;color:#64756b;padding:14px 7px 4px;margin-top:4px;border-top:1px solid #edf2ee}
main{margin-left:224px;padding:20px 2.2vw 42px;max-width:1720px}header{display:flex;align-items:center;gap:14px;flex-wrap:wrap;padding:4px 0 15px}h1{margin:0;font-size:19px;color:#344f4a}i{flex:1}header span{font-size:12px;color:#5c6c65}
article{background:white;scroll-margin-top:12px;border:1px solid #d5dcd3;margin:0 0 32px}figure{margin:0;overflow:auto}svg{width:100%;min-width:940px;height:auto;display:block}.roles,.note{display:grid;grid-template-columns:repeat(3,1fr);gap:2vw;padding:15px 2.7%;border-top:1px solid #d5dcd3;background:#f8faf7}.roles{font-size:13px}.roles div+div{border-left:1px solid #d5dcd3;padding-left:1.8vw}.note{grid-template-columns:1fr 1fr;background:#fff;gap:3vw;line-height:1.85}strong{color:#344f4a;display:block;font-size:13px;margin-bottom:3px}.roles div:nth-child(2) strong{color:#225d75}.example{border-left:3px solid #789581;padding:12px 16px;background:#faf9f3;margin:0 2.7% 14px}footer{display:flex;align-items:center;flex-wrap:wrap;gap:16px;border-top:1px solid #edf2ee;padding:12px 2.7%;font-size:12px}nav>strong{padding-left:7px;letter-spacing:2px}summary{cursor:pointer}
@media(max-width:1100px){nav{position:static;width:100%;display:flex;white-space:nowrap;gap:6px;padding:8px}nav .sub,nav small,nav strong{display:none}main{margin:0;padding:10px}.roles,.note{grid-template-columns:1fr;gap:10px}.roles div+div{padding:0;border:0}header a{font-size:12px}header h1{width:100%}}
@media print{@page{size:A3 landscape;margin:9mm}nav,header,footer{display:none}main{margin:0;padding:0}article{break-after:page;margin:0;border:none;break-inside:avoid}article:last-child{break-after:auto}svg{min-width:0;max-height:190mm}.roles,.note{font-size:10pt;padding:7px 2.7%}.example{font-size:10pt}*{print-color-adjust:exact}}
</style></head><body><nav aria-label="图集目录"><strong>JIESHENG　/　结绳</strong>'''+nav+'''</nav><main>
<header><h1>Codec 证明流程图集</h1><span>中文讨论稿　·　19 张图</span><i></i><a href="#p8">08 生成</a><a href="#p9">09 合成</a><a href="#p18">18 漏支检验</a><a href="#p17">17 ABBA</a></header>'''+body+'''</main>
<script>const list=Array.from(document.querySelectorAll('article'));const navs=document.querySelectorAll('nav a');function mark(){let ix=0;list.forEach((a,i)=>{if(a.getBoundingClientRect().top<innerHeight*.42)ix=i});navs.forEach((el,i)=>el.classList.toggle('active',i===ix))}addEventListener('scroll',mark,{passive:true});mark()</script></body></html>'''
assert not warnings and len(pages)==19
assert set(re.findall('href="#(p[0-9]+)"',html))==set(re.findall('id="(p[0-9]+)"',html))
(out/fn).write_text(html,encoding='utf8')
readme=r"""结绳 Codec 证明流程图集  /  中文讨论稿
00 是简化总图，01–16 对应详细验证方案的讨论章节，17、18 为专题。图号仅用于导航，不替换 A0–A8、定理族或现有义务编号。
所有证明目标均待核验。图中提出的分解方式供评审，未变更原仓库的证明思路和 Semantic Contracts。
直接打开 HTML 即可离线阅读和跳转，只有底部参照链接需要联网。每图下的分工及反例说明保存在 HTML 中。
svg/ 含逐图矢量文件，保留文本。建议使用微软雅黑、思源黑体或苹方。
tikz/ 含逐图可编辑 LaTeX 源码。Atlas.tex 是独立排版示例。解压后在根目录执行 xelatex Atlas.tex。
移入既有模板时，需用 XeLaTeX，并加载 fontspec、xeCJK、tikz、amssymb 和 graphicx，设置中西文字体。示例
\resizebox{\linewidth}{!}{\input{tikz/Jiesheng-08.tex}}
图面为 960 × 480 bp，保留宽高比。若模板已经包含页标题或页脚，可以在相应 tex 中删去标题、标志或页脚节点。
SVG 与 TikZ 各自可独立编辑，HTML 内嵌了 SVG。修改单个文件不会自动同步其他版本。
依据
"""+outline+'\n'+formal+'\n'+sem+'\n\n'+'\n'.join('%02d  %s  %s'%(p['no'],p['ax'],p['title']) for p in pages)
with zipfile.ZipFile(out/zn,'w',zipfile.ZIP_DEFLATED) as z:
 z.writestr('README.zh-CN.txt',readme.encode('utf-8-sig'))
 z.write(out/fn,fn)
 z.write(D/'Atlas.tex','Atlas.tex')
 for i in range(19):
  for sub,ext in [('svg','svg'),('tikz','tex')]:
   name=f'{sub}/Jiesheng-{i:02}.{ext}'
   if sub=='svg':ET.parse(D/name)
   z.write(D/name,name)
with zipfile.ZipFile(out/zn) as z:assert len(z.namelist())==41 and z.testzip()==None
print('HTML+ZIP OK',len(html),len(pages[0]['hit']))
