#!/usr/bin/env python3
"""Build the 16:9 proof-overview PDF and PPTX from one content definition.

The PDF is a single vector TikZ page in the Jiesheng presentation theme.
The PPTX uses native editable text boxes and shapes on the same 960 x 540 bp
canvas, so the two outputs can be compared element by element.
"""

from __future__ import annotations

import shutil
import subprocess
import sys
from pathlib import Path


HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
TEX = HERE / "overview.tex"
PDF = OUT / "jiesheng-proof-overview.zh-CN.pdf"
PPTX = OUT / "jiesheng-proof-overview.zh-CN.pptx"

COLORS = {
    "jscangdai": "344F4A",
    "jshaiqing": "225D75",
    "jszheshi": "B47A55",
    "jssmoke": "5C6C65",
    "jsqinghui": "D5DCD3",
    "jssuzhi": "FAF9F3",
    "jsyuebai": "F3F1E8",
    "jsshenzhu": "496D57",
    "jswhite": "FFFFFF",
}

SLIDE = {
    "title": "一份声明，两次合成：如何证明 Schema 在指定范围内符合 NAS",
    "subtitle": "主例 QC-04：01 00 03 0xA1 03 09 ｜ 固定 H_QC 的局部片段，不是整条 QoS Rules、NAS 或产品证明",
    "meta": "结绳 01 · Issue #37 · 2026-12-31",
    "columns": [
        {
            "num": "1",
            "accent": "jshaiqing",
            "title": "独立协议规格",
            "subtitle": "A0–A1 · 先固定 Γ，再看候选 S",
            "rail": "条文 → A0 要求 → A1 输入划分 → Allow_Γ",
            "rail_tex": r"条文 $\rightarrow$ A0 要求 $\rightarrow$ A1 输入划分 $\rightarrow$ Allow$_\Gamma$",
            "items": [
                (
                    r"$\Gamma$ 先于 $S$ 固定：版本、过程、角色、入口、方向与例外。",
                    "Γ 先于 S 固定：版本、过程、角色、入口、方向与例外。",
                ),
                (
                    r"$U_\Gamma(d)$ 含 $I_\Gamma(d)$、有据排除、规范未定与未决；$I_\Gamma(d)=J_\Gamma(d)\uplus B_r(d)$。",
                    "U_Γ(d) 含 I_Γ(d)、有据排除、规范未定与未决；I_Γ(d)=J_Γ(d)⊎B_r(d)。",
                ),
                (
                    r"对 $u\in I_\Gamma(d)$：$\operatorname{Allow}_\Gamma=\bigcap\operatorname{Allowed}_i\ne\varnothing$；QC-04 的 $H_{\mathrm{QC}}^{\mathrm{P}}$ 只允许 $y^\star$。",
                    "对 u∈I_Γ(d)：Allow_Γ=∩ Allowed_i≠∅；QC-04 的 H_QC^P 只允许 y*。",
                ),
            ],
            "status": "A0 人工证据 · A1 待证",
        },
        {
            "num": "2",
            "accent": "jsshenzhu",
            "title": "声明解释与结构组合",
            "subtitle": "A2–A3 · 同一语言版本 L，对同一份 S",
            "rail": "s → SourceContract → 构造合同",
            "rail_tex": r"$s$ $\rightarrow$ SourceContract $\rightarrow$ 构造合同",
            "items": [
                (
                    r"A2：合法写法有唯一解释；A3：构造器给出入口、全部出口、边界、失败与资源。",
                    "A2：合法写法有唯一解释；A3：构造器给出入口、全部出口、边界、失败与资源。",
                ),
                (
                    r"结构归纳 + 良基 $\mu$：局部合同与子项 $C_0$ 推出父项 $C_0$，覆盖任意有限消息。",
                    "结构归纳 + 良基 μ：局部合同与子项 C_0 推出父项 C_0，覆盖任意有限消息。",
                ),
                (
                    r"QC-04：$p_i=4+i$，剩 $n-i$ 项，保留 $r_i$；P-only 分支 $r_i=1$，先查空间再读。",
                    "QC-04：p_i=4+i，剩 n−i 项，保留 r_i；P-only 分支 r_i=1，先查空间再读。",
                ),
            ],
            "status": "S* 为条件模型 · A2–A3 待证",
        },
        {
            "num": "3",
            "accent": "jszheshi",
            "title": "第一次合成：A4",
            "subtitle": "同一个 S、Γ、M、π、方向与输入域",
            "rail": "u → M → {v} → Out_S → π → Allow_Γ",
            "rail_tex": r"$u$ $\rightarrow$ $M$ $\rightarrow$ $\{v\}$ $\rightarrow$ $Out_S$ $\rightarrow$ $\pi$ $\rightarrow$ Allow$_\Gamma$",
            "items": [
                (
                    r"Conforms 三条：$M(d,u)\ne\varnothing$；$\forall v\in M$，$\operatorname{Out}_S(d,v)\ne\varnothing$；$\forall v\in M$，$\pi[\operatorname{Out}]\subseteq\operatorname{Allow}_\Gamma$。",
                    "Conforms 三条：M(d,u)≠∅；∀v∈M，Out_S(d,v)≠∅；∀v∈M，π[Out]⊆Allow_Γ。",
                ),
                (
                    r"$F(S)=\operatorname{WF}\land\operatorname{MapOK}\land\operatorname{Reverse}$\\$\land\forall d,u\ \operatorname{Conforms}$；结果包含仅第三条，V1 歧义纪律为外部前提。",
                    "F(S)=WF ∧ MapOK ∧ Reverse ∧ ∀d,u Conforms；结果包含仅第三条，V1 歧义纪律为外部前提。",
                ),
                (
                    r"QC-04 示范：$S^\star$ 按计数停止 $\Rightarrow o^\star$ 获准；$S_{\mathrm{end}}$ 把 09 收作第二项 $\Rightarrow$ 第三条失败。",
                    "QC-04 示范：S* 按计数停止 ⇒ o* 获准；S_end 把 09 收作第二项 ⇒ 第三条失败。",
                ),
            ],
            "status": "单输入示范成立 · 全域 F(S) 待证",
        },
        {
            "num": "4",
            "accent": "jscangdai",
            "title": "工具链保持与交付",
            "subtitle": "A5–A8 · 同一 S 到真实制品",
            "rail": "S → 工件 → IR → Plan → Rust → wheel",
            "rail_tex": r"$S$ $\rightarrow$ 工件 $\rightarrow$ IR $\rightarrow$ Plan $\rightarrow$ Rust $\rightarrow$ wheel",
            "items": [
                (
                    r"A5 读同一 $S$：接受得不变量计划，或按规定拒绝且不发布半份计划；A6 双向保持全部可观察行为。",
                    "A5 读同一 S：接受得不变量计划，或按规定拒绝且不发布半份计划；A6 双向保持全部可观察行为。",
                ),
                (
                    r"A7 固定修订、配置、$\sigma$、$e$、$Q$：精化计划并保留首次拒付与回退；A8 要求 Python/FFI/wheel 同一构建。",
                    "A7 固定修订、配置、σ、e、Q：精化计划并保留首次拒付与回退；A8 要求 Python/FFI/wheel 同一构建。",
                ),
                (
                    r"依赖：A2/A3 $\rightarrow$ A5，A3 $\rightarrow$ A6；A4 不流经 A5–A8，只在 C2 的交付合成中合并。",
                    "依赖：A2/A3 → A5，A3 → A6；A4 不流经 A5–A8，只在 C2 的交付合成中合并。",
                ),
            ],
            "status": "A5–A6 待证 · A7–A8 后置 · 无产品结论",
        },
    ],
    "compositions": [
        {
            "id": "C1",
            "accent": "jshaiqing",
            "title": "第一次合成（A4）",
            "tex": r"对同一个 $S$，固定 $\Gamma,\mathcal L,M,\pi$、方向与输入域；若 $\operatorname{WF}\land\operatorname{MapOK}\land\operatorname{Reverse}\land\forall d,u\in J_\Gamma(d).\ \operatorname{Conforms}$，则 $S$ 在该范围符合协议。覆盖来自完整分区 $\rightarrow$ 全称/参数化叶子 $\rightarrow$ 每个 Split 的覆盖与还原；这是 A4 的判定式，对具体 $S$ 证明四项合取才是证明目标，不是已证定理。",
            "plain": "对同一个 S，固定 Γ、L、M、π、方向与输入域；若 WF ∧ MapOK ∧ Reverse ∧ ∀d,u∈J_Γ(d) Conforms，则 S 在该范围符合协议。覆盖来自完整分区 → 全称/参数化叶子 → 每个 Split 的覆盖与还原；这是 A4 的判定式，对具体 S 证明四项合取才是证明目标，不是已证定理。",
        },
        {
            "id": "C2",
            "accent": "jszheshi",
            "title": "第二次合成（交付）",
            "tex": r"A4 的同一 $S$ $+$ A5 读到的同一 $S$ $+$ A6 保持 $+$ A7 精化 $+$ A8 同一构建，且 $\Gamma,\mathcal L,P,M,\pi,T,\sigma,e,\kappa$、输入与预算一致 $\Rightarrow$ A8-COMMON-004 对真实安装包、平台与调用的结论（目标，待证）。任一环缺失，结论停在前一个有证据的对象。",
            "plain": "A4 的同一 S + A5 读到的同一 S + A6 保持 + A7 精化 + A8 同一构建，且 Γ、L、P、M、π、T、σ、e、κ、输入与预算一致 ⇒ A8-COMMON-004 对真实安装包、平台与调用的结论（目标，待证）。任一环缺失，结论停在前一个有证据的对象。",
        },
    ],
    "assumptions": "前提清单：语言/协议版本 · 方向与入口 · 输入域 · M/π · 预算与成本版本 · 策略/委托环境 · 同一 S 与同一构建",
    "status_line": "状态：A0 人工证据 · A1–A6 待证 · A7–A8 后置 · A4-NAS-008–A4-NAS-010 待裁决 · Language V1 未冻结",
    "legend": "图例：定义｜证明义务｜待证｜后置；框为论证位置，不是完成度或已证结果。机器证明、产品实现与协议实例结论均未在本页被宣称完成。",
}


