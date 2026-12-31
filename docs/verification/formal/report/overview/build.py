#!/usr/bin/env python3
"""Build the fifth-round 16:9 proof overview PDF and editable PPTX.

The single scene definition below is rendered twice: as a vector TikZ page
compiled with XeLaTeX, and as native editable PowerPoint shapes and text on
the same 960 x 540 bp canvas.  The two renderings share geometry and content;
only the typography backend differs.
"""

from __future__ import annotations

import shutil
import subprocess
from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

HERE = Path(__file__).resolve().parent
OUT = HERE / "out"
TEX = HERE / "overview.tex"
PDF = OUT / "jiesheng-proof-overview.zh-CN.pdf"
PPTX = OUT / "jiesheng-proof-overview.zh-CN.pptx"
NOTES_ZH_FILE = HERE / "speaker-notes.zh-CN.md"

TITLE = "如何证明结绳 Codec 在指定范围内符合 NAS 协议？"
SUBTITLE = (
    "同一份 Schema S · 两次合成 · 从协议要求到实际交付 ｜ "
    "主例 QC-04：01 00 03 0xA1 03 09（H_QC^P 局部片段）"
)

COLORS = {
    "jscangdai": "344F4A",
    "jszhuqing": "789581",
    "jszheshi": "B47A55",
    "jsmose": "292E2B",
    "jsyuebai": "F3F1E8",
    "jsqingci": "A5B9A5",
    "jszhusha": "B94E43",
    "jssuzhi": "FAF9F3",
    "jsqinghui": "D5DCD3",
    "jswhite": "FFFFFF",
    "jssmoke": "5C6C65",
    "jshaiqing": "225D75",
    "jsshenzhu": "496D57",
    "jschenzhe": "915531",
    "jsshilan": "48789C",
    "jssonglv": "22604C",
}

# ---------------------------------------------------------------------------
# Scene primitives
# ---------------------------------------------------------------------------


@dataclass
class Item:
    kind: str
    data: dict[str, Any] = field(default_factory=dict)


class Scene:
    def __init__(self) -> None:
        self.items: list[Item] = []
        self._counter = 0

    def _name(self, name: str | None, prefix: str) -> str:
        self._counter += 1
        return name or f"{prefix}-{self._counter:03d}"

    def rect(
        self,
        x: float,
        y: float,
        w: float,
        h: float,
        *,
        fill: str | None = None,
        stroke: str | None = None,
        lw: float = 0.55,
        dash: str | None = None,
        name: str | None = None,
    ) -> None:
        self.items.append(
            Item(
                "rect",
                {
                    "x": x,
                    "y": y,
                    "w": w,
                    "h": h,
                    "fill": fill,
                    "stroke": stroke,
                    "lw": lw,
                    "dash": dash,
                    "name": self._name(name, "rect"),
                },
            )
        )

    def text(
        self,
        x: float,
        y: float,
        w: float,
        h: float,
        *,
        plain: str,
        tex: str | None = None,
        size: float = 9.0,
        color: str = "jscangdai",
        bold: bool = False,
        mono: bool = False,
        align: str = "L",
        valign: str = "T",
        name: str | None = None,
    ) -> None:
        self.items.append(
            Item(
                "text",
                {
                    "x": x,
                    "y": y,
                    "w": w,
                    "h": h,
                    "plain": plain,
                    "tex": tex,
                    "size": size,
                    "color": color,
                    "bold": bold,
                    "mono": mono,
                    "align": align,
                    "valign": valign,
                    "name": self._name(name, "text"),
                },
            )
        )

    def line(
        self,
        x1: float,
        y1: float,
        x2: float,
        y2: float,
        *,
        color: str = "jscangdai",
        lw: float = 0.7,
        dash: str | None = None,
        arrow: bool = False,
        name: str | None = None,
    ) -> None:
        self.polyline(
            [(x1, y1), (x2, y2)],
            color=color,
            lw=lw,
            dash=dash,
            arrow=arrow,
            name=name,
        )

    def polyline(
        self,
        points: list[tuple[float, float]],
        *,
        color: str = "jscangdai",
        lw: float = 0.7,
        dash: str | None = None,
        arrow: bool = False,
        name: str | None = None,
    ) -> None:
        self.items.append(
            Item(
                "polyline",
                {
                    "points": points,
                    "color": color,
                    "lw": lw,
                    "dash": dash,
                    "arrow": arrow,
                    "name": self._name(name, "line"),
                },
            )
        )


# ---------------------------------------------------------------------------
# Rendering helpers
# ---------------------------------------------------------------------------


def esc(value: str) -> str:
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
    return "".join(replacements.get(ch, ch) for ch in value)


def num(value: float) -> str:
    text = f"{value:.3f}".rstrip("0").rstrip(".")
    return text or "0"


def dash_option(dash: str | None, for_pptx: bool = False) -> str | None:
    if not dash:
        return None
    if for_pptx:
        return {"dash": "dash", "dot": "round_dot"}.get(dash, dash)
    return {
        "dash": "dash pattern=on 4.5bp off 3bp",
        "dot": "dash pattern=on 1.1bp off 2.3bp",
    }.get(dash, dash)


def tint_hex(spec: str) -> str:
    if spec.startswith("#"):
        return spec.lstrip("#").upper()
    if "!" in spec:
        base, pct_text = spec.split("!", 1)
        pct = float(pct_text)
    else:
        base, pct = spec, 100.0
    if base not in COLORS:
        raise KeyError(f"Unknown colour: {spec}")
    rgb = tuple(int(COLORS[base][i : i + 2], 16) for i in (0, 2, 4))
    if pct >= 100:
        return COLORS[base]
    blended = tuple(round(255 * (100 - pct) / 100 + c * pct / 100) for c in rgb)
    return "".join(f"{c:02X}" for c in blended)


def tikz_color(spec: str | None) -> str | None:
    return spec


