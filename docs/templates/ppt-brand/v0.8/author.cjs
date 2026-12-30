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
 t(26,27,title,24,pine,1);logo(785,15.5,.145);rt(934,28,'结绳    '+part,10,pine,1);
 line(26,50,934,50,'qingci',.7);if(sub)t(26,70,sub,11,ink);
 line(26,500,934,500,'qingci',.65);t(26,516,src,8,fog);rt(899,516,'d84b39c   /   v0.8',8.5,fog);rt(934,516,String(pages.length).padStart(2,'0'),9,pine,1)
}
function note(x,y,h,ar){tag(x,y,h,warm,11);txt(x,y+20,ar)}
function bar(x,y,ar,widths){
 let off=x;ar.forEach(([z,c],i)=>{r(off,y,widths[i]-1.5,29,c);mid(off+(widths[i]-1.5)/2,y+14,z,10,[pine,blue,ink].includes(c)?w:ink,1);off+=widths[i]})
}
function lum(k){return colors[k].hex.match(/../g).map(s=>parseInt(s,16)/255).reduce((t,c,i)=>t+[.2126,.7152,.0722][i]*(c<=.04045?c/12.92:((c+.055)/1.055)**2.4),.05)}
const contrast=(k,b=w)=>Math.max(lum(k),lum(b))/Math.min(lum(k),lum(b));

function band(x,y,items,dx,dy=30,s=10.5){
items.forEach(([z,col,c],i)=>{r(x+dx*i,y,dx-1.5,dy,col);mid(x+dx*(i+.5)-.75,y+dy/2,z,s,c||([blue,ink,pine,ok,bad,warm].includes(col)?w:ink),1)})
}
function br(x,a,b,y,str,c=pine){path([[x,a],[x,b],[y,b],[y,a]],c,.85,'');mid((x+y)/2,b+(a<b?12:-12),str,10,c,1)}


