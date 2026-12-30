// Finite Q witness. Included only in the temporary reference overlay.
// The caller selects a trial. This code never reads a ledger or a probe ID.
package nascodec

import (
    "encoding/binary"
    "errors"
)

type QCost [6]int // extent, steps, instances, cumulative scratch, live peak, depth
type QTrace struct {
    Used QCost
    Axis int
    Code, Action, Secondary string
    Bit, Frontier, UnitEnd, Resume, At int
}
type QView struct {
    Base *Decoded // ordinary fields; the audited occurrence is in Additional
    Additional []byte // canonical retained TLV-E, separate from raw Base.Wire
    Cursor int
}
type qTrial struct {
    QTrace
    limit QCost
    start,live int
    projected []byte
    slots [2][16]byte
}
var qBudget=errors.New("Q exhausted")
var qFrame=errors.New("Q unbounded")
var qDomain=errors.New("Q outside witness")

// Atomic pre-charge. A failed reservation consumes nothing.
func (q *qTrial) pay(n,rep,alloc,depth int) error {
    u:=q.Used
    u[0]+=n; u[1]++; u[2]+=rep; u[3]+=alloc
    if q.live+alloc>u[4] {u[4]=q.live+alloc}
    if depth>u[5] {u[5]=depth}
    for i,x:=range u {
        if x>q.limit[i] {q.Axis=i; return qBudget}
    }
    q.live+=alloc; q.Used=u
    return nil
}
func (q *qTrial) take(w []byte,end,n,depth int)([]byte,error){
    if n<0 || n>end-q.At {return nil,qFrame}
    if e:=q.pay(n,0,0,depth);e!=nil{return nil,e}
    q.At+=n
    return w[q.At-n:q.At:q.At],nil
}
func (q *qTrial) mark(code,action string,bit int){
    q.Code=code; q.Action=action; q.Bit=bit; q.Frontier=q.At
}
func beQ(b []byte) int {return int(binary.BigEndian.Uint16(b))}

func (q *qTrial) run(w []byte,start int) error {
    if q.At!=start+3{return qDomain}
    h:=w[start:q.At:q.At]
    var e error
    n:=beQ(h[1:])
    if n>len(w)-q.At{return qFrame}
    end:=q.At+n
    if e=q.pay(0,1,16,2);e!=nil{return e}
    defer func(){q.live-=16}()
    binary.BigEndian.PutUint64(q.slots[0][:],uint64(end))
    switch {
    case h[0]==0x7a && start==4:
        b,e:=q.take(w,end,4,2);if e!=nil{return e}
        if beQ(b[1:])!=n-3 || b[3]>>5!=6 || b[3]&15==0{return qDomain}
        q.mark("COUNT_CONTRADICTION","OMIT",84)
        tail,e:=q.take(w,end,end-q.At,2);if e!=nil{return e}
        if len(tail)>0 && tail[0]==80{q.Secondary="RESERVED_80"}
        if len(tail)==2 && w[3]==0xcb && tail[1]&63==0{q.Secondary="DL_TX_ZERO"}
    case h[0]==0x71 && start==5:
        b,e:=q.take(w,end,8,2);if e!=nil{return e}
        if beQ(b)!=6 || b[5]&6!=4 || beQ(b[6:])!=0{return qDomain}
        q.mark("CAG_EMPTY_BOTH","OMIT",64)
    case h[0]==0x71 && start==4:
        b,e:=q.take(w,end,3,2);if e!=nil{return e}
        width:=4;if b[1]==17{width=16}
        if b[1]!=1 && b[1]!=17 || int(b[2])+2*width!=end-q.At+1{return qDomain}
        if _,e=q.take(w,end,end-q.At,2);e!=nil{return e}
        q.mark("MBS_TRUNCATION","OMIT",end*8)
    case h[0]==0x7b && start==4:
        if e=q.list(w,end,w[3]==0xc9);e!=nil{return e}
    default:return qDomain
    }
    if q.At!=end {if _,e=q.take(w,end,end-q.At,1);e!=nil{return e}}
    q.Resume=end
    return nil
}

