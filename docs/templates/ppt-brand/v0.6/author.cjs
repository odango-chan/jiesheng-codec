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
 line(26,500,934,500,'qingci',.65);t(26,516,src,8,fog);rt(899,516,'efc20ba   /   v0.6',8.5,fog);rt(934,516,String(pages.length).padStart(2,'0'),9,pine,1)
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

const doc={"m":"docs/validation/nas/nas-schema-mapping.zh-CN.md","r":"docs/validation/nas/r-s-relay.csv","q":"docs/validation/nas/q-r-procedure.csv","t":"docs/validation/nas/s-t-endpoints.csv","f":"docs/verification/formal/formal-verification.zh-CN.md","s":"docs/design/schema/semantic-contracts.zh-CN.md","e":"docs/design/schema/encoding-rules.zh-CN.md","c":"docs/design/schema/compilation-design.zh-CN.md","tt":"experiments/poc/nas-defaults/result_t.py","rr":"experiments/poc/nas-defaults/figure_r.py","p":"docs/design/schema/type-system.zh-CN.md","a":"docs/validation/nas/p-q-adjudication.csv"}
function slide(title,part,sub,ref,files,layout,arr){
page(title,part,sub,ref,files.split('').map(k=>doc[k]).join(' '),arr.map((s,i)=>[1,2,2,2,1][i]+' 分钟　'+s))
p.use=layout
}
function fin(label,z){line(26,447,934,447,'qingci');tag(26,471,label,warm,11);t(125,471,z,10.5,ink,1)}
function cap(x,y,h,tit,c=pine){tag(x,y,h,warm,11);t(x+27,y,tit,12,c,1)}
function step(x,y,ww,z,c=pine,bg=lt,fs=10){node(x,y,ww,40,z,bg,c,c,fs)}
function stroke(x,y,x2,c=pine){path([[x,y],[x2,y]],c,1.05)}
function bits(x,y,str,n,cc,height=29){band(x,y,str.split(' ').map((z,i)=>[z,cc(i)]),n,height,10.5)}
function normal(x,y,z,c=ink){t(x,y,z,10.5,c)}
function key(x,y,h,b,c=pine){tag(x,y,h,c,11);txt(x,y+20,b,10,ink,16)}
function scale(x,y,dx,n,off=0){for(let i=0;i<n;i++)mid(x+(i+.5)*dx,y,String(off+i),8.5,fog)}
function groups(x,y,sz,gr){for(let [z,k,c] of gr){r(x,y,k*sz-1.5,27,c);mid(x+(k*sz-1.5)/2,y+13.5,z,10,[blue,pine,ink,bad,ok,warm].includes(c)?w:ink,1);x+=k*sz}}

