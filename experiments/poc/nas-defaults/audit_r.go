// Finite Registration Accept trial. Only the empty forms of 01,03,04
// and values provably below the minimum or truncated are exercised.
package nascodec

import (
    "errors"
    "fmt"
)

var requiredR=errors.New("R mandatory evidence")

// Preserve observation order independently from clause priority.
// Secondary is an instrumentation channel outside the logical scratch model.
func (q *qTrial) noteR(code,action string,bit int) {
    rank:=func(c string)int{
        switch c{
        case "REQUIRED":return 1
        case "ORDER","UNKNOWN","REPEAT":return 2
        default:return 3
        }
    }
    if q.Secondary=="-"{q.Secondary=""}else{q.Secondary+="|"}
    q.Secondary+=fmt.Sprintf("%s@%d",code,bit)
    if q.Code==""||rank(code)<rank(q.Code){q.mark(code,action,bit)}
}

func (q *qTrial) type6R(w []byte, end int) error {
    if end-q.At<3{return qDomain}
    var seen [5]bool
    var last byte
    // Reserve storage for the largest possible retained subsequence.
    if err:=q.pay(0,0,end-q.start,2);err!=nil{return err}
    out:=make([]byte,3,end-q.start)
    out[0]=125
    for q.At<end {
        if err:=q.pay(0,1,16,3);err!=nil{return err}
        start:=q.At
        if end-start<3 {
            q.noteR("TAIL","END_CONTAINER",start*8)
            if _,err:=q.take(w,end,end-start,3);err!=nil{return err}
            q.live-=16
            break
        }
        h,err:=q.take(w,end,3,3);if err!=nil{return err}
        id,n:=h[0],beQ(h[1:])
        if n>end-q.At {
            q.noteR("TAIL","END_CONTAINER",start*8)
            if _,err=q.take(w,end,end-q.At,3);err!=nil{return err}
            q.live-=16
            break
        }
        // The IEI space is local. An unknown comprehension-required IE
        // escalates instead of entering optional syntax recovery.
        if id&0xfe==0x7e {
            q.noteR("REQUIRED","MANDATORY_ERROR",start*8)
            return requiredR
        }
        v,err:=q.take(w,end,n,3);if err!=nil{return err}
        switch {
        case id<1||id>4:q.noteR("UNKNOWN","IGNORE",start*8)
        case seen[id]:q.noteR("REPEAT","IGNORE",start*8)
        case id<last:q.noteR("ORDER","IGNORE",start*8)
        default:
            seen[id]=true
            last=id
            switch {
            case id==2 && n<14, id>=3 && n==1 && int(v[0])>0:
                q.noteR("SYNTAX","OMIT_CHILD",start*8)
            case n==0 && id!=2:out=append(out,w[start:q.At]...)
            default:return qDomain
            }
        }
        q.live-=16
    }
    if len(out)>3{
        out[1]=byte((len(out)-3)>>8);out[2]=byte(len(out)-3)
        q.projected=out
    }
    return nil
}