NOTES_ZH = """# 一页总览演讲备注（约 10 分钟）

## 0. 开场（0:00–0:45）

这一页不是流程图，而是回答一个问题：怎样证明同一份 Schema 在指定范围内符合 NAS。页面上有四个区域和底部两次合成。先说明三次范围收窄：第一，协议输入域先独立确定，不能由待查 Schema 决定；第二，所有输入分成有限条件分支，每个叶子承担一个带变量的全称命题；第三，所有局部结论只在同一 S、同一范围和共同假设下合成。主例是 QC-04 的六个字节，但它只是条件性局部片段。

## 1. 左侧：独立规格（0:45–2:15）

指 Z1。A0 从条文找全要求并记录裁决，A1 把要求写成输入划分与允许观察。看输入条：U_Γ(d) 不只包括交给 Schema 的 I_Γ(d)，还要列出具名入口、有据排除、规范未定和未决；未决不计数。对每个必须处理的 u，生效规则非空，允许集是这些规则允许集的交集且非空。若两条规则都要求接受和拒绝，交集为空，是协议整理问题；若无规则命中，是覆盖缺口。QC-04 的 H_QC 固定版本、过程、角色、方向、尾部规则；在这个分支下，正确读法只允许 y*：QRI 1，IDs=[3]，Prio 9，无 QFI，K=6。强调 A0 只有人工记录，A1 未关闭。

## 2. 中左：声明与组合（2:15–4:00）

指 Z2。A2 看声明写了什么，A3 看组合行为。合法写法唯一解释成 S；局部合同不只是“读对值”，还包括精确游标、区域、失败原子性、用量和恢复。右侧结构归纳：父结构对每个首次转移检查入口、出口、状态连接，并要求良基度量严格下降；每个子项满足 C0，就推出父项 C0。QC-04 的参数化推导展示“从具体数值到参数化结构”：列表从偏移 4 开始，每项一字节，p_i=4+i，剩 n−i 项，r_i 是剩余必需字节；每一步先查空间再读。QC-04 只是 (L,n)=(3,1) 的取值；同一分支的其他 n,L 也覆盖，但不覆盖其他操作码或未裁决尾部。

## 3. 中右：第一次合成 A4（4:00–6:20）

指 Z3。对固定 u 和 S，三条 Conforms：接口至少一种约定表示；每种表示有结果；每个结果经 π 后都在 Allow_Γ 内。不要只记“结果包含”——完整 F(S) 还包含 WF、MapOK、Reverse 和全部方向输入的 Conforms；V1 源端歧义纪律是外部共同前提。QC-04 示范：S* 按计数停止，结果 o* 等于 y*；S_end 把 09 收作第二项，结果落在 Allow 之外，第三条失败；无匹配分支导致 Out=∅，是第二条失败，而不是第三条；接口遗漏表示则 M=∅，是第一条失败。说明 S* 是数学示范模型，不是真实 NAS Schema，因此这里不关闭 A4-NAS 证据。

## 4. 右侧：工具链保持与交付（6:20–8:00）

指 Z4。A5 实际读到同一 S：接受就给不变计划，拒绝就按约定阶段与错误类拒绝，不能发布半份计划；A6 从 SourceContract 到 IR 到计划双向保持全部可观察结果、错误位置、预算前缀，不能删掉合法选择；A7 在固定修订、配置、策略 σ、环境 e 和预算 Q 下检查实现精化计划，并保留首次拒付、用量和回退；A8 检查 Python、FFI、wheel 与 Rust 构建对应同一构建。依赖关系要单独说：A2/A3→A5，A3→A6；A4 的结论不流经 A5–A8，二者只在底部第二次合成处合并。

## 5. 底部：两次合成（8:00–9:20）

指 C1、C2。第一次合成在 A4：同一个 S、Γ、L、M、π 和方向输入域下，四项合取成立，才得到 S 在该范围符合协议。第二次合成：A4 的同一 S 加上 A5–A8 对同一 S 的保持与交付，并且 Γ、L、P、M、π、T、σ、e、κ、输入与预算一致，才得到 A8-COMMON-004 的安装包结论。它是待证目标；任一环缺失，结论只能停在前一个有证据的对象。

## 6. 收束与边界（9:20–10:00）

总结四句话：协议侧独立确定；局部保证通过结构与良基归纳组合；有限证明树靠完整分区、全称叶子和每个 Split 覆盖全部参数化输入；同一份 S 由单一见证承担全部要求。最后读出页面底部前提与状态：A0 人工证据，A1–A6 待证，A7–A8 后置，A4-NAS-008–010 待裁决，Language V1 未冻结；本页不主张 Lean、Rust/Python 或任何产品已经正确。
"""