slide('同一条 QoS 规则，先删后改会拒绝，先改后删会提交','QoS 顺序','前提为 UE 已有非默认规则 QRI = 1，处于非 NB-N1 模式，其他检查均通过。两条修改命令都能被 Go 参考实现解码并逐字节回编码。','R 提案  ·  TS 24.501 V19.6.2 §§6.3.2.3–4  ·  q-r-procedure.csv  ·  NI-P16、NI-P17 待证','mqsf','D 状态与时间 + H 并行验证。先比较原始字节，再比较同一初始状态下的暂存结果。',[
'给出前提后先遮住结论。两条报文的头部和长度完全相同。请先判断能否按 QRI 合并两项。','在 7A 后找到 00 08，两条四字节规则都指向标识 1。每条规则的 00 01 表示一个操作字节，40 是删除，C0 为修改且不改变过滤器。这是原始解码证据。','走第一条路径。删除先在暂存状态生效，接着修改时已找不到目标。a8 的模式条件成立，拒绝并撤销前一步。第二条先修改已有目标，再删除，最后提交。','改一个条件。若目标原为默认规则，删除触发 a4，原因同为 83 但动作是释放。若删除的目标原本不存在，a11 可以在其他检查通过时幂等成功。','解释证明义务。Codec 只保留证据和顺序。a5、a7 和最终集合检查需要的状态不同，不能在解码阶段把同一 QRI 的操作压成一项。'])
cap(26,100,'01','两条 PDU Session Modification Command 只交换了两个 4 字节操作')
rt(934,100,'偏移从 0 开始，数值为十六进制',9)
let dx1=55.4
scale(103,121,dx1,15)
;[['先删后改','40','C0'],['先改后删','C0','40']].forEach(([lab,a,b],i)=>{
let y=131+i*32;tag(26,y+13,lab,i?ok:bad);bits(103,y,'2E 01 00 CB 7A 00 08 01 00 01 '+a+' 01 00 01 '+b,dx1,j=>j<4?lt:j<7?pine:j<11?(i?blue:warm):(i?warm:blue),26)})
;[[0,4,'5GSM 消息头'],[4,7,'7A · 值长 8'],[7,11,'QRI 1  /  长度 1  /  操作一'],[11,15,'QRI 1  /  长度 1  /  操作二']].forEach(([a,b,z])=>br(103+dx1*a,193,198,102+dx1*b,z))
cap(26,239,'02','同一初始快照，两条暂存路径');rt(934,239,'40 删除规则     C0 修改规则，过滤器不变',10)
node(26,285,100,49,'初始快照|规则 1 存在',pale,pine,pine)
;[[261,'40  删除 1|暂存中已无规则 1','C0  修改 1|目标已不存在','a8  拒绝 83|放弃全部修改','原规则 1 仍在',bad],[319,'C0  修改 1|目标仍在集合内','40  删除 1|暂存中已无规则 1','完成命令|提交暂存结果','规则 1 已删除',ok]].forEach(([y,a,b,c,d,k])=>{
path([[126,309],[149,309],[149,y+20],[178,y+20]],k)
;[[178,143,a],[367,152,b],[566,146,c],[760,174,d]].forEach(([x,u,v],i)=>{step(x,y,u,v,i<2?pine:k,i===3?w:lt);if(i<3)stroke(x+u,y+20,[367,566,760][i],i<1?fog:k)})})
line(26,375,934,375)
key(26,392,'a4   若目标是默认规则',['删除触发释放，原因值同为 83。','拒绝命令与释放会话的效果不同。'],warm)
key(329,392,'a11   若目标已经不存在',['再次删除可幂等成功。','不能把删除缺失与修改缺失合并处理。'],blue)
key(637,392,'a5 与 a7   取哪份状态？',['a5 查命令前的优先级冲突。','a7 查处理到当前操作时已存在的规则。'])
fin('设计约束','Codec 保留每次出现及线缆顺序。上层过程维护初始快照和暂存集合，按检查顺序决定拒绝、释放或提交。')

