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
 line(26,500,934,500,'qingci',.65);t(26,516,src,8,fog);rt(899,516,'d84b39c   /   v0.7',8.5,fog);rt(934,516,String(pages.length).padStart(2,'0'),9,pine,1)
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


page('ProfilePlan 如何让两条 NAS 消息共用一个 EAP 子计划？','编译与执行','Load 为一个 Profile 生成一份只读计划。两个消息入口各自绑定封装，共用 EAP 值的解析规则。每次调用独立维护游标、预算和暂存值。','设计提案  ·  通用架构 §3.1、语义合同 §2.1.2、Rust Runtime  ·  NAS 审计 T  ·  TS 24.501 §§8.2.5、8.2.3、9.11.2.2',
"https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/generic-codec/architecture.zh-CN.md https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/generic-codec/rust-runtime.zh-CN.md https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/schema/compilation-design.zh-CN.md https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/design/schema/semantic-contracts.zh-CN.md https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/validation/nas/s-t-endpoints.csv https://github.com/odango-chan/jiesheng-codec/blob/d84b39c63075812bcb5c37120cf7c4f34f392118/docs/validation/nas/nas-schema-mapping.zh-CN.md#t-joint https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/protocol.tex",[
'1 分钟　先看中间的两个消息入口。它们引用同一类 EAP 值，但一个在值前放入标签和两字节长度，另一个只放两字节长度。请先区分能共享的定义和必须保留的位置差异。',
'2 分钟　回到左侧。Load 是唯一公开加载入口。描述符前端保留类型化选项、字段身份和来源。合同校验后降级为 CoreSyntax IR，解析引用、绑定消息与区域，再做静态检查。源信息不足、必要构造不受支持或前缀有歧义时，返回带来源的 LoadError。不能在收到报文后试读另一种宽度。',
'2 分钟　中间展示同一个不可变计划的一部分。DispatchTable 指向各 MessageEntry，字段位置分别保留格式、区域、规则与来源。NodeTable 中只需要一份 EAP 值子计划。T 的结构约束为 4 至 1500 字节，具体 EAP 分支仍需单独检查。这里展示逻辑引用关系，不规定 Rust 物理内存布局。',
'2 分钟　沿右侧时序和下方字节带走 A 路。调用方传入共享计划 D、10 字节有界输入和预算。读取 7E 00 58 后定位 AuthenticationReject。读取 78 00 04，把子调用限制在 [6, 10)。04 01 00 04 是 Code 为 4、标识符为 1、含头总长为 4 的 EAP-Failure。只有所有检查都通过才发布结果。图中的计划和状态是进程内对象，箭头表示逻辑访问。各读写和分配前都要检查预算。',
'1 分钟　再看 Encode。它用新的 CallState，独立检查发送约束，按使用位置写入前缀，全部成功后再发布字节。下方 B 是四字节值区的封装尺寸对照，不表示可以把 EAP-Failure 原样发送到 AuthenticationResult。最后讨论若将游标放进共享计划，两次并发调用会如何互相影响。'])
p.use='左侧编译流程，中部共享架构，右侧解码时序。下方用同一消息的字节坐标和封装尺寸检验三幅图。'
function heading(x,y,k,z){
tag(x,y,k,warm,11);t(x+24,y,z,12.5,pine,1)}
heading(26,101,'01','Load 编译流程')
heading(244,101,'02','ProfilePlan 共享架构')
heading(578,101,'03','Decode 调用时序')
rt(934,101,'A 路成功示例',9.5,blue,1)
const L=111
;[[121,'DescriptorSet','类型化选项与注册表'],[174,'SourceContract','校验字段、规则与版本'],[227,'CoreSyntax IR','解析引用，绑定入口与边界']].forEach(([y,h,z],i)=>{
node(26,y,170,38,h+'|'+z,i==2?pale:lt,i==2?blue:pine,i==2?blue:pine,10.5)
path([[L,y+38],[L,y+53]],i==2?blue:pine,1.1)})
const gate=[[L,280],[192,306],[L,332],[30,306],[L,280]]
path(gate,pine,1,'');mid(L,306,'绑定唯一且受支持？',10,pine,1)
path([[192,306],[220,306],[220,137],[244,137]],ok,1.2)
mid(205,297,'是',8.5,ok,1)
path([[L,332],[L,351]],bad,1.1);t(120,341,'否',9,bad)
r(26,351,170,26,w,bad,.9);mid(111,364,'LoadError  ·  定位到来源',10,bad,1)
r(244,120,311,258,lt,'qingci',.75)
r(244,120,311,33,pine)
t(255,136,'ProfilePlan   D',12,w,1);rt(544,136,'只读   /   可并发复用',9,w)
r(257,165,285,25,w,pine,.75);mid(399.5,177,'DispatchTable    按消息类型定位入口',10,pine,1)
path([[399,153],[399,165]],pine,.95)
path([[399,190],[399,199],[324,199],[324,211]],blue,.95)
path([[399,190],[399,199],[475,199],[475,211]],fog,.95)
;[[257,'A','AuthenticationReject','TLV-E','78   +   L(2)   +   V',blue],[408,'B','AuthenticationResult','LV-E','L(2)   +   V',pine]].forEach(([x,k,msg,h,z,c])=>{
r(x,211,134,77,w,c,.9);r(x,211,134,21,c)
mid(x+67,221,k+'   MessageEntry',9.5,w,1);mid(x+67,246,msg,9.5,ink,1)
mid(x+67,269,h+'    '+z,8.5,c,1)
path([[x+67,288],[x+67,301],[399,301]],c,1,'')})
path([[399,301],[399,311]],pine,1.15)
r(257,311,285,43,pale,pine,.85)
mid(399.5,324,'NodeTable    /    EapMessage',11,pine,1)
mid(399.5,341,'同一份 NestedValuePlan    ·    V 为 4–1,500 字节',9,ink)
mid(399.5,366,'各位置分别保留封装、区域、规则和来源',9,fog)
const life=[605,696,804,904]
;['调用方','Runtime','CallState','计划 D'].forEach((z,i)=>{
let x=life[i];mid(x,132,z,10.5,i===2?warm:pine,1)
path([[x,144],[x,374]],'qingci',.75,'',1)})
r(693,161,6,204,'qinghui');r(801,187,6,149,'yuebai',och,.45)
function signal(i,j,y,z,c=pine,reply=0,f=9){
let a=life[i],b=life[j],dir=Math.sign(b-a)
path([[a+(i===1||i===2?3:0)*dir,y],[b-(j===1||j===2?3:0)*dir,y]],c,.95,reply?'open':'full',reply)
let n=Math.min(Math.abs(b-a)-9,Array.from(z).reduce((s,m)=>s+(m.charCodeAt(0)>255?1:.58),0)*f+5)
r((a+b-n)/2,y-16,n,13,w)
mid((a+b)/2,y-10,z,f,c,reply?0:1)}
signal(0,1,163,'D、输入、预算',pine)
signal(1,2,188,'创建状态，读消息头',warm)
signal(1,3,213,'以 7E 和 58 查入口',blue)
signal(3,1,237,'A 入口、位置规则与子计划引用',blue,1)
signal(1,2,262,'读 78 00 04',pine)
signal(1,2,288,'划定 [6, 10)',pine)
path([[693,293],[674,293],[674,310],[693,310]],blue,1);rt(668,301,'执行子计划',8.5,blue,1)
signal(1,2,317,'暂存 EAP 值',blue)
signal(2,1,338,'值与游标 10',warm,1)
signal(1,0,364,'发布 Decoded',ok,1)
line(26,391,934,391,'qingci',.72)
heading(26,410,'04','A 路报文示例');rt(541,410,'Authentication Reject   /   偏移从 0 开始',9,fog)
let wire='7E 00 58 78 00 04 04 01 00 04'.split(' ')
band(26,426,wire.map((a,i)=>[a,i<3?pine:i==3?warm:i<6?pale:blue]),51.7,26,10.5)
;[[0,3,'消息头  [0, 3)',pine],[3,6,'标签和长度  [3, 6)',warm],[6,10,'EAP-Failure  [6, 10)',blue]].forEach(([i,j,z,c])=>br(26+51.7*i,455,462,25+51.7*j,z,c))
heading(578,410,'05','Encode 封装对照');rt(934,410,'假设两个值区均为 4 字节',9,fog)
;[[426,'A',blue],[449,'B',pine]].forEach(([y,k,c],i)=>{tag(578,y+10,k,c);if(!i){r(603,y,35,20,warm);mid(620.5,y+10,'78',9,w,1)}r(639.5,y,71.5,20,pale);mid(675,y+10,'00 04',9,ink,1);r(712.5,y,144.5,20,c);mid(784.75,y+10,'值区    4 字节',9,w,1);rt(934,y+10,i?'LV-E   6 字节':'TLV-E   7 字节',9.5,c,1)})
t(578,484,'Encode 新建调用状态，独立校验发送约束，全部成功后交付字节。',10,ink)
fs.writeFileSync('pages.json',JSON.stringify(pages,null,2));