# The standalone notes are the single source embedded in the PPTX notes page.
NOTES_ZH = (HERE / "speaker-notes.zh-CN.md").read_text(encoding="utf-8")


def tint(hex_color: str, amount: int, base: str = "FFFFFF") -> str:
    """Blend color with white; amount is percent of the original color."""
    def rgb(value: str) -> tuple[int, int, int]:
        return tuple(int(value[i : i + 2], 16) for i in (0, 2, 4))

    a, b = rgb(hex_color), rgb(base)
    return "".join(f"{round(b[i] * (100 - amount) / 100 + a[i] * amount / 100):02X}" for i in range(3))


def latex_escape(text: str) -> str:
    """Escape plain slide text for LaTeX, without touching formula source."""
    replacements = {
        "\\": r"\textbackslash{}",
        "&": r"\&",
        "%": r"\%",
        "$": r"\$",
        "#": r"\#",
        "_": r"\_",
        "{": r"\{",
        "}": r"\}",
        "~": r"\textasciitilde{}",
        "^": r"\textasciicircum{}",
    }
    return "".join(replacements.get(ch, ch) for ch in text)


def build_tex() -> str:
    lines: list[str] = []
    add = lines.append
    add(r"""\documentclass{article}
\usepackage[template=jiesheng,scheme=jiesheng]{ppt-slides}
\usepackage{amsmath,amssymb}
\usetikzlibrary{arrows.meta,calc,positioning}
\hypersetup{pdftitle={一份声明，两次合成：如何证明 Schema 在指定范围内符合 NAS},pdfauthor={Jiesheng Codec}}
\newcommand{\ovbullet}[1]{\leavevmode\llap{\textcolor{jshaiqing}{\rule[0.45ex]{2.6bp}{2.6bp}}\hspace{4.5bp}}#1\par\vspace{2.7bp}}
\setlength{\parindent}{0pt}
\setlength{\parskip}{0pt}
\begin{document}
\pdfbookmark[1]{一份声明，两次合成}{overview}
\thispagestyle{empty}
\null\begin{textblock*}{960bp}(0bp,0bp)\noindent
\begin{tikzpicture}[x=1bp,y=-1bp,inner sep=0pt,outer sep=0pt,line join=miter]
\path[use as bounding box] (0,0) rectangle (960,540);
""")
    # Header.
    add(r"\node[anchor=west,inner sep=0pt,text=jscangdai,font=\fontsize{21bp}{25bp}\selectfont\sffamily\bfseries] at (26,27) {"
        + latex_escape(SLIDE["title"]) + r"};")
    add(r"\node[anchor=east,inner sep=0pt,text=jssmoke,font=\fontsize{8.6bp}{10bp}\selectfont] at (934,26) {"
        + latex_escape(SLIDE["meta"]) + r"};")
    add(r"\node[anchor=west,inner sep=0pt,text=jssmoke,font=\fontsize{9.4bp}{12bp}\selectfont] at (26,48) {"
        + latex_escape(SLIDE["subtitle"]) + r"};")
    add(r"\draw[jscangdai,line width=.65bp] (26,61) -- (934,61);")
    # Zones.
    for i, col in enumerate(SLIDE["columns"]):
        x = 26 + i * 230
        accent = col["accent"]
        accent_hex = COLORS[accent]
        add(f"% ---- Zone {i+1} ----")
        add(r"\path[draw=" + accent + r",line width=.55bp,fill=white] (" + str(x) + r",72) rectangle (" + str(x + 218) + r",394);")
        add(r"\fill[" + accent + r"] (" + str(x) + r",72) rectangle (" + str(x + 218) + r",75.5);")
        add(r"\fill[" + accent + r"] (" + str(x + 10) + r",87) circle (6bp);")
        add(r"\node[anchor=center,text=white,font=\fontsize{9bp}{10bp}\selectfont\sffamily\bfseries] at (" + str(x + 10) + r",87) {" + col["num"] + r"};")
        add(r"\node[anchor=west,inner sep=0pt,text=jscangdai,font=\fontsize{14.5bp}{17bp}\selectfont\sffamily\bfseries] at (" + str(x + 21) + r",87) {" + latex_escape(col["title"]) + r"};")
        add(r"\node[anchor=north west,inner sep=0pt,text=jssmoke,font=\fontsize{9.0bp}{11bp}\selectfont,text width=202bp,align=left] at (" + str(x + 9) + r",98) {" + latex_escape(col["subtitle"]) + r"};")
        add(r"\path[fill=" + accent + r"!7,draw=" + accent + r"!35,line width=.35bp,rounded corners=1.5bp] (" + str(x + 9) + r",113) rectangle (" + str(x + 209) + r",126);")
        add(r"\node[anchor=west,inner sep=0pt,text=" + accent + r",font=\fontsize{9.0bp}{10.5bp}\selectfont] at (" + str(x + 13) + r",119.5) {" + col["rail_tex"] + r"};")
        body = r"\ovbullet{" + r"}\ovbullet{".join(item[0] for item in col["items"]) + r"}"
        add(r"\node[anchor=north west,inner sep=0pt,text=jscangdai,font=\fontsize{11.4bp}{14.8bp}\selectfont,text width=200bp,align=left] at (" + str(x + 9) + r",133) {" + body + r"};")
        add(r"\path[draw=" + accent + r"!75,fill=" + accent + r"!8,line width=.45bp,rounded corners=2bp] (" + str(x + 9) + r",367) rectangle (" + str(x + 209) + r",386);")
        add(r"\node[anchor=west,inner sep=0pt,text=" + accent + r",font=\fontsize{8.6bp}{10bp}\selectfont] at (" + str(x + 14) + r",376.5) {" + latex_escape(col["status"]) + r"};")
    # Composition bands.
    y_positions = [(402, 441), (447, 496)]
    for idx, comp in enumerate(SLIDE["compositions"]):
        top, bottom = y_positions[idx]
        accent = comp["accent"]
        add(f"% ---- {comp['id']} ----")
        add(r"\path[draw=" + accent + r",line width=.6bp,fill=" + accent + r"!5] (26," + str(top) + r") rectangle (934," + str(bottom) + r");")
        add(r"\fill[" + accent + r"] (26," + str(top) + r") rectangle (31," + str(bottom) + r");")
        add(r"\node[anchor=north west,inner sep=0pt,text=" + accent + r",font=\fontsize{10bp}{12bp}\selectfont\sffamily\bfseries] at (39," + str(top + 6) + r") {" + comp["id"] + r"  " + latex_escape(comp["title"]) + r"};")
        add(r"\node[anchor=north west,inner sep=0pt,text=jscangdai,font=\fontsize{8.8bp}{11.8bp}\selectfont,text width=748bp,align=left] at (164," + str(top + 5) + r") {" + comp["tex"] + r"};")
    # Footer.
    add(r"\draw[jsqinghui,line width=.5bp] (26,501) -- (934,501);")
    add(r"\node[anchor=north west,inner sep=0pt,text=jssmoke,font=\fontsize{8.0bp}{9.6bp}\selectfont,text width=904bp] at (26,504.5) {" + latex_escape(SLIDE["assumptions"]) + r"};")
    add(r"\node[anchor=north west,inner sep=0pt,text=jscangdai,font=\fontsize{8.0bp}{9.6bp}\selectfont,text width=904bp] at (26,514.5) {" + latex_escape(SLIDE["status_line"]) + r"};")
    add(r"\node[anchor=north west,inner sep=0pt,text=jssmoke,font=\fontsize{7.6bp}{9.2bp}\selectfont,text width=904bp] at (26,524.5) {" + latex_escape(SLIDE["legend"]) + r"};")
    add(r"\end{tikzpicture}\end{textblock*}")
    add(r"\end{document}")
    return "\n".join(lines) + "\n"


