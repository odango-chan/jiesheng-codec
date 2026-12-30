const fs=require('node:fs');process.chdir(__dirname);const THEMEDATA=require('./theme.json');
const pages=[], theme=THEMEDATA, colors=theme.palette, rgb=k=>'#'+colors[k].hex;
let p;
const ink='mose',pine='cangdai',fog='smoke',rule='qinghui',lt='suzhi',w='white',warm='chenzhe',blue='haiqing',bad='zhusha',ok='songlv',pale='yuebai',och='zheshi',leaf='zhuqing';
function start(title,src,files,notes){p={title,src,files:files.split(' '),notes,e:[]};pages.push(p)}
function add(...a){p.e.push(a)}
function t(x,y,text,size=10.5,c=ink,b=0,a='l',f='',width=0){add('t',x,y,text,size,c,b,a,f,width)}
function r(x,y,dx,dy,fill,stroke='',v=.65){add('r',x,y,dx,dy,fill,stroke,v)}
function line(x,y,X,Y,c=rule,v=.6){add('p',[[x,y],[X,Y]],c,v,'',0)}
function path(points,c=fog,v=.95,end='full',dash=0){add('p',points,c,v,end,dash)}
function mid(x,y,text,size=10,c=ink,b=0){t(x,y,text,size,c,b,'c')}
function rt(x,y,text,size=10,c=fog,b=0){t(x,y,text,size,c,b,'r')}
function txt(x,y,ar,s=10.5,c=ink,lead=16){ar.forEach((a,i)=>t(x,y+i*lead,a,s,c))}
function small(x,y,z){t(x,y,z,8.5,fog)}
function hd(x,y,z){t(x,y,z,13,pine,1)}
function tag(x,y,z,c=pine,size=10.5){t(x,y,z,size,c,1)}
function table(x,y,widths,heights,rows,align='',size=10,style={}){add('tb',x,y,widths,typeof heights=='number'?rows.map(()=>heights):heights,rows,align,size,style)}
function node(x,y,width,h,label,fill=lt,stroke=pine,col=pine,s=10,terminal=false){
 r(x,y,width,h,fill,stroke,.9);if(terminal)r(x+3,y+3,width-6,h-6,'',stroke,.55);
 const lines=label.split('|');lines.forEach((z,i)=>mid(x+width/2,y+h/2+(i-(lines.length-1)/2)*13,z,i?Math.min(9,s):s,i?ink:col,!i?1:0))
}
// Original ribbon coordinates from brand-assets/lockup.pdf objects 20 and 24.
// Expand the stroked paths before applying the original oblique transformation.
function logo(x,y,k=1){
 const g=[[-71.101,124.393],[-20.315,73.607],[20.315,100.693],[71.101,49.908]],d=g.map(([a,b])=>[a,174.301-b]);
 const dot=(p,q)=>p[0]*q[0]+p[1]*q[1],sub=(p,q)=>[p[0]-q[0],p[1]-q[1]],move=(p,q,n=1)=>[p[0]+n*q[0],p[1]+n*q[1]],unit=(p,q)=>{let v=sub(q,p);return v.map(t=>t/Math.hypot(...v))},norm=([a,b])=>[-b,a],cross=([a,b],[u,v])=>a*v-b*u;
 const R=16.928135/2, gap=R+(k<.3?4.1:2.65)
 function part(arr,first,last,other,startClip,endClip,col){
   function edge(sign){
    let A=[],u=unit(arr[first],arr[first+1])
    function cut(i,P,v,dir){
      if(i==null)return move(P,v,dir*R);
      let N=norm(unit(other[i],other[i+1])),cur=dot(N,sub(P,other[i])),slope=dot(N,v);
      return move(P,v,(-dir*Math.sign(slope)*gap-cur)/slope)
    }
    A.push(cut(startClip,move(arr[first],norm(u),sign*R),u,-1))
    for(let i=first+1;i<last;i++){
     let v=unit(arr[i],arr[i+1]),P=arr[i],n=norm(u),m=norm(v),turn=Math.atan2(cross(u,v),dot(u,v));
     if(sign*turn>0)A.push(move(P,move(n,m),sign*R/(1+dot(u,v))));
     else for(let j=0;j<=12;j++){let f=Math.atan2(n[1],n[0])+turn*j/12;A.push(move(P,[Math.cos(f),Math.sin(f)],sign*R))}
     u=v
    }
    A.push(cut(endClip,move(arr[last],norm(u),sign*R),u,1))
    return A
   }
   let v=edge(1).concat(edge(-1).reverse()).map(([a,b])=>[x+k*(.47619*a+b-4.1),y+k*(-.47619*a+b-4.1)].map(z=>+z.toFixed(4)))
   add('ribbon',v,col)
 }
 part(g,0,1,d,null,0,leaf);part(g,0,3,d,0,2,leaf);part(g,2,3,d,2,null,leaf);
 part(d,0,2,g,null,1,pine);part(d,1,3,g,1,null,pine);
}
function page(title,part,sub,src,files,notes){
 start(title,src,files,notes);
 t(26,27,title,24,pine,1);logo(775,15.5,.145);rt(934,28,'结绳    '+part,10,pine,1);
 line(26,50,934,50,'qingci',.7);if(sub)t(26,70,sub,11,ink);
 line(26,500,934,500,'qingci',.65);t(26,516,src,8,fog);rt(899,516,'Jiesheng   v0.5',8.5,fog);rt(934,516,String(pages.length).padStart(2,'0'),9,pine,1)
}
function note(x,y,h,ar){tag(x,y,h,warm,11);txt(x,y+20,ar)}
function bar(x,y,ar,widths){
 let off=x;ar.forEach(([z,c],i)=>{r(off,y,widths[i]-1.5,29,c);mid(off+(widths[i]-1.5)/2,y+14,z,10,[pine,blue,ink].includes(c)?w:ink,1);off+=widths[i]})
}
function lum(k){return colors[k].hex.match(/../g).map(s=>parseInt(s,16)/255).reduce((t,c,i)=>t+[.2126,.7152,.0722][i]*(c<=.04045?c/12.92:((c+.055)/1.055)**2.4),.05)}
const contrast=(k,b=w)=>Math.max(lum(k),lum(b))/Math.min(lum(k),lum(b));
const base='结绳《技术文档设计规范》v1.5  ';
const src='https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/';