slide('计数矛盾先于尾部错误，恢复位置也不是首错位置','首错与恢复','上行修改请求中，操作 6 要求包过滤器计数为 0。C1 的低四位却是 1。随后的 50 还带有保留优先级，两项证据应分别记录。','Q 提案  ·  p-q-adjudication.csv  /  tail~U-0-1-50  ·  TS 24.501 §9.11.4.13  ·  偏移按字节，位锚点从最高位起算','amsf','A 多层对齐 + E 故障复盘。按原始字节、位域、读取次序和资源失败四层展开。',[
'找出 7A 声明的五个值字节，再用内部规则的 00 02 划出 C1 与 50。两处长度都合法，错误来自控制值。','将 C1 拆成 110、0、0001。最高位从零计，偏移 10 的第五位是 84。控制字节读完后才能确认矛盾，此时已检查前缀结束在 11。','在本可选使用位置，按已证实的 7A 终点 12 恢复。50 作为并发证据保留。旧 P 引擎给出局部偏移 5，不能直接和绝对坐标相减。','比较两次资源失败。控制字段预扣失败时没有计数证据。若后续恢复消耗失败，诊断可以保留，但不得发布部分结构或对外游标。','把样本扩展到两方向、两个 DQR、十五个计数和五种后缀。保留优先级和下行零 QFI 是附加证据，不能与 300 相加，也不能据此虚构实际过滤器。'])
cap(26,101,'01','外层长度 5，规则正文长度 2');rt(934,101,'PDU Session Modification Request   /   12 字节',10)
scale(26,125,75.7,12)
bits(26,137,'2E 01 01 C9 7A 00 05 01 00 02 C1 50',75.7,i=>i<4?lt:i<7?pine:i<10?blue:i===10?bad:warm,31)
;[[0,4,'5GSM 消息头'],[4,7,'QoS Rules · TLV-E'],[7,10,'QRI = 1，规则长度 = 2'],[10,12,'控制字节与尾部']].forEach(([a,b,z])=>br(26+a*75.7,172,179,25+b*75.7,z))
cap(26,222,'02','放大偏移 10 的 C1');cap(482,222,'03','三个坐标分别回答什么问题？')
scale(26,246,51,8,80);bits(26,256,'1 1 0 0 0 0 0 1',51,j=>j<3?pine:j==3?pale:bad,27)
groups(26,286,51,[['操作 6',3,lt],['DQR',1,pale],['计数 1，要求 0',4,lt]])
small(26,330,'计数锚点 = 10 × 8 + 4 = 84 位。首错为 COUNT_CONTRADICTION。')
;[[482,'84 位','证据锚点','计数起始位',bad],[644,'11 字节','发现位置','C1 已读完',blue],[805,'12 字节','恢复位置','到达 7A 终点',pine]].forEach(([x,v,a,b,c],i)=>{t(x,261,v,18,c,1);tag(x,295,a,c);t(x,318,b,10);if(i<2)stroke(x+100,261,x+144,fog)})
line(26,347,934,347)
key(26,367,'操作数未齐时',['预扣失败 → 不读取 C1。','尚无计数证据，不能预先报告计数矛盾。'],pine)
key(330,367,'控制矛盾已成立时',['计数为首错，50 的十进制值为 80。','保留这条附加证据，不覆盖首错。'],bad)
key(637,367,'已获准局部恢复时',['省略可选 7A，余段只计费一次。','若恢复时预算耗尽，停止发布值和游标。'],warm)
small(26,433,'裁决表覆盖 2 个方向 × 2 个 DQR × 15 个非法计数 × 5 种后缀 = 300 条。其中 60 条带保留优先级，30 条带下行 QFI 零值发送禁令。')
fin('处置边界','计数矛盾不能证明过滤器实际存在。保留原始控制值和诊断，由上层结合方向与过程条件决定后续动作。')

