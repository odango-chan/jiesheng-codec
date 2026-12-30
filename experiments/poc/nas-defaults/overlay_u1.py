"""Concrete reference experiments only. Each hook has a bounded owner."""
from pathlib import Path
import json

gen=Path('../T/gen').resolve()
overlay=json.loads((gen/'directed.json').read_text())

def insert(anchor, addition, start=0):
    global src
    pos=src.index(anchor,start)+len(anchor)
    src=src[:pos]+addition+src[pos:]

for mode in ('decode','encode'):
    key=str(Path(mode+'.go').resolve())
    src=Path(overlay['Replace'].get(key,key)).read_text()
    rx=mode=='decode'
    def start(name):
        return src.index('\n',src.index('func (s *Schema) '+mode+name+'('))
    insert('\n', '''    if md.Name()=="LpWuspsAssistanceInformation" && len(data)==0 {return nil}
''' if rx else '''    if md.Name()=="LpWuspsAssistanceInformation" && !msg.Has(md.Fields().ByName("assistance_information_type")) {return []byte{},nil}
''',start('MessageValue'))
    insert('case layoutStepOneofVariant:\n', '''            if md.Name()=="Non3gppDevice" && step.Field=="connection_information" && d.cursor==d.limit {continue}
''' if rx else '''            if md.Name()=="Non3gppDevice" && step.Field=="connection_information" && msg.WhichOneof(md.Oneofs().ByName("connection_information"))==nil {continue}
''',start('LayoutStepsMode'))
    if rx:
        # Independent framing consumed the complete optional IE. Commit a
        # bounded prefix for NSSAI. Remove a failed definitions value atomically.
        insert('ieMsg := msg.Mutable(f.Desc).Message()\n','''        if f.Desc.Message().Name()=="Nssai" {
            cap:=0
            switch f.Desc.Name(){
            case "allowed_nssai": cap=8
            case "configured_nssai","pending_nssai": cap=16
            }
            j:=0
            for i:=0;i<cap && j<len(value);i++{
                l:=int(value[j])
                if (l!=1 && l!=2 && l!=4 && l!=5 && l!=8)||j+1+l>len(value){break}
                j+=1+l
                if i+1==cap{value=value[:j]}
            }
        }
        if f.Desc.Message().Name()=="OperatorDefinedAccessCategoryDefinitions" {
            if err:=s.decodeMessageValue(f.Desc.Message(),ieMsg,value,ctx);err!=nil{
                return nil,err
            }
            ls:=ieMsg.Get(ieMsg.Descriptor().Fields().ByName("definitions")).List()
            if ls.Len()>32 {msg.Clear(f.Desc)}
            continue
        }
''')
    else:
        insert('\n','''    if f.Desc.Message().Name()=="Nssai"{
        cap:=16
        if f.Desc.Name()=="allowed_nssai" || f.Desc.Name()=="requested_nssai"{cap=8}
        if element.Get(element.Descriptor().Fields().ByName("snssai_values")).List().Len()>cap{
            return nil,&Error{Code:ErrInvalidLength,Field:string(f.Desc.Name()),Offset:-1,Message:"NSSAI count"}
        }
    }
''',start('IEOccurrence'))
        insert('list := msg.Get(f.Desc).List()\n','''    if md.Name()=="OperatorDefinedAccessCategoryDefinitions" && list.Len()>32 {
        return &Error{Code:ErrInvalidLength,Field:step.Field,Offset:-1,Message:"definition count"}
    }
''',start('RepeatedElement'))
    dest=gen/('u1_'+mode+'.go')
    dest.write_text(src)
    overlay['Replace'][key]=str(dest)
(gen/'u1.json').write_text(json.dumps(overlay))
