from check_colours import colours, ratio, lum
from check_model import decode
from pathlib import Path
import csv
with Path('gray-values.tex').open('w') as f:
    for key in colours:
        y=lum(key)
        value=12.92*y if y<=.0031308 else 1.055*y**(1/2.4)-.055
        f.write('\\definecolor{%s}{gray}{%.6f}\n'%(key,value))
with open('diagram-contrast.csv','w',newline='') as f:
    w=csv.writer(f)
    w.writerow(['foreground','hex','background','ratio','threshold'])
    for c,bg,n in [('jscangdai','jswhite',4.5),('jssmoke','jswhite',4.5),('jszhuqing','jswhite',3),('jszheshi','jswhite',3),('jschenzhe','jswhite',4.5),('jszhusha','jswhite',4.5),('jssmoke','jssuzhi',4.5),('jscangdai','jsyuebai',4.5),('jschenzhe','jssuzhi',4.5),('jszheshi','jssuzhi',3),('jszhuqing','jssuzhi',3),('jsmose','jsyuebai',4.5)]:
        assert ratio(c,bg)>=n
        w.writerow([c,colours[c],bg,round(ratio(c,bg),5),n])
b=bytes.fromhex('01 00 02')
assert decode(b,0,2)==([(1,b'')],2)
assert decode(b,0,3)==(None,0)
nas=bytes.fromhex('7E 00 58 78 00 04 04 01 00 04')
assert len(nas)==10 and int.from_bytes(nas[4:6],'big')==len(nas[6:])==4
print('Contrast, length and both TLV outcomes verified')

# Execute the state transitions shown in the plates and compare with Appendix B.
from itertools import product
def walk(b,s,e):
    x,items=s,[]
    while True:
        h=e-x
        if h==0:
            return items,e
        if h<2:
            return None,s
        length=b[x+1]
        if length>h-2:
            return None,s
        q=x+2+length
        assert x+2<=q<=e
        items.append((b[x],b[x+2:q]))
        x=q

count=0
for n in range(8):
    for values in product(range(3), repeat=n):
        for s in (0,1):
            b=bytes(s)+bytes(values)+b'\xff'
            assert walk(b,s,s+n)==decode(b,s,s+n)
            count+=1
assert count==6560
print('State transitions agree with the bounded decoder on',count,'cases')