const models=["https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/07_log_replication.svg","https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_cloudflare_outage_postmortem/svg_output/04_dual_proxy_asymmetry.svg","https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/08_safety_fig8_trap.svg","https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/05_fsm_and_terms.svg","https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_cloudflare_outage_postmortem/svg_output/06_technical_root_cause.svg","https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_kubernetes_blueprint_2026/svg_output/03_control_plane.svg","https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_swiss_grid_systems/svg_output/09_math_derivation.svg","https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_attention_is_all_you_need/svg_output/06_multi_head_attention.svg","https://github.com/hugohe3/ppt-master-examples/blob/main/examples/ppt169_raft_consensus_deepdive/svg_output/12_eval_user_study.svg"]
const names=['多层对齐','同源分支','连续快照','状态与时间','故障复盘','中心关系','组合拆解','并行验证','数据复核']
const file='check_model.py proof.tex'
function two(x,y,a,b,c=pine){tag(x,y,a,c,11);txt(x,y+21,Array.isArray(b)?b:[b],10.5,ink,17)}
function sample(title,sub,source,why,steps,files=file){
let n=pages.length-2
page(title,String.fromCharCode(65+n)+'   '+names[n],sub,source,files,steps.map((v,i)=>[1,2,2,1][i]+' 分钟　'+v))
p.ref=models[n];p.use=why
}
function band(x,y,items,dx,dy=30,s=10.5){
items.forEach(([z,col,c],i)=>{r(x+dx*i,y,dx-1.5,dy,col);mid(x+dx*(i+.5)-.75,y+dy/2,z,s,c||([blue,ink,pine,ok,bad,warm].includes(col)?w:ink),1)})
}
function br(x,a,b,y,str,c=pine){path([[x,a],[x,b],[y,b],[y,a]],c,.85,'');mid((x+y)/2,b+(a<b?12:-12),str,10,c,1)}
function takeaway(h,z){line(26,443,934,443,'qingci');tag(26,468,h,warm,11);t(130,468,z,10.5)}
const modelsrc='结绳《技术文档设计规范》v1.5  ·  简化 TLV 模型，类型与长度各占 1 字节。'

start('结绳技术汇报版式样册',base+'封面与品牌标识','guide.tex brand-assets/lockup.pdf',['封面使用结绳标识的两条交织折带。按评审问题选择一页，复制后替换证据。'])
logo(40,25,.235);t(95,43,'结绳   Jiesheng',15,pine,1);rt(920,43,'版式样册    v0.5',11,pine,1)
line(40,80,920,80,'qingci',.8)
logo(552,103,2.02)
t(40,188,'Jiesheng Codec',14,warm,1)
t(38,239,p.title,32,pine,1)
t(40,297,'九种版式，讲清协议结构、解码过程与验证结果',14,fog)
line(40,459,920,459,'qingci',.8)
tag(40,491,'演示版    16∶9',pine,11);rt(920,491,'2026 年 12 月 30 日',10.5,fog)
t(40,516,'依据《技术文档设计规范》v1.5',9,fog)