def render_tikz(scene: Scene) -> str:
    lines: list[str] = []
    add = lines.append
    add(r"\documentclass{article}")
    add(r"\usepackage[template=jiesheng,scheme=jiesheng]{ppt-slides}")
    add(r"\usepackage{amsmath,amssymb}")
    # Keep mathematical scripts at a projection-readable size even inside
    # 8-12 pt labels.  Math-bearing labels use integer sizes (see below).
    add(r"\DeclareMathSizes{8}{8}{8}{8}")
    add(r"\DeclareMathSizes{9}{9}{8}{8}")
    add(r"\DeclareMathSizes{10}{10}{8}{8}")
    add(r"\DeclareMathSizes{11}{11}{8}{8}")
    add(r"\DeclareMathSizes{12}{12}{8}{8}")
    add(r"\usetikzlibrary{arrows.meta,calc,positioning}")
    add(
        r"\hypersetup{pdftitle={如何证明结绳 Codec 在指定范围内符合 NAS 协议？},"
        r"pdfauthor={Jiesheng Codec}}"
    )
    add(r"\setlength{\parindent}{0pt}")
    add(r"\setlength{\parskip}{0pt}")
    add(r"\begin{document}")
    add(r"\pdfbookmark[1]{如何证明结绳 Codec 在指定范围内符合 NAS 协议？}{overview}")
    add(r"\thispagestyle{empty}")
    add(r"\null\begin{textblock*}{960bp}(0bp,0bp)\noindent")
    add(
        r"\begin{tikzpicture}[x=1bp,y=-1bp,inner sep=0pt,outer sep=0pt,"
        r"line join=miter]"
    )
    add(r"\path[use as bounding box] (0,0) rectangle (960,540);")

    for item in scene.items:
        d = item.data
        if item.kind == "rect":
            opts: list[str] = []
            if d["fill"]:
                opts.append(f"fill={d['fill']}")
            if d["stroke"]:
                opts.extend([f"draw={d['stroke']}", f"line width={num(d['lw'])}bp"])
                if d["dash"]:
                    opts.append(dash_option(d["dash"]) or "")
            elif d["dash"]:
                opts.append(dash_option(d["dash"]) or "")
            x, y, w, h = d["x"], d["y"], d["w"], d["h"]
            add(
                r"\path[" + ",".join(o for o in opts if o) + "] "
                f"({num(x)},{num(y)}) rectangle ({num(x + w)},{num(y + h)});"
            )
        elif item.kind == "polyline":
            pts = d["points"]
            if len(pts) == 2:
                path = f"({num(pts[0][0])},{num(pts[0][1])}) -- ({num(pts[1][0])},{num(pts[1][1])})"
            else:
                path = " -- ".join(f"({num(px)},{num(py)})" for px, py in pts)
            opts = [f"draw={d['color']}", f"line width={num(d['lw'])}bp"]
            if d["dash"]:
                opts.append(dash_option(d["dash"]) or "")
            if d["arrow"]:
                opts.append("-{Stealth[length=4.6bp,width=3.7bp]}")
            add(r"\draw[" + ",".join(o for o in opts if o) + "] " + path + ";")
        elif item.kind == "text":
            x, y, w, h = d["x"], d["y"], d["w"], d["h"]
            content = d["tex"] if d["tex"] is not None else esc(d["plain"])
            size = d["size"]
            if "$" in content:
                size = float(round(size))
            leading = max(size * 1.17, size + 1.0)
            if d["align"] == "C":
                anchor = "center"
                at = f"({num(x + w / 2)},{num(y + h / 2)})"
                align = "center"
            elif d["valign"] == "M":
                if d["align"] == "R":
                    anchor = "east"
                    at = f"({num(x + w)},{num(y + h / 2)})"
                    align = "right"
                elif d["align"] == "C":
                    anchor = "center"
                    at = f"({num(x + w / 2)},{num(y + h / 2)})"
                    align = "center"
                else:
                    anchor = "west"
                    at = f"({num(x)},{num(y + h / 2)})"
                    align = "left"
            else:
                if d["align"] == "R":
                    anchor = "north east"
                    at = f"({num(x + w)},{num(y)})"
                    align = "right"
                elif d["align"] == "C":
                    anchor = "north"
                    at = f"({num(x + w / 2)},{num(y)})"
                    align = "center"
                else:
                    anchor = "north west"
                    at = f"({num(x)},{num(y)})"
                    align = "left"
            family = r"\ttfamily" if d["mono"] else r"\sffamily"
            weight = r"\bfseries" if d["bold"] else ""
            opts = [
                f"anchor={anchor}",
                "inner sep=0pt",
                "outer sep=0pt",
                f"text={d['color']}",
                f"font=\\fontsize{{{num(size)}pt}}{{{num(leading)}pt}}\\selectfont"
                + family
                + weight,
                f"text width={num(w)}bp",
                f"align={align}",
            ]
            add(r"\node[" + ",".join(opts) + "] at " + at + " {" + content + "};")

    add(r"\end{tikzpicture}\end{textblock*}")
    add(r"\end{document}")
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------------------
# Scene definition
# ---------------------------------------------------------------------------


