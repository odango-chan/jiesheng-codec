# 结绳 LaTeX 品牌模板（归档）

本目录是 `language-design.zh-CN.md` LaTeX 试排成果的**可复用归档**：原生 TikZ 图 + 结绳品牌视觉（页眉组合字标 + 居中页码）+《结绳技术文档色谱（精简评审版）》20 色体系。页面背景纯白；浅色代码块用素纸 `#FAF9F3`，深色代码高亮用墨色 `#292E2B`（可选主题）。

- 归档分支：`archive/latex-brand-template-20261229`
- 示例源文档快照：`src/docs/design/schema/language-design.zh-CN.md`（来自 `origin/dev`，不覆盖仓库其它文档）
- 产物示例：`out/language-design.zh-CN.pdf`（12 页 A4，约 192 KB，全矢量）

## 目录

| 路径 | 说明 |
|---|---|
| `preamble.tex` | 结绳品牌 LaTeX 导言区（颜色、字体、标题、表格、图题、页眉页脚、代码块） |
| `brand-palette.tex` | 品牌色令牌与图派生色（文档导言区与 SVG 导出共用） |
| `diagrams.tex` | 示例文档的 5 张原生 TikZ 图（`\diagramASNOne` 等），颜色从品牌令牌派生 |
| `brand.theme` | 浅色代码高亮主题：素纸 `#FAF9F3` 底 + 5 组语法色 |
| `brand-dark.theme` | 可选深色代码高亮主题：墨色 `#292E2B` 底 + 浅玉/天青/杏色/青瓷 |
| `tango.theme` | 两个主题的结构来源（Tango 底色） |
| `make_theme.py` | 从 `tango.theme` 生成 `brand.theme` 与 `brand-dark.theme` |
| `build.sh` | 一键重建：预处理 → Pandoc → XeLaTeX ×3 |
| `preprocess.py` | Markdown 预处理：标题、TikZ 图插入、链接改写 |
| `brand-assets/` | 官方 Logo 源文件/裁剪版/PDF、色彩令牌与资产说明 |
| `prepare_logo.py` / `render_logos.sh` / `convert_logos.sh` | Logo 裁剪为矢量 PDF 的管线 |
| `export_svg.sh` | 把 `diagrams.tex` 中的每张 TikZ 图导出为独立 SVG（`out/svg/*.svg`） |
| `src/` | 示例 Markdown 快照 |
| `out/` | 示例 PDF、TeX 源码、页面预览 |

## 相关设计记录

- [结绳技术文档色谱（精简评审版，2026-12-30 采用）](technical-document-color-system.zh-CN.md)
- 评审版原始页面：`brand-assets/tokens/technical-document-color-review.html`

## 当前成品验证

- 12 页 A4；PDF 约 192 KB，字体（Inter / Noto Sans CJK SC / JetBrains Mono）全部嵌入，图为矢量。
- 日志：0 Overfull、0 缺字、0 未定义引用。
- 渲染像素抽样：页面空白处 `#FFFFFF`，代码块底色 `#FAF9F3`（素纸）。
- 目录 16 条与正文标题页码一致；页脚 `N / 12`。

## 环境

WSL Ubuntu 26.04：

```bash
sudo apt-get update
sudo apt-get install -y --no-install-recommends \
  texlive-xetex texlive-lang-chinese texlive-latex-extra \
  texlive-latex-recommended texlive-fonts-recommended texlive-plain-generic \
  pandoc librsvg2-bin fonts-noto-cjk fonts-inter fonts-jetbrains-mono \
  lmodern poppler-utils
```

实测版本：TeX Live 2025（XeTeX/Debian）、Pandoc 3.7.0.2、librsvg 2.61.3。

## 重建本示例

```powershell
wsl.exe -d Ubuntu-26.04 -- bash /mnt/c/Users/z00587616/Documents/ConnectionAgent/jiesheng-codec/docs/templates/latex-brand/build.sh
```

流程：

1. `preprocess.py` 把 `src/` 复制到 `build/`（已 `.gitignore`）。
2. 标题处理：首行 H1 → YAML `title`；其余标题上提一级 → 完整目录。
3. Mermaid 块与 4 张 SVG 图片 → 原生 TikZ `figure` 块（`\diagram...` + `\resizebox` + `\caption`）。
4. 文档内相对链接 → GitHub `dev` 链接。
5. 复制 `diagrams.tex`、`brand-palette.tex`、`brand-assets/lockup.pdf` 到编译目录。
6. `pandoc` 用 `brand.theme` + `-H preamble.tex` 输出 tex，`xelatex` 跑 3 遍稳定目录与总页数。

`build/` 中的结果路径：`build/docs/design/schema/language-design.zh-CN.pdf`。

可选深色代码主题：把 `build.sh` 中的 `THEME="$PWD/brand.theme"` 改成 `THEME="$PWD/brand-dark.theme"` 即可（背景色、前景色由主题定义 `shadecolor`，无需另改导言区）。

## 导出 SVG

TikZ 图可以同时产出 SVG，供 Markdown / GitHub / 网页复用同一套矢量源：

```powershell
wsl.exe -d Ubuntu-26.04 -- bash /mnt/c/Users/z00587616/Documents/ConnectionAgent/jiesheng-codec/docs/templates/latex-brand/export_svg.sh
```

