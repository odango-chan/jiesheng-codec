# 结绳演示配色 v0.2

主题沿用[技术文档 v1.5 的 20 色](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/brand-palette.tex)。本版只定义配色。色样页中的分行、列宽和代码示例仅用于对照颜色。

## 用在演示稿里

**Beamer**  把 beamercolorthemeJiesheng.sty 放到主文件旁，在导言区写入 \usecolortheme{Jiesheng}。白底正文、标题和链接会应用主题颜色。可用 \textcolor{jsrolenumber}{42} 标记重点数值。主题不覆盖正文字号或字体。

**PowerPoint**  [配色色样](Jiesheng-Colors.pdf)。文本和色块可单独编辑。Jiesheng.xml 是独立的 Office 主题颜色文件，包含两个深色、两个浅色、六个强调色和两种链接色。它不包含母版、字体和版式。样例中的文字和色块直接指定 RGB，修改主题色不会自动重绘这些指定了颜色的对象。Office 主题外的状态色和代码色按色样页取值。尚未在 Microsoft PowerPoint 桌面端试装此 XML。

## 用色

1. 纯白是唯一的整页背景。素纸和月白只用于局部浅底。墨色底仅用于需要深底的代码。
2. 图表按苍黛、赭石、竹青、石蓝的顺序分配。配合直接标注、线型或符号，尤其是苍黛和竹青同时出现时。Office 第五、第六强调色用海青和沉赭。
3. 赭石和竹青用于图形。白底小字改用沉赭和深竹。重点数字才使用沉赭，普通表格数值保持墨色。
4. 松绿、秋棕和朱砂分别表示通过、警告和失败，配合文字呈现。待验证用烟灰。示例中的告警色不充当装饰。
5. contrast.csv 列出每种颜色对白底和墨色底的相对亮度对比度。构建时按当前色样页逐项检查文字与背景，最低 4.5∶1。投影设备仍需实地核对。

## 重建

在本目录内用 Python 3.9 或更新版本运行 python build.py。需要完整 TeX Live 的 XeLaTeX、Beamer、fontspec 和正常的宏包索引。也可以直接运行 xelatex Jiesheng-Colors.tex。使用微软雅黑、苹方或相应中文字体。若不构建 PDF，可执行 python build.py --no-pdf。

theme.json 是颜色与示例文案的来源。build.py 输出主题包、Office 颜色 XML、对比度清单及色样页数据。swatches.tex 用于 Beamer，swatches.json 用于在线可编辑稿。paint.mjs 是演示文稿编辑接口的示例，需在支持 Artifact Tool 的环境中对空白演示稿调用 paint(presentation, theme, scene)。本地 Python 脚本不会自动输出 PPTX，也不会覆盖在线稿。

示例已分别渲染为 Beamer PDF 和在线可编辑演示稿。后续技术页可复用配色，图表与正文按实际内容布局。SVG 可单独用于需要矢量保真的插图。