func (q *qTrial) list(w []byte,end int,up bool)error{
    b,e:=q.take(w,end,1,2);if e!=nil{return e}
    if b[0]!=128{return qDomain}
    kept:=0
    defer func(){q.live=16}() // drop both temporary unit slots on every exit
    for i:=0;i<2;i++ {
        if e=q.pay(0,1,16,3);e!=nil{return e}
        k,e:=q.take(w,end,2,3);if e!=nil{return e}
        id:=beQ(k)
        width:=1
        if id==65||id==81||id==86||!up&&(id==35||id==36||id>=48&&id<=50){width=2}
        length:=q.At
        l,e:=q.take(w,end,width,3);if e!=nil{return e}
        n:=int(l[0]);if width==2{n=beQ(l)}
        if n>end-q.At{return qFrame}
        next:=q.At+n
        binary.BigEndian.PutUint64(q.slots[1][:],uint64(next))
        if i==0 {
            q.UnitEnd=next
            if n>1{return qDomain}
            switch {
            case up && (id==35||id==36||id==49||id==50):
                kept=id
                q.mark("OK","KEEP",-1)
                if n>0{q.mark("NONEMPTY_INDICATOR","DROP_CONTENT",length*8)}
            case id==86:
                q.mark("POLICY_SHORT","DROP_POLICY",length*8)
            case id==35||id==36||id==81||n==0:
                q.mark("SHORT_VALUE","OMIT",length*8)
            default:
                pos:=q.At*8
                v,e:=q.take(w,next,1,3);if e!=nil{return e}
                if v[0]!=0x78{return qDomain}
                switch id{
                case 48:
                    if up{q.mark("ATSSS_RESERVED","OMIT",pos+4)}else{q.mark("ATSSS_STATUS","OMIT",next*8)}
                case 49:q.mark("DNS_UNKNOWN","OMIT",pos)
                case 50:q.mark("ECS_SPARE","DROP_ECS",pos+4)
                case 65:q.mark("AA_UNKNOWN","DROP_UNKNOWN",pos)
                default:return qDomain
                }
            }
        }else{
            if id!=1||next!=end{return qDomain}
            if up && n!=0 || !up && n!=0 && n!=16{return qDomain}
            if !up && n==0{q.Secondary="DL_0001_L0"}
            if q.Secondary=="-" && q.Action!="OMIT"{
                size:=4+3+n
                if kept!=0{size+=3}
                if e=q.pay(0,0,size,3);e!=nil{return e}
                q.projected=make([]byte,0,size)
                q.projected=append(q.projected,123,0,byte(size-3),128)
                if kept!=0{q.projected=append(q.projected,0,byte(kept),0)}
                q.projected=append(q.projected,0,1,byte(n))
            }
        }
        if q.At<next{
            value,e:=q.take(w,next,next-q.At,3);if e!=nil{return e}
            if i==1&&q.projected!=nil{q.projected=append(q.projected,value...)}
        }
        q.live-=16
    }
    return nil
}

// No caller-visible cursor, structured value or send buffer on failure.
// Trace.At is an internal high-water mark, not a return cursor.
func (s *Schema) DecodeQ(w []byte,start int,limit QCost)(*QView,QTrace,error){
    t:=&qTrial{start:start,limit:limit,QTrace:QTrace{Axis:-1,Secondary:"-"}}
    d,e:=s.Decode(w,DecodeOptions{trial:t})
    if e!=nil{return nil,t.QTrace,e}
    if t.Resume==0{return nil,t.QTrace,qDomain}
    return &QView{d,t.projected,len(w)},t.QTrace,nil
}

// Encode the composed view into private storage. The ordinary PB encode is
// independently checked in the driver. Its implementation costs are excluded.
func (v *QView) EmitQ(base []byte,h int,limit QCost)([]byte,QTrace,error){
    t:=qTrial{limit:limit,QTrace:QTrace{Axis:-1}}
    size:=len(base)+len(v.Additional)
    if e:=t.pay(0,0,size,1);e!=nil{return nil,t.QTrace,e}
    buf:=make([]byte,0,size)
    for _,part:=range [][]byte{base[:h],v.Additional,base[h:]}{
        if len(part)==0{continue}
        if e:=t.pay(0,1,0,2);e!=nil{return nil,t.QTrace,e}
        for _,b:=range part{
            if e:=t.pay(1,0,0,2);e!=nil{return nil,t.QTrace,e}
            buf=append(buf,b)
            t.At++
        }
    }
    return buf,t.QTrace,nil
}
