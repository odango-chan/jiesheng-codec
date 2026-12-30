// Finite receiver model for the audited message shapes only. No runtime dispatch.
// Classify from bytes, before consulting the ledger. Keep raw errors observable.
package main

import (
    "bytes"
    "encoding/csv"
    "encoding/hex"
    "encoding/binary"
    "fmt"
    "os"
    "strings"

    nas "github.com/odango-chan/nas-codec"
)

func requireO(ok bool, args ...any) {
    if !ok { panic(fmt.Sprint(args...)) }
}

func boundO(w []byte, start int) int {
    if start+3>len(w) {return -1}
    end:=start+3+int(binary.BigEndian.Uint16(w[start+1:]))
    if end>len(w) {return -1}
    return end
}

func roundO(a *nas.Schema, w []byte) ([]byte,string) {
    d,e:=a.Decode(w,nas.DecodeOptions{})
    if e!=nil {return nil,"D-"+diagnostic(e)}
    x,err:=enc(a,d.Message.ProtoReflect().Descriptor().FullName(),marshal(d.Message))
    if err!="" {return nil,"E-"+err}
    return x,""
}

// Return a generic optional-IE view, plus the untouched evidence for procedures.
// A physical overrun has no recovery boundary. A schema failure alone never authorizes a skip.
func viewO(a *nas.Schema, w []byte) (string,string,[]byte) {
    h:=4
    if w[0]==0x7e {h=5}
    end:=boundO(w,h)
    if end<0 {return "UNBOUNDED","",nil}
    raw:=w[:end]
    value:=raw[h+3:]
    tx,rx,errPrefix:="STRUCTURE_OK","PRESENT",""
    expected:=bytes.Clone(raw)
    switch {
    case h==4 && w[h]==0x7a:
        n:=int(binary.BigEndian.Uint16(value[1:3]))
        requireO(n>=1 && n<=3 && len(value)>=3+n && value[3]>>5==6,"shape ",raw)
        dl:=w[3]==0xcb
        switch {
        case value[3]&15!=0:
            tx,rx,errPrefix="DENY_COUNT","ABSENT","D-INVALID_LENGTH/"+fmt.Sprint(3+n)+"/R-COUNT-QOSRULE-PACKET-FILTERS/"
        case n>=2 && value[4]==80:
            tx,rx,errPrefix="DENY_RESERVED","ABSENT","E-INVALID_LENGTH/-1///qos_rule_precedence//"
        case n==3 && dl && value[5]&63==0:
            tx,errPrefix="DENY_DL_ZERO","E-INVALID_LENGTH/-1///qos_flow_identifier//"
        case n==3 && dl && value[5]&64!=0:
            tx,rx="ZERO_SPARE","PRESENT_MASKED"
            expected[h+8] &^=64
        }
    case h==4 && w[h]==0x71:
        requireO(value[0]==2 && (value[2]==3 || value[2]==6),"mbs")
        extent:=3+int(value[2])
        if value[1]&1!=0 {
            extent+=8
            if value[1]&16!=0 {extent+=24}
        }
        if len(value)<extent {
            requireO(len(value)==extent-1,"cut")
            tx,rx,errPrefix="DENY_TRUNCATED","ABSENT","D-TRUNCATED/"
        } else {
            requireO(bytes.Equal(value[extent:],[]byte{2,0,3,1,2,3}),"MBS successor")
        }
    case h==5 && w[h]==0x71:
        l:=binary.BigEndian.Uint16(value[:2])
        requireO(binary.BigEndian.Uint16(value[6:8])==0 && value[5]&4!=0,"LCI")
        if value[5]&8==0 {
            requireO(l==6,"CAG entry")
            tx,rx,errPrefix="DENY_EMPTY_L6","ABSENT","D-INVALID_LENGTH/6///length_of_cag_id_list//"
        } else {requireO(l==15 && binary.BigEndian.Uint16(value[8:])==7,"additional list")}
    case h==5 && w[h]==0x7d:
        requireO(boundO(value,0)==3 && boundO(value,3)==6 && value[0]==1 && value[3]==4,"inner")
        tx="EMPTY_TLV_E"
    default: panic("outside fixture domain")
    }
    out,err:=roundO(a,raw)
    if errPrefix!="" {requireO(strings.HasPrefix(err,errPrefix),"unexpected diagnostic ",err," vs ",errPrefix," ",raw)
    } else {requireO(err=="" && bytes.Equal(out,expected),"round trip ",raw," ",err," ",out)}
    if rx!="ABSENT" {return rx,tx,nil}
    evidence:=bytes.Clone(w[h:end])
    projected:=append(bytes.Clone(w[:h]),w[end:]...)
    result,why:=roundO(a,projected)
    requireO(why=="" && bytes.Equal(result,projected),"projection ",projected," ",why," ",result)
    return rx,tx,evidence
}