page('按评审问题选择版式','版式索引','横向比较同类问题的不同讲法。每张样页都可以独立使用，讲者备注列出适用条件和讲解顺序。','结绳技术汇报设计规范 v0.4  ·  布局参考见各页备注。','guide.tex',['先选需要回答的问题，再看版式的主图和阅读顺序。每张内容页按约六分钟设计。'])
let uses=['字段占哪几位？','同一输入有几种结果？','失败之前发生了什么？','何时可以提交？','哪一步读错了数据？','谁负责回滚？','36 个合法串怎么算？','怎样独立验证？','分母和结论是否一致？']
let types=['字节、位域、嵌套','共用前提与差异','逐步推演和回放','状态转换和实例','因果链与代码','组件职责与交接','计数和分类证明','两种方法交叉核对','总体规模与局部反例']
names.forEach((n,i)=>{
let x=26+(i%3)*310,y=108+Math.floor(i/3)*130
tag(x,y,String.fromCharCode(65+i),warm,13);hd(x+24,y,n);rt(x+286,y,String(3+i).padStart(2,'0'),10,fog,1);line(x,y+16,x+288,y+16)
let v=y+33, b=(a,c,wid,h,col=pine)=>r(x+a,v+c,wid,h,col),l=(a,c,u,d,col=pine)=>line(x+a,v+c,x+u,v+d,col,1)
r(x,v,96,54,w,rule)
if(i==0){[pine,blue,och].forEach((c,j)=>b(6+28*j,8,26,9,c));b(6,21,54,6,leaf);b(62,21,26,6,blue);b(6,33,23,12,pale);b(32,33,56,12,rule)}
if(i==1){b(6,19,21,16);l(27,27,41,27);l(40,10,40,44);[pine,blue,och].forEach((c,j)=>{l(40,10+17*j,53,10+17*j);b(53,6+17*j,35,9,c)})}
if(i==2){for(let j=0;j<3;j++)b(6+29*j,7,25,15,j==2?och:leaf);b(6,28,40,18,bad);b(50,28,39,18,pine)}
if(i==3){for(let j=0;j<3;j++)b(6+31*j,13,20,12,j==1?blue:pine);l(26,19,68,19);l(16,13,16,6);l(16,6,47,6);l(47,6,47,13);for(let j=0;j<4;j++)b(6+21*j,35,19,10,j==3?och:leaf)}
if(i==4){for(let j=0;j<5;j++)b(6+17*j,7,15,9,j==4?bad:leaf);b(6,21,48,26,ink);b(60,21,29,9,och);b(60,35,29,12,rule)}
if(i==5){l(13,26,81,26);l(47,8,47,46);b(33,20,28,13);for(let [a,d] of [[5,22],[72,22],[38,4],[38,40]])b(a,d,18,10,leaf)}
if(i==6){for(let j=0;j<3;j++)for(let h=0;h<3;h++)b(6+j*15,7+h*14,13,12,j==0?pine:h==0?och:rule);b(58,8,30,9,blue);b(58,23,23,6,leaf);b(58,37,29,6,leaf)}
if(i==7){b(6,22,14,11);for(let j of [12,41]){l(20,27,33,j);l(61,j,75,27);b(33,j-6,28,12,j===12?blue:leaf)}b(75,22,15,11)}
if(i==8){for(let j=0;j<5;j++)b(7,7+j*8,[16,35,43,28,50][j],6,j===2?och:pine);b(66,7,22,15,leaf);b(66,29,22,16,pale)}
t(x+109,v+14,uses[i],10.5,ink,1);t(x+109,v+39,types[i],10,fog)
})

