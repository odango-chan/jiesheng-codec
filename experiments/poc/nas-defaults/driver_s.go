// Reference probes for length ownership. Bytes in delegated bodies are synthetic.
package main
import (
    "bytes"
    "fmt"
    "os"
    nas "github.com/odango-chan/nas-codec"
    pr "google.golang.org/protobuf/reflect/protoreflect"
)
func liS(n,intWidth int)[]byte{
    if n<0||n>=1<<(8*intWidth){return nil}
    return []byte{byte(n>>8),byte(n)}[2-intWidth:]
}
func growS(m pr.Message,field string)bool{
    found:=false
    m.Range(func(f pr.FieldDescriptor,v pr.Value)bool{
        if f.Kind()==pr.BytesKind&&string(f.Name())==field{
            m.Set(f,pr.ValueOfBytes(append(bytes.Clone(v.Bytes()),1)))
            found=true
        }else if f.Message()!=nil{
            if f.IsList(){for i:=0;i<v.List().Len()&&!found;i++{found=growS(v.List().Get(i).Message(),field)}}else{found=growS(v.Message(),field)}
        }
        return !found
    })
    return found
}
func probeS(a *nas.Schema,arm string){
    f,err:=os.Create("../s-"+arm+".csv");must(err);defer f.Close()
    fmt.Fprintln(f,"case,length,status,grown")
    probe:=func(tag string,w []byte,n int,field string) {
        original:=bytes.Clone(w)
        d,e:=a.Decode(w,nas.DecodeOptions{})
        status,grown:="exact","-"
        if e!=nil{requireO(d==nil,"partial decode");status="D-"+diagnostic(e)}else{
            b,x:=a.Encode(d.Message,nas.EncodeOptions{})
            if x!=nil{requireO(b==nil,"partial encode");status="E-"+diagnostic(x)}else if !bytes.Equal(b,w){status="changed"}
            if field!=""{
                if field=="u1"{
                    p:=d.Message.ProtoReflect()
                    grew:=false
                    p.Range(func(fd pr.FieldDescriptor,val pr.Value)bool{
                        if fd.Message()!=nil && (fd.Message().Name()=="OperatorDefinedAccessCategoryDefinitions"||fd.Name()=="allowed_nssai"){
                            q:=val.Message()
                            q.Range(func(child pr.FieldDescriptor,item pr.Value)bool{
                                if child.IsList(){ls:=item.List();ls.Append(ls.Get(0));grew=true;return false}
                                return true
                            })
                        }
                        return !grew
                    })
                    requireO(grew,"missing list")
                }else if field=="rules"{
                    p:=d.Message.ProtoReflect()
                    q:=p.Get(p.Descriptor().Fields().ByName("authorized_qos_rules")).Message()
                    q.Range(func(fd pr.FieldDescriptor,val pr.Value)bool{
                        if fd.IsList(){ls:=val.List();ls.Append(ls.Get(0));return false}
                        return true
                    })
                }else{requireO(growS(d.Message.ProtoReflect(),field),"missing child ",field)}
                b,x=a.Encode(d.Message,nas.EncodeOptions{})
                if x!=nil{requireO(b==nil,"partial overflow");grown="E-"+diagnostic(x)}else{grown=fmt.Sprintf("emitted-%d",len(b))}
            }
        }
        requireO(bytes.Equal(w,original),"input mutation")
        fmt.Fprintf(f,"%s,%d,%s,%s\n",tag,n,status,grown)
        if field!=""||n<=4||n==21||tag[:2]=="su"||tag=="qos" {fmt.Println("S-probe",arm,tag,n,status,grown)}
    }
    if arm=="clear-t"||arm=="clear-u"{
        probe("alt-absent",bytesQ("7e0054"),0,"")
        probe("alt-empty",bytesQ("7e00544c00"),0,"")
        probe("alt-one",bytesQ("7e00544c0401010102"),1,"")
        probe("alt-half",bytesQ("7e00544c020101"),1,"")
        probe("alt-reg",bytesQ("7e004201014c00"),0,"")
        for _,body:=range []string{"00","010000","01000400020104","01000100"}{
            val:=joinQ(joinQ([]byte{0x14},make([]byte,18)),bytesQ(body))
            raw:=joinQ(joinQ(bytesQ("7e0042010173"),liS(len(val),2)),val)
            probe("cmci-"+body,raw,len(val),"")
        }
        return
    }
    if arm=="u1"{
        for _,count:=range []int{8,9,16}{
            for _,num:=range []int{1,8}{
                item:=append([]byte{byte(num)},bytes.Repeat([]byte{1},num)...)
                val:=bytes.Repeat(item,count)
                w:=joinQ(joinQ([]byte{21,byte(len(val))},val),bytesQ("31020102"))
                raw:=joinQ(bytesQ("7e0054"),w)
                probe(fmt.Sprintf("tail-%d",num),raw,count,"u1")
                d,err:=a.Decode(raw,nas.DecodeOptions{});must(err)
                back,err:=a.Encode(d.Message,nas.EncodeOptions{});must(err)
                want:=joinQ(joinQ([]byte{21,byte(8*len(item))},bytes.Repeat(item,8)),bytesQ("31020102"))
                requireO(bytes.Equal(back,joinQ(bytesQ("7e0054"),want)),"NSSAI prefix or sibling")
            }
        }
        for _,count:=range []int{32,33}{
            val:=bytes.Repeat(bytesQ("0700000402010101"),count)
            w:=joinQ(joinQ(joinQ(bytesQ("7e005476"),liS(len(val),2)),val),bytesQ("31020102"))
            key:="";if count==32{key="u1"}
            probe("quota",w,count,key)
            d,err:=a.Decode(w,nas.DecodeOptions{});must(err)
            back,err:=a.Encode(d.Message,nas.EncodeOptions{});must(err)
            if count==33 {requireO(bytes.Equal(back,bytesQ("7e005431020102")),"optional rollback")}
        }
    }
    if arm=="t-wide"||arm=="t-projected"||arm=="t-seven"||arm=="u1" {
        var defs []byte
        for i:=0;i<32;i++{
            defs=append(defs,255,byte(i),byte(i),252,2,50)
            for k:=1;k<=50;k++{
                n:=i*50+k
                defs=append(defs,4,1,0,byte(n>>8),byte(n))
            }
        }
        for _,body:=range [][]byte{bytes.Repeat(bytesQ("0700000402010101"),33),defs[:256],defs[:8191],defs,joinQ(defs,bytesQ("0700000402010101"))}{
            probe("definitions",joinQ(joinQ(bytesQ("7e005476"),liS(len(body),2)),body),len(body),"")
        }
        for _,size:=range []int{1,63,64,127,128}{
            val:=joinQ([]byte{1,byte(size+1),byte(size)},bytes.Repeat([]byte{'a'},size))
            probe("device",joinQ(joinQ(bytesQ("2e0101c97c"),liS(len(val),2)),val),size,"")
            active:=joinQ(val,bytesQ("01c0000201"))
            active[1]=byte(size+6)
            probe("device-active",joinQ(joinQ(bytesQ("2e0101c97c"),liS(len(active),2)),active),size,"")
        }
        for _,h:=range []string{"7e006c01","7e005878"}{
            for _,n:=range []int{3,4,5,1499,1500,1501}{
                v:=make([]byte,n);v[0]=1;v[1]=1
                if n>=4{copy(v[2:],liS(n,2))}
                if n>=5{v[4]=1}
                w:=joinQ(joinQ(bytesQ(h),liS(n,2)),v)
                key:="";if n==1500{key="value"}
                probe("eap-"+h,w,n,key)
                probe("cut-"+h,w[:len(w)-1],n,"")
            }
        }
        for _,h:=range []string{"2e0100d8","2e0100d9"}{
            for _,v:=range []string{"","a1","a1a1","70000101","400101","40010170000101"}{
                raw:=bytesQ(v)
                probe("aa-"+h+"-"+v,joinQ(joinQ(bytesQ(h),liS(len(raw),2)),raw),len(raw),"")
            }
        }
        for _,v:=range []string{"790000","79000100","6400","640100","6300","630100","63020000","6303000000"}{
            probe("reg-"+v,bytesQ("7e00420101"+v),len(v)/2,"")
        }
        for _,k:=range []int{1,8,9,16}{
            for _,num:=range []int{1,8}{
                var val []byte
                for i:=1;i<=k;i++{
                    part:=bytes.Repeat([]byte{byte(i)},num)
                    val=append(val,byte(num));val=append(val,part...)
                }
                for _,tag:=range []byte{21,49}{
                    probe(fmt.Sprintf("nssai-%d-%d",tag,num),joinQ(bytesQ("7e0054"),joinQ([]byte{tag,byte(len(val))},val)),k,"")
                }
            }
        }
        return
    }
    for _,width:=range []int{1,2}{
        for _,size:=range []int{20,21,22,254,255,256,257,65534,65535,65536}{
            li:=liS(size,width)
            if li==nil{continue}
            val:=make([]byte,size);val[19]=1
            w:=joinQ(joinQ(bytesQ("7e006901"),li),val)
            field:="";if size==255||size==65535{field="cp_pruk_id"}
            probe(fmt.Sprintf("relay%d",width),w,size,field)
            probe(fmt.Sprintf("relay%d-cut",width),w[:len(w)-1],size,"")
        }
    }
    // UIT=0. Start the identity at octet 2, including its own length.
    for _,width:=range []int{1,2}{
        for _,inner:=range []int{12,13,14}{
            v:=joinQ(bytesQ("0000011111111111111111111111111111111100"),liS(inner,2))
            v=joinQ(v,bytesQ("0102f8390000000021436587f9"))
            w:=joinQ(joinQ(bytesQ("7e006901"),liS(len(v),width)),v)
            probe(fmt.Sprintf("suci%d",width),w,inner,"")
        }
    }
    for _,h:=range []string{"2e0100d8","2e0100d9"}{
        head:=bytesQ(h)
        for _,hex:=range []string{"","a1","a1a1","400101","70000101","40010170000101","400101a170000101"}{
            v:=bytesQ(hex)
            probe(h+"-"+hex,joinQ(joinQ(head,liS(len(v),2)),v),len(v),"")
        }
        for _,typePrefix:=range []string{"","400101"}{
            p:=bytesQ(typePrefix)
            for _,size:=range []int{255,256,65534,65535}{
                payload:=size-3-len(p)
                v:=joinQ(joinQ(joinQ(p,[]byte{112}),liS(payload,2)),make([]byte,payload))
                w:=joinQ(joinQ(head,liS(size,2)),v)
                field:="";if size==65535{field="payload"}
                probe(h+"-data"+typePrefix,w,size,field)
                probe(h+"-cut"+typePrefix,w[:len(w)-1],size,"")
            }
        }
    }
    for _,size:=range []int{4,255,256,65534,65535}{
        // Preserve the mandatory Session-AMBR suffix. Repeated identifiers
        // are structural stress cases only, outside the procedure oracle.
        v:=bytes.Repeat(bytesQ("01000140"),size/4)
        for i:=0;i<size%4;i++{v=v[4:];v=append(v,bytesQ("020002c001")...)}
        requireO(len(v)==size,"fixture")
        w:=joinQ(joinQ(joinQ(bytesQ("2e0101c211"),liS(size,2)),v),bytesQ("0601000101000129050101020304"))
        field:="";if size==65535{field="rules"}
        probe("qos",w,size,field)
        probe("qos-cut",w[:len(w)-8],size,"")
    }
}
