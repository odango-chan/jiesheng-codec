"""Differential probes for registered A- and operation 6."""
from pathlib import Path
import sys,csv
root=Path(sys.argv[1]).resolve()/'I/gen'
B=bytes.fromhex
def size(v):return len(v).to_bytes(2,'big')+v
tests=[]
for direction,head in [('U','2e0101c9'),('D','2e0100cb')]:
    def probe(f,k,b):tests.append([f,direction+'-'+k,head+b.hex()])
    for octet in range(160,176):
        b=bytes([octet])
        probe('inline',b.hex(),B('72')+size(b))
        probe('ep',b.hex(),B('7b')+size(B('800041')+size(b)))
    for body in ['a0a1','a1a0','a0200501c0000201','200501c0000201a0','b0a1','a1b0','a0700001']:
        probe('aa-edge',body,B('72')+size(B(body)))
    for dqr in [0,1]:
        for count in range(16):
            for tail in ['','00','01','50','0000','0101','0141','0181','503f','ff3f','010100']:
                q=bytes([0xc0+dqr*16+count])+B(tail)
                probe('tail',f'{dqr}-{count}-{tail or "nil"}',B('7a')+size(B('01')+size(q)))
    for data in ['010001c0','010002c001','010003c00101','010004c00101','010000','01000140']:
        probe('q-edge',data,B('7a')+size(B(data+'02000140')))
with (root/'i.csv').open('w',newline='') as fp:
    csv.writer(fp).writerows([['kind','key','wire']]+tests)
print('I-PROBES',len(tests))