sample('两个长度字段为何都指向这四个字节？','这条 NAS 鉴权拒绝消息携带一条 EAP-Failure。外层从值区起算，内层从自身的 Code 起算，两个起点恰好重合。','结绳《技术文档设计规范》v1.5  ·  明文 Authentication Reject 示例。偏移从 0 开始，区间右端不包含在内。','几层结构需要共用同一偏移时，让字节格成为横向标尺，再把不同层级的含义沿标尺对齐。',[
'先让听众在整条消息里找到 58 和 78。前者是消息类型，后者引出可选信息元素。','沿偏移 4 读出 00 04，说明类型和长度本身都不计入 NAS 的值区。从 6 起计四个字节，右端是 10。','切换到 EAP 行。内层长度在偏移 8 和 9，计算范围仍从 6 开始。再把外层父区间缩到 9，指出最后一个字节已经不可读。','放大偏移 1，检查两个半字节只占一个字节。若误占两格，其后的所有偏移都会改变。'],'protocol.tex guide-plates.tex')
const bytes=['7E','00','58','78','00','04','04','01','00','04']
const ax=119,dx=81.5
br(ax,126,112,ax+3*dx,'必选消息头 · 3 字节')
br(ax+3*dx,126,112,934,'可选 EAP 信息元素 · 7 字节',blue)
tag(26,144,'偏移',fog,10);bytes.forEach((_,i)=>mid(ax+dx*(i+.5),144,''+i,9,fog))
tag(26,177,'原始字节');band(ax,158,bytes.map((z,i)=>[z,i<3?pine:i==3?rule:i<6?pale:blue]),dx,38,14)
tag(26,217,'NAS 外层');['鉴别符','共享字节','消息类型','标签'].forEach((z,i)=>mid(ax+dx*(i+.5),217,z,10))
r(ax+4*dx,202,2*dx-1.5,30,pale);mid(ax+5*dx,217,'长度 00 04',10,warm,1)
r(ax+6*dx,202,4*dx-1.5,30,lt);mid(ax+8*dx,217,'值区 [6, 10)',11,blue,1)
tag(26,260,'EAP 内层');t(ax,260,'外层先确定值区边界，内层解析只能在这个范围内进行。',10,fog)
band(ax+6*dx,242,[['Code',pine],['标识符',pine],['长度高位',pale],['长度低位',pale]],dx,34,10)
br(ax+6*dx,281,291,933,'内层总长 4，包括自身头部',blue)
hd(26,329,'偏移 1 的两个半字节');hd(373,329,'两个长度的计数起点');hd(675,329,'把父区间缩短 1 字节')
for(let i=0;i<8;i++)mid(45+i*37,354,''+(8-i),9,fog)
band(26,367,[['备用位  0000',lt],['安全头类型  0000',pale]],148,31)
small(26,419,'位 5 与位 4 之间才是分界，58 仍在偏移 2。')
txt(373,362,['NAS 长度在 [4, 6)，不含标签和长度。','EAP 长度在 [8, 10)，包括自身的头部。','两者都覆盖 04 01 00 04。'],10.5,ink,22)
txt(675,362,['若终点为 9，只能读到 04 01 00。','缓冲区里的最后一个 04 已在父区间之外。','此时不能继续解释内层长度。'],10.5,ink,22)
takeaway('核对方法','先标出长度字段的位置，再画其覆盖区间。相同的数值不保证有相同的计数规则。')
sample('同一串字节，三个终点，三种退出路径','输入固定为 01 00 02 01 AA，入口为 0。只改变父区间的右端点 e，就能分清正常结束、头部不全和值区不足。',modelsrc,'多条路径共享同一前提时，输入只写一次。横向读条件与后果，纵向比较三个分支。',[
'先说明缓冲区有五个字节，而调用方给出的可读范围可以更短。第一项是一个空值。','让游标走到 2。分别以 2、3、4 为终点，余量依次为 0、1、2。第二个分支没有读长度的权限，第三个分支可以读长度。','检查第二项声明的值长。终点为 4 时，值区实际可用为零。两个失败分支都丢弃已暂存的第一项，但诊断原因不同。','把终点改到 5，重读输入。这次可以提交两项，第二个值为 AA。'])
hd(26,115,'共同前缀');hd(308,115,'改变可读范围');hd(574,115,'检查条件');hd(786,115,'调用方收到')
tag(26,166,'入口 s = 0');band(26,187,[['01',pine],['00',pine],['02',rule],['01',rule],['AA',rule]],42,32)
br(26,222,232,109,'第一项')
txt(26,278,['长度为 0，头部仍占 2 字节。','暂存第一项后，游标 x = 2。','下一步先看 r = e − x。'],10.5,ink,21)
path([[236,203],[268,203],[268,368]],fog,1,'');line(268,203,268,171,fog,1)
;[[2,'剩余 0 字节','x 已到终点。','提交第一项','返回游标 2',ok],[3,'剩余 1 字节','只读到类型 02，缺少长度。','头部不全','返回 None 和 0',bad],[4,'剩余 2 字节','L = 1，可用值字节为 0。','值区不足','返回 None 和 0',bad]].forEach(([e,a,b,d,f,c],i)=>{
let y=171+98*i;path([[268,y],[300,y]],fog);tag(308,y,'e = '+e,c,11);band(357,y-15,['01','00','02','01','AA'].map((z,j)=>[z,j>=e?lt:j<2?pine:blue,j>=e?fog:w]),35,30,10)
line(356+35*e,y-21,356+35*e,y+21,c,1.4);tag(574,y-10,a,pine);t(574,y+12,b,10);path([[727,y],[770,y]],c);tag(786,y-10,d,c,12);t(786,y+12,f,10.5)
if(i<2)line(306,y+49,934,y+49)})
takeaway('再放开一格','当 e = 5 时，AA 落入值区。第二项读完，列表提交两项并返回 5。浅色格始终表示区间外的字节。')

