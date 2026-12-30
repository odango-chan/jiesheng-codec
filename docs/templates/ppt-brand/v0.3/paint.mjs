export async function paint(presentation,pages,start,theme,weave){
const k=4/3, rgb=x=>x?'#'+theme.palette[x].hex:'none',none={style:'solid',width:0,fill:'none'},box=(x,y,w,h)=>({left:x*k,top:y*k,width:w*k,height:h*k});
let stats=[];
for(let [ii,p] of pages.entries()){
let index=start+ii,s=index<presentation.slides.items.length?presentation.slides.items[index]:presentation.slides.add();s.size={width:1280,height:720};
for(const a of [...s.shapes.items])a.delete();
for(const a of [...s.tables.items])a.delete();
s.background.fill='#FFFFFF';
let font='Microsoft YaHei',id=0;
const path=(pts,c,sw,fill='',dash=false,name='线条')=>{
let xs=pts.map(q=>q[0]),ys=pts.map(q=>q[1]),x=Math.min(...xs),y=Math.min(...ys),w=Math.max(.01,Math.max(...xs)-x),h=Math.max(.01,Math.max(...ys)-y);
let commands=pts.map(([X,Y,m],i)=>({[i&&!m?'lineTo':'moveTo']:{x:X-x,y:Y-y}}));
if(fill)commands.push({close:{}});
s.shapes.add({geometry:'custom',name:name+(++id),position:box(x,y,w,h),line:c?{style:dash?'dashed':'solid',fill:rgb(c),width:sw*k}:none,fill:rgb(fill),customPaths:[{width:w,height:h,commands}]})}
function braid(){
 const paths=weave.split(/\\def\\strand[ABC]/).slice(1).map(x=>[...x.split('}')[0].matchAll(/\((-?[0-9.]+),([0-9.]+)\)/g)].map(q=>[+q[1],+q[2]]));
 function group(num,a,b,color){let data=paths[num],sx=4.6,sy=3.02;
 for(const band of [false,true]){
 let cmds=[];
 for(let j=band?-6:0;j<=(band?6:0);j++){
 let cv=n=>({x:(data[n][0]+5)*sx,y:(60-data[n][1]-j*.73)*sy});
 cmds.push({moveTo:cv(a*3)});
 for(let n=a*3+1;n<=b*3;n+=3){let p=cv(n),q=cv(n+1),r=cv(n+2);cmds.push({cubicBezTo:{x1:p.x,y1:p.y,x2:q.x,y2:q.y,x:r.x,y:r.y}})}}
 let ww=180*sx,hh=52*sy;
 s.shapes.add({name:'结绳封面编织纹 '+(++id),geometry:'custom',position:box(66,245,ww,hh),fill:'none',line:{style:'solid',fill:band?rgb(color):'#FFFFFF',width:(band?.94:35)*k},customPaths:[{width:ww,height:hh,commands:cmds}]})}}
 group(2,0,12,'zheshi');group(1,0,12,'zhuqing');group(0,0,12,'cangdai');group(2,4,6,'zheshi');group(2,10,12,'zheshi')
}

for(let row of p.e){
let [kind,x,y,a,b,c,d,g,h,j]=row;
if(kind==='weave'){braid();continue}
if(kind==='r'){s.shapes.add({geometry:'rect',name:'填色 '+(++id),fill:rgb(c),position:box(x,y,a,b),line:d?{style:'solid',width:g*k,fill:rgb(d)}:none});continue}
if(kind==='p'){
 path(x,y,a,'',c);
 if(b){let [u,v]=x[x.length-1],[i,l]=x[x.length-2],f=Math.atan2(v-l,u-i),dx=Math.cos(f),dy=Math.sin(f),sz=5;let q=[[u-dx*sz-dy*2.4,v-dy*sz+dx*2.4],[u,v],[u-dx*sz+dy*2.4,v-dy*sz-dx*2.4]];path(q,b==='full'?'':y,.95,b==='full'?y:'',0,'方向')}
 continue}
if(kind==='t'&&h==='m'){
 let chunk=p.e.filter(a=>a[0]==='t'&&a[8]==='m'&&a[2]===y&&(a[1]<490)===(x<490))
 if(chunk[0]!==row) continue;
 let z=s.shapes.add({geometry:'textbox',name:'代码行 '+y,fill:'none',line:none,position:box(x,y-7,350,14)});
 let phrase='',prev=x;
 for(let tok of chunk){phrase+=' '.repeat(Math.max(0,Math.round((tok[1]-prev)/5.225)))+tok[3]; prev=tok[1]+tok[3].length*5.225}
 z.text=phrase;z.text.style={fontSize:'9.5pt',typeface:'Consolas',color:rgb(x<490?'mose':'white'),insets:{left:0,right:0,top:0,bottom:0},alignment:'left',verticalAlignment:'middle',autoFit:'none',wrap:'none'};
 for(let tok of chunk){let a=z.text.get(tok[3]);a.fill=rgb(tok[5]);if(tok[6])a.bold=true}
 continue}
if(kind==='t'){
 let width=j||Math.ceil([...a].reduce((q,l)=>q+(/[\u2e80-\uffff]/.test(l)?1.02:.69),0)*b)+4;let height=b*1.34;
 width=Math.min(width,g==='r'?x:g==='c'?2*Math.min(x,960-x):960-x);
 let z=s.shapes.add({geometry:'textbox',name:b>=20?'Title':b===13?'Panel heading':y===70?'Subtitle':a.slice(0,32),fill:'none',line:none,position:box(x-(g==='l'?0:g==='r'?width:width/2),y-height/2,width,height)});
 z.text=a;z.text.style={fontSize:b+'pt',typeface:h==='m'?'Consolas':font,bold:!!d,color:rgb(c),insets:{left:0,right:0,top:0,bottom:0},alignment:g==='l'?'left':g==='r'?'right':'center',verticalAlignment:'middle',autoFit:'none',wrap:'none'};continue}
if(kind==='tb'){
 let widths=a,heights=b,vals=c,st=h,total=arr=>arr.reduce((a,b)=>a+b,0);
 let tab=s.tables.add({rows:vals.length,columns:a.length,...box(x,y,total(a),total(b)),columnWidths:a.map(v=>v*k),values:vals});
 tab.styleOptions={headerRow:false,bandedRows:false,firstColumn:false};
 for(let i=0;i<b.length;i++){tab.rows[i].height=b[i]*k;
 for(let j=0;j<a.length;j++){
 let cell=tab.getCell(i,j),[color,bold,fill,sz]=st[i+','+j]||[];
 cell.fill=rgb(fill||(i?'white':'yuebai'));cell.margins={top:0,bottom:0,left:5*k,right:5*k};cell.anchor='center';
 cell.text.style={typeface:font,fontSize:(sz||g)+'pt',bold:bold===undefined?!i:!!bold,color:rgb(color||(i?'mose':'cangdai')),alignment:d[j]==='c'?'center':d[j]==='r'?'right':'left',verticalAlignment:'middle'};
 let hr={style:'solid',width:.48*k,fill:rgb('qinghui')},no={style:'solid',width:0,fill:'none'};cell.borders={left:no,right:no,top:i?hr:no,bottom:hr};
 }}}
}
const bullet=t=>({bulletCharacter:'•',marginLeft:228600,indent:-114300,spaceAfter:0,runs:[t]});
s.speakerNotes.text=[{runs:[{run:'Notes',textStyle:{bold:true}}]},...p.notes.map(bullet),{runs:[]},{runs:[]},{runs:[{run:'Sources',textStyle:{bold:true}}]},bullet(p.src),...p.files.map(n=>bullet('https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/'+n))];
stats.push([index+1,s.shapes.items.length,s.tables.items.length])
}return stats}