导出结果在 `out/svg/`：

| SVG | TikZ 宏 |
|---|---|
| `asn1-schema-layers.svg` | `\diagramASNOne` |
| `5gmm-header-bit-layout.svg` | `\diagramGmmHeader` |
| `size-length-comparison.svg` | `\diagramSizeLength` |
| `type-option-architecture.svg` | `\diagramTypeOptions` |
| `schema-type-layers.svg` | `\diagramTypeLayers` |

实现方式：为每张图生成 `standalone` 独立文档（XeLaTeX 编译成单页 PDF）→ `pdftocairo -svg`。文字由字形路径组成（不依赖字体、跨端显示稳定，但不可选中文本）。改 `diagrams.tex` 后重跑即可；颜色仍由 `brand-palette.tex` 统一控制。

## 复用到别的文档

这份归档是「结绳品牌 LaTeX 模板 + 一个完整示例」，复用时可分三步：

1. **换内容**：替换 `src/` 里的 Markdown；修改 `preprocess.py` 里的源文件名、YAML 标题/副标题/日期、`REPO_BASE`/`DOC_DIR`、`FIG_MAP`；修改 `preamble.tex` 的 `\jsheaderleft{Schema 语言设计}` 与 `\jsrepo` 页眉文字。
2. **换图**：在 `diagrams.tex` 中增加/修改 `\newcommand{\diagram...}`；颜色继续使用 `js*` 品牌色或 `\colorlet{dgfill}{...}` 派生色。
3. **重建**：直接跑 `build.sh`（确保 WSL 里已装上述 TeX/Pandoc/字体）。

全部令牌位于 `brand-palette.tex`（详见[色谱规范](technical-document-color-system.zh-CN.md)）：苍黛 `#344F4A`、竹青 `#789581`、赭石 `#B47A55`、墨色 `#292E2B`、月白 `#F3F1E8`、青瓷 `#A5B9A5`、朱砂 `#B94E43`、素纸 `#FAF9F3`、青灰 `#D5DCD3`、纯白 `#FFFFFF`、烟灰 `#5C6C65`、海青 `#225D75`、深竹 `#496D57`、沉赭 `#915531`、石蓝 `#48789C`、松绿 `#22604C`、秋棕 `#805310`、浅玉 `#9DDECF`、杏色 `#FFC49A`、天青 `#AAD4FA`。链接为海青 `#225D75` + 下划线。

## 品牌资产更新

当前 Logo 来自品牌包 v0.5.0，**为候选资产，非最终定稿**。替换步骤：

1. 将新版 SVG 以 `lockup.svg`（横向组合字标）、`micro.svg`（微型标）等名称放入 `brand-assets/`。
2. `wsl ... bash render_logos.sh`（生成 `*_full.png` 量测图）。
3. `python prepare_logo.py`（按 alpha 包围盒裁掉留白，写 `*_crop.svg`）。
4. `wsl ... bash convert_logos.sh`（输出 `lockup.pdf` / `micro.pdf`）。
5. 重跑 `build.sh`。

品牌说明与令牌见 `brand-assets/README.md` 与 `brand-assets/tokens/`。

## 设计决定与限制

- 页面保持纯白 `#FFFFFF`；月白/素纸只用于局部：素纸作浅色代码块底与浅填充，月白作局部衬底与色阶。
- 代码高亮遵循精简评审版：浅色素纸底（字段/变量/标点墨色，关键字/属性/宏苍黛加粗，类型/函数海青，字符串/数值/常量沉赭，注释烟灰斜体）；深色版为 `brand-dark.theme`（墨色底 + 浅玉/天青/杏色/青瓷）。
- 标题苍黛；图注/次级说明烟灰；链接海青且带下划线；状态色：通过松绿、信息海青、警告秋棕、失败朱砂、待验/未知烟灰；数据系列顺序为苍黛→赭石→竹青→石蓝。
- 页眉字标高度约 0.86 cm（克制），首页页眉只保留字标；页脚只保留居中页码（`N / 总页数`），不再并排微型标（`brand-assets/micro.pdf` 仍保留供其它载体复用）。
- TikZ 图只使用 20 色令牌（不派生新 HEX）：卡片/浅填充为素纸或白，核心描边苍黛，连接线/轴烟灰；5GMM 位布局按苍黛/烟灰/深竹+竹青/沉赭+赭石分字段；Option 分层按苍黛/竹青/赭石/石蓝系列描边。
- 圆角规范：图表 Canvas、卡片、芯片与代码块统一 **4pt 小圆角**；表格为开放三线表（表头素纸底、上下边线烟灰、内线青灰、行距 `1.22`、列距 `5pt`），不画外框。
- 代码块用 `tcolorbox`（不跨页）：内边距横向 10pt / 纵向 7pt，块前后间距 8pt；背景与语法色来自 `brand.theme`。
- 图片 `[H]` 固定、代码块不跨页，部分页面底部会留白；长表格跨页重复表头（含表头底色）。
- 品牌包 v0.5.0 声明：候选稿，非最终定稿；商标/同名冲突复核未做。本归档沿用该状态。
