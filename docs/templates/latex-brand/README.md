# 结绳 LaTeX 品牌模板（归档）

本目录是 `language-design.zh-CN.md` LaTeX 试排成果的**可复用归档**：原生 TikZ 图 + 结绳品牌视觉（页眉字标、页脚微型标、品牌配色、月白代码块），页面背景保持纯白。

- 归档分支：`archive/latex-brand-template-20261229`
- 示例源文档快照：`src/docs/design/schema/language-design.zh-CN.md`（来自 `origin/dev`，不覆盖仓库其它文档）
- 产物示例：`out/language-design.zh-CN.pdf`（12 页 A4，约 192 KB，全矢量）

## 目录

| 路径 | 说明 |
|---|---|
| `preamble.tex` | 结绳品牌 LaTeX 导言区（颜色、字体、标题、表格、图题、页眉页脚、代码块） |
| `brand-palette.tex` | 品牌色令牌与图派生色（文档导言区与 SVG 导出共用） |
| `diagrams.tex` | 示例文档的 5 张原生 TikZ 图（`\diagramASNOne` 等），颜色从品牌令牌派生 |
| `brand.theme` | 品牌语法高亮主题（月白 `#F3F1E8` 代码底） |
| `tango.theme` | `brand.theme` 的 Tango 底色源 |
| `make_theme.py` | `tango.theme` → `brand.theme` 的配色映射脚本 |
| `build.sh` | 一键重建：预处理 → Pandoc → XeLaTeX ×3 |
| `preprocess.py` | Markdown 预处理：标题、TikZ 图插入、链接改写 |
| `brand-assets/` | 官方 Logo 源文件/裁剪版/PDF、色彩令牌与资产说明 |
| `prepare_logo.py` / `render_logos.sh` / `convert_logos.sh` | Logo 裁剪为矢量 PDF 的管线 |
| `export_svg.sh` | 把 `diagrams.tex` 中的每张 TikZ 图导出为独立 SVG（`out/svg/*.svg`） |
| `src/` | 示例 Markdown 快照 |
| `out/` | 示例 PDF、TeX 源码、页面预览 |

## 相关设计记录

- [结绳技术文档配色体系扩展提案（2026-12-29，尚未实施）](technical-document-color-system.zh-CN.md)

## 当前成品验证

- 12 页 A4；PDF 约 192 KB，字体（Inter / Noto Sans CJK SC / JetBrains Mono）全部嵌入，图为矢量。
- 日志：0 Overfull、0 缺字、0 未定义引用。
- 渲染像素抽样：页面空白处 `#FFFFFF`，代码块底色 `#F3F1E8`。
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
5. 复制 `diagrams.tex`、`brand-palette.tex`、`brand-assets/lockup.pdf`、`brand-assets/micro.pdf` 到编译目录。
6. `pandoc` 用 `brand.theme` + `-H preamble.tex` 输出 tex，`xelatex` 跑 3 遍稳定目录与总页数。

`build/` 中的结果路径：`build/docs/design/schema/language-design.zh-CN.pdf`。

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

品牌色令牌位于 `preamble.tex` 顶部：苍黛 `#344F4A`、竹青 `#789581`、赭石 `#B47A55`、月白 `#F3F1E8`、墨色 `#292E2B`、青瓷 `#A5B9A5`、朱砂 `#B94E43`、素纸 `#FAF9F3`、青灰 `#D5DCD3`。链接使用通过对比度的竹青深色 `#526B58`。

## 品牌资产更新

当前 Logo 来自品牌包 v0.5.0，**为候选资产，非最终定稿**。替换步骤：

1. 将新版 SVG 以 `lockup.svg`（横向组合字标）、`micro.svg`（微型标）等名称放入 `brand-assets/`。
2. `wsl ... bash render_logos.sh`（生成 `*_full.png` 量测图）。
3. `python prepare_logo.py`（按 alpha 包围盒裁掉留白，写 `*_crop.svg`）。
4. `wsl ... bash convert_logos.sh`（输出 `lockup.pdf` / `micro.pdf`）。
5. 重跑 `build.sh`。

品牌说明与令牌见 `brand-assets/README.md` 与 `brand-assets/tokens/`。

## 设计决定与限制

- 页面保持白色（用户要求），未采用品牌样板中的整页月白背景；月白只用于代码块底色。
- 代码高亮使用品牌派生色，不用竹青/赭石原始浅色写小字（品牌规范要求）；注释/运算符为 `#627367` 灰绿。
- 页眉字标高度约 0.86 cm（克制），首页页眉只保留字标；页脚是微型双交织彩色标 + 页码。
- TikZ 图：卡片用素纸/白、模块填充为 14% 浅竹青、边框/连接线为竹青、暖色块为 15% 赭石、正文墨色/苍黛。
- 图片 `[H]` 固定 + 代码块 `minipage` 不跨页，部分页面底部会留白；长表格跨页重复表头。
- 品牌包 v0.5.0 声明：候选稿，非最终定稿；商标/同名冲突复核未做。本归档沿用该状态。