def build_scene() -> Scene:
    s = Scene()

    # Page ground.
    s.rect(0, 0, 960, 540, fill="jswhite", name="page-ground")

    # Header.
    s.text(
        24,
        12,
        720,
        27,
        plain=TITLE,
        tex=esc(TITLE),
        size=21.2,
        color="jscangdai",
        bold=True,
        name="title",
    )
    s.text(
        740,
        18,
        196,
        12,
        plain="结绳 01 · Issue #37 · 2026-12-31",
        size=8.4,
        color="jssmoke",
        align="R",
        name="meta",
    )
    s.text(
        24,
        39,
        912,
        13,
        plain=SUBTITLE,
        tex=(
            r"同一份 Schema $S$ · 两次合成 · 从协议要求到实际交付 ｜ "
            r"主例 \texttt{QC-04}：\texttt{01 00 03 0xA1 03 09}"
            r"（$H_{\mathrm{QC}}^{\mathrm{P}}$ 局部片段）"
        ),
        size=9.6,
        color="jssmoke",
        name="subtitle",
    )
    s.line(24, 54.5, 936, 54.5, color="jscangdai", lw=0.65, name="header-rule")

    # ------------------------------------------------------------------
    # Left: A0 protocol extraction and A1 independent specification
    # ------------------------------------------------------------------
    s.rect(24, 64, 166, 106, fill="jshaiqing!4", name="A0-bg")
    s.rect(24, 64, 2.8, 106, fill="jshaiqing", name="A0-accent")
    s.text(33, 67, 108, 14, plain="A0 提取协议要求", size=12.0, bold=True)
    s.text(140, 70, 46, 10, plain="人工证据", size=8.4, color="jshaiqing", align="R")

    for yy, label in [(86, "TS 24.501"), (103, "TS 24.007"), (120, "表注 / 例外")]:
        s.rect(33, yy, 54, 14, fill="jssuzhi", stroke="jsqinghui", lw=0.4)
        s.text(
            33,
            yy,
            54,
            14,
            plain=label,
            size=8.4,
            color="jscangdai",
            align="C",
            valign="M",
        )
    s.line(91, 93, 91, 127, color="jshaiqing", lw=0.55)
    s.line(91, 93, 95, 93, color="jshaiqing", lw=0.55)
    s.line(91, 127, 95, 127, color="jshaiqing", lw=0.55)
    s.line(91, 110, 99, 110, color="jshaiqing", lw=0.55, arrow=True)
    s.text(101, 86, 84, 10, plain="消息表 / IE 定义", size=8.5)
    s.text(101, 98, 84, 10, plain="表注 / 例外 / 引用", size=8.5)
    s.text(101, 110, 84, 10, plain="逐节清点至闭包", size=8.5)
    s.text(101, 123, 84, 11, plain="人工裁决 → 要求", size=8.5, bold=True)
    s.text(
        33,
        148,
        148,
        10,
        plain="要求清单 → A1 固定 Γ",
        tex=r"要求清单 $\rightarrow$ A1 固定 $\Gamma$",
        size=8.6,
        color="jshaiqing",
        bold=True,
        align="C",
    )
    s.line(106, 170, 106, 178, color="jscangdai", lw=0.8, arrow=True)

    s.rect(24, 178, 166, 258, fill="jshaiqing!4", name="A1-bg")
    s.rect(24, 178, 2.8, 258, fill="jshaiqing", name="A1-accent")
    s.text(
        33,
        181,
        118,
        13,
        plain="A1 独立协议规格 Γ",
        tex=r"A1 独立协议规格 $\Gamma$",
        size=12.0,
        bold=True,
    )
    s.text(154, 184, 28, 10, plain="待证", size=8.4, color="jszheshi", align="R")
    s.text(
        33,
        196,
        150,
        10,
        plain="先固定 Γ，再比较候选 S",
        tex=r"先固定 $\Gamma$，再比较候选 $S$",
        size=8.6,
        color="jssmoke",
    )

    # U / I / J / B nested domains.
    s.rect(33, 211, 148, 70, fill="jswhite", stroke="jshaiqing!45", lw=0.5)
    s.text(37, 214, 50, 11, plain="U_Γ(d)", tex=r"$U_\Gamma(d)$", size=9.0, bold=True)
    s.text(91, 215, 86, 10, plain="未决不计覆盖", size=8.4, color="jssmoke", align="R")
    s.rect(40, 228, 142, 49, fill="jshaiqing!9", stroke="jshaiqing!55", lw=0.45)
    s.text(45, 231, 44, 11, plain="I_Γ(d)", tex=r"$I_\Gamma(d)$", size=9.0, bold=True)
    for xx, ww, l1, l2, t1, t2 in [
        (44, 77, "J_Γ(d)", "交给 Schema", r"$J_\Gamma(d)$", r"交给 Schema"),
        (125, 52, "B_r(d)", "具名入口", r"$B_r(d)$", r"具名入口"),
    ]:
        s.rect(xx, 244, ww, 24, fill="jswhite", stroke="jshaiqing!50", lw=0.4)
        s.text(
            xx,
            245,
            ww,
            10,
            plain=l1,
            tex=t1,
            size=8.6,
            align="C",
            bold=True,
        )
        s.text(xx, 255, ww, 10, plain=l2, tex=t2, size=8.4, align="C")

    s.rect(33, 288, 146, 35, fill="jshaiqing!8", stroke="jshaiqing!50", lw=0.45)
    s.text(
        35,
        290,
        142,
        12,
        plain="Allow_Γ(d,u) = ⋂ Allowed_i ≠ ∅",
        tex=r"$\operatorname{Allow}_\Gamma(d,u)=\bigcap_i\operatorname{Allowed}_i\ne\varnothing$",
        size=9.2,
        bold=True,
        align="C",
    )
    s.text(
        35,
        305,
        142,
        10,
        plain="无规则或交集空：协议缺口",
        size=8.4,
        color="jssmoke",
        align="C",
    )
    s.line(106, 277, 106, 288, color="jshaiqing", lw=0.65, arrow=True)

    # QC-04 P-only requirement branch.
    s.rect(30, 334, 152, 78, fill="jshaiqing!10", stroke="jshaiqing!75", lw=0.65)
    s.text(
        36,
        337,
        142,
        10,
        plain="H_QC^P：列表后仅 Prio，且必需",
        tex=r"$H_{\mathrm{QC}}^{\mathrm{P}}$：列表后仅 $\mathrm{Prio}$，且必需",
        size=9.4,
        bold=True,
        color="jshaiqing",
    )
    s.text(
        36,
        350,
        140,
        9,
        plain="t=1 · R=1 ⇔ L=n+2",
        tex=r"$t=1$ · $R=1\Leftrightarrow L=n+2$",
        size=9.0,
    )
    s.text(
        36,
        361,
        140,
        9,
        plain="i=n ⇒ r_n=1；R=L−1−n",
        tex=r"$i=n\Rightarrow r_n=1$；$R=L-1-n$",
        size=8.8,
    )
    s.text(
        36,
        373,
        140,
        11,
        plain="Allow_Γ = {y*}",
        tex=r"$\operatorname{Allow}_\Gamma=\{y^\star\}$",
        size=9.4,
        bold=True,
        color="jshaiqing",
    )
    s.text(
        36,
        385,
        140,
        9,
        plain="y* = (ok, 1, [3], 9, absent, 6)",
        tex=r"$y^\star=(\mathrm{ok},1,[3],9,\mathrm{absent},6)$",
        size=8.4,
        color="jscangdai",
    )
    s.text(
        36,
        397,
        140,
        10,
        plain="S* 按此读；S_end 越计数",
        tex=r"$S^\star$ 按此读；$S_{\mathrm{end}}$ 越计数",
        size=8.4,
        color="jschenzhe",
    )
    s.line(106, 323, 106, 333, color="jshaiqing", lw=0.65, arrow=True)
    s.text(112, 320, 76, 10, plain="QC-04 示范", size=8.4, color="jshaiqing")
    s.text(
        30,
        420,
        152,
        10,
        plain="A4-NAS-003/004/005 仍待证",
        size=8.4,
        color="jschenzhe",
        align="C",
    )

    # A1 Allow enters A4 at the protocol-allow row of process 3.
    s.polyline(
        [(179, 300), (197, 300), (197, 342), (204, 342)],
        color="jshaiqing",
        lw=0.9,
        arrow=True,
        name="A1-Allow-to-A4",
    )

    # ------------------------------------------------------------------
    # Top: one Schema S through A2 and A3, with dependency rails to A5/A6
    # ------------------------------------------------------------------
    s.text(
        260,
        74.5,
        220,
        12,
        plain="同一份 Schema S · 同一语言版本 ℒ",
        tex=r"同一份 Schema $S$ · 同一语言版本 $\mathcal L$",
        size=9.4,
        bold=True,
        align="C",
    )

    # Proof-dependency rails.  They sit above A2/A3 so A4 is not used as a hub.
    s.polyline(
        [(232, 89), (232, 61), (699, 61), (699, 93), (706, 93)],
        color="jscangdai",
        lw=0.9,
        arrow=True,
        name="dep-A2A3-A5",
    )
    # A3 also shares the A2/A3 -> A5 dependency rail.  The riser at x=500 is
    # outside the shared-S label and left of the A3 -> A6 horizontal rail.
    s.line(500, 89, 500, 61, color="jscangdai", lw=0.9)
    s.rect(440, 56.4, 96, 9.2, fill="jswhite")
    s.text(
        440,
        56.7,
        96,
        9,
        plain="A2/A3 → A5",
        tex=r"A2/A3 $\rightarrow$ A5",
        size=8.2,
        color="jscangdai",
        align="C",
    )
    s.polyline(
        [(600, 89), (600, 70.5), (702, 70.5), (702, 169), (706, 169)],
        color="jscangdai",
        lw=0.9,
        arrow=True,
        name="dep-A3-A6",
    )
    s.rect(612, 66.0, 76, 9.2, fill="jswhite")
    s.text(
        612,
        66.3,
        76,
        9,
        plain="A3 → A6",
        tex=r"A3 $\rightarrow$ A6",
        size=8.2,
        color="jscangdai",
        align="C",
    )

    # A2 panel.
    s.rect(204, 89, 234, 65, fill="jsshenzhu!4", stroke="jsshenzhu!45", lw=0.5)
    s.rect(204, 89, 234, 2.4, fill="jsshenzhu")
    s.text(212, 91.5, 160, 15, plain="A2 声明解释", size=12.0, bold=True)
    s.text(404, 94.5, 28, 10, plain="待证", size=8.4, color="jszheshi", align="R")
    s.text(
        212,
        104,
        198,
        11,
        plain="s → SourceContract → S",
        tex=r"$s\rightarrow\mathrm{SourceContract}\rightarrow S$",
        size=9.2,
        color="jscangdai",
    )
    # 0xA1 = 101 | 0 | 0001.
    bits = [
        (212, 44, "101", "op=5"),
        (256, 20, "0", "DQR"),
        (276, 56, "0001", "n=1"),
    ]
    for xx, ww, bit, label in bits:
        s.rect(xx, 118, ww, 18, fill="jswhite", stroke="jsshenzhu!65", lw=0.45)
        s.text(
            xx,
            118,
            ww,
            18,
            plain=bit,
            size=8.8,
            mono=True,
            align="C",
            valign="M",
        )
        s.text(
            xx,
            138,
            ww,
            10,
            plain=label,
            size=8.4,
            color="jsshenzhu",
            align="C",
        )
    s.text(340, 116, 92, 10, plain="字段身份", size=8.4, color="jssmoke")
    s.text(340, 127.5, 92, 10, plain="位宽 / 选项", size=8.4, color="jssmoke")
    s.text(340, 139, 92, 10, plain="→ 唯一解释", size=8.4, bold=True, color="jsshenzhu")

    # A3 panel.
    s.rect(446, 89, 248, 65, fill="jsshenzhu!4", stroke="jsshenzhu!45", lw=0.5)
    s.rect(446, 89, 248, 2.4, fill="jsshenzhu")
    s.text(454, 91.5, 200, 15, plain="A3 结构组合与归纳", size=12.0, bold=True)
    s.text(660, 94.5, 28, 10, plain="待证", size=8.4, color="jszheshi", align="R")
    for xx, ww, label in [
        (454, 48, "SEQUENCE"),
        (506, 42, "CHOICE"),
        (552, 42, "REPEAT"),
        (598, 46, "NESTED"),
    ]:
        s.rect(xx, 104, ww, 14, fill="jswhite", stroke="jsshenzhu!40", lw=0.35)
        s.text(
            xx,
            104,
            ww,
            14,
            plain=label,
            size=8.2,
            color="jsshenzhu",
            align="C",
            valign="M",
        )
    s.rect(454, 120, 50, 18, fill="jsshenzhu!12", stroke="jsshenzhu!55", lw=0.4)
    s.text(454, 120, 50, 18, plain="子项 C0", tex=r"子项 $C_0$", size=8.4, align="C", valign="M")
    s.line(505, 129, 513, 129, color="jscangdai", lw=0.65, arrow=True)
    s.rect(514, 120, 62, 18, fill="jswhite", stroke="jsshenzhu!40", lw=0.4)
    s.text(514, 120, 62, 18, plain="首次转移", size=8.4, align="C", valign="M")
    s.line(577, 129, 585, 129, color="jscangdai", lw=0.65, arrow=True)
    s.rect(586, 120, 62, 18, fill="jsshenzhu!12", stroke="jsshenzhu!55", lw=0.4)
    s.text(586, 120, 62, 18, plain="父项 C0", tex=r"父项 $C_0$", size=8.4, align="C", valign="M")
    s.text(
        454,
        140.5,
        234,
        9,
        plain="结构归纳 + 良基 μ↓：局部合同 ∧ 子项 C0 ⇒ 父项 C0",
        tex=r"结构归纳 + 良基 $\mu\downarrow$：局部合同 $\land$ 子项 $C_0\Rightarrow$ 父项 $C_0$",
        size=8.2,
        color="jsshenzhu",
    )

    # Both A2 and A3 feed the first composition; separate short arrows keep
    # the shared-S label out of the narrow inter-panel gap.
    s.line(321, 154, 321, 164, color="jsshenzhu", lw=0.9, arrow=True)
    s.line(570, 154, 570, 164, color="jsshenzhu", lw=0.9, arrow=True)

    # ------------------------------------------------------------------
    # Right: A5-A8 toolchain and common preconditions
    # ------------------------------------------------------------------
    def pipeline(
        x: float,
        y: float,
        widths: list[float],
        labels: list[str],
        *,
        size: float = 8.0,
        color: str = "jshaiqing",
    ) -> None:
        cx = x
        for i, (ww, label) in enumerate(zip(widths, labels)):
            s.rect(cx, y, ww, 16, fill="jswhite", stroke=f"{color}!60", lw=0.4)
            s.text(cx, y, ww, 16, plain=label, size=size, align="C", valign="M")
            cx += ww
            if i < len(widths) - 1:
                s.line(cx + 0.8, y + 8, cx + 5.2, y + 8, color=color, lw=0.55, arrow=True)
                cx += 6

    # A5
    s.rect(706, 64, 230, 58, fill="jswhite", stroke="jshaiqing!38", lw=0.5)
    s.rect(706, 64, 2.6, 58, fill="jshaiqing")
    s.text(716, 67, 160, 15, plain="A5 解析与准入", size=12.0, bold=True)
    s.text(892, 70, 38, 10, plain="待证", size=8.4, color="jszheshi", align="R")
    pipeline(715, 84, [28, 92, 72], ["S", ".proto / DescriptorSet", "SourceContract"], size=9.0)
    s.text(716, 104, 210, 10, plain="接受→计划；拒绝→按约定，不发布半份", size=9.6, color="jssmoke")

    # A6
    s.rect(706, 140, 230, 58, fill="jswhite", stroke="jshaiqing!38", lw=0.5)
    s.rect(706, 140, 2.6, 58, fill="jshaiqing")
    s.text(716, 143, 160, 15, plain="A6 编译保持", size=12.0, bold=True)
    s.text(892, 146, 38, 10, plain="待证", size=8.4, color="jszheshi", align="R")
    pipeline(714, 160, [78, 42, 78], ["SourceContract", "IR", "ProfilePlan"], size=9.0)
    s.text(716, 180, 210, 10, plain="双向保持：结果、错误、预算前缀", size=9.6, color="jssmoke")

    # A7
    s.rect(706, 216, 230, 58, fill="jswhite", stroke="jshaiqing!38", lw=0.5)
    s.rect(706, 216, 2.6, 58, fill="jscangdai")
    s.text(716, 219, 170, 15, plain="A7 Rust 实现精化", size=12.0, bold=True)
    s.text(892, 222, 38, 10, plain="后置", size=8.4, color="jssmoke", align="R")
    pipeline(715, 236, [74, 52, 72], ["ProfilePlan", "Rust", "执行轨迹"], size=9.0)
    s.text(716, 256, 210, 10, plain="固定 σ/e/Q：精化、首次拒付、回退", tex=r"固定 $\sigma$/e/Q：精化、首次拒付、回退", size=9.6, color="jssmoke")

    # A8
    s.rect(706, 292, 230, 58, fill="jswhite", stroke="jshaiqing!38", lw=0.5)
    s.rect(706, 292, 2.6, 58, fill="jscangdai")
    s.text(716, 295, 182, 15, plain="A8 Python / wheel 交付", size=12.0, bold=True)
    s.text(892, 298, 38, 10, plain="后置", size=8.4, color="jssmoke", align="R")
    pipeline(715, 312, [46, 54, 64], ["Rust", "PyO3", "wheel"], size=9.0)
    s.text(716, 333, 210, 10, plain="运行时：Python API ⇢ FFI ⇢ Rust", tex=r"运行时：Python API $\rightsquigarrow$ FFI $\rightsquigarrow$ Rust", size=9.6, color="jsshilan")

    # Artifact/implementation conversion between A5-A8: 18 bp gaps keep the
    # long-dash pattern readable as dashes rather than a short solid tick.
    for y1, y2 in [(122, 140), (198, 216), (274, 292)]:
        s.line(821, y1, 821, y2, color="jscangdai", lw=1.1, dash="dash", arrow=True)

    # Common preconditions for the second composition.
    s.rect(706, 365, 230, 83, fill="jscangdai!4", stroke="jscangdai!55", lw=0.55, dash="dash")
    s.text(714, 368, 190, 13, plain="第二次合成的共同前提", size=9.8, bold=True)
    for xx, ww, yy, label, tex in [
        (713, 104, 385, "同一份受支持 S", r"同一份受支持 $S$"),
        (821, 106, 385, "Γ · L · P · M · π", r"$\Gamma$ · $\mathcal L$ · $P$ · $M$ · $\pi$"),
        (713, 92, 403, "T · σ · e · κ", r"$T$ · $\sigma$ · $e$ · $\kappa$"),
        (809, 118, 403, "方向/输入/预算一致", "方向/输入/预算一致"),
    ]:
        s.rect(xx, yy, ww, 15, fill="jswhite", stroke="jscangdai!30", lw=0.35)
        s.text(xx, yy, ww, 15, plain=label, tex=tex, size=8.8, align="C", valign="M")
    s.text(
        713,
        424,
        212,
        10,
        plain="A4 不流入 A5–A8；只在 C2 汇合",
        tex=r"A4 不流入 A5--A8；只在 C2 汇合",
        size=8.8,
        color="jschenzhe",
        align="C",
    )
    # Visual grouping line without an arrowhead: common preconditions are a
    # shared input, not a consequence derived from A8.
    s.line(821, 350, 821, 365, color="jssmoke", lw=0.6)

    # ------------------------------------------------------------------
    # A4: first composition (the visual centre)
    # ------------------------------------------------------------------
    s.rect(204, 164, 490, 284, fill="jshaiqing!4", stroke="jshaiqing", lw=1.05, name="A4-core")
    s.rect(204, 164, 490, 3.2, fill="jshaiqing", name="A4-top-rule")
    s.text(
        214,
        167,
        366,
        17,
        plain="A4 第一次合成：同一条报文，为什么只有一种解释获准？",
        tex=r"A4 第一次合成：同一条报文，为什么只有一种解释获准？",
        size=12.8,
        bold=True,
        color="jscangdai",
    )
    s.text(
        590,
        170,
        94,
        10,
        plain="证明目标 · 待证",
        size=8.4,
        color="jszheshi",
        align="R",
    )

    # ----- Process 1: one byte axis, two interpretations -----
    s.text(
        214,
        183,
        230,
        14,
        plain="(1) 同一条报文，两种解释",
        tex="(1) 同一条报文，两种解释",
        size=12.0,
        bold=True,
        color="jshaiqing",
    )
    s.text(
        480,
        184,
        198,
        12,
        plain="都读到 6，为何 S_end 仍违约？",
        tex=r"都读到 6，为何 $S_{\mathrm{end}}$ 仍违约？",
        size=9.6,
        bold=True,
        color="jschenzhe",
        align="R",
    )
    s.text(
        348,
        195,
        70,
        10,
        plain="列表终点 5",
        size=8.8,
        color="jsshenzhu",
        bold=True,
        align="R",
    )
    s.text(
        454,
        195,
        66,
        10,
        plain="正文终点 6",
        size=8.8,
        color="jscangdai",
        bold=True,
    )

    byte_start = 270
    byte_w = 30
    byte_y = 216
    byte_h = 28
    offsets = [0, 1, 2, 3, 4, 5]
    values = ["01", "00", "03", "0xA1", "03", "09"]
    fills = ["jsyuebai", "jssuzhi", "jssuzhi", "jswhite", "jsshenzhu!12", "jszheshi!13"]
    for i, (off, value, fill) in enumerate(zip(offsets, values, fills)):
        x = byte_start + i * byte_w
        s.text(
            x,
            206,
            byte_w,
            10,
            plain=str(off),
            size=8.4,
            color="jssmoke",
            align="C",
        )
        s.rect(x, byte_y, byte_w, byte_h, fill=fill, stroke="jshaiqing!45", lw=0.45)
        s.text(
            x,
            byte_y,
            byte_w,
            byte_h,
            plain=value,
            size=9.2 if value != "0xA1" else 8.8,
            mono=True,
            align="C",
            valign="M",
        )

    # Shared boundaries: list end at 5, body end at 6.
    s.line(420, 215, 420, 303, color="jsshenzhu", lw=0.65, dash="dash")
    s.line(450, 215, 450, 303, color="jscangdai", lw=0.65, dash="dash")

    field_labels = [
        (0, 1, "QRI"),
        (1, 2, "长度 L=3"),
        (3, 1, "控制"),
        (4, 1, "项1"),
        (5, 1, "尾"),
    ]
    for start, span, label in field_labels:
        xx = byte_start + start * byte_w
        s.text(
            xx,
            247,
            span * byte_w,
            10,
            plain=label,
            size=8.4,
            color="jssmoke",
            align="C",
        )

    s.text(460, 211, 224, 11, plain="L=3 · n=1 · R=1", size=9.2, bold=True, color="jshaiqing")
    s.text(460, 225, 224, 10, plain="列表终点 5 · 正文终点 6", size=8.8, color="jssmoke")
    s.text(460, 238, 224, 10, plain="09 在两种读法中都到 6", size=8.8, color="jscangdai")
    s.text(460, 251, 224, 10, plain="但 n=1 只许 1 项", size=8.8, color="jschenzhe")

    # Candidate rows aligned to the same cells for 03 (offset 4) and 09 (offset 5).
    for ry, label, vals, fill, outline, outcome in [
        (263, "S* 按计数", ["ID=3", "Prio 9"], "jsshenzhu!13", "jsshenzhu", "K=6 · 符合 n=1"),
        (284, "S_end 读尽", ["ID=3", "ID2=9"], "jschenzhe!12", "jschenzhe", "K=6 · n=1 已满，缺 Prio"),
    ]:
        s.text(
            288,
            ry,
            94,
            18,
            plain=label,
            size=9.0,
            bold=True,
            color=outline,
            align="R",
            valign="M",
        )
        for j, vv in enumerate(vals):
            xx = 390 + j * 30
            s.rect(xx, ry, 30, 18, fill=fill, stroke=f"{outline}!65", lw=0.45)
            s.text(
                xx,
                ry,
                30,
                18,
                plain=vv,
                size=8.8,
                color=outline,
                align="C",
                valign="M",
            )
        s.text(458, ry, 224, 18, plain=outcome, size=9.0, color=outline, valign="M")

    s.line(214, 303.5, 684, 303.5, color="jshaiqing!22", lw=0.45)

    # ----- Process 3 (bottom-left, next to A1): comparison with Allow -----
    s.text(
        216,
        305,
        160,
        14,
        plain="(3) 协议与候选对齐",
        tex="(3) 协议与候选对齐",
        size=12.0,
        bold=True,
        color="jshaiqing",
    )
    cols = [(216, 52), (268, 40), (308, 30), (338, 36)]
    headers = ["来源", "IDs", "Prio", "K"]
    for (xx, ww), header in zip(cols, headers):
        s.rect(xx, 321, ww, 11, fill="jsqinghui!25", stroke=None)
        s.text(xx, 321, ww, 11, plain=header, size=8.8, color="jssmoke", align="C", valign="M")
    rows = [
        (333, "jshaiqing!8", "jshaiqing", "Allow y*", ["[3]", "9", "6"]),
        (353, "jschenzhe!11", "jschenzhe", "o_end", ["[3,9]", "—", "6"]),
    ]
    for ry, fill, edge, label, vals in rows:
        for (xx, ww), val in zip(cols, [label] + vals):
            s.rect(xx, ry, ww, 18, fill=fill, stroke=f"{edge}!55", lw=0.4)
            s.text(
                xx,
                ry,
                ww,
                18,
                plain=val,
                size=9.0,
                color=edge if val in ("[3,9]", "—") else "jscangdai",
                align="C",
                valign="M",
                bold=val in ("[3,9]", "—"),
            )
    s.text(
        216,
        374,
        160,
        10,
        plain="S*: o*=y*，命中 Allow",
        tex=r"$S^\star$: $o^\star=y^\star$，命中 $\operatorname{Allow}$",
        size=9.2,
        color="jsshenzhu",
    )
    s.text(
        216,
        385,
        160,
        10,
        plain="S_end: o_end ∉ Allow，第三条失败",
        tex=r"$S_{\mathrm{end}}$: $o_{\mathrm{end}}\notin\operatorname{Allow}$，第三条失败",
        size=9.2,
        color="jschenzhe",
    )

    # Separator between process 3 and process 2.
    s.line(379, 305, 379, 395, color="jshaiqing!22", lw=0.45)

    # ----- Process 2 (bottom-right): partition, cursor, arbitrary inputs -----
    s.text(
        384,
        305,
        220,
        14,
        plain="(2) 从一个实例到任意输入",
        tex="(2) 从一个实例到任意输入",
        size=12.0,
        bold=True,
        color="jshaiqing",
    )
    # Conditional partition tree.  The guard L>=1 / control readable is made
    # explicit; the three leaves therefore cover the branch after that guard.
    s.rect(428, 317, 82, 22, fill="jssuzhi", stroke="jshaiqing!60", lw=0.5)
    s.text(428, 318, 82, 10, plain="H_QC^fam", tex=r"$H_{\mathrm{QC}}^{\mathrm{fam}}$", size=8.8, bold=True, align="C")
    s.text(428, 328, 82, 10, plain="L≥1 · 控制可读", tex=r"$L\ge1$ · 控制可读", size=8.0, align="C")

    leaves = [
        (384, 56, 343, 21, ["n>L−1", "第n项前拒绝"], [r"$n>L-1$", "第n项前拒绝"], "jswhite", "jsqinghui", "jscangdai"),
        (444, 42, 343, 21, ["R=0", "按表处理"], [r"$R=0$", "按表处理"], "jswhite", "jsqinghui", "jscangdai"),
        (490, 68, 342, 29, ["R≥1", "H_QC^P: R=1", "QC-04 (3,1)"], [r"$R\ge1$", r"$H_{\mathrm{QC}}^{\mathrm{P}}$: $R=1$", "QC-04 (3,1)"], "jsshenzhu!11", "jsshenzhu", "jsshenzhu"),
    ]
    for lx, lw, ly, lh, lines, texs, fill, stroke, color in leaves:
        s.rect(lx, ly, lw, lh, fill=fill, stroke=stroke, lw=0.5)
        step = 9.2 if len(lines) == 3 else 8.8
        for idx, (line, tex) in enumerate(zip(lines, texs)):
            s.text(lx, ly + 1.2 + idx * step, lw, step, plain=line, tex=tex, size=8.2, color=color, align="C")
    s.line(469, 339, 412, 343, color="jshaiqing", lw=0.6, arrow=True)
    s.line(469, 339, 465, 343, color="jshaiqing", lw=0.6, arrow=True)
    s.line(469, 339, 524, 342, color="jshaiqing", lw=0.6, arrow=True)

    s.text(384, 373, 174, 10, plain="Split：覆盖 + 每支还原父目标", size=8.8, bold=True)
    s.text(384, 385, 174, 10, plain="叶子保留 ∀n,L：归纳非抽样，样本≠全称", tex=r"叶子保留 $\forall n,L$：归纳非抽样，样本$\ne$全称", size=8.2, color="jshaiqing")

    # Graphical cursor bar: read items | cursor p_i | remaining items | tail.
    s.line(560, 305, 560, 395, color="jshaiqing!22", lw=0.45)
    s.text(565, 307, 125, 10, plain="游标 p_i=4+i；剩 n−i 项", tex=r"游标 $p_i=4+i$；剩 $n-i$ 项", size=8.8, color="jssmoke")
    for xx, ww, label, fill, tfill in [
        (565, 34, "已读 i", "jsshenzhu!12", "jsshenzhu"),
        (599, 51, "剩 n−i", "jswhite", "jscangdai"),
        (650, 40, "尾 t=1", "jszheshi!12", "jszheshi"),
    ]:
        s.rect(xx, 319, ww, 16, fill=fill, stroke=f"{tfill}!55", lw=0.4)
        s.text(xx, 319, ww, 16, plain=label, size=8.4, color=tfill, align="C", valign="M")
    s.line(599, 315, 599, 338, color="jszhuqing", lw=0.9)

    s.text(565, 337, 125, 11, plain="r_i=(n−i)+1", tex=r"$r_i=(n-i)+1$", size=10.0)
    s.text(565, 348, 125, 11, plain="4+i+(n−i)+1≤3+L", tex=r"$4+i+(n-i)+1\le 3+L$", size=9.6)
    s.text(565, 360, 125, 14, plain="⇒ n≤L−2", tex=r"$\Rightarrow\ n\le L-2$", size=12.0, bold=True, color="jshaiqing")
    s.text(565, 374, 125, 10, plain="R=L−1−n；R=1⇔L=n+2", tex=r"$R=L-1-n$；$R=1\Leftrightarrow L=n+2$", size=8.4)
    s.text(565, 386, 125, 10, plain="R≥1 只保空间；获准另证", tex=r"$R\ge1$ 只保空间；获准另证", size=8.8, color="jschenzhe")

    # Bottom technical strip: Conforms, F(S), failure modes and evidence boundary.
    s.rect(212, 397, 474, 46, fill="jsqinghui!20", name="A4-formula-strip")
    s.rect(212, 397, 2.2, 46, fill="jshaiqing")
    s.text(
        218,
        399.5,
        226,
        10,
        plain="Conforms：M(d,u)≠∅",
        tex=r"$\operatorname{Conforms}$：$M(d,u)\ne\varnothing$",
        size=10.0,
        color="jscangdai",
    )
    s.text(
        218,
        413.5,
        226,
        10,
        plain="∧ ∀v∈M. Out_S(d,v)≠∅",
        tex=r"$\land\ \forall v\in M(d,u).\ \operatorname{Out}_S(d,v)\ne\varnothing$",
        size=10.0,
        color="jscangdai",
    )
    s.text(
        218,
        427.5,
        226,
        10,
        plain="∧ ∀v∈M. π[Out_S(d,v)]⊆Allow_Γ(d,u)",
        tex=r"$\land\ \forall v\in M(d,u).\ \pi[\operatorname{Out}_S(d,v)]\subseteq\operatorname{Allow}_\Gamma(d,u)$",
        size=9.8,
        color="jscangdai",
    )
    s.text(
        452,
        399.5,
        230,
        10,
        plain="F(S)=WF(L,S) ∧ MapOK(S,Γ,M,π)",
        tex=r"$F(S)=\operatorname{WF}(\mathcal L,S)\land\operatorname{MapOK}(S,\Gamma,M,\pi)$",
        size=10.0,
        color="jscangdai",
    )
    s.text(
        452,
        413.0,
        230,
        10,
        plain="∧ Reverse(S,Γ,M) ∧ ∀d,u∈J_Γ(d). Conforms",
        tex=r"$\land\ \operatorname{Reverse}(S,\Gamma,M)\land\forall d,u\in J_\Gamma(d).\ \operatorname{Conforms}$",
        size=9.6,
        color="jscangdai",
    )
    s.text(
        452,
        427.5,
        230,
        10,
        plain="结果包含仅第三条；V1 为前提；S*、S_end 仅示范",
        tex=r"结果包含仅第三条；V1 为前提；$S^\star$、$S_{\mathrm{end}}$ 仅示范",
        size=9.0,
        color="jssmoke",
    )

    # ------------------------------------------------------------------
    # C2: second composition (A4 and A5-A8 meet here, not in series)
    # ------------------------------------------------------------------
    s.rect(24, 454, 912, 46, fill="jszheshi!6", stroke="jszheshi!75", lw=0.65, name="C2-band")
    s.rect(24, 454, 4, 46, fill="jszheshi", name="C2-accent")
    s.text(36, 456.5, 170, 14, plain="C2 第二次合成 · 待证", size=12.0, bold=True, color="jszheshi")
    s.text(
        214,
        454,
        710,
        13,
        plain="A4 同一 S 符合协议（待证） ∧ A5–A8 同一 S 保持·精化·绑定并交付（待证）",
        tex=r"A4 同一 $S$ 符合协议（待证） $\land$ A5--A8 同一 $S$ 保持·精化·绑定并交付（待证）",
        size=11.0,
        bold=True,
        color="jscangdai",
    )
    s.text(
        214,
        466.5,
        712,
        12,
        plain=(
            "共同：同一受支持 S · Γ,ℒ,P,M,π,T,σ,e,κ · 方向/输入/预算/假设一致 "
            "⇒ A8-COMMON-004（真实安装包·平台·调用，待证）"
        ),
        tex=(
            r"共同：同一受支持 $S$ · $\Gamma,\mathcal L,P,M,\pi,T,\sigma,e,\kappa$ · "
            r"方向/输入/预算/假设一致 $\Rightarrow$ A8-COMMON-004"
            r"（真实安装包·平台·调用，待证）"
        ),
        size=9.6,
        color="jscangdai",
    )
    s.text(
        214,
        478.5,
        712,
        10,
        plain="A4 不流入 A5–A8；两者只在 C2 合成。任一环缺失，结论止于前一个有证据的对象。",
        size=9.2,
        color="jssmoke",
    )
    s.line(682, 448, 682, 454, color="jscangdai", lw=1.0, arrow=True, name="A4-to-C2")
    s.line(821, 448, 821, 454, color="jscangdai", lw=1.0, arrow=True, name="right-path-to-C2")

    # ------------------------------------------------------------------
    # Footer: assumptions, status, legend.
    # ------------------------------------------------------------------
    s.line(24, 503, 936, 503, color="jsqinghui", lw=0.5)
    s.text(
        24,
        505.5,
        912,
        9,
        plain=(
            "前提：同一 S 与语言/协议版本 · 方向与入口 · 范围与预算 · M/π · "
            "策略/委托环境 · 同一构建"
        ),
        tex=(
            r"前提：同一 $S$ 与语言/协议版本 · 方向与入口 · 范围与预算 · $M/\pi$ · "
            r"策略/委托环境 · 同一构建"
        ),
        size=8.2,
        color="jssmoke",
    )
    s.text(
        24,
        515.5,
        912,
        9,
        plain=(
            "状态：A0 人工证据 · A1–A6 待证 · A7–A8 后置 · "
            "A4-NAS-008–010 待裁决 · Language V1 未冻结 · 本页为证明目标"
        ),
        tex=(
            r"状态：A0 人工证据 · A1--A6 待证 · A7--A8 后置 · "
            r"A4-NAS-008--010 待裁决 · Language V1 未冻结 · 本页为证明目标"
        ),
        size=8.2,
        color="jscangdai",
    )
    s.text(
        24,
        525.5,
        912,
        9,
        plain=(
            "图例：深色实线箭头=证明依赖 · 蓝色细箭头=步骤/制品流 · 长虚线=制品转换 · ⇢=运行时数据流 · "
            "绿=获准 / 红=未许可 ｜ S*、S_end 仅示范，不构成真实 Schema/NAS 证据"
        ),
        tex=(
            r"图例：深色实线箭头=证明依赖 · 蓝色细箭头=步骤/制品流 · 长虚线=制品转换 · $\rightsquigarrow$=运行时数据流 · "
            r"绿=获准 / 红=未许可 ｜ $S^\star$、$S_{\mathrm{end}}$ 仅示范，不构成真实 Schema/NAS 证据"
        ),
        size=8.2,
        color="jssmoke",
    )

    return s


