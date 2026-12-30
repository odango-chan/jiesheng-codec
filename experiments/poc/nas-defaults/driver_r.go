package main
import(
    "bytes"
    "fmt"
    "os"
    nas "github.com/odango-chan/nas-codec"
)
func auditR(a *nas.Schema){
    // First to last within a list. Same QRI, opposite operation order.
    for _,hex:=range []string{"2e0100cb7a000801000140010001c0","2e0100cb7a0008010001c001000140"} {
        w:=bytesQ(hex)
        d,err:=a.Decode(w,nas.DecodeOptions{});must(err)
        b,err:=a.Encode(d.Message,nas.EncodeOptions{});must(err)
        requireO(bytes.Equal(b,w),"rule order",hex)
        fmt.Println("R-order",hex)
    }
    base:=bytesQ("7e00420101")
    suffix:=bytesQ("4b0101")
    ctrl,err:=a.Decode(joinQ(base,suffix),nas.DecodeOptions{});must(err)
    trials:=[][3]string{
        {"010000030000040000","010000030000040000",""},
        {"020000030000","030000","SYNTAX"},
        {"03000101040000","040000","SYNTAX"},
        {"0300000400","030000","TAIL"},
        {"03000004","030000","TAIL"},
        {"030000040001","030000","TAIL"},
        {"03000101030000040000","040000","REPEAT"},
        {"040000030000","040000","ORDER"},
        {"030000030000040000","030000040000","REPEAT"},
        {"020000","","SYNTAX"},
        {"0200007e0000","","REQUIRED"},
        {"7d000003000104040000","040000","UNKNOWN"},
    }
    // Every possible unknown key. Include the outer tag, high-bit tags and 7E/7F.
    for i:=0;i<256;i++{
        if i>=1&&i<=4{continue}
        label:="UNKNOWN";if i==126||i==127{label="REQUIRED"}
        trials=append(trials,[3]string{fmt.Sprintf("%02x0000040000",i),"040000",label})
    }
    report,err:=os.Create("../r-container.csv");must(err);defer report.Close()
    fmt.Fprintln(report,"wire,code,retained,resume,raw_accepted,observations")
    hist:=map[string]int{}
    for _,row:=range trials{
        start:=joinQ(base,bytesQ("7d00"+fmt.Sprintf("%02x",len(row[0])/2)+row[0]))
        wire:=joinQ(start,suffix)
        raw,rawErr:=a.Decode(wire,nas.DecodeOptions{})
        v,t,e:=a.DecodeQ(wire,len(base),bigQ)
        hist[row[2]]++
        requireO(t.Code==row[2],row,t,e)
        switch row[0]{
        case "03000101030000040000":requireO(t.Secondary=="SYNTAX@64|REPEAT@96",t)
        case "0200007e0000":requireO(t.Secondary=="SYNTAX@64|REQUIRED@88",t)
        case "7d000003000104040000":requireO(t.Secondary=="UNKNOWN@64|SYNTAX@88",t)
        }
        out:=""
        if row[2]=="REQUIRED"{
            requireO(e!=nil&&e.Error()=="R mandatory evidence"&&v==nil&&t.Resume==0,row)
        }else{
            requireO(e==nil&&v.Cursor==len(wire)&&t.Resume==len(start)&&t.Used[0]==len(start)-len(base),row,t,e)
            requireO(bytes.Equal(v.Base.Wire,wire)&&bytes.Equal(marshal(v.Base.Message),marshal(ctrl.Message)),row)
            out=fmt.Sprintf("%x",v.Additional)
            expected:=""
            if row[1]!=""{expected=fmt.Sprintf("7d%04x%s",len(row[1])/2,row[1])}
            requireO(out==expected,row,out)
            h,err:=a.Encode(v.Base.Message,nas.EncodeOptions{});must(err)
            encoded,_,err:=v.EmitQ(h,len(base),bigQ);must(err)
            requireO(bytes.Equal(encoded,joinQ(joinQ(base,bytesQ(expected)),suffix)),row)
            for i:=range t.Used{
                lim:=t.Used;lim[i]--
                f,z,err:=a.DecodeQ(wire,len(base),lim)
                requireO(f==nil&&err!=nil&&z.Axis==i,row,z)
            }
            f,z,err:=a.DecodeQ(wire[:len(wire)-1],len(base),bigQ)
            requireO(f==nil&&err!=nil&&z==t,row)
        }
        f,z,err:=a.DecodeQ(start[:len(start)-1],len(base),bigQ)
        requireO(f==nil&&err!=nil&&z.Resume==0&&z.Code=="",row)
        fmt.Fprintf(report,"%x,%s,%s,%d,%t,%s\n",wire,t.Code,out,t.Resume,rawErr==nil&&raw!=nil,t.Secondary)
    }
    fmt.Println("R-container",len(trials),hist)
}
