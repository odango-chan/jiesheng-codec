"""Compare only continuous prose. Same text and fonts, no forced breaks."""
from pathlib import Path
import subprocess as sp
import re
folder=Path(__file__).resolve().parent / 'build' / 'specimen'
unit="""一个容器可以只占输入缓冲区的一部分。解码器必须知道当前容器的右边界。如果它只检查缓冲区还有多少字节，就可能把下一个容器的开头误作当前值的末尾。这个错误在单独测试第一个容器时很容易被遗漏。

为区分两种边界，我们把输入看成一个字节序列。左端点指向尚未消费的第一个字节，右端点指向容器外的第一个位置。两者相等时，剩余区间为空。此时循环直接结束，无须再读取字段头。

每次迭代先检查剩余区间能否容纳字段头，再读取长度。如果值区超过剩余空间，立即报告失败。只有两个检查都通过，解码器才把值放入临时序列，并将内部游标移到下一项的起点。

这里需要区分局部成功和整体成功。某一项能够被正确读出，不代表整个序列可以提交。最后一项的长度仍然可能超出父边界，因此调用方只能在所有项目处理完毕之后看到结果。

验证时，为同一段输入分别构造恰好结束和末尾带有额外字节的两个缓冲区。保持容器的左右端点不变。如果解码结果随外部字节变化，就应当检查读取操作使用的边界。"""
body=(unit+'\n\n')*40
print(len(''.join(body.split())), 'non-space characters')
for name,package in [('baseline','{jiesheng}'),('publication','[zh]{jiesheng-paper}')]:
    src=r'\documentclass[11pt]{article}\usepackage'+package+r'\begin{document}'+'\n'+body+r'\end{document}'
    (folder/(name+'-bench.tex')).write_text(src,encoding='utf-8')
    for _ in range(2):
        sp.run(['xelatex','-no-shell-escape','-interaction=nonstopmode','-halt-on-error',name+'-bench.tex'],cwd=folder,check=True,stdout=sp.DEVNULL)
    out=sp.check_output(['pdftotext','-layout',name+'-bench.pdf','-'],cwd=folder,text=True)
    pages=[s for s in out.split('\f') if s.strip()]
    print(name,len(pages),'pages')
    assert not re.search('Overfull|Missing character:',(folder/(name+'-bench.log')).read_text())