func receiverAudit(a *nas.Schema,path string) {
    f,e:=os.Open(path);must(e);defer f.Close()
    rows,e:=csv.NewReader(f).ReadAll();must(e)
    requireO(len(rows)==417 && rows[0][12]=="tx" && rows[0][13]=="rx","columns")
    histogram:=map[string]int{}
    seen:=map[string]bool{}
    unique:=map[string]int{}
    siblings,cuts:=0,0
    for _,r:=range rows[1:] {
        w,e:=hex.DecodeString(r[2]);must(e)
        rx,tx,ev:=viewO(a,w)
        requireO(tx==r[12] && rx==r[13],"mismatch ",r[0]," ",tx," ",rx)
        histogram[rx]++
        if !seen[r[2]] {unique[rx]++;seen[r[2]]=true}
        cut,_,_:=viewO(a,w[:len(w)-1])
        requireO(cut=="UNBOUNDED","unsafe skip")
        cuts++
        if rx=="ABSENT" && r[1]=="D" {
            h:=4
            if w[0]==0x7e {h=5}
            requireO(bytes.Equal(ev,w[h:]),"lost evidence")
            if w[h]==0x7a {
                // Real optional ePCO after Requested / Authorized QoS rules.
                plus:=append(bytes.Clone(w),0x7b,0,1,0x80)
                x,y,z:=viewO(a,plus)
                requireO(x==rx && y==tx && bytes.Equal(z,ev),"sibling")
                siblings++
            }
        }
    }
    fmt.Println("O-VIEW",histogram,"distinct",len(seen),unique,"outer cuts",cuts,"ePCO",siblings)
    requireO(histogram["ABSENT"]==378 && histogram["PRESENT"]==34 && unique["ABSENT"]==374 && unique["PRESENT"]==31 && unique["PRESENT_MASKED"]==2 && histogram["PRESENT_MASKED"]==4 && len(seen)==407 && siblings==368,"inventory")
    // Exhaust the precedence octet, with and without a QFI, at both DQR settings.
    tested,excluded:=0,0
    for _,header:=range [][]byte{{0x2e,1,1,0xc9},{0x2e,1,0,0xcb}} {
        for _,op:=range []byte{0xc0,0xd0} {
            for _,n:=range []byte{2,3} {
                for v:=0;v<256;v++ {
                    w:=append(bytes.Clone(header),0x7a,0,3+n,1,0,n,op,byte(v))
                    if n==3 {w=append(w,1)}
                    rx,tx,_:=viewO(a,w)
                    if v==80 {requireO(rx=="ABSENT" && tx=="DENY_RESERVED","80");excluded++
                    } else {requireO(rx=="PRESENT" && tx=="STRUCTURE_OK","non-reserved")}
                    tested++
                }
            }
        }
    }
    fmt.Println("O-PRECEDENCE",tested,"excluded",excluded,"exact",tested-excluded)
}
