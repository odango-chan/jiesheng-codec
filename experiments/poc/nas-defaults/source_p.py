"""Build actual author-visible PB declarations. The P compiler runs separately.
No layout or supplementary .in file is copied to its input directory.
"""
import csv,re,shutil,subprocess,sys
from pathlib import Path
from compare import files

home=Path(__file__).parent
base=Path(sys.argv[1]).resolve()
src,dst=base/'M',base/'typed-p'
root=dst/'schema'
shutil.copytree(src/'schema',root)
shutil.copytree(src/'nascodec',dst/'nascodec')
shutil.copyfile(home/'wire_p.proto',root/'wire_p.proto')
rows=list(csv.DictReader((home/'epco_n.csv').open()))
def item(r):
    def width(d):return {1:'U8',2:'U16'}[int(r[d+'_octets'])]
    def assigned(d):return {'assigned':'true','reserved':'false'}[r[d]]
    return ('    container { key: 0x'+r['key']+' up: '+width('up')+' down: '+width('down')+
            ' up_assigned: '+assigned('up')+' down_assigned: '+assigned('down')+' }')
# Migrate the existing directional object set. Never read its historical marker.
tables='lists) = {\n    first: 2 second: 3 protocol: [0xc021,0xc023,0xc223,0x8021] operator_start: 0xff00\n'+'\n'.join(map(item,rows))+'\n  }'
message={
    'ExtendedProtocolConfigurationOptions':tables,
    'QosRule':'prefix) = { octet { field: 8 } octet { field: [9,10] } }',
    'Non3gppDelayBudgetEntry':'support) = PARTIAL',
    'UnknownAdditionalParameter':'support) = EXTERNAL',
}
selection={'PacketFilterComponent.component':'TAG_U8','CiotSmallDataContainer.contents':'IN_TAG_OCTET',
           'ServiceLevelAaParameter.value':'IN_TAG_OCTET'}
member={
    'CipheringDataSet.c0':'octets_by) = 3',
    'CipheringDataSet.eutra_pos_sib_applicability':'octets_by) = 5',
    'CipheringDataSet.nr_pos_sib_applicability':'octets_by) = 7',
    'TnanInformation.ssid_length':'carrier) = U8',
    'ExtendedLadnEntry.snssai_length':'carrier) = U8',
    'ExtendedLadnEntry.tai_list_length':'carrier) = U8',
    'ExtendedCagInformationListEntry.length_of_additional_info_list':'carrier) = U16',
    'SorTransparentContainer.ap':'presence) = CARRIER_SLICE',
    'UeParametersUpdateTransparentContainer.reg':'presence) = CARRIER_SLICE',
    'ServiceLevelAaParameter.length':'presence) = SELECTED_LENGTH',
}
def convert(m):
    name=m[1]
    def one(x):
        key=name+'.'+x[1]
        if key not in selection:return x[0]
        return x[0]+'\n    option (wirep.selection) = '+selection.pop(key)+';'
    def field(x):
        key=name+'.'+x[2]
        if key not in member:return x[0]
        return x[1]+' ['+(x[3]+', ' if x[3] else '')+'(wirep.'+member.pop(key)+'];'
    b=re.sub(r'\boneof\s+(\w+)\s*\{',one,m[0])
    b=re.sub(r'^([ \t]+(?:optional |repeated )?[\w.]+ (\w+) = \d+)(?: \[(.*)\])?;',field,b,flags=re.M)
    if name in message:b=b.replace('{','{\n  option (wirep.'+message.pop(name)+';',1)
    return b
for f in files:
    path=root/f
    s=path.read_text()
    out=re.sub(r'^message (\w+) \{[\s\S]*?^\}',convert,s,flags=re.M)
    if out!=s:
        start=out.index('import ')
        path.write_text(out[:start]+'import "wire_p.proto";\n'+out[start:])
assert not (message or selection or member),(message,selection,member)
gen=dst/'gen'
gen.mkdir()
subprocess.run(['protoc','-I.','-I..','-I/usr/include','--python_out='+str(gen),'--pyi_out='+str(gen),
                '--descriptor_set_out='+str(gen/'all.pb'),'--include_imports','nascodec/v1/nas_options.proto',
                *sorted(p.name for p in root.glob('*.proto'))],cwd=root,check=True)
def sizes(h):
    return [sum((h/'schema'/f).stat().st_size for f in files),
            sum(p.stat().st_size for p in (h/'schema').glob('*.proto')),(h/'gen/all.pb').stat().st_size]
print('P-COST',sizes(src),sizes(dst),'standalone source without supplemental files')