sample('第一项已经读完，为什么仍然返回空结果？','把 01 00 02 放在带前缀的缓冲区中。前三幅图记录内部进度，后两幅对照失败回滚与正常提交。',modelsrc,'当先后顺序影响判断时，每帧固定字节位置，只移动游标或终点。最后并排展示两种结局。',[
'确认 82 和 FF 都是区间外的保护字节。可读区间为 [1, 4)，恢复位置为 1。','从左到右追踪第一项。01 00 的长度为零，读取后游标到 3。此时第一项存在于暂存区，尚未向调用方发布。','末尾只剩类型 02。若借用 FF 作为长度，就越过了父区间。判断失败后恢复到 1。再将终点收回到 3，第一项刚好覆盖整个区间。','强调入口不是固定的 0。将偏移改成 1 可以发现硬编码返回 0 的错误。'])
function frame(x,y,step,title,cursor,end,how,why,col=pine){
tag(x,y,step,warm,12);hd(x+34,y,title)
let w0=48, x0=x+4
for(let j=0;j<5;j++)mid(x0+w0*(j+.5),y+29,''+j,8.5,fog)
band(x0,y+42,['82','01','00','02','FF'].map((z,j)=>[z,j===0||j>=end?lt:j<cursor?pine:j===3?warm:blue]),w0,31,11)
let u=x0+w0*cursor-1;path([[u,y+89],[u,y+74]],col,1.1);mid(u,y+100,'x = '+cursor,9,col,1);line(x0+w0*end-1,y+38,x0+w0*end-1,y+73,warm,1.4)
txt(x,y+125,[how,why],10.5,ink,17)}
frame(26,107,'01','进入父区间',1,4,'入口 s = 1，终点 e = 4。','第一项从 01 开始，暂存列表为空。')
frame(344,107,'02','暂存第一项',3,4,'长度为 0，游标越过两个头部字节。','可见结果仍为空。')
frame(662,107,'03','下一项缺少长度',3,4,'e − x = 1，不能读取偏移 4 的 FF。','错误发生在 3，恢复位置仍是 1。',bad)
;[286,604].forEach(x=>path([[x,165],[x+35,165]],pine,1.2))
line(26,277,934,277)
;[[26,'04','保持 e = 4，回滚','(None, 1)','丢弃暂存项。调用方只看到失败和原入口。',bad],[493,'05','对照实验，改为 e = 3','([ (01, 空值) ], 3)','第一项恰好填满区间，提交一个空值项。',ok]].forEach(([x,n,z,res,desc,c])=>{
tag(x,307,n,warm,12);hd(x+34,307,z);t(x,354,res,21,c,1);t(x,399,desc,10.5)})
takeaway('实现约束','若第一项读完就触发外部回调，清空内部列表也撤不回通知。需要等到整个父区间读取成功后再提交。')
sample('列表只能在剩余字节为零时提交','上半页给出所有状态转移，下半页用一条正常输入走两轮。沿相同变量追踪抽象规则和具体游标。',modelsrc,'上方讲通用状态机，下方沿时间复算一条轨迹。把抽象变量写在转移条件上，把实值写在时间轴上。',[
'先找两个双框。正常路径返回列表和右端点，失败路径恢复入口。回到判断点代表下一轮动作。','依次解释三个剩余量条件。头部齐全后才能读长度，值区上限是 r 减去 2。指出错误分支合流处。','用 01 01 7F 02 00 走一遍。第一项长度一，第二项长度零，游标从 0 到 3 再到 5。暂存数从零变到二，直到最后一步才对外可见。','把终点改成 4，第二次到达检查点时只剩一个字节。比较实际错误位置和返回位置。'])
hd(26,105,'状态转移');rt(934,105,'r = e − x，L 为声明长度。双框表示终态。',10)
node(26,160,110,42,'提交列表|返回 e',lt,ok,ok,10,true);node(220,160,120,42,'检查剩余量|r = e − x')
node(432,160,120,42,'读取头部|取得 L',pale,blue,blue);node(651,160,124,42,'暂存并前进|x = x + 2 + L')
node(816,230,118,44,'撤销暂存|返回入口 s',w,bad,bad,10,true)
path([[220,181],[136,181]],ok);mid(178,170,'r = 0',9,ok)
path([[340,181],[432,181]],pine);mid(386,170,'r ≥ 2',9,pine)
path([[552,181],[651,181]],pine);mid(601,170,'L ≤ r − 2',9,pine)
path([[713,160],[713,135],[280,135],[280,160]],pine);mid(494,122,'开始下一项',9,pine)
path([[280,202],[280,263],[816,263]],bad);t(293,251,'r = 1，头部不完整',9,bad)
path([[492,202],[492,241],[816,241]],bad);t(514,228,'L > r − 2，值区不足',9,bad)
line(26,292,934,292);hd(26,314,'一次成功读取');rt(934,314,'输入 01 01 7F 02 00，区间 [0, 5)。',10)
path([[48,374],[927,374]],fog,.9)
;[['进入','x = 0','暂存 0 项'],['读完 01 01 7F','x = 3','L = 1，暂存 1 项'],['读完 02 00','x = 5','L = 0，暂存 2 项'],['提交','r = 0','返回 2 项和游标 5']].forEach(([z,q,h],i)=>{
let x=112+244*i;mid(x,348,z,11,pine,1);r(x-4,370,8,8,i===3?ok:pine);mid(x,396,q,11,blue,1);mid(x,416,h,10)})
takeaway('失败对照','若把 e 改成 4，第二轮从 x = 3 开始，只剩类型 02。此时丢弃第一项，返回入口 0。')
sample('把缓冲区末尾当成父区间终点，会多读一个字节','给定 01 02 AA BB，调用方只允许访问 [0, 3)。沿着判断链找到错误的长度上限，再比较修正前后的可见结果。',modelsrc,'故障页上方保留完整因果链，下方左侧展示相关代码，右侧放入能触发问题的输入和修正后的输出。',[
'先约定这是一个人为构造的错误实现。输入有四个字节，可读区间只有前三个。','沿因果链说明为什么按缓冲区总长计算会错。错误上限为 2，声明长度 2 刚好通过，导致越界读取 BB。','对照右端点为 3 和 4 的两次运行。前者必须失败，后者允许成功。只检查完整缓冲区无法区分正确实现和错误实现。','给出最小回归测试。固定缓冲区和入口，分别验证返回值与游标。若外层是列表，还要核对失败后没有部分结果。'])
;[['01','读入父区间','e = 3'],['02','读取声明长度','L = 2'],['03','误用缓冲区总长','len(b) = 4'],['04','放宽上限','允许读 2 字节'],['05','越界读入 BB','错误返回 4']].forEach(([n,a,b],i)=>{
let x=26+188*i;tag(x,113,n,i>=2?bad:blue,12);line(x,130,x+146,130,i>=2?bad:pine,1.3);tag(x,152,a,i>=2?bad:pine,11);t(x,176,b,10.5)
if(i<4)path([[x+146,130],[x+176,130]],i>=2?bad:pine,1.15)})
r(26,210,486,214,ink);tag(43,234,'单项读取器的边界检查',w,12)
;['def step(b, p, e):','    if e - p < 2:','        return None','    size = b[p + 1]','    if size > e - p - 2:','        return None','    q = p + 2 + size','    return (b[p], b[p + 2:q]), q'].forEach((z,i)=>{
rt(59,260+i*20,''+(i+1),9,'qingci');t(76+z.search(/\S/)*5.5,260+i*20,z.trim(),10,i===4?'xingse':w,i===4?1:0,'l','code')})
hd(541,224,'修正后只使用 e − p − 2')
;[3,4].forEach((e,i)=>{let y=253+69*i;tag(541,y+14,'e = '+e,i?ok:bad)
band(599,y,['01','02','AA','BB'].map((z,j)=>[z,j>=e?lt:j<2?pine:blue]),49)
line(598+e*49,y-5,598+e*49,y+35,i?ok:bad,1.6);tag(812,y+14,i?'返回 AA BB':'返回 None',i?ok:bad)
t(599,y+45,i?'可用 2 字节，返回新游标 4。':'可用 1 字节，不能读取 BB。',10)})
small(541,412,'本例用于构造回归测试。错误路径是人为假设，未指向实际实现。')
takeaway('测试要点','固定缓冲区，只改变 e。若两次都成功，就应检查读取器是否用总长度代替了父区间上限。')