# ---------------------------------------------------------------------------
# PDF build
# ---------------------------------------------------------------------------


def compile_pdf() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    xelatex = shutil.which("xelatex")
    if not xelatex:
        raise SystemExit("xelatex not found on PATH")
    for run in range(1, 4):
        log = HERE / f"overview.pass{run}.log"
        with log.open("w", encoding="utf-8") as stream:
            result = subprocess.run(
                [
                    xelatex,
                    "-no-shell-escape",
                    "-halt-on-error",
                    "-interaction=nonstopmode",
                    "overview.tex",
                ],
                cwd=HERE,
                stdout=stream,
                stderr=subprocess.STDOUT,
                text=True,
                encoding="utf-8",
            )
        if result.returncode:
            tail = log.read_text(encoding="utf-8", errors="replace").splitlines()[-50:]
            raise SystemExit(
                "\n".join(tail) + f"\nOverview XeLaTeX failed on pass {run}."
            )
    final_log = (HERE / "overview.log").read_text(encoding="utf-8", errors="replace")
    problems = [
        line
        for line in final_log.splitlines()
        if any(
            key in line
            for key in (
                "Overfull \\hbox",
                "Overfull \\vbox",
                "Missing character:",
                "Reference `",
                "Rerun to get",
            )
        )
    ]
    if problems:
        raise SystemExit("Overview log check failed:\n" + "\n".join(problems[:30]))
    shutil.copy2(HERE / "overview.pdf", PDF)
    print(f"Built {PDF.relative_to(HERE.parents[3])}")