slide('ePCO 首单元可以局部忽略，后继仍能改变结果','方向与恢复','同一个 0032 和内容 78，上行按指示处理，下行按 ECS 选择值处理。首单元处理完毕后，还要在当前方向下重新检查后继 0001。','Q 提案  ·  TS 24.008 §10.5.6.3A、表 10.5.154  ·  TS 24.501 §9.11.4.34  ·  下行 ECS 的检查顺序为待评审解释','ams','A 多层对齐 + G 组合拆解。上下行共用颜色语义，局部处置与最终投影分开阅读。',[
'指出两条消息的 7B 和外层长度。只看 0032 和 78 会丢失方向以及内部长度字段宽度。假定接收方支持图中八种标识。','上行 0032 作为指示，本不应携带内容。省去 78 后仍保留指示。下行把 78 的选择值 8 解释为备用，优先使用明确的忽略处置。此顺序是项目解释。','再看同一个 0001 00。上行空请求可用，下行需要 16 字节 IPv6 地址。在原输入下两条消息的通用视图不同，不能把首单元动作当成全部结果。','复算矩阵。32 个首单元有 17 个直接省略，其余 15 个中有 4 个还被下行后继改变。修正下行后继，恢复的是 0032/78、0041/78 和两个 0056。','视图中保留 ePCO 不代表过程接受，也不授权发送原本被忽略的字节。区分发送义务、接收端投影和外部过程。'])
cap(26,99,'01','两条原始线缆');rt(934,99,'蓝色为首单元，赭色为后继。7B 后的长度只量 ePCO 值区。',9.5)
;[['上行','2E 01 01 C9 7B 00 08 80 00 32 01 78 00 01 00'],['下行','2E 01 00 CB 7B 00 09 80 00 32 00 01 78 00 01 00']].forEach(([a,z],i)=>{
let y=116+i*35;tag(26,y+13,a);bits(85,y,z,43,j=>j<4?lt:j<8?pine:j<12+i?blue:warm,27)
tag(790,y+13,i?'L = 00 01，选择值 8':'L = 01，额外带 78',i?warm:blue,10)})
cap(26,208,'02','32 个首单元的局部处置');cap(515,208,'03','把后继放回原消息')
const epMap={"up-0023-0":"KEEP","up-0023-1":"DROP_CONTENT","up-0024-0":"KEEP","up-0024-1":"DROP_CONTENT","up-0030-0":"OMIT","up-0030-1":"OMIT","up-0031-0":"KEEP","up-0031-1":"DROP_CONTENT","up-0032-0":"KEEP","up-0032-1":"DROP_CONTENT","up-0041-0":"OMIT","up-0041-1":"DROP_UNKNOWN","up-0051-0":"OMIT","up-0051-1":"OMIT","up-0056-0":"DROP_POLICY","up-0056-1":"DROP_POLICY","down-0023-0":"OMIT","down-0023-1":"OMIT","down-0024-0":"OMIT","down-0024-1":"OMIT","down-0030-0":"OMIT","down-0030-1":"OMIT","down-0031-0":"OMIT","down-0031-1":"OMIT","down-0032-0":"OMIT","down-0032-1":"DROP_ECS","down-0041-0":"OMIT","down-0041-1":"DROP_UNKNOWN","down-0051-0":"OMIT","down-0051-1":"OMIT","down-0056-0":"DROP_POLICY","down-0056-1":"DROP_POLICY"}
const acts={KEEP:['留',ok],DROP_CONTENT:['去值',blue],DROP_ECS:['ECS',warm],DROP_UNKNOWN:['未知',warm],DROP_POLICY:['策略',warm],OMIT:['省',pale]}
;['0023','0024','0030','0031','0032','0041','0051','0056'].forEach((id,i)=>{
let x=113+46*i;mid(x+22,235,id,9.5,pine,1)
;['up','down'].forEach((dir,k)=>{for(let l=0;l<2;l++){
let y=248+k*61+26*l,[s,c]=acts[epMap[dir+'-'+id+'-'+l]]
r(x,y,44,24,c);mid(x+22,y+12,s,9,c===pale?ink:w,1)
if(!i)t(26,y+12,(k?'下行':'上行')+(l?'   78':'   空值'),10)}})})
small(26,378,'留 = 合法 4 次。去值 = 丢弃内容，保留指示 4 次。省 = 省略外层 17 次。')
small(26,396,'赭色格按对象忽略，共 7 次。其中策略消息 4 次、未知 AA 参数 2 次、ECS 1 次。')
;[[245,'上行 0032','丢内容，留指示','0001 可为空','保留 7B',ok],[308,'下行 0032','忽略 ECS','缺 16 字节地址','省略 7B',bad]].forEach(([y,a,b,c,d,k])=>{
step(515,y,116,a+'|'+b,blue,w,10);stroke(631,y+20,652);step(652,y,135,'检查后继|'+c,pine,lt);stroke(787,y+20,810,k);step(810,y,124,d,k,w)})
tag(515,378,'若把下行后继改成合法地址',warm,10.5)
t(515,399,'0032/78、0041/78 和两条 0056 共 4 条可额外保留。',10)
tag(26,427,'原始通用视图',pine);t(121,427,'32 例 = 11 例保留 + 21 例省略。21 例中有 17 例首单元已要求省略，另 4 例由后继改变结果。',10.5)
fin('恢复边界','限定在当前使用位置、方向和已证实的单元终点。通用视图保留或省略 ePCO，都不能替上层决定整条消息是否接受。')