const source="设计提案  ·  通用架构 §3.1、语义合同 §2.1.2、Rust Runtime  ·  NAS 审计 T  ·  TS 24.501 §§8.2.5、8.2.3、9.11.2.2", files="https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/generic-codec/architecture.zh-CN.md https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/generic-codec/rust-runtime.zh-CN.md https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/schema/compilation-design.zh-CN.md https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/schema/semantic-contracts.zh-CN.md https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/validation/nas/s-t-endpoints.csv https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/validation/nas/nas-schema-mapping.zh-CN.md#t-joint https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/protocol.tex",notes0=["1 分钟　先看中间的两个消息入口。它们引用同一类 EAP 值，但一个在值前放入标签和两字节长度，另一个只放两字节长度。请先区分能共享的定义和必须保留的位置差异。","2 分钟　回到左侧。Load 是唯一公开加载入口。描述符前端保留类型化选项、字段身份和来源。合同校验后降级为 CoreSyntax IR，解析引用、绑定消息与区域，再做静态检查。源信息不足、必要构造不受支持或前缀有歧义时，返回带来源的 LoadError。不能在收到报文后试读另一种宽度。","2 分钟　中间展示同一个不可变计划的一部分。DispatchTable 指向各 MessageEntry，字段位置分别保留格式、区域、规则与来源。NodeTable 中只需要一份 EAP 值子计划。T 的结构约束为 4 至 1500 字节，具体 EAP 分支仍需单独检查。这里展示逻辑引用关系，不规定 Rust 物理内存布局。","2 分钟　沿右侧时序和下方字节带走 A 路。调用方传入共享计划 D、10 字节有界输入和预算。读取 7E 00 58 后定位 AuthenticationReject。读取 78 00 04，把子调用限制在 [6, 10)。04 01 00 04 是 Code 为 4、标识符为 1、含头总长为 4 的 EAP-Failure。只有所有检查都通过才发布结果。图中的计划和状态是进程内对象，箭头表示逻辑访问。各读写和分配前都要检查预算。","1 分钟　再看 Encode。它用新的 CallState，独立检查发送约束，按使用位置写入前缀，全部成功后再发布字节。下方 B 是四字节值区的封装尺寸对照，不表示可以把 EAP-Failure 原样发送到 AuthenticationResult。最后讨论若将游标放进共享计划，两次并发调用会如何互相影响。"]
function go(part,subtitle,note,begin){
let notes=[begin,notes0[1].replace('回到左侧。','看编译流程。'),notes0[2].replace('中间展示','架构图展示'),notes0[3].replace('沿右侧时序和下方字节带','沿时序和字节图'),notes0[4].replace('下方 B','B 路')];page('ProfilePlan 如何让两条 NAS 消息共用一个 EAP 子计划？',part,subtitle,source,files,notes);p.use=note
}
const wire='7E 00 58 78 00 04 04 01 00 04'.split(' '),cn='qingci'
function packet(x,y,dx,h=23,fs=10.5){
band(x,y,wire.map((a,i)=>[a,i<3?pine:i==3?warm:i<6?pale:blue]),dx,h,fs)}
function bytelabel(x,y,dx,brief=0){
;[[0,3,'消息头  [0, 3)',pine],[3,6,brief?'前缀  [3, 6)':'标签与长度  [3, 6)',warm],[6,10,'EAP-Failure  [6, 10)',blue]].forEach(([i,j,z,c])=>br(x+dx*i,y,y+6,x-1.5+dx*j,z,c))}
function ab(x,y,u,h,i,txt,show=1){
let c=i?pine:blue
if(!i){r(x,y,u-1,h,warm);mid(x+u/2,y+h/2,'78',9.5,w,1)}
r(x+u,y,u*2-1,h,pale);mid(x+u*2,y+h/2,'00 04',9.5,ink,1)
r(x+3*u,y,u*4-1,h,c);mid(x+5*u,y+h/2,txt,9.5,w,1)
if(show)rt(x+u*7+75,y+h/2,i?'LV-E   6 字节':'TLV-E   7 字节',9.5,c,1)
}
function gate(x,y,a,b,z,s=9.5){path([[x-a,y],[x,y-b],[x+a,y],[x,y+b],[x-a,y]],pine,1,'');mid(x,y,z,s,pine,1)}
function header(x,y,x2,title,note='',col=pine,h=29,sz=13){
r(x,y,x2-x,h,col);t(x+12,y+h/2,title,sz,w,1);if(note)rt(x2-12,y+h/2,note,9.5,w)}
function label(x,y,z,c=pine){t(x,y,z,12,c,1)}
function lifelines(xs,yy,end){
xs.forEach(x=>path([[x,yy],[x,end]],cn,.75,'',1))}
function msg(a,b,y,z,c=pine,reply=0,f=9.5){
let dir=Math.sign(b-a)
path([[a+dir*2,y],[b-dir*2,y]],c,.95,reply?'open':'full',reply)
let n=Math.min(Math.abs(b-a)-6,Array.from(z).reduce((s,m)=>s+(m.charCodeAt(0)>255?1:.61),0)*f+5)
r((a+b-n)/2,y-16,n,13,w)
mid((a+b)/2,y-10,z,f,c,reply?0:1)}
function straight(x,y,X,Y,c=pine){path([[x,y],[X,Y]],c,1.1)}
function flowTop(y,dy=0){
node(26,y,130,34,'DescriptorSet|字段、选项与来源',lt,cn,pine)
straight(156,y+17,172,y+17);node(172,y,130,34,'SourceContract|校验字段和规则',lt,cn,pine)
straight(302,y+17,318,y+17);node(318,y,125,34,'CoreSyntax IR|解析引用与绑定',lt,cn,pine)
straight(443,y+17,460,y+17);gate(516,y+17,56,21,'绑定有效？')
straight(516,y+38,516,y+55+dy,ok);t(523,y+46,'是',8.5,ok,1)
}