def compile_pdf() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    xelatex = shutil.which("xelatex")
    if not xelatex:
        raise SystemExit("xelatex not found on PATH")
    for run in range(1, 4):
        log = HERE / f"overview.pass{run}.log"
        with log.open("w", encoding="utf-8") as stream:
            result = subprocess.run(
                [xelatex, "-no-shell-escape", "-halt-on-error", "-interaction=nonstopmode", "overview.tex"],
                cwd=HERE,
                stdout=stream,
                stderr=subprocess.STDOUT,
                text=True,
                encoding="utf-8",
            )
        if result.returncode:
            tail = log.read_text(encoding="utf-8", errors="replace").splitlines()[-40:]
            raise SystemExit("\n".join(tail) + f"\nOverview XeLaTeX failed on pass {run}.")
    final_log = (HERE / "overview.log").read_text(encoding="utf-8", errors="replace")
    problems = [
        line
        for line in final_log.splitlines()
        if any(key in line for key in ("Overfull \\hbox", "Overfull \\vbox", "Missing character:", "Reference `", "Rerun to get"))
    ]
    if problems:
        raise SystemExit("Overview log check failed:\n" + "\n".join(problems[:20]))
    shutil.copy2(HERE / "overview.pdf", PDF)
    print(f"Built {PDF.relative_to(HERE.parents[3])}")