sample('列表解码器负责回滚，单项读取器只报告失败','以列表解码器为中心，区分调用方交来的区间、每次读取的结果、内部暂存项和外部可见的返回值。',modelsrc,'用中心关系图交代所有权。将读写对象放在上下两侧，调用方和结果放在左右两端，右侧保留一个完整反例。',[
'从左侧调用方读起。它提交缓冲区和父区间，列表解码器在入口保存 s。','沿上半部分读单项调用。单项读取器只得到当前位置和终点，可以返回一个项及新游标，或只报告 None。它不知道列表最初的入口。','沿下半部分读暂存列表。失败时释放未提交的项，调用方取得入口。用非零偏移例子检查这一点。','如果允许逐项向外发布，回滚合同也会改变。需要另行定义部分结果的可见性。'])
node(214,108,184,47,'单项读取器 step|读取一项或报告失败',pale,blue,blue,11)
node(204,232,204,67,'列表解码器 decode|保存 s，维护 x，决定是否提交',pine,pine,w,12)
p.e.at(-1)[5]=w
node(217,369,178,46,'内部暂存列表|恰好覆盖 [s, x)',lt,pine,pine,11)
node(26,244,105,44,'调用方|给定父区间',w,pine,pine)
node(489,243,112,46,'可见结果|列表或 None',w,ok,ok)
path([[131,266],[204,266]],pine);mid(167,252,'b, s, e',9)
path([[408,266],[489,266]],pine,1,'open');mid(449,252,'结果与游标',9)
path([[245,232],[245,155]],blue);rt(233,192,'传入 b, x, e',10,blue)
path([[367,155],[367,232]],blue,1,'open',1);t(380,192,'返回 (item, q) 或 None',10,blue)
path([[247,299],[247,369]],pine);rt(235,333,'成功后追加一项',10)
path([[361,299],[361,369]],bad);t(375,333,'失败时全部丢弃',10,bad)
hd(639,122,'为什么不能由 step 恢复入口？')
band(639,153,[['82',lt],['01',pine],['00',pine],['02',warm],['FF',lt]],58)
small(639,202,'可读区间 [1, 4)，只剩一个未读字节 02。')
txt(639,240,['第一项结束后，当前游标已到 3。','第二次调用 step 时，只传入 x = 3 和 e = 4，','以及同一个缓冲区 b。'],10.5,ink,19)
tag(639,318,'错误位置 3 与恢复位置 1',warm,12)
txt(639,350,['单项读取器能判断头部不全。','列表解码器保存了原入口 1，因此能丢弃','已完成的第一项并返回 (None, 1)。'],10.5,ink,19)
takeaway('接口边界','逐项发布会让调用方提前看见第一项。若要求整个列表失败时不可见，就把对外提交留在列表层。')
sample('四字节输入有 81 种，只有 36 种能完整切分','每个字节只取 00、01、02。先固定两个长度相关的位置，再把其余两个位置的自由取值折算为每格 9 种输入。',modelsrc,'计数证明可用二维格子展示互斥类别。轴标明固定变量，格内写清数量，右侧用同色字节带解释构成。',[
'写出四个字节 b0 到 b3。固定 b1 和 b3 之后，b0、b2 都有三种独立取值，每格恰好九个输入。','看 b1 等于 02 的一行。一个值长为二的项占满四个字节，此时 b3 是值，不再受第二个长度字段的约束。','再看 b1 为 00 的一行。第二项的长度必须等于零，所以只有左上角可接受。若 b1 为 01，第一项后只剩一个字节，必然失败。','四个合法格合计 36，五个失败格合计 45。独立检查两者相加是否等于 81。'])
hd(26,111,'按第二字节和第四字节分类');mid(278,146,'第四字节  b[3]',10,fog,1)
for(let i=0;i<3;i++){
mid(158+119*i,172,'0'+i,10,pine,1);rt(86,211+72*i,'b[1] = 0'+i,10,pine,1)
for(let j=0;j<3;j++){let x=99+j*119,y=185+i*72,valid=i==2||i+j==0;let c=i==2?pine:valid?blue:lt
r(x,y,116,69,c);mid(x+58,y+23,'9 种',14,valid?w:fog,1);mid(x+58,y+48,i===2?'一项':valid?'两项':i===1?'只剩 1 字节':'第二项越界',9,valid?w:fog)}}
small(26,418,'每格的 b[0] 与 b[2] 各有三种取值。浅色格均不能完整切分。')
hd(503,111,'四个深色格对应两种切分')
tag(503,151,'一项带两个值字节',pine,11);rt(934,151,'3 格 × 9 = 27 种',11,pine,1)
band(503,171,[['类型',pine],['02',pine],['值',pine],['值',pine]],107.5)
t(503,219,'第四字节属于值区，可取 00、01 或 02，因此整行都合法。',10)
tag(503,259,'两项都带空值',blue,11);rt(934,259,'1 格 × 9 = 9 种',11,blue,1)
band(503,278,[['类型',blue],['00',blue],['类型',blue],['00',blue]],107.5)
t(503,327,'两个长度都必须是 00。类型仍可独立取值。',10)
line(503,350,934,350)
t(503,384,'36 / 81 = 44.4%',20,pine,1);t(503,417,'另外 45 种输入被拒绝，合计 81 种。',10.5)
takeaway('边界条件','只有首项为空值时，第四字节才是第二项的长度。把它始终视为长度字段，会误删合法的两字节值。')