slide('Relay Key Request 的两种长度解释在 37 例上报错不同','长度冲突','消息表写 LV，Type 6 定义和图示给出两个长度字节。S 提案建议显式绑定 LV-E，保留冲突记录，禁止根据某一次解码成败换宽重试。','S 提案  ·  TS 24.501 V19.6.2 §§8.2.34.1、9.11.3.89  ·  r-s-relay.csv  ·  NI-P22、NI-P23 待证','mrecf','B 同源分支 + E 故障复盘。上面切换解释，下面放大内层边界，右侧核算诊断分组。',[
'区分物理容量和语义允许值。24.501 消息表的第六列是资料性长度。宽度需要独立裁决。在 V18.14.0、V19.6.2 和 V19.8.0 均能看到同类冲突。','按 LV 和 LV-E 分别从偏移 4 读取。LV 读出零，LV-E 读出 33。展示为什么同一载荷在两种解释下触发不同检查。','沿 UIT 为零的路径展开。先扣掉 20 个固定八位组，再从剩下的 13 个中读取内层长度 01 02。258 远大于可用 11。样本末尾再追加一个字节也不改变子区间。','对照 37 行记录。前缀截断分别发生在长度和正文，三条完整父区间在身份内部失败。诊断中的 13 是局部报告值。原 LV 的负一也不代表绝对位置。','只声明有限回放结果。另有 21 个八位组的不透明值定向探针证明两种格式存在单边成功。相同的拒绝结论不能证明错误等价，S 的建议也没有取消规范冲突。'])
cap(26,101,'01','同一输入，从偏移 4 开始解释');cap(577,101,'02','换成 LV-E 后，首错分布在哪里？')
tag(26,141,'LV',warm,12);bits(94,128,'00 21 …',42,i=>i===0?warm:lt,26)
t(239,141,'读 1 字节，L = 0',10.5);stroke(342,141,371,warm);tag(383,141,'长度非法',bad)
tag(26,181,'LV-E',blue,12);bits(94,168,'00 21 …',42,i=>i<2?blue:lt,26)
t(239,181,'读 2 字节，L = 33',10.5);stroke(342,181,371,blue);tag(383,181,'进入 [6, 39)',blue)
small(26,213,'LV 的 V 容量为 255，LV-E 为 65,535。两者都是载体上限。')
;[['1','长度缺字节','偏移 4，只取得 00'],['33','正文不完整','偏移 6，可用 0–32 字节'],['3','父区间完整','身份内部报告 13']].forEach(([v,a,b],i)=>{
let y=131+32*i;t(577,y,v,16,i==2?bad:pine,1);tag(622,y,a,i==2?bad:pine,10.5);t(711,y,b,10)})
small(577,222,'34 个截断前缀 + 1 个原样本 + 2 个追加变体 = 37。')
line(26,237,934,237)
cap(26,256,'03','放大原样本的 33 字节值区，UIT = 0');rt(934,256,'块宽按字节数绘制。父区间右端为 39。',9.5)
groups(26,277,27.5,[['业务码 3',3,pine],['随机数 16',16,blue],['1',1,pine],['01 02',2,warm],['实际身份内容 11',11,pale]])
br(26,307,315,575,'固定部分 20 = 3 + 16 + 1，末字节含 UIT')
br(577,307,315,933,'身份区 13 = 内层长度 2 + 内容 11',warm)
;[['01 02','声明 258 字节'],['剩余 11','缺 247 字节'],['追加 00 或 FF','仍在父区间之外'],['身份内部失败','13 不是绝对游标']].forEach(([a,b],i)=>{
let x=26+i*233;step(x,349,192,a+'|'+b,i==3?bad:pine,i===3?w:lt,11);if(i<3)stroke(x+192,369,x+232)})
tag(26,417,'定向反例',warm);t(102,417,'21 字节不透明值按匹配宽度可往返，换宽即失败。有限回放中成功观测一致，不能推出两种格式的接受域相同。',10.5)
fin('加载策略','Profile 必须先绑定一种前缀宽度。未裁决时拒绝加载。把固定格式内的约束省略，与切换格式的行为变化分开验证。')

