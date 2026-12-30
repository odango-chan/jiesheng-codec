package main
import (
    "bytes"
    "encoding/csv"
    "encoding/hex"
    "fmt"
    "os"
    "strconv"
    "strings"
    nas "github.com/odango-chan/nas-codec"
)
var bigQ=nas.QCost{100000,100000,100000,100000,100000,100000}
func bytesQ(s string)[]byte{b,e:=hex.DecodeString(s);must(e);return b}
func numberQ(s string)int{x,e:=strconv.Atoi(s);must(e);return x}
func joinQ(a,b []byte)[]byte{return append(bytes.Clone(a),b...)}

// Structural eligibility of this finite experiment only. Outside it use P.
// Includes the 300 count contradictions without an L/P diagnostic delta.
func eligibleQ(w []byte)int{
    if len(w)<11{return 0}
    if bytes.HasPrefix(w,bytesQ("7e0042010171")) && boundO(w,5)==len(w) &&
        bytes.HasPrefix(w[8:],bytesQ("000600f110040000")){return 5}
    if !bytes.HasPrefix(w,bytesQ("2e0101c9"))&&!bytes.HasPrefix(w,bytesQ("2e0100cb"))||boundO(w,4)!=len(w){return 0}
    switch w[4]{
    case 0x7a:
        if len(w)<=13 && w[7]==1&&w[8]==0&&int(w[9])==len(w)-10&&w[10]>>5==6&&w[10]&15!=0{return 4}
    case 0x71:
        if w[3]==0xcb && w[7]==2 && (w[9]==3||w[9]==6) &&
            (w[8]==1&&len(w)==17+int(w[9])||w[8]==17&&len(w)==41+int(w[9])){return 4}
    case 0x7b:
        if w[7]!=128||w[8]!=0||len(w)<14||!bytes.HasSuffix(w,bytesQ("000100")){return 0}
        switch w[9]{case 35,36,48,49,50,65,81,86:default:return 0}
        at:=11;if w[3]==0xcb||w[9]>=65{at++;if w[10]!=0{return 0}}
        if len(w)==at+3&&w[at-1]==0||len(w)==at+4&&w[at-1]==1&&w[at]==120{return 4}
    }
    return 0
}
func campaignQ(a *nas.Schema,w []byte)(*nas.Decoded,error){
    if os.Getenv("ACTIVE_Q")=="1"{
        if h:=eligibleQ(w);h>0 {
            v,t,e:=a.DecodeQ(w,h,bigQ);must(e)
            fmt.Printf("Q-active %x %s %x\n",w,t.Code,v.Additional)
            // A gain over P lacks a successful baseline PB. Compare Q and R
            // directly, including recovered re-encoding and diagnostic evidence.
            base,err:=a.Encode(v.Base.Message,nas.EncodeOptions{});must(err)
            sent,usage,err:=v.EmitQ(base,h,bigQ);must(err)
            fmt.Printf("RX-identity %x %x %x %d %v %x %v\n",w,marshal(v.Base.Message),v.Base.Wire,v.Cursor,t,sent,usage)
            return v.Base,nil
        }
    }
    return a.Decode(w,nas.DecodeOptions{})
}
func auditQ(a *nas.Schema,path string){
    f,e:=os.Open(path);must(e);defer f.Close()
    rows,e:=csv.NewReader(f).ReadAll();must(e)
    out,e:=os.Create("../q-trace.csv");must(e);defer out.Close()
    log:=csv.NewWriter(out)
    must(log.Write(strings.Fields("id code bit frontier unit_end resume secondary cursor projection decode_usage encode_usage")))
    hist:=map[string]int{}
    for _,r:=range rows[1:]{
        w:=bytesQ(r[2]);original:=bytes.Clone(w);h:=eligibleQ(w)
        check:=func(ok bool,x ...any){if !ok{panic(fmt.Sprint(r[0]," ",x))}}
        check(h>0,"ineligible")
        raw,err:=a.Decode(w,nas.DecodeOptions{})
        check(raw==nil&&diagnostic(err)==r[4],"P",err)
        v,t,e:=a.DecodeQ(w,h,bigQ);check(e==nil,"trial",e,t)
        check(t.Code==r[9]&&t.Action==r[8]&&t.Bit==numberQ(r[10])&&t.Frontier==numberQ(r[11])&&t.Resume==numberQ(r[12]),"location",t)
        check(t.At==len(w)&&t.Used[0]==len(w)-h&&v.Cursor==len(w)&&bytes.Equal(v.Base.Wire,w),"cursor",t)
        check(t.Secondary==strings.Split(r[13],"@")[0],"secondary",t)
        if r[18]!="-" {check(t.UnitEnd==numberQ(r[18]),"unit",t)}
        want:=[]byte(nil)
        if r[15]=="PRESENT"{
            want=bytesQ("7b000480000100")
            if r[8]=="KEEP"||r[8]=="DROP_CONTENT"{want=bytesQ("7b00078000"+r[0][5:7]+"00000100")}
        }
        check(bytes.Equal(v.Additional,want),"projection",v.Additional,want)
        base,e:=a.Encode(v.Base.Message,nas.EncodeOptions{});check(e==nil&&bytes.Equal(base,w[:h]),"ordinary",base,e)
        sent,u,e:=v.EmitQ(base,h,bigQ);check(e==nil&&bytes.Equal(sent,joinQ(base,want)),"output")
        must(log.Write([]string{r[0],t.Code,fmt.Sprint(t.Bit),fmt.Sprint(t.Frontier),fmt.Sprint(t.UnitEnd),fmt.Sprint(t.Resume),t.Secondary,fmt.Sprint(v.Cursor),hex.EncodeToString(sent),fmt.Sprint(t.Used),fmt.Sprint(u.Used)}))
        again,tr,e:=a.DecodeQ(w,h,t.Used);check(e==nil&&tr==t&&bytes.Equal(again.Additional,want),"exact")
        againOut,ur,e:=again.EmitQ(base,h,u.Used);check(e==nil&&ur==u&&bytes.Equal(againOut,sent),"send exact")
        for i:=0;i<6;i++{
            l:=t.Used;l[i]--
            fail,z,e:=a.DecodeQ(w,h,l)
            check(e!=nil&&fail==nil&&z.Axis==i&&z.At==h+z.Used[0],"short decode",i,z,e)
            l=u.Used;l[i]--
            buf,z,e:=v.EmitQ(base,h,l)
            check(e!=nil&&buf==nil&&z.Axis==i&&z.At==z.Used[0],"short send",i,z,e)
            hist["short_each_direction"]++
        }
        // Every proper prefix of the step schedule must fail without publishing.
        for steps:=0;steps<t.Used[1];steps++{
            lim:=bigQ;lim[1]=steps
            f,z,e:=a.DecodeQ(w,h,lim)
            check(f==nil&&e!=nil&&z.Axis==1&&z.Used[1]==steps&&z.Used[0]==z.At-h,"decode step",steps,z)
            hist["decode_prefix"]++
        }
        for steps:=0;steps<u.Used[1];steps++{
            lim:=bigQ;lim[1]=steps
            b,z,e:=v.EmitQ(base,h,lim)
            check(b==nil&&e!=nil&&z.Axis==1&&z.Used[1]==steps&&z.Used[0]==z.At,"encode step",steps,z)
            hist["encode_prefix"]++
        }
        // Incomplete parent wins over child-enter charge. Unpaid header wins first.
        bad:=w[:len(w)-1]
        l:=bigQ;l[2]=0
        fail,z,e:=a.DecodeQ(bad,h,l)
        check(fail==nil&&e!=nil&&e.Error()=="Q unbounded"&&z.Used[0]==3&&z.Code=="","frame",e,z)
        l[0]=2;fail,z,e=a.DecodeQ(bad,h,l)
        check(fail==nil&&e!=nil&&z.Axis==0&&z.Used[0]==0,"precharge",z)
        suffix:=bytesQ("7b000180")
        if h==5{suffix=bytesQ("7d0003040000")}
        if w[h]==0x7b{suffix=bytesQ("7a0004010001c0")}
        extended:=joinQ(w,suffix)
        sibling,st,e:=a.DecodeQ(extended,h,bigQ)
        check(e==nil&&st==t&&sibling.Cursor==len(extended)&&bytes.Equal(sibling.Base.Wire,extended)&&bytes.Equal(sibling.Additional,want),"suffix",e,st)
        ctrl,e:=a.Decode(joinQ(w[:h],suffix),nas.DecodeOptions{})
        check(e==nil&&bytes.Equal(marshal(ctrl.Message),marshal(sibling.Base.Message)),"sibling fields",e)
        actual,e:=a.Encode(sibling.Base.Message,nas.EncodeOptions{})
        check(e==nil&&bytes.Equal(actual,joinQ(w[:h],suffix)),"sibling wire",e,actual)
        fail,z,e=a.DecodeQ(extended[:len(extended)-1],h,bigQ)
        check(fail==nil&&e!=nil&&z==t,"late failure",e,z)
        if r[1]=="epco" {
            inner:=bytes.Clone(extended);inner[t.UnitEnd+2]=1
            fail,z,e=a.DecodeQ(inner,h,bigQ)
            check(fail==nil&&e!=nil&&e.Error()=="Q unbounded"&&z.At==len(w),"borrow",z)
            if r[5]=="DL"{
                fixed:=joinQ(w[:len(w)-1],bytesQ("1020010db8000000000000000000000001"))
                fixed[6]+=16
                alt,at,e:=a.DecodeQ(fixed,h,bigQ)
                check(e==nil&&at.Secondary=="-"&&at.Code==t.Code&&at.UnitEnd==t.UnitEnd&&at.Resume==len(fixed),"DL control",e,at)
                expect:=[]byte(nil)
                if t.Action!="OMIT"{expect=joinQ(bytesQ("7b001480"),fixed[t.UnitEnd:]);hist["DL_restored"]++}
                check(bytes.Equal(alt.Additional,expect),"DL projection",alt.Additional)
                hist["DL_controls"]++
            }
        }
        fresh,rt,e:=a.DecodeQ(w,h,t.Used);check(e==nil&&rt==t&&bytes.Equal(fresh.Additional,want),"retry")
        check(bytes.Equal(w,original),"mutated")
        hist[r[15]]++;hist["suffix_and_abort"]++
    }
    log.Flush();must(log.Error())
    fmt.Println("Q-witness",hist)
}
