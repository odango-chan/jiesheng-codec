import fs from 'node:fs/promises';
import path from 'node:path';
// Portable archival copy. Local publication and validation paths omitted.
const {Presentation,PresentationFile,FileBlob}=await import('@oai/artifact-tool');
const root=process.cwd(),name='Jiesheng-Codec-A0-A8';
const p=Presentation.create({slideSize:{width:1280,height:720}}),s=p.slides.add();
s.background.fill='#ffffff';
const palette=JSON.parse(await fs.readFile('theme.json','utf8')).palette;
const graphic=await fs.readFile('back.png');
s.images.add({blob:graphic.buffer.slice(graphic.byteOffset,graphic.byteOffset+graphic.byteLength),contentType:'image/png',alt:'结绳 v0.9 版式与 LaTeX 原生绘制的 12 条证明依赖',fit:'contain',position:{left:0,top:0,width:1280,height:720}});
const labels=(await fs.readFile('labels.txt','utf8')).trim().split(/\r?\n/),K=4/3,legend=['人工评审','机器证明','工程验证'];
let texts=[];
for(let [i,l] of labels.entries()){
 let [anchor,ink,pt,x,y,str]=l.split('|');pt=+pt;x=+x;y=+y;
 let bold=str.includes('bfseries'),mono=str.includes('ttfamily'),txt=str.replace(/\\(?:bfseries|ttfamily)\s*/g,'').replace(/\\hspace\s*\{[^}]*\}/g,'  ').replace(/\\qquad\s*/g,'    ').replace(/\\quad\s*/g,'  ').replace(/\\lab/g,()=>legend.shift()).trim();
 let width=pt*(0.3+[...txt].reduce((n,c)=>n+(mono?.57:(c.codePointAt(0)>255?1:(c===' '?.30:.62))),0)), height=pt*1.30;
 let left=x-(anchor==='east'?width:anchor==='center'?width/2:0);
 let sh=s.shapes.add({name:i===0?'Title':i===2?'Subtitle':'LaTeX '+i+' '+txt.slice(0,10),geometry:'textbox',position:{left:left*K,top:(y-height/2-.5)*K,width:width*K,height:height*K},fill:"none",line:{style:'solid',fill:'none',width:0}});
 let c=palette[ink.slice(2)].hex;
 sh.text=txt;sh.text.style={typeface:mono?'Consolas':'Microsoft YaHei',fontSize:pt+'pt',bold,color:c.startsWith('#')?c:'#'+c,alignment:anchor==='west'?'left':anchor==='east'?'right':'center',verticalAlignment:'middle',wrap:'none',autoFit:'none',insets:{top:0,left:0,bottom:0,right:0}};texts.push(txt)
}
s.speakerNotes.text="这张图说明结绳 Codec 正确性的证明方法。A0–A8 已定稿，具体机器证明仍是后续工作。\n\n先看左上方。协议专家以 TS 24.501 和 TS 24.007 为起点，逐节核对适用条款、引用、表注和例外，记录裁决。由人确认提取得全、理解得对。A1 把这些判断写成可核对的条件，机器再检查是否有未覆盖的输入、冲突的处置，或执行时拿不到的判断依据。\n\n再看第二行。A2 确定声明的唯一解释，A3 证明这些构造组合后的行为。把两侧放到 A4 对照，要求一份固定的、实际可写的 Schema 对所有适用输入都满足要求。这样既验证了这份声明，也给出了语言在这个范围内表达完备的实例。\n\n用下方合成报文举例。T、L 各占一个字节，02 仅表示值域长度。11 和 22 是值，3B 才是下一项的标签。A1 按独立规格确定起点，A3 从声明计算消费终点，A4 比较两者。偏移 3 的错误能被抓住，即便两边编解码往返一致。单个样例只说明如何发现错误，不能替代全域证明。\n\n最后沿下排看产品。A5 核对源码、DescriptorSet 和准入行为，A6 证明转换及优化保持可观察语义。A7 要求 Rust 履行必需行为，证明充足预算确实可用，失败不提交部分结果。A8 按平台核对绑定和 wheel。只有交付包使用同一份受支持声明、版本和假设一致时，两条路径才能合并。Python 交付证据依赖工程验证。\n\n证明方法 https://github.com/odango-chan/jiesheng-codec/blob/4baa4cb3113a393439c9baf6a839e8092ff7b0a4/docs/verification/formal/reviews/PROOF-OUTLINE-2026-12-30.zh-CN.md\n模板 https://github.com/odango-chan/jiesheng-codec/tree/94f053d1a6b6909e30dd362fc9f92ac35fff4088/docs/templates/ppt-brand/v0.9";
console.log(texts.length,'labels');const candidate=path.resolve('candidate.pptx');await (await PresentationFile.exportPptx(p)).save(candidate);
let deck=await PresentationFile.importPptx(await FileBlob.load(candidate));
let png=await deck.export({slide:deck.slides.items[0],format:'png',scale:1});await fs.writeFile('office.png',new Uint8Array(await png.arrayBuffer()));