def build_pptx() -> None:
    try:
        from pptx import Presentation
        from pptx.dml.color import RGBColor
        from pptx.enum.shapes import MSO_SHAPE
        from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
        from pptx.util import Inches, Pt
    except ImportError as exc:  # pragma: no cover - dependency error path
        raise SystemExit("python-pptx is required to build the editable PPTX") from exc

    def xbp(value: float):
        return Inches(value / 72.0)

    def color(value: str) -> RGBColor:
        return RGBColor.from_string(value)

    def set_font(run, name: str = "Microsoft YaHei", size: float = 9.0, color_hex: str = "344F4A", bold: bool = False):
        run.font.name = name
        run.font.size = Pt(size)
        run.font.bold = bold
        run.font.color.rgb = color(color_hex)
        rpr = run._r.get_or_add_rPr()
        ea = rpr.find("{http://schemas.openxmlformats.org/drawingml/2006/main}ea")
        if ea is None:
            ea = rpr.makeelement("{http://schemas.openxmlformats.org/drawingml/2006/main}ea", {})
            rpr.append(ea)
        ea.set("typeface", name)

    prs = Presentation()
    prs.slide_width = xbp(960)
    prs.slide_height = xbp(540)
    slide = prs.slides.add_slide(prs.slide_layouts[6])

    def pretty(text: str) -> str:
        """Use Unicode subscripts where available for flat PPTX runs."""
        return (
            text.replace("p_i", "pᵢ")
            .replace("r_i", "rᵢ")
            .replace("C_0", "C₀")
            .replace("Out_S", "Outₛ")
        )

    def add_text(name: str, left: float, top: float, width: float, height: float, text: str,
                 size: float = 9.0, color_hex: str = "344F4A", bold: bool = False,
                 align=PP_ALIGN.LEFT, valign=MSO_ANCHOR.TOP, line_spacing: float = 1.12):
        box = slide.shapes.add_textbox(xbp(left), xbp(top), xbp(width), xbp(height))
        box.name = name
        frame = box.text_frame
        frame.clear()
        frame.word_wrap = True
        frame.margin_left = 0
        frame.margin_right = 0
        frame.margin_top = 0
        frame.margin_bottom = 0
        frame.vertical_anchor = valign
        p = frame.paragraphs[0]
        p.alignment = align
        p.line_spacing = line_spacing
        p.space_before = Pt(0)
        p.space_after = Pt(0)
        run = p.add_run()
        run.text = pretty(text)
        set_font(run, size=size, color_hex=color_hex, bold=bold)
        return box

    def add_rect(name: str, left: float, top: float, width: float, height: float,
                 fill_hex: str, line_hex: str | None = None, rounded: bool = False,
                 line_width: float = 0.55):
        shape_type = MSO_SHAPE.ROUNDED_RECTANGLE if rounded else MSO_SHAPE.RECTANGLE
        shp = slide.shapes.add_shape(shape_type, xbp(left), xbp(top), xbp(width), xbp(height))
        shp.name = name
        shp.fill.solid()
        shp.fill.fore_color.rgb = color(fill_hex)
        if line_hex:
            shp.line.color.rgb = color(line_hex)
            shp.line.width = Pt(line_width)
        else:
            shp.line.fill.background()
        if rounded:
            try:
                shp.adjustments[0] = 0.05
            except Exception:
                pass
        return shp

    # Header.
    add_text("OV-title", 26, 13, 720, 34, SLIDE["title"], size=21, bold=True)
    add_text("OV-meta", 760, 18, 174, 18, SLIDE["meta"], size=8.6, color_hex="5C6C65", align=PP_ALIGN.RIGHT)
    add_text("OV-subtitle", 26, 40, 908, 20, SLIDE["subtitle"], size=9.4, color_hex="5C6C65")
    add_rect("OV-rule", 26, 60.5, 908, 0.7, "344F4A")

    for i, col in enumerate(SLIDE["columns"]):
        x = 26 + i * 230
        accent = COLORS[col["accent"]]
        add_rect(f"Z{i+1}-panel", x, 72, 218, 322, "FFFFFF", accent, line_width=0.55)
        add_rect(f"Z{i+1}-top-rule", x, 72, 218, 3.5, accent)
        badge = slide.shapes.add_shape(MSO_SHAPE.OVAL, xbp(x + 4), xbp(81), xbp(12), xbp(12))
        badge.name = f"Z{i+1}-badge"
        badge.fill.solid(); badge.fill.fore_color.rgb = color(accent)
        badge.line.fill.background()
        add_text(f"Z{i+1}-num", x + 4, 82.4, 12, 10, col["num"], size=9, color_hex="FFFFFF", bold=True, align=PP_ALIGN.CENTER)
        add_text(f"Z{i+1}-title", x + 21, 77, 190, 22, col["title"], size=14.5, bold=True)
        add_text(f"Z{i+1}-subtitle", x + 9, 95, 202, 17, col["subtitle"], size=9.0, color_hex="5C6C65")
        rail = add_rect(f"Z{i+1}-rail-bg", x + 9, 113, 200, 13, tint(accent, 7), tint(accent, 35), rounded=True, line_width=0.35)
        add_text(f"Z{i+1}-rail", x + 13, 114.2, 193, 12, col["rail"], size=9.0, color_hex=accent)
        # Native paragraphs, one bullet per requirement.
        # One flowing text box per zone keeps wrapped bullets from overlapping.
        bullet_box = slide.shapes.add_textbox(xbp(x + 10), xbp(132), xbp(198), xbp(232))
        bullet_box.name = f"Z{i+1}-items"
        frame = bullet_box.text_frame
        frame.clear()
        frame.word_wrap = True
        frame.margin_left = 0
        frame.margin_right = 0
        frame.margin_top = 0
        frame.margin_bottom = 0
        for j, (_, plain) in enumerate(col["items"]):
            para = frame.paragraphs[0] if j == 0 else frame.add_paragraph()
            para.text = ""
            para.line_spacing = 1.08
            para.space_before = Pt(0)
            para.space_after = Pt(3.2)
            run = para.add_run()
            run.text = "▪ " + pretty(plain)
            set_font(run, size=11.2)
        add_rect(f"Z{i+1}-status-bg", x + 9, 368, 200, 18, tint(accent, 8), tint(accent, 75), rounded=True, line_width=0.4)
        add_text(f"Z{i+1}-status", x + 14, 370.2, 192, 14, col["status"], size=8.6, color_hex=accent)

    # Composition bands.
    bands = [(402, 39), (447, 49)]
    for idx, comp in enumerate(SLIDE["compositions"]):
        top, height = bands[idx]
        accent = COLORS[comp["accent"]]
        add_rect(f"{comp['id']}-panel", 26, top, 908, height, tint(accent, 5), accent, line_width=0.65)
        add_rect(f"{comp['id']}-bar", 26, top, 5, height, accent)
        add_text(f"{comp['id']}-title", 39, top + 5, 125, 28, f"{comp['id']}  {comp['title']}", size=10, color_hex=accent, bold=True)
        add_text(
            f"{comp['id']}-body",
            164,
            top + 4,
            748,
            height - 6,
            comp["plain"],
            size=8.0 if comp["id"] == "C2" else 8.3,
            line_spacing=1.12,
        )

    add_rect("OV-footer-rule", 26, 500.5, 908, 0.5, "D5DCD3")
    add_text("OV-assumptions", 26, 503.5, 908, 12, SLIDE["assumptions"], size=8.0, color_hex="5C6C65")
    add_text("OV-status-line", 26, 513.5, 908, 12, SLIDE["status_line"], size=8.0, color_hex="344F4A")
    add_text("OV-legend", 26, 523.5, 908, 12, SLIDE["legend"], size=7.6, color_hex="5C6C65")

    slide.notes_slide.notes_text_frame.text = NOTES_ZH
    OUT.mkdir(parents=True, exist_ok=True)
    prs.save(PPTX)
    print(f"Built {PPTX.relative_to(HERE.parents[3])}")


def main() -> int:
    TEX.write_text(build_tex(), encoding="utf-8", newline="\n")
    compile_pdf()
    build_pptx()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