slide('两个子项各需 4 字节，父级峰值为什么是 7？','嵌套预算','父级已持有 2 字节。两个子项顺序执行，新增峰值各为 4，成功后各留 1 字节给父级。以下是 R 的逻辑记账示例，未计额外证据存储。','R 提案  ·  semantic-contracts §嵌套作用域的成本  ·  NI-P19 待证  ·  单位为逻辑活跃字节，非实测堆占用','smf','C 连续快照 + D 时间轴。以每个仍存活的字节为一个方格，在第二次调用前核对哪些归属尚未释放。',[
'给出父级持有量、子峰值和子返回保留量。只计算同时活跃的字节。子调用内部曾用过的每个字节不一定都要保留。','沿五个快照追踪归属。A 峰值时父级加 A 共 6。A 返回后有 1 个字节还要留给父级，因此 B 开始前的基线是 3。B 峰值时合计 7。','若只取两个子峰值中的最大值再加父级，会丢掉 A 的保留结果。简单求和又会把两个不同时存活的峰值叠加。比较限额为 6 和 7 的效果，假设其他预算充分。','若 A 获准省略，数据保留量归零，但仍需另计诊断证据。若后续失败，释放暂存结果，不能抹掉已经消耗的工作量和达到的高水位。','说明实验限度。合成调度与穷举树检查具体组合，并不构成任意高度的证明。向任意深度推广还需良基进展和逐次预扣一致性。'])
cap(26,101,'01','同一父区间内的五个存活快照');cap(625,101,'02','三种算法，只有一种保持归属')
;[[26,pine,'父级'],[106,blue,'活动子项'],[209,warm,'返回后仍持有'],[343,pale,'尚未使用']].forEach(([x,c,s])=>{r(x,122,15,11,c);t(x+22,128,s,9.5)})
small(462,128,'每格 1 字节，按存活量堆叠。')
let snaps=[[2,0,0,'进入父级'],[2,0,4,'A 峰值'],[2,1,0,'A 返回'],[2,1,4,'B 峰值'],[2,2,0,'B 返回']]
snaps.forEach(([pa,keep,child,name],i)=>{
let x=31+i*117;for(let j=0;j<7;j++){
let fill=j<pa?pine:j<pa+keep?warm:j<pa+keep+child?blue:lt
r(x,260-16*j,86,14.5,fill)
if(fill!==lt)mid(x+43,267-16*j,j<pa?'父':j<pa+keep?(j===2?'A 保留':'B 保留'):i===1?'A':'B',8.5,w,1)}
mid(x+43,290,name,10,pine,1);mid(x+43,311,String(pa+keep+child)+' 字节',11,i===3?warm:ink,1)
if(i<4)stroke(x+91,251,x+112,fog)})
path([[26,179],[601,179]],bad,.7,'',1);rt(601,151,'虚线为 6 字节限额，B 峰值还需 1 字节',8.5,bad)
;[['6','2 + max(4, 4)','漏掉了 A 已交给父级的 1 字节。',bad],['10','2 + 4 + 4','把两个不同时刻的峰值相加了。',warm],['7','max(2 + 4, 3 + 4)','B 进入时的基线已从 2 升到 3。',ok]].forEach(([n,z,h,c],i)=>{
let y=146+i*63;t(625,y,n,22,c,1);tag(676,y,z,c,11);t(676,y+21,h,10)})
line(26,328,934,328)
key(26,349,'进入子级前',['基线 B 含父状态和前面保留的结果。','峰值更新为 max(旧峰值, B + 子峰值)。','先判溢出，再预扣全部相关用量。'])
key(333,349,'成功返回或局部省略',['返回后合并保留量，再减去已释放空间。','获准省略时，丢弃的数据保留量为 0。','证据另计，累计工作量和既有峰值保留。'],blue)
key(647,349,'若预扣或后继失败',['本次预扣失败，各计数器保持原值。','后继失败时撤销尚未发布的结果。','已执行前缀的成本仍能在诊断中观察。'],bad)
small(26,431,'R 合成检查覆盖 922 个调度、6,454 次内联与余额对照、3,238 棵有序树和 37,492 个失败位置，另测深度 4,096 的链。')
fin('验收条件','换成共享子计划或内联后，首次预扣失败的位置、已消耗的用量和对外可见结果都要一致。')