# ---------------------------------------------------------------------------
# PPTX build
# ---------------------------------------------------------------------------


def build_pptx(scene: Scene) -> None:
    try:
        from lxml import etree
        from pptx import Presentation
        from pptx.dml.color import RGBColor
        from pptx.enum.dml import MSO_LINE_DASH_STYLE
        from pptx.enum.shapes import MSO_CONNECTOR, MSO_SHAPE
        from pptx.enum.text import MSO_ANCHOR, MSO_AUTO_SIZE, PP_ALIGN
        from pptx.oxml.ns import qn
        from pptx.util import Pt
    except ImportError as exc:  # pragma: no cover
        raise SystemExit("python-pptx, lxml and Pillow are required") from exc

    def xbp(value: float):
        # 1 bp = 1/72 in (PowerPoint's point grid; the PDF uses big points).
        from pptx.util import Inches

        return Inches(value / 72.0)

    def rgb(spec: str) -> RGBColor:
        return RGBColor.from_string(tint_hex(spec))

    def set_font(
        run,
        *,
        size: float,
        color: str,
        bold: bool,
        mono: bool,
    ) -> None:
        family = "Consolas" if mono else "Microsoft YaHei"
        run.font.name = family
        run.font.size = Pt(size)
        run.font.bold = bold
        run.font.color.rgb = rgb(color)
        rpr = run._r.get_or_add_rPr()
        for tag in ("a:ea", "a:cs"):
            node = rpr.find(qn(tag))
            if node is None:
                node = etree.SubElement(rpr, qn(tag))
            node.set("typeface", family)

    def set_arrow(shape) -> None:
        ln = shape.line._get_or_add_ln()
        tail = ln.find(qn("a:tailEnd"))
        if tail is None:
            tail = etree.SubElement(ln, qn("a:tailEnd"))
        tail.set("type", "triangle")
        tail.set("w", "med")
        tail.set("len", "med")

    def set_dash(shape, dash: str | None) -> None:
        if not dash:
            return
        shape.line.dash_style = (
            MSO_LINE_DASH_STYLE.ROUND_DOT
            if dash == "dot"
            else MSO_LINE_DASH_STYLE.DASH
        )

    prs = Presentation()
    prs.slide_width = xbp(960)
    prs.slide_height = xbp(540)
    prs._element.sldSz.set("type", "screen16x9")
    prs.core_properties.title = TITLE
    prs.core_properties.author = "Jiesheng Codec"
    prs.core_properties.subject = "Issue #37 round-five one-page proof overview"
    slide = prs.slides.add_slide(prs.slide_layouts[6])

    for item in scene.items:
        d = item.data
        if item.kind == "rect":
            shp = slide.shapes.add_shape(
                MSO_SHAPE.RECTANGLE,
                xbp(d["x"]),
                xbp(d["y"]),
                xbp(d["w"]),
                xbp(d["h"]),
            )
            shp.name = d["name"]
            shp.shadow.inherit = False
            if d["fill"]:
                shp.fill.solid()
                shp.fill.fore_color.rgb = rgb(d["fill"])
            else:
                shp.fill.background()
            if d["stroke"]:
                shp.line.color.rgb = rgb(d["stroke"])
                shp.line.width = Pt(d["lw"])
                set_dash(shp, d["dash"])
            else:
                shp.line.fill.background()
        elif item.kind == "polyline":
            pts = d["points"]
            for i in range(len(pts) - 1):
                (x1, y1), (x2, y2) = pts[i], pts[i + 1]
                conn = slide.shapes.add_connector(
                    MSO_CONNECTOR.STRAIGHT,
                    xbp(x1),
                    xbp(y1),
                    xbp(x2),
                    xbp(y2),
                )
                conn.name = f"{d['name']}-seg{i + 1}"
                conn.line.color.rgb = rgb(d["color"])
                conn.line.width = Pt(d["lw"])
                set_dash(conn, d["dash"])
                if d["arrow"] and i == len(pts) - 2:
                    set_arrow(conn)
        elif item.kind == "text":
            box = slide.shapes.add_textbox(
                xbp(d["x"]),
                xbp(d["y"]),
                xbp(d["w"]),
                xbp(d["h"]),
            )
            box.name = d["name"]
            frame = box.text_frame
            frame.clear()
            frame.word_wrap = False
            frame.margin_left = 0
            frame.margin_right = 0
            frame.margin_top = 0
            frame.margin_bottom = 0
            frame.auto_size = MSO_AUTO_SIZE.NONE
            frame.vertical_anchor = (
                MSO_ANCHOR.MIDDLE if d["valign"] == "M" else MSO_ANCHOR.TOP
            )
            p = frame.paragraphs[0]
            p.alignment = {
                "L": PP_ALIGN.LEFT,
                "C": PP_ALIGN.CENTER,
                "R": PP_ALIGN.RIGHT,
            }[d["align"]]
            p.line_spacing = 1.0
            p.space_before = Pt(0)
            p.space_after = Pt(0)
            run = p.add_run()
            run.text = d["plain"]
            set_font(
                run,
                size=d["size"],
                color=d["color"],
                bold=d["bold"],
                mono=d["mono"],
            )

    notes = NOTES_ZH_FILE.read_text(encoding="utf-8")
    slide.notes_slide.notes_text_frame.text = notes
    OUT.mkdir(parents=True, exist_ok=True)
    prs.save(PPTX)
    print(f"Built {PPTX.relative_to(HERE.parents[3])}")


def main() -> int:
    scene = build_scene()
    TEX.write_text(render_tikz(scene), encoding="utf-8", newline="\n")
    compile_pdf()
    build_pptx(scene)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
