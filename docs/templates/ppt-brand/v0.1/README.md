# 结绳技术汇报模板 v0.1

这是一个 16∶9 的技术分析内页。样例取自结绳 v1.5 的明文鉴权拒绝消息。上方的字节带按字节等宽排布，中间左图按字段展开，右图只改变父区间的结束位置，底部说明含 EAP 时的读取顺序。

## 在 PowerPoint 中使用

- 插入图片时选 Jiesheng-NAS.svg，或从 Jiesheng-NAS-parts 中选一张局部图。整页适配宽屏 33.867 × 19.05 厘米。局部图为透明背景。
- 在支持这一功能的 PowerPoint 桌面版中，选中 SVG 后使用“图形格式”中的“转换为形状”。需要时再取消组合。建议保留一份原 SVG。
- SVG 含 Unicode 文本。PowerPoint 可能将文字转为轮廓，或因系统字体不同而改变字宽。需要逐字编辑时，用随附在线演示稿导出的 PPTX。该版本独立保留文本、图形及边界表格。修改 SVG 不会自动同步演示稿。
- 首选微软雅黑。其他系统可使用思源黑体的 Noto Sans CJK SC 版本或苹方。请在投屏前检查 Identifier 一列及页眉。

## 生成另一页

复制 Jiesheng-NAS.tex 并改名，例如 Review.tex。保留同目录下的 jiesheng-svg.tex。前者定义内容与位置，后者定义颜色、字号用法、字节格和流程箭头。页面采用左上角原点，横向 1920 单位，纵向 1080 单位。文本的 y 坐标是基线。改写时注意 XML 与 TeX 特殊字符，避免直接输入 &、<、%、# 等字符。

使用 TeX Live 的 XeLaTeX。在文件所在目录执行以下任意一条命令。

```powershell
.\build.ps1 -Source Review.tex
```

```sh
xelatex -no-shell-escape -halt-on-error Review.tex
```

宏直接写出 Review.svg。日志末尾出现 No pages of output 属于正常现象。没有中间 PDF，也不把汉字轮廓化。SVG 中按内容命名分组，不依赖外部样式、脚本或网络资源。版面采用固定坐标，文字超长时须自行换行或调整位置。

如需导出四个分区，在原布局下运行 `python split.py Review.svg`。此步骤只用 Python 3 标准库。调整版面后同步修改 split.py 的 frames。该工具仅适用于当前模板使用的矩形、文本和直线段。

## 视觉约定

纯白画布。苍黛 #344F4A 用于标题和必选头部，沉赭 #915531 用于长度，海青 #225D75 用于值区，朱砂 #B94E43 用于越界。标签、长度与值区沿用同一配色。页首保留一句结论。中部双栏以留白分隔。线条只用于分区和指向。

## 依据

- [结绳技术文档 v1.5 的协议示例](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/protocol.tex)
- [结绳色谱](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/v1.5/brand-palette.tex) 和 [微型标志](https://github.com/odango-chan/jiesheng-codec/blob/docs/latex-theme-20261230/docs/templates/latex-brand/brand-assets/micro_crop.svg)
- [技术图版式参考](https://github.com/LookAround0301/huawei-html-ppt/blob/main/skills/huawei-html-ppt/references/model-insight-example.svg)
- [Microsoft 365 的 SVG 编辑说明](https://support.microsoft.com/en-gb/office/graphics-visuals/edit-svg-images-in-microsoft-365)