slide('427 个 IE 使用位置中，哪些长度限制可以继承？','长度推导','S 方案将每个使用位置拆为上下两个端点。T 实验再对剩下的 54 个端点分类，分别检查类型继承、角色、收发方向和放宽条件。','S 统计与 T 实验快照  ·  s-t-endpoints.csv  ·  efc20ba  ·  T 分类为审计候选，非已批准的 Schema 变更','mtpecf','I 数据复核 + B 同源分支。先把端点、使用位置和 IE 类型三个统计单位拆开，下面用三个字段做交叉核对。',[
'先区分 177 个 IE 类型和 427 个消息中的 IE 使用位置。每个位置都有下限和上限两个候选项，合计 854 个端点。','S 基线可继承下限 407 个、上限 390 个。三处上限修正后可继承 800 个。剩余的 54 个端点落在 48 个使用位置，说明有 6 个位置同时保留上下限。','逐项复算 T 分类。可继承 21 个均为 EAP 上限。角色类有 6 个下限及 10 个上限。方向类三个都是 NSSAI 上限。暂留和放宽类各有九个和五个下限。','以 EAP、5G-S-TMSI、NSSAI 为例。区分修正类型总长换算、确定特定身份角色和发送时的条目数量限制。不能把八条发送约束直接当作接收字节上限。','目前只陈述表中候选。放宽需要合法反例和双向行为验证，暂留项仍需过程或外部合同。不能把端点的归类数量直接换算成可删除的字段数量。'])
cap(26,101,'01','先按端点计量，再按使用位置复核')
;[[26,142,'427 × 2','854 个端点'],[204,152,'407 + 390','原可继承 797 个'],[391,146,'再修正 3 个上限','800 个，93.68%'],[574,149,'余下 54 个','20 个下限、34 个上限'],[761,173,'分布在 48 个位置','其中 6 个同时覆盖两端']].forEach(([x,wid,h,z],i)=>{step(x,119,wid,h+'|'+z,i>=3?warm:pine,i===2?pale:lt,10.5);if(i<4)stroke(x+wid,139,[204,391,574,761][i],fog)})
cap(26,188,'02','T 实验的五种处置候选');rt(460,188,'单位为端点，共 54 个',9)
add('plot',26,205,435,176,[21,16,3,9,5])
small(26,395,'继承 21 个上限。角色绑定含 6 个下限与 10 个上限。')
small(26,414,'按方向处理 3 个上限。暂留 9 个下限，另有 5 个下限建议放宽。')
cap(491,188,'03','S 类型值与位置值的差异')
mid(649,208,'S 类型约束',8.5,fog);mid(785,208,'S 位置约束',8.5,fog);mid(881,208,'T 候选',8.5,fog)
;[[220,'EAP','1,501','1,500','按完整 IE 长度扣除 3 字节头部。',ok],[291,'5G-S-TMSI','1…65,535','7','Service Request 中由身份角色定长。',blue],[362,'NSSAI','144','72','8 条的发送约束不能直接当作接收字节上限。',warm]].forEach(([y,type,a,b,z,c],i)=>{
tag(491,y+12,type,c,10.5);r(596,y,107,25,lt);mid(649,y+12,a,10.5,pine,1);stroke(703,y+12,739,c);r(741,y,89,25,pale);mid(785,y+12,b,10.5,c,1)
tag(847,y+12,['继承候选','角色绑定','区分方向'][i],c,10);t(596,y+43,z,10)
})
fin('评审边界','S 的 800 个继承端点与 T 的 54 个候选分开计数。只有证明收发范围、首错、成本和证据不变，才能删除对应检查。')


fs.writeFileSync('pages.json',JSON.stringify(pages,null,2));
