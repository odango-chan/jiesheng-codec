// Finite Registration Accept trial. Only the empty forms of 01,03,04
// and values provably below the minimum or truncated are exercised.
package nascodec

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
            q.mark("TAIL","END_CONTAINER",start*8)
            if _,err:=q.take(w,end,end-start,3);err!=nil{return err}
            q.live-=16
            break
        }
        h,err:=q.take(w,end,3,3);if err!=nil{return err}
        id,n:=h[0],beQ(h[1:])
        if n>end-q.At {
            q.mark("TAIL","END_CONTAINER",start*8)
            if _,err=q.take(w,end,end-q.At,3);err!=nil{return err}
            q.live-=16
            break
        }
        // The IEI space is local. An unknown comprehension-required IE
        // escalates instead of entering optional syntax recovery.
        if id&0xfe==0x7e {
            q.mark("REQUIRED","MANDATORY_ERROR",start*8)
            return qFrame
        }
        v,err:=q.take(w,end,n,3);if err!=nil{return err}
        switch {
        case id<1||id>4:q.mark("UNKNOWN","IGNORE",start*8)
        case seen[id]:q.mark("REPEAT","IGNORE",start*8)
        case id<last:q.mark("ORDER","IGNORE",start*8)
        default:
            seen[id]=true
            last=id
            switch {
            case id==2 && n<14, id>=3 && n==1 && int(v[0])>0:
                q.mark("SYNTAX","OMIT_CHILD",start*8)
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
