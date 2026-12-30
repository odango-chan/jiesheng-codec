// One-shot differential experiment. Imported only on the isolated audit branch.
package main

import (
 "bytes"
 "encoding/csv"
 "encoding/hex"
 "errors"
 "fmt"
 "os"
 "sort"

 nas "github.com/odango-chan/nas-codec"
 "google.golang.org/protobuf/proto"
 "google.golang.org/protobuf/reflect/protoreflect"
 "google.golang.org/protobuf/types/dynamicpb"
)

func must(err error) { if err != nil { panic(err) } }
func load(path string) *nas.Schema {
 b,err:=os.ReadFile(path); must(err)
 s,err:=nas.Load(b); must(err)
 if len(s.Messages())!=58 { panic("message inventory") }
 return s
}
func diagnostic(err error) string {
 if err==nil {return ""}
 var v *nas.Error
 if !errors.As(err,&v) {panic(err)}
 return fmt.Sprintf("%s/%d/%s/%s/%s/%s/%s",v.Code,v.Offset,v.RuleID,v.RuleKind,v.Field,v.ContextKey,v.MessageTy)
}
func marshal(m proto.Message) []byte {
 b,e:=proto.MarshalOptions{Deterministic:true}.Marshal(m);must(e);return b
}
func enc(s *nas.Schema,n protoreflect.FullName,pb []byte)([]byte,string) {
 m:=dynamicpb.NewMessage(s.Messages()[n].Desc)
 must(proto.Unmarshal(pb,m))
 out,err:=s.Encode(m,nas.EncodeOptions{})
 return out,diagnostic(err)
}
// Range reports populated PB fields. Implicit scalar zero does not imply absence on the wire.
func walk(m protoreflect.Message, hit map[string]bool) {
 m.Range(func(f protoreflect.FieldDescriptor,v protoreflect.Value)bool{
   hit[string(m.Descriptor().Name())+"."+string(f.Name())]=true
   if f.Message()!=nil {
     if f.IsList() {
       l:=v.List()
       for i:=0;i<l.Len();i++ {walk(l.Get(i).Message(),hit)}
     } else {walk(v.Message(),hit)}
   }
   return true
 })
}
// Restricted to the raw-octet ID alternatives of the P witness. The supplied
// flag represents the caller's input presence before proto3 scalar erasure.
func checkedRemoteP(a *nas.Schema,x proto.Message,item protoreflect.Message,supplied bool)([]byte,string) {
  id:=item.Get(item.Descriptor().Fields().ByName("remote_ue_id")).Message()
  member:=id.WhichOneof(id.Descriptor().Oneofs().ByName("remote_ue_id"))
  if member==nil {return nil,"branch"}
  leaf:=id.Get(member).Message()
  field:=leaf.Descriptor().Fields().ByNumber(1)
  if field==nil || field.Kind()!=protoreflect.BytesKind || leaf.Descriptor().Fields().Len()!=1 {return nil,"shape"}
  count:=len(leaf.Get(field).Bytes())
  if count>255 {return nil,"overflow"}
  carrier:=item.Descriptor().Fields().ByName("length_of_remote_ue_id")
  if supplied && item.Get(carrier).Uint()!=uint64(count) {return nil,"conflict"}
  return enc(a,x.ProtoReflect().Descriptor().FullName(),marshal(x))
}
func main() {
 a,b:=load(os.Args[1]),load(os.Args[2])
 if path:=os.Getenv("RX_O");path!="" {receiverAudit(a,path);return}
 f,e:=os.Open(os.Args[3]);must(e);defer f.Close()
 rows,e:=csv.NewReader(f).ReadAll();must(e)
 if len(rows)!=409 || rows[0][8]!="plain_hex" {panic("corpus")}
 // Isolate one SOR rule in a Registration Accept, plus sibling and tail controls.
 if os.Getenv("CHOICE")=="1" {
   probe:=func(rules string) string {
     payload,err:=hex.DecodeString(rules);must(err)
     body:=append(append([]byte{0x14},make([]byte,18)...),1,0,byte(len(payload)))
     body=append(body,payload...)
     buf:=append([]byte{0x7e,0,0x42,1,1,0x73,0,byte(len(body))},body...)
     dec,e:=a.Decode(buf,nas.DecodeOptions{})
     if e!=nil { return "D-"+diagnostic(e) }
     if os.Getenv("RECEIVE")=="1" {
       codes:=[]int{}
       var visit func(protoreflect.Message)
       visit=func(m protoreflect.Message){
         if m.Descriptor().Name()=="SorCmciRule" {
           codes=append(codes,int(m.Get(m.Descriptor().Fields().ByName("criterion_type")).Enum()))
         }
         m.Range(func(f protoreflect.FieldDescriptor,v protoreflect.Value)bool{
           if f.Message()!=nil {
             if f.IsList(){for i:=0;i<v.List().Len();i++ {visit(v.List().Get(i).Message())}} else {visit(v.Message())}
           }
           return true
         })
       }
       visit(dec.Message.ProtoReflect())
       kept:=[]int{}
       for _,t:=range codes {if t>=1 && t<=8 || t==255 {kept=append(kept,t)}}
       if len(codes)==0 {panic("lost raw list")}
       if len(codes)>1 {fmt.Println("RAW",rules,codes)}
       return fmt.Sprint(kept)
     }
     n:=dec.Message.ProtoReflect().Descriptor().FullName()
     encoded,why:=enc(a,n,marshal(dec.Message))
     if why!="" {return "E-"+why}
     if !bytes.Equal(encoded,buf){return fmt.Sprintf("normalized-%x",encoded)}
     if rules=="00020104" {
       var corrupt func(protoreflect.Message)
       changed:=false
       corrupt=func(m protoreflect.Message) {
         if m.Descriptor().Name()=="SorCmciRule" {
           m.Set(m.Descriptor().Fields().ByName("snssai_sst"),protoreflect.ValueOfUint32(1))
           changed=true;return
         }
         m.Range(func(f protoreflect.FieldDescriptor,v protoreflect.Value)bool{
           if f.Message()!=nil {
             if f.IsList(){for i:=0;i<v.List().Len();i++ {corrupt(v.List().Get(i).Message())}} else {corrupt(v.Message())}
           }
           return true
         })
       }
       corrupt(dec.Message.ProtoReflect())
       if !changed {panic("missing rule")}
       _,err:=enc(a,n,marshal(dec.Message))
       fmt.Println("MISMATCH",err)
       if err=="" {panic("accepted inconsistent PB")}
     }
     return "exact"
   }
   counts:=map[string]int{}
   for i:=0;i<256;i++ {
     out:=probe(fmt.Sprintf("000201%02x",i))
     if os.Getenv("RECEIVE")=="1" {
       if i>=1 && i<=3 {if len(out)<11 || out[:11]!="D-TRUNCATED" {panic(out)}} else if i>=4 && i<=8 || i==255 {if out!=fmt.Sprint([]int{i}) {panic(out)}} else if out!="[]" {panic(fmt.Sprintf("%d %s",i,out))}
     }
     counts[out]++
   }
   fmt.Println("CODES",counts)
   for _,v:=range []string{"00020104","000201ff","00020100","00020109","0003010201","0003010200","00020102","0006010301020304","00050101020161","00030104aa","0002010400020105","00030109aa00020104","0002010200020104","0004010201aa00020104","0003010400020105","000101","00030104","000201040003010201","00030909","0002010400030109aa00020105","00030104aa00020105","0004010201aa00020105","0002010900020102"} {
      fmt.Println("PROBE",v,probe(v))
   }
   return
 }
 unique:=map[string]bool{}
 seen:=map[protoreflect.FullName]bool{}
 counters:=map[string]int{}
 hit:=map[string]bool{}
 sample:=0
 checkEncode:=func(n protoreflect.FullName,pb []byte,mode string,wire []byte) {
  x,p:=enc(a,n,pb);y,q:=enc(b,n,pb)
  if p!=q || !bytes.Equal(x,y) || (x==nil)!=(y==nil) {panic("encode mismatch "+mode+" "+string(n))}
  if p!="" {counters[mode+"-reject"]++;return}
  counters[mode+"-ok"]++
  if bytes.Equal(x,wire) {counters[mode+"-exact"]++} else if mode=="same-input" {
    fmt.Println("NONIDENTICAL",sample,n,len(wire),len(x))
  }
 }
 check:=func(wire []byte,mode string) {
  x,p:=a.Decode(wire,nas.DecodeOptions{});y,q:=b.Decode(wire,nas.DecodeOptions{})
  if diagnostic(p)!=diagnostic(q) || (x==nil)!=(y==nil) {panic("decode diagnostic "+mode)}
  if p!=nil {counters[mode+"-reject"]++;return}
  n:=x.Message.ProtoReflect().Descriptor().FullName()
  pb:=marshal(x.Message)
  if n!=y.Message.ProtoReflect().Descriptor().FullName() || !bytes.Equal(pb,marshal(y.Message)) {panic("decoded value "+mode)}
  counters[mode+"-ok"]++
  if mode=="raw" {
   seen[n]=true
   walk(x.Message.ProtoReflect(),hit)
   checkEncode(n,pb,"same-input",wire)
  }
 }
 if os.Getenv("DELTA")!="" {
  groups:=map[string]map[string]int{}
  inc:=func(mode,k string){if groups[mode]==nil {groups[mode]=map[string]int{}};groups[mode][k]++}
  record:=os.Getenv("DELTA")=="record"
  var wr *csv.Writer
  var rd *csv.Reader
  if record {fp,err:=os.Create("../base.csv");must(err);defer fp.Close();wr=csv.NewWriter(fp)} else {fp,err:=os.Open("../base.csv");must(err);defer fp.Close(); rd=csv.NewReader(fp)}
  label:=""
  delta:=func(wire []byte,mode string) {
    x,p:=a.Decode(wire,nas.DecodeOptions{})
    row:=[]string{mode,hex.EncodeToString(wire),diagnostic(p),fmt.Sprint(x==nil),"","","","",""}
    if p==nil {
      row[4]=string(x.Message.ProtoReflect().Descriptor().FullName())
      row[5]=hex.EncodeToString(marshal(x.Message))
      if !record && mode=="samples" {u,r:=enc(a,protoreflect.FullName(row[4]),marshal(x.Message));if r!="" {inc(mode,"sendErr")} else if bytes.Equal(u,wire){inc(mode,"exact")} else {inc(mode,"changed")}}
      if record {u,r:=enc(a,protoreflect.FullName(row[4]),marshal(x.Message));row[6],row[7],row[8]=hex.EncodeToString(u),r,fmt.Sprint(u==nil)}
    }
    if record {must(wr.Write(row));return}
    base,err:=rd.Read();must(err)
    if row[0]!=base[0] || row[1]!=base[1]{panic("order")}
    if base[2]=="" {
      pb,err:=hex.DecodeString(base[5]);must(err)
      v,s:=enc(a,protoreflect.FullName(base[4]),pb)
      if base[7]!=s || base[6]!=hex.EncodeToString(v) || base[8]!=fmt.Sprint(v==nil){inc(mode,"encDiff"); fmt.Println("N-OBS",label,"E",row[1],"old="+base[6]+base[7],"new="+hex.EncodeToString(v)+s); fmt.Println("N-ENC-WHY",mode,row[1],base[6],base[7],hex.EncodeToString(v),s)}else{inc(mode,"encSame")}
    }
    if row[2]!=base[2] || row[3]!=base[3] {inc(mode,"diagDiff");fmt.Println("N-OBS",label,"D",row[1],"old="+base[2],"new="+row[2]);if mode=="samples" {fmt.Println("L-CHANGE",base[2],"=>",row[2])};if base[2]=="" {inc(mode,"lost")} else if p==nil {inc(mode,"gain")} else {inc(mode,"changedError")};return}
    if p!=nil {inc(mode,"rejectSame");return}
    if row[4]!=base[4] || row[5]!=base[5]{inc(mode,"valueDiff");fmt.Println("N-OBS",label,"V",row[1],"old="+base[5],"new="+row[5])}else{inc(mode,"valueSame")}
  }
  for _,r:=range rows[1:] {
    wire,err:=hex.DecodeString(r[8]);must(err);delta(wire,"samples")
    if unique[string(wire)] {continue};unique[string(wire)]=true
    for i:=0;i<len(wire);i++ {delta(wire[:i],"prefix")}
    for _,v:=range []byte{0,255}{delta(append(append([]byte{},wire...),v),"append")}
  }
  for _,file:=range os.Args[4:] {
    fp,err:=os.Open(file);must(err);cases,err:=csv.NewReader(fp).ReadAll();must(err);fp.Close()
    for _,row:=range cases[1:] {wire,err:=hex.DecodeString(row[2]);must(err);label=row[0]+"~"+row[1];delta(wire,file)}
  }
  if record {wr.Flush();must(wr.Error())}
  for mode,c:=range groups{fmt.Println("L-DIFF",mode,c)}
  return
 }
 if path:=os.Getenv("POLICY");path!=""{fixture(b,path);return}
 if os.Getenv("JOINT")=="1" {
   cases,err:=os.Open(os.Getenv("JOINTFILE"));must(err); defer cases.Close()
   inputs,err:=csv.NewReader(cases).ReadAll();must(err)
   for _,row:=range inputs[1:]{
     wire,err:=hex.DecodeString(row[2]);must(err)
     check(wire,"joint")
     dec,err:=a.Decode(wire,nas.DecodeOptions{})
     if err!=nil && (row[0]=="tail" && row[1]=="U-0-0-0101" || len(row)==4) {fmt.Println("I-WHY",err);var detail *nas.Error;if errors.As(err,&detail){fmt.Println("I-DETAIL",detail.Message)}}
     if row[0]=="ladncap" {
       expected:=row[3]
       observed:="reject"
       if err==nil {
         m:=dec.Message.ProtoReflect()
         field:=m.Descriptor().Fields().ByName("registration_accept_type_6_ie_container")
         observed="missing-container"
         if field!=nil && m.Has(field) {
           container:=m.Get(field).Message()
           entries:=container.Get(container.Descriptor().Fields().ByName("entries")).List()
           observed=fmt.Sprintf("entries=%d",entries.Len())
           if entries.Len()==2 {
             first,second:=entries.Get(0).Message(),entries.Get(1).Message()
             child:=first.Descriptor().Fields().ByName("extended_ladn_information")
             next:=second.Descriptor().Fields().ByName("partially_rejected_nssai")
             if first.Has(child) && second.Has(next) {
               lm:=first.Get(child).Message()
               count:=lm.Get(lm.Descriptor().Fields().ByName("ladns")).List().Len()
               observed=fmt.Sprintf("keep=%d;sibling=4",count)
                 if row[1]=="8" {
                   clone:=proto.Clone(dec.Message)
                   cm:=clone.ProtoReflect()
                   ce:=cm.Get(field).Message().Get(container.Descriptor().Fields().ByName("entries")).List().Get(0).Message()
                   cl:=ce.Get(child).Message()
                   ll:=cl.Mutable(lm.Descriptor().Fields().ByName("ladns")).List()
                   ll.Append(ll.Get(0))
                   _,why:=enc(a,cm.Descriptor().FullName(),marshal(clone))
                   fmt.Println("LADN-SEND ninth",why)
                 }
             }
           }
         }
       }
       result:="MATCH"
       if observed!=expected {result="DIFFERENCE"}
       fmt.Println("LADN-RUNTIME",row[1],result,"expected="+expected,"observed="+observed,diagnostic(err))
     }
     if err!=nil {fmt.Println("OBS",row[0],row[1],"D-"+diagnostic(err));continue}
     n:=dec.Message.ProtoReflect().Descriptor().FullName()
     pb:=marshal(dec.Message)
     if row[0]=="remote" {
       // Change only the ID length of the first context. Never reuse a mutated value.
       for _,mode:=range []string{"absent","conflict","exact","zero"} {
         x:=proto.Clone(dec.Message)
         m:=x.ProtoReflect()
         list:=m.Get(m.Descriptor().Fields().ByName("remote_ue_context_connected")).Message()
         item:=list.Get(list.Descriptor().Fields().ByName("remote_ue_contexts")).List().Get(0).Message()
         field:=item.Descriptor().Fields().ByName("length_of_remote_ue_id")
         size:=item.Get(field).Uint()
         if size!=uint64(wire[10]) {panic("ID length decode")}
         if mode=="absent" || mode=="zero" {item.Clear(field)} else if mode=="conflict" {item.Set(field,protoreflect.ValueOfUint32(uint32(size+1)))}
         checked,reason:=checkedRemoteP(a,x,item,mode!="absent")
         if mode=="conflict" || mode=="zero" {
           if reason!="conflict" || checked!=nil {panic("conflict published")}
         } else if reason!="" || !bytes.Equal(checked,wire) {panic("measurement failed")}
         fmt.Println("P-PREFLIGHT",row[1],mode,reason)
         if mode=="zero" || mode=="exact" {continue}
         got,why:=enc(a,n,marshal(x))
         state:="unexpected"
         if why!="" {state="reject"} else if bytes.Equal(got,wire) {state="derived"}
         fmt.Println("P-TX",row[1],mode,state,why)
         if state=="unexpected" {panic("wrong remote wire")}
       }
     }
     checkEncode(n,pb,"joint-encode",wire)
     v,why:=enc(a,n,pb)
     state:="exact"
     if why!="" {state="E-"+why} else if !bytes.Equal(wire,v) {state=fmt.Sprintf("changed-%x",v)}
     fmt.Println("OBS",row[0],row[1],state)
   }
   fmt.Println("JOINT-RG",len(inputs)-1,counters);return
 }
 for _,r:=range rows[1:] {
  wire,err:=hex.DecodeString(r[8]);must(err)
  sample++
  check(wire,"raw")
  if unique[string(wire)] {continue};unique[string(wire)]=true
  for i:=0;i<len(wire);i++ {check(wire[:i],"prefix")}
  for _,v:=range []byte{0,255} {check(append(append([]byte{},wire...),v),"append")}
 }
 // Exercise two optional IE placements with distinct absence / clear / mapping cases.
 for _,head:=range []string{"7e00420101","7e0054"} {
  for _,tail:=range []string{"","4c00","4c0401010102","4c0100","4c04010101"} {
   buf,e:=hex.DecodeString(head+tail);must(e)
   check(buf,"alt")
   dec,e:=a.Decode(buf,nas.DecodeOptions{})
   if e!=nil {fmt.Println("ALT",head+tail,diagnostic(e));continue}
   m:=dec.Message.ProtoReflect()
   fd:=m.Descriptor().Fields().ByName("alternative_nssai")
   if fd==nil {panic("wrong root")}
   count:=-1
   if m.Has(fd) {
    sub:=m.Get(fd).Message()
    count=sub.Get(sub.Descriptor().Fields().ByName("entries")).List().Len()
   }
   n:=m.Descriptor().FullName()
   checkEncode(n,marshal(dec.Message),"alt-enc",buf)
   encoded,why:=enc(a,n,marshal(dec.Message))
   fmt.Printf("ALT %x count=%d out=%x %s\n",buf,count,encoded,why)
   if tail=="" {
    m.Mutable(fd)
    checkEncode(n,marshal(dec.Message),"explicit-clear",nil)
    encoded,why=enc(a,n,marshal(dec.Message))
    fmt.Printf("CLEAR %s out=%x %s\n",head,encoded,why)
   }
  }
 }
 // Plain list type + AP. Fixed-size delegated octets are opaque placeholders.
 for _,tail:=range []string{"00","010000","030000","01000400020104","010004000201","04000100","040003010000","040003020000","080003010000","080003020000","080018010015001302000000000000000000010100000000000000","01000400020105","01000400020106","01000400020107","01000400020108","010004000201ff","01000400020109","0100050003010201","01000400020102"} {
   suffix,e:=hex.DecodeString(tail);must(e)
   body:=append(append([]byte{0x14},make([]byte,18)...),suffix...)
   buf:=append([]byte{0x7e,0,0x42,1,1,0x73,0,byte(len(body))},body...)
   check(buf,"sor")
   dec,e:=a.Decode(buf,nas.DecodeOptions{})
   if e!=nil {fmt.Println("SOR",tail,diagnostic(e));continue}
   n:=dec.Message.ProtoReflect().Descriptor().FullName()
   pb:=marshal(dec.Message)
   checkEncode(n,pb,"sor-enc",buf)
   encoded,why:=enc(a,n,pb)
   fmt.Printf("SOR %s exact=%v out=%x %s\n",tail,bytes.Equal(buf,encoded),encoded,why)
 }
 var names []string
 for n:=range a.Messages() {names=append(names,string(n))}
 sort.Strings(names)
 for _,name:=range names {
  n:=protoreflect.FullName(name)
  checkEncode(n,nil,"empty",nil)
  d:=a.Messages()[n].Desc
  for i:=0;i<d.Fields().Len();i++ {
   fd:=d.Fields().Get(i)
   m:=dynamicpb.NewMessage(d)
   if fd.IsList() {l:=m.Mutable(fd).List();l.Append(l.NewElement())} else {m.Set(fd,m.NewField(fd))}
   checkEncode(n,marshal(m),"single-default",nil)
  }
 }
 var keys []string
 for k:=range hit {keys=append(keys,k)}
 sort.Strings(keys)
 for _,k:=range keys {fmt.Println("POPULATED",k)}
 fmt.Println("REPLAY",len(rows)-1,len(unique),len(seen),counters)
}