{go('01   主图与时序','Load 将两种外层封装绑定到各自的消息入口。解码时，Runtime 只把当前报文的 EAP 值区交给共享子计划。','先看主图中的两条路径，再从右侧时序回到左下的字节区间。','1 分钟　先看深色标题下两条路径，沿着两个 MessageEntry 找到唯一的 EapMessage。再向上追踪加载结果，向右观察谁使用计划，最后回到报文核对区间。')
flowTop(94)
path([[488,122],[488,139],[446,139]],bad,1);t(465,131,'否',8.5,bad)
rt(440,139,'LoadError   定位到来源',9.5,bad,1);tag(26,139,'Load   编译与静态检查',pine,10.5)
r(26,149,548,250,lt,cn,.7)
header(26,149,574,'ProfilePlan   D','只读计划    /    多次调用共享',pine,32,15)
r(43,193,514,27,w,pine,.8);t(55,206,'DispatchTable',11,pine,1);rt(545,206,'按消息类型选择入口',10,ink)
straight(300,181,300,193)
;[0,1].forEach(i=>{
let x=43+270*i,c=i?pine:blue,m=x+122
path([[300,220],[300,228],[m,228],[m,239]],c)
r(x,239,244,89,w,c,.9);header(x,239,x+244,i?'B    AuthenticationResult':'A    AuthenticationReject','',c,24,11.5)
t(x+11,278,'MessageEntry',9.5,c,1);rt(x+233,278,i?'LV-E   /   L(2) + V':'TLV-E   /   78 + L(2) + V',9.5,ink)
ab(x+12,293,23,23,i,'V    4 字节',0);rt(x+232,304,i?'6 字节':'7 字节',10.5,c,1)
path([[m,328],[m,339],[300,339]],c,1.1,'')})
straight(300,339,300,350)
r(43,350,514,37,pale,pine,.85);t(55,368,'NodeTable    /    EapMessage',12,pine,1);rt(545,368,'共享值子计划     V 为 4–1,500 字节',10,ink)
label(26,419,'A 路报文');rt(574,419,'Authentication Reject   /   偏移从 0 开始',9.5,fog)
packet(26,434,54.95,24);bytelabel(26,461,54.95)
label(605,100,'Decode 调用时序');rt(934,100,'A 路成功示例',9.5,blue,1)
let [D,R,S,C]=[622,728,830,914]
;['计划 D','Runtime','CallState','调用方'].forEach((v,i)=>mid([D,R,S,C][i],131,v,10,i==2?warm:pine,1))
lifelines([D,R,S,C],144,400)
path([[574,165],[D,165]],pine,1,'',1);r(D-3,161,6,8,pine)
r(R-3,160,6,227,'qinghui');r(S-3,189,6,167,pale,och,.5)
msg(C,R,161,'D、输入、预算')
msg(R,S,189,'创建调用状态',warm)
msg(R,S,215,'读 7E 00 58')
msg(R,D,243,'按 7E 和 58 查入口',blue,0,9)
msg(D,R,269,'A 与子计划引用',blue,1)
msg(R,S,294,'读 78 00 04')
msg(R,S,320,'划定 [6, 10)',pine)
path([[R-3,323],[R-23,323],[R-23,341],[R-3,341]],blue);rt(R-29,332,'执行子计划',9,blue,1)
msg(R,S,345,'暂存 EAP 值',blue)
msg(S,R,366,'游标到达 10',warm,1)
msg(R,C,390,'校验通过，发布 Decoded',ok,1)
line(605,406,934,406,cn,.65)
label(605,422,'Encode 封装对照');rt(934,422,'假设两个值区均为 4 字节',9.5,fog)
t(605,444,'A 路写入标签 78。B 路直接写入两字节长度，少 1 字节。',10,ink)
t(605,464,'每次编码新建 CallState，独立维护游标、预算和暂存值。',10,ink)
t(605,483,'发送约束全部通过后，才交付完整字节。',10,ink)
}
{go('02   架构与生命线','ProfilePlan 保存入口和共享规则。Runtime 读取计划，把游标、预算和暂存值留在本次调用的 CallState 中。','架构图上方区分共享对象和调用对象。沿着对象下方的生命线读取一次解码。','1 分钟　从左上方的分派表开始，两条消息路径在同一个 EAP 值子计划汇合。请沿上方对象往下看，确认时序中哪些访问指向只读计划，哪些动作只影响当前调用。')
r(26,92,538,195,lt,cn,.7);header(26,92,564,'ProfilePlan   D','加载后只读    /    跨调用共享',pine,30,14)
r(40,166,108,79,w,pine,.8)
mid(94,184,'DispatchTable',10.5,pine,1);mid(94,205,'按消息类型',10,ink);mid(94,221,'定位入口',10,ink)
;[0,1].forEach(i=>{
let y=i?214:134,m=y+31,c=i?pine:blue
path([[148,205],[159,205],[159,m],[175,m]],c)
r(175,y,192,62,w,c,.85);header(175,y,367,i?'B   AuthenticationResult':'A   AuthenticationReject','',c,21,10.5)
mid(271,y+33,i?'MessageEntry     LV-E':'MessageEntry     TLV-E',9,c,1)
mid(271,y+49,i?'L(2) + V':'78 + L(2) + V',9.5,ink)
path([[367,m],[383,m],[383,205]],c,1.1,'')})
straight(383,205,400,205)
r(400,147,150,117,pale,pine,.8)
mid(475,165,'NodeTable',10,pine,1);line(414,179,536,179,cn,.7)
mid(475,195,'EapMessage',13,pine,1);mid(475,215,'NestedValuePlan',10,ink,1);mid(475,233,'V 为 4–1,500 字节',9.5,ink);mid(475,250,'两个入口共用',9.5,fog)
header(589,92,934,'Decode','单次调用    /    A 路成功示例',blue,30,14)
const [D,R,S,C]=[475,641,762,882]
;[[R,'Runtime','执行子计划','检查操作预算',blue],[S,'CallState','游标与预算','暂存解码值',warm],[C,'调用方','输入与计划','接收结果',pine]].forEach(([x,o,f,g,c])=>{
r(x-52,166,104,79,w,c,.85);mid(x,182,o,11,c,1);mid(x,206,f,10,ink);mid(x,223,g,10,ink)})
straight(589,205,550,205,blue);straight(693,205,710,205,warm);path([[882,166],[882,141],[641,141],[641,166]],pine);mid(761,133,'发起解码',9.5,pine)
mid(569,196,'读取',8.5,blue,1)
lifelines([D],287,488);lifelines([R,S,C],245,488)
r(R-3,277,6,202,'qinghui');r(S-3,302,6,152,pale,och,.55)
msg(C,R,277,'decode (D, input, budget)',pine)
msg(R,S,302,'新建状态，读取消息头',warm)
msg(R,D,327,'按 7E 和 58 查找入口',blue)
msg(D,R,352,'返回 A 及其 EAP 子计划引用',blue,1)
msg(R,S,377,'读取 78 00 04',pine)
msg(R,S,402,'限制值区 [6, 10)',pine)
path([[638,405],[618,405],[618,424],[638,424]],blue);rt(611,414,'执行 EAP 子计划',9,blue,1)
msg(R,S,427,'暂存 EAP 值',blue)
msg(S,R,452,'值与游标 10',warm,1)
msg(R,C,478,'所有检查通过，发布 Decoded',ok,1)
label(26,311,'Load 编译流程')
node(26,330,104,35,'DescriptorSet|字段与选项',lt,cn,pine,10)
node(146,330,109,35,'SourceContract|校验规则',lt,cn,pine,10)
node(271,330,100,35,'CoreSyntax IR|解析引用',lt,cn,pine,10)
straight(130,347,146,347);straight(255,347,271,347)
path([[371,347],[398,347],[398,336]],pine,1)
gate(398,317,49,19,'绑定有效？',9)
straight(398,298,398,287,ok);t(404,293,'是',8.5,ok)
path([[349,317],[320,317]],bad);mid(334,308,'否',8.5,bad);rt(315,317,'LoadError',9.5,bad,1)
label(26,387,'A 路报文与封装开销');rt(429,387,'按 4 字节值区比较',9.5,fog)
packet(26,402,40.4,21);bytelabel(26,426,40.4,1)
t(26,468,'A    TLV-E     1 + 2 + 4 = 7 字节',10,blue,1)
t(235,468,'B    LV-E     2 + 4 = 6 字节',10,pine,1)
t(26,485,'Encode 另建调用状态，校验发送约束后才交付完整字节。',9.5,ink)
}
{go('03   双入口对照','封装同长度的 EAP 值时，AuthenticationReject 比 AuthenticationResult 多一个标签字节 78。两个入口都引用同一份 EAP 值子计划。','两个入口从两侧指向同一份子计划。横向时序把报文分段放在对应操作上方，时间从左到右。','1 分钟　从架构图中央的 EapMessage 向左右看。先比较值区等长的两次封装，再沿下方横向时序跟踪 A 路的十个字节，区分本次调用的边界和共享定义。')
label(26,102,'Load 编译流程')
;[[121,'DescriptorSet|字段与类型化选项'],[169,'SourceContract|校验字段与规则'],[217,'CoreSyntax IR|解析引用与绑定']].forEach(([y,z])=>{node(26,y,148,34,z,lt,cn,pine);straight(100,y+34,100,y+48)})
gate(100,283,71,18,'绑定有效？')
path([[171,283],[190,283],[190,107],[205,107]],ok,1.2);mid(180,273,'是',8.5,ok,1)
straight(100,301,100,315,bad);t(108,308,'否',8.5,bad)
r(26,315,148,22,w,bad,.7);mid(100,326,'LoadError',10,bad,1)
r(205,92,729,245,lt,cn,.75);header(205,92,934,'ProfilePlan   D','两条消息入口    /    一份共享值子计划',pine,30,14.5)
r(440,136,259,31,w,pine,.9);mid(569.5,151,'DispatchTable    按消息类型分派',11,pine,1);straight(569.5,122,569.5,136)
;[0,1].forEach(i=>{
let x=i?715:222,c=i?pine:blue
path([[i?699:440,151],[x+101,151],[x+101,179]],c,1.2)
r(x,179,202,119,w,c,.85);header(x,179,x+202,i?'B    AuthenticationResult':'A    AuthenticationReject','',c,26,11)
mid(x+101,220,i?'MessageEntry     LV-E':'MessageEntry     TLV-E',10,c,1)
ab(x+13,235,25.3,23,i,'V    4 字节',0)
mid(x+101,278,i?'2 + 4 = 6 字节':'1 + 2 + 4 = 7 字节',10.5,c,1)
straight(i?715:424,246,i?674:465,246,c);mid(i?694:444,235,'引用',9,c,1)})
r(465,192,209,106,pale,pine,.85);mid(569.5,208,'NodeTable',10,pine,1)
mid(569.5,234,'EapMessage',16,pine,1);mid(569.5,258,'NestedValuePlan',10.5,ink,1);mid(569.5,279,'V 为 4–1,500 字节',10,ink)
mid(569.5,317,'Encode 按各自入口写入前缀。图中仅比较 4 字节值区的封装长度，发送约束分别校验。',10,ink)
label(26,358,'A 路解码时序');t(135,358,'时间',9.5,fog);straight(164,358,206,358,fog)
function strip(x,i,n,u,z,c){band(x,347,wire.slice(i,i+n).map((v,j)=>[v,i===3&&j>0?pale:c]),u,22,10);t(x+n*u+6,358,z,9.5,c,1)}
strip(225,0,3,29,'消息头  [0, 3)',pine)
strip(478,3,3,29,'前缀  [3, 6)',warm)
strip(660,6,4,32,'EAP-Failure  [6, 10)',blue)
let [C,R,D,S]=[388,418,448,478]
;[[C,'调用方',pine],[R,'Runtime',pine],[D,'计划 D',blue],[S,'CallState',warm]].forEach(([y,z,c])=>{tag(26,y,z,c,10);path([[96,y],[934,y]],cn,.8,'',1)})
r(109,416,776,4,rule);r(234,476,570,4,pale,och,.45)
function down(x,a,b,z,c,ret=0){let k=Math.sign(b-a);path([[x,a+2*k],[x,b-2*k]],c,1.1,ret?'open':'full',ret);t(x+6,(a+b)/2-((Math.abs(a-b)>30)?13:0),z,9.5,c,!ret?1:0)}
down(109,C,R,'输入、D 与预算',pine)
down(234,R,S,'新建状态',warm);t(240,464,'读取消息头',9.5,warm,1)
down(329,R,D,'查入口',blue);down(398,D,R,'返回 A',blue,1)
down(490,R,S,'读取前缀',warm);t(496,464,'限定 [6, 10)',9.5,warm,1)
path([[624,416],[624,398],[665,398],[665,416]],blue,1);t(671,404,'执行 EAP 子计划',9.5,blue,1)
down(713,R,S,'暂存值',warm);down(804,S,R,'游标 10',warm,1)
down(885,R,C,'提交值',ok,1)
}
fs.writeFileSync('pages.json',JSON.stringify(pages,null,2));
