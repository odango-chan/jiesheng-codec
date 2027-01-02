"""Query the installed Pyright language server. No editor extension required."""
import json
from pathlib import Path
import re
import subprocess
import sys
from urllib.parse import urlparse, unquote


def navigate(root):
    folder=(root/'bindings').resolve()
    script=folder/'definition_probe.py'
    cases=[
        ('n.AuthenticationRequest().ng_ksi','AuthenticationRequest','nas'),
        ('n.AuthenticationRequest().ng_ksi','ng_ksi','nas'),
        ('m.Snssai().mapped_hplmn_sd.value','mapped_hplmn_sd','nas_ies'),
        ('m.Snssai().mapped_hplmn_sd.value','value','nas_types'),
        ('m.Truncated5gSTmsiConfiguration().truncated_amf_pointer_value','truncated_amf_pointer_value','nas_ies'),
        ('m.PeipsAssistanceInformationTypeParameter().paging_subgroup_id','paging_subgroup_id','nas_ies'),
        ('m.LpWuspsAssistanceInformationType().lp_wusps_paging_subgroup_id','lp_wusps_paging_subgroup_id','nas_ies'),
        ('m.QosRule().add_filters.filters.add().identifier','add_filters','nas_ies'),
        ('m.QosRule().add_filters.filters.add().identifier','filters','nas_ies'),
        ('m.QosRule().add_filters.filters.add().identifier','identifier','nas_ies'),
        ('m.SnssaiLocationValidityNsAos().nr_cgis.add().nr_cell_id','nr_cell_id','nas_ies'),
        ('m.PduSessionPairId().pdu_session_pair_id.value','value','nas_types'),
        ('m.SnssaiLocationValidityNsAos.Size','Size','nas_ies'),
        ('m.MaxNumberOfSupportedPacketFilters.Range','Range','nas_ies')]
    source='import nas_pb2 as n\nimport nas_ies_pb2 as m\n'+'\n'.join(x[0] for x in cases)+'\n'
    script.write_text(source)
    proc=subprocess.Popen(['pyright-langserver','--stdio'],cwd=folder,
                          stdin=subprocess.PIPE,stdout=subprocess.PIPE)

    def send(**obj):
        buf=json.dumps(dict(jsonrpc='2.0',**obj)).encode()
        proc.stdin.write(f'Content-Length: {len(buf)}\r\n\r\n'.encode()+buf)
        proc.stdin.flush()

    def rpc(i,method,params):
        send(id=i,method=method,params=params)
        while True:
            line=proc.stdout.readline()
            assert line, 'server exited'
            length=None
            while line.strip():
                if line.lower().startswith(b'content-length:'):
                    length=int(line.split(b':')[1])
                line=proc.stdout.readline()
            msg=json.loads(proc.stdout.read(length))
            if 'method' in msg:
                if 'id' in msg:
                    send(id=msg['id'],result=None)
                continue
            if msg.get('id')==i:
                assert 'error' not in msg,msg
                return msg['result']

    hits=[]
    try:
        rpc(1,'initialize',dict(processId=None,rootUri=folder.as_uri(),capabilities={}))
        send(method='initialized',params={})
        send(method='textDocument/didOpen',params={'textDocument':dict(
            uri=script.as_uri(),languageId='python',version=1,text=source)})
        for i,(line,word,module) in enumerate(cases):
            targets=rpc(i+2,'textDocument/definition',dict(textDocument={'uri':script.as_uri()},
                        position=dict(line=i+2,character=line.rindex(word)+1))) or []
            found=[]
            for link in targets if isinstance(targets,list) else [targets]:
                dest=Path(unquote(urlparse(link['uri']).path))
                r=link['range']
                row=r['start']['line']
                s=dest.read_text().splitlines()[row]
                hit=(dest.parent==folder and dest.name==module+'_pb2.pyi'
                     and bool(re.search(r'\b'+word+r'\b',s)))
                found.append(dict(file=dest.name,line=row+1,text=s[:150],match=hit))
            hits.append(dict(expr=line,token=word,targets=found,ok=any(x['match'] for x in found)))
        rpc(200,'shutdown',None)
        send(method='exit',params=None)
    finally:
        proc.terminate()
        proc.wait(timeout=10)
        script.unlink()
    (root/'review'/'definitions.json').write_text(json.dumps(hits,indent=2))
    print('Definition',root.name,[x['token'] for x in hits if not x['ok']],
          sum(x['ok'] for x in hits),flush=True)
    return [x['ok'] for x in hits]


if __name__=='__main__':
    navigate(Path(sys.argv[1]))