// Audited Profile rules on typed PB values. Not a change to the Go reference.
func reserved(m protoreflect.Message) string {
 name:=string(m.Descriptor().Name())
 read:=func(k protoreflect.Name) int {return int(m.Get(m.Descriptor().Fields().ByName(k)).Enum())}
 switch name {
 case "QosRule": if x:=read("rule_operation_code"); x==0 || x==7{return name}
 case "RemoteUeProtocolAndAddressInformation": if x:=read("protocol_used"); x==3 || x==6 || x==7{return name}
 case "Ipv4v6ConnectionInformation": if read("ipv6_address_or_prefix_presence")==3{return name}
 }
 why:=""
 m.Range(func(f protoreflect.FieldDescriptor,v protoreflect.Value)bool{
  if f.Message()==nil{return true}
  if f.IsList(){l:=v.List();for i:=0;i<l.Len()&&why=="";i++ {why=reserved(l.Get(i).Message())}} else {why=reserved(v.Message())}
  return why==""
 })
 return why
}
func safeSend(a *nas.Schema,m proto.Message)([]byte,string){
 if why:=reserved(m.ProtoReflect());why!=""{return nil,"reserved-"+why}
 return enc(a,m.ProtoReflect().Descriptor().FullName(),marshal(m))
}
func scopedReceive(m proto.Message)(proto.Message,string) {
 clone:=proto.Clone(m)
 x:=clone.ProtoReflect()
 roles:=map[protoreflect.Name][]protoreflect.Name{
 "PduSessionModificationRequest":{"requested_qos_rules","non_3gpp_device_information"},
 "RemoteUeReport":{"remote_ue_context_connected","remote_ue_context_disconnected"}}
 changed:=""
 for _,k:=range roles[x.Descriptor().Name()]{
   fd:=x.Descriptor().Fields().ByName(k)
   if x.Has(fd)&&reserved(x.Get(fd).Message())!=""{x.Clear(fd);changed+=string(k)}
 }
 return clone,changed
}
func fixture(a *nas.Schema,path string){
 neighbours,e:=os.Open(os.Getenv("NEIGHBOURS"));must(e);defer neighbours.Close()
 good,e:=csv.NewReader(neighbours).ReadAll();must(e)
 for _,row:=range good[1:]{
    v,e:=hex.DecodeString(row[1]);must(e)
    d,e:=a.Decode(v,nas.DecodeOptions{})
    if e!=nil{fmt.Println("H-NEAR",row[0],diagnostic(e));continue}
    clean,changed:=scopedReceive(d.Message)
    if changed!=""||!proto.Equal(clean,d.Message)||reserved(d.Message.ProtoReflect())!=""{panic(row)}
    out,why:=safeSend(a,clean)
    fmt.Println("H-NEAR",row[0],bytes.Equal(out,v),why)
 }
 f,e:=os.Open(path);must(e);defer f.Close()
 rows,e:=csv.NewReader(f).ReadAll();must(e)
 unwrap:=func(s string)[]byte{b,e:=hex.DecodeString(s);must(e);return b}
 for _,r:=range rows[1:]{
  for i:=2;i<=3;i++{
    wire:=unwrap(r[i]); expected:=unwrap(r[4]);if i==2{expected=expected[:4]}
    d,e:=a.Decode(wire,nas.DecodeOptions{});must(e)
    orig:=marshal(d.Message)
    if out,why:=safeSend(a,d.Message);len(out)!=0||why!="reserved-"+r[0]{panic(r)}
    clean,changed:=scopedReceive(d.Message)
    if changed!=r[5]||!bytes.Equal(orig,marshal(d.Message)){panic(r)}
    ctrl,e:=a.Decode(expected,nas.DecodeOptions{});must(e)
    if !bytes.Equal(marshal(clean),marshal(ctrl.Message)){panic(fmt.Sprintf("mismatch %v",r))}
    sent,why:=safeSend(a,clean)
    if why!=""||!bytes.Equal(sent,expected){panic(fmt.Sprintf("send %v %s %x",r,why,sent))}
    fmt.Printf("H-FIX %s %s %d %s %x %x\n",r[0],r[1],i,changed,wire,sent)
  }
 }
}