sample('同一输入用两种方法判定，最后核对结构和游标','用 01 01 02 00 00 演示一次完整切分。上路按长度推进，下路枚举切点，两条路径只在末端比较结果。',modelsrc,'并行路径从同一输入出发，分别展示两种算法的中间证据，汇合后明确需要相等的对象。',[
'给出字节串与父区间 [0, 5)。两条路径都要解释整个输入，不能因为第一个元素合法就提前结束。','上路按游标执行。第一项声明一个值字节，得到 02 并前进到 3。第二项长度零，正好到达 5。','下路枚举首段终点 2、3、4、5。只有 3 满足首段长度等于 2 加声明值长。剩余两个字节仅有一个合法切分。','比较类型、值字节、顺序和最终游标。把 5 改成 4 时，两种方法都应拒绝输入，列表解码器还要恢复入口。'])
hd(26,109,'同一输入');hd(217,109,'方法一　按声明长度推进');hd(749,109,'比较完整结果')
band(26,230,[['01',pine],['01',pine],['02',blue],['00',pine],['00',pine]],30,31,10)
mid(101,282,'父区间 [0, 5)',10,fog)
path([[176,246],[195,246],[195,166],[217,166]],pine);path([[195,246],[195,333],[217,333]],blue)
node(217,139,144,54,'起点 x = 0|L = 1，读值 02')
node(394,139,144,54,'新游标 x = 3|L = 0，值为空')
node(571,139,134,54,'到达终点 5|提交两个项',lt,ok,ok)
path([[361,166],[394,166]],pine);path([[538,166],[571,166]],pine)
t(217,215,'每次先检查头部，再检查可用值区。游标依次为 0、3、5。',10)
hd(217,268,'方法二　枚举合法切点')
node(217,306,144,54,'候选首段终点|2、3、4、5',pale,blue,blue)
node(394,306,144,54,'保留切点 3|3 − 2 = 1',pale,blue,blue)
node(571,306,134,54,'递归检查 00 00|空值项占 2 字节',pale,blue,blue)
path([[361,333],[394,333]],blue);path([[538,333],[571,333]],blue)
t(217,384,'其他切点与声明长度不符。后缀也必须恰好用尽，不能留下单字节。',10)
path([[705,166],[724,166],[724,247],[749,247]],pine);path([[705,333],[724,333],[724,247]],blue,1,'')
r(749,152,185,195,lt);tag(764,178,'两条路径结果一致',ok,11)
txt(764,211,['第 1 项　类型 01，值 02','第 2 项　类型 00，空值','最终游标　5'],10,ink,23)
line(764,281,917,281);tag(764,307,'回编码检查',pine,10);t(764,329,'01 01 02 00 00',10.5,ink,1)
takeaway('改动一个前提','将终点从 5 改到 4，后缀仅剩 00。切分法找不到完整分解，列表解码器返回 None 和入口 0。')
sample('3,280 个输入串对应 6,560 次解码','每串分别在独立区间和带前后缀的缓冲区中执行。两种布局的解码结果都与独立切分法一致。','结绳《技术文档设计规范》v1.5  ·  check_model.py 复算。字母表为 {00, 01, 02}，长度从 0 至 7，含空串。','把需要比较的分布放在左侧主图。右侧解释分母与执行口径，底部明确外推边界。',[
'先说明每个长度的分母都是该长度下的输入串数，长度为零时只有空串。比较接受比例时不能直接把八个百分数相加求平均。','复算长度 4，27 种单项和 9 种双项合计 36，分母为 81。长度 7 的样本有 2,187 个，单独占全部样本约三分之二。','沿右侧复算输入与执行。1,102 个合法串在两种布局中执行 2,204 次，2,178 个非法串执行 4,356 次。核对相加是否为 6,560。','回到结论。脚本核对了成功结构、失败返回、游标和重编码。有限枚举不能证明任意长度的模型正确性，也不代表网络流量通过率。'])
hd(26,110,'每种输入长度的接受率');rt(594,110,'分母为该长度下的全部输入串',9,fog)
let counts=[1,0,3,9,36,54,270,729]
add('plot',26,136,570,221,counts)
small(26,376,'横轴为输入长度，单位为字节。纵轴为接受率，空串表示合法的空列表。')
tag(26,409,'长度 4',blue,11);t(91,409,'36 / 81 = 44.4%。长度 7 有 2,187 个输入，接受 729 个，占 33.3%。',10.5)
hd(633,110,'从输入数量到执行次数')
t(633,157,'1,102 + 2,178',22,pine,1)
txt(633,193,['前者接受，后者拒绝，共 3,280 个输入串。','总体接受率为 33.6%，按各长度的输入量加权。'],10,ink,17)
line(633,234,934,234)
tag(633,260,'每串执行两次',warm,11)
txt(633,285,['第一次从偏移 0 开始。第二次在前面加 82，','后面加三个 FF，父区间整体右移 1 字节。'],10.5,ink,18)
t(633,350,'2,204 + 4,356 = 6,560',18,pine,1)
txt(633,384,['成功时核对结构、终点和回编码。','失败时核对空结果和入口位置。'],10.5,ink,18)
takeaway('结论边界','这些结果只覆盖给定字母表、长度和两种缓冲区布局。接受率描述枚举域的构成，不能用来估计真实网络通过率。')

fs.writeFileSync('pages.json',JSON.stringify(pages,null,2));
