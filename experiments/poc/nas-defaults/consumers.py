"""Emit identical Python PB payloads and compile real generated consumers."""
from pathlib import Path
import json, sys, subprocess
root=Path(sys.argv[1]).resolve()
src=root/'schema'
java=root/'java'
cpp=root/'cpp'
java.mkdir()
cpp.mkdir()
subprocess.run(['protoc','-I.','-I..','-I/usr/include','--java_out='+str(java),'--cpp_out='+str(cpp),'nascodec/v1/nas_options.proto',*sorted(p.name for p in src.glob('nas_*.proto'))],cwd=src,check=True)
classes,api,*_=json.loads((root.parent/'R/gen/result.json').read_text())
with (root/'vectors.txt').open('w') as f:
    for _,owner,name in classes: print(name,0,'-', '-',file=f)
    for owner,field,tag,*_,payload in api:
        if not payload:
            import importlib
            sys.path.insert(0,str(root.parent/'R/gen'))
            mod=next(m for m,o,n in classes if o==owner)
            msg=getattr(importlib.import_module(mod),owner)()
            desc=msg.DESCRIPTOR.fields_by_name[field]
            assert desc.enum_type is not None
            print('DEFAULT',owner,field,desc.enum_type.full_name,flush=True)
            setattr(msg,field,1)
            payload=msg.SerializeToString(deterministic=True).hex()
            assert payload
        print('ca.protocol.nas.v1.'+owner,tag,field,payload,file=f)
(java/'Check.java').write_text(r'''
import com.google.protobuf.*;
import java.io.*;
import java.util.HexFormat;
public class Check {
  public static void main(String[] args) throws Exception {
    int nc=0, nf=0;
    var input=new BufferedReader(new InputStreamReader(System.in));
    String s;
    while ((s=input.readLine())!=null) {
      var r=s.split(" ");
      String cls=r[0].replace("ca.protocol.nas.v1.", "dev.connectionagent.protocol.nas.v1.");
      var blank=(Message)Class.forName(cls).getMethod("getDefaultInstance").invoke(null);
      var d=blank.getDescriptorForType();
      if (!d.getFullName().equals(r[0])) throw new Exception(s);
      if (r[1].equals("0")) {nc++;continue;}
      var f=d.findFieldByNumber(Integer.parseInt(r[1]));
      var parsed=blank.getParserForType().parseFrom(HexFormat.of().parseHex(r[3]));
      if (!f.getName().equals(r[2]) || !parsed.getAllFields().containsKey(f) ||
          !HexFormat.of().formatHex(parsed.toByteArray()).equals(r[3])) throw new Exception(s);
      nf++;
    }
    System.out.printf("JAVA-ROUND %d %d%n",nc,nf);
    if (nc!=461 || nf!=1930) throw new Exception();
  }
}
''')
(cpp/'check.cc').write_text(r'''
#include <google/protobuf/message.h>
#include <iostream>
#include <memory>
using namespace google::protobuf;
int main(){
  int nc=0,nf=0,tag;
  std::string name,field,hex;
  while (std::cin>>name>>tag>>field>>hex) {
    auto d=DescriptorPool::generated_pool()->FindMessageTypeByName(name);
    if (!d) {std::cerr<<name; return 1;}
    auto prototype=MessageFactory::generated_factory()->GetPrototype(d);
    if (!prototype) return 2;
    if (!tag) {++nc;continue;}
    std::unique_ptr<Message> obj(prototype->New());
    auto f=d->FindFieldByNumber(tag);
    if (!f || f->name()!=field) return 3;
    std::string b;
    for (size_t i=0;i<hex.size();i+=2) b.push_back(std::stoi(hex.substr(i,2),nullptr,16));
    if (!obj->ParseFromString(b) || obj->SerializeAsString()!=b) return 4;
    auto ref=obj->GetReflection();
    if (f->is_repeated()?ref->FieldSize(*obj,f)!=1:!ref->HasField(*obj,f)) return 5;
    ++nf;
  }
  std::cout<<"CPP-ROUND "<<nc<<" "<<nf<<"\n";
  return nc!=461 || nf!=1930;
}
''')
