// Entry point for an editable swatch page with the Artifact Tool presentation API.
// Pass a blank presentation and the two JSON objects produced by build.py.
export async function paint(presentation, data, scene) {
  const s = presentation.slides.items[0] || presentation.slides.add();
  const rgb = key => '#' + data.palette[data.roles[key] || key].hex;
  const none = {style:'solid',width:0,fill:'none'};
  s.size={width:1280,height:720};
  s.background.fill=rgb('white');
  for(const [index,row] of scene.entries()){
    const [kind,x,y,a,b,c,bold,align]=row;
    if(kind==='R'){
      s.shapes.add({geometry:'rect',name:'色样 '+c+' '+index,position:{left:x,top:y,width:a,height:b},fill:rgb(c),line:none});
      continue;
    }
    const width=Math.min(align==='r'?x:1280-x,Math.ceil([...c].reduce((sum,ch)=>sum+(/[\u3000-\uffff]/.test(ch)?1:.69),0)*a*1.06)+6);
    const h=a*1.32;
    const role=a===36?'Title':y===92?'Subtitle':x===44&&a===22?'Panel heading':c;
    const t=s.shapes.add({geometry:'textbox',name:role,position:{left:x-(align==='r'?width:0),top:y-h/2,width,height:h},fill:'none',line:none});
    t.text=c;
    t.text.style={fontSize:Math.round(a*1.5)/2+'pt',typeface:'Microsoft YaHei',bold:!!bold,color:rgb(b),insets:{left:0,right:0,top:0,bottom:0},autoFit:'none',alignment:align==='r'?'right':'left',verticalAlignment:'middle',wrap:'none'};
  }
  const note=t=>({bulletCharacter:'•',marginLeft:228600,indent:-114300,spaceAfter:0,runs:[t]});
  s.speakerNotes.text=[{runs:[{run:'Notes',textStyle:{bold:true}}]},note('在投影时先比较赭石和沉赭。前者用于图形，后者可用于白底小字。'),{runs:[]},{runs:[]},{runs:[{run:'Sources',textStyle:{bold:true}}]},note('结绳技术文档配色 v1.5 https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/brand-palette.tex')];
  return {objects:s.shapes.items.length,colors:Object.keys(data.palette).length};
}
