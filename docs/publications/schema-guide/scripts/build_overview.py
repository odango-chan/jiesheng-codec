#!/usr/bin/env python3
"""Build the editable 16:9 Chinese technical overview (one slide).

The slide is intentionally made from native editable shapes and text boxes.
LibreOffice converts the resulting PPTX to the vector PDF in CI.
"""

from __future__ import annotations

import argparse
from pathlib import Path

from pptx import Presentation
from pptx.dml.color import RGBColor
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, MSO_AUTO_SIZE, PP_ALIGN
from pptx.oxml.ns import qn
from pptx.util import Inches, Pt
from pptx.oxml.xmlchemy import OxmlElement


GUIDE = Path(__file__).resolve().parents[1]
OVERVIEW = GUIDE / "overview"
OUT = GUIDE / "out"

COLORS = {
    "cangdai": "344F4A",
    "zhuqing": "789581",
    "zheshi": "B47A55",
    "mose": "292E2B",
    "yuebai": "F3F1E8",
    "qingci": "A5B9A5",
    "zhusha": "B94E43",
    "suzhi": "FAF9F3",
    "qinghui": "D5DCD3",
    "white": "FFFFFF",
    "smoke": "5C6C65",
    "haiqing": "225D75",
    "shenzhu": "496D57",
    "chenzhe": "915531",
}

SANS = "Source Han Sans CN"
MONO = "DejaVu Sans Mono"


def rgb(name: str) -> RGBColor:
    return RGBColor.from_string(COLORS[name])


def set_run_font(run, size: float, color: str, *, bold: bool = False,
                 font: str = SANS) -> None:
    run.font.name = font
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = rgb(color)
    rpr = run._r.get_or_add_rPr()
    latin = rpr.find(qn("a:latin"))
    if latin is None:
        latin = OxmlElement("a:latin")
        rpr.append(latin)
    latin.set("typeface", font)
    ea = rpr.find(qn("a:ea"))
    if ea is None:
        ea = OxmlElement("a:ea")
        latin.addnext(ea)
    ea.set("typeface", font)


def textbox(slide, x, y, w, h, paragraphs, *, margin=0.03, anchor="top"):
    """Add a textbox. paragraphs is a list of lists of (text, opts)."""
    box = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    tf = box.text_frame
    tf.clear()
    tf.word_wrap = True
    tf.auto_size = MSO_AUTO_SIZE.NONE
    tf.margin_left = Inches(margin)
    tf.margin_right = Inches(margin)
    tf.margin_top = Inches(margin)
    tf.margin_bottom = Inches(margin)
    tf.vertical_anchor = (
        MSO_ANCHOR.TOP if anchor == "top" else MSO_ANCHOR.MIDDLE
    )
    for index, runs in enumerate(paragraphs):
        p = tf.paragraphs[0] if index == 0 else tf.add_paragraph()
        p.alignment = PP_ALIGN.LEFT
        p.space_after = Pt(0)
        p.line_spacing = 1.0
        for text, opts in runs:
            run = p.add_run()
            run.text = text
            set_run_font(
                run,
                opts.get("size", 8.5),
                opts.get("color", "mose"),
                bold=opts.get("bold", False),
                font=opts.get("font", SANS),
            )
    return box


def box(slide, x, y, w, h, *, fill="white", line="qinghui", width=0.6,
        rounded=True):
    shape = slide.shapes.add_shape(
        MSO_SHAPE.ROUNDED_RECTANGLE if rounded else MSO_SHAPE.RECTANGLE,
        Inches(x), Inches(y), Inches(w), Inches(h),
    )
    if rounded:
        try:
            shape.adjustments[0] = 0.06
        except Exception:
            pass
    shape.fill.solid()
    shape.fill.fore_color.rgb = rgb(fill)
    shape.line.color.rgb = rgb(line)
    shape.line.width = Pt(width)
    shape.shadow.inherit = False
    return shape


def card(slide, x, y, w, h, title, *, title_color="cangdai"):
    box(slide, x, y, w, h, fill="white", line="qinghui", width=0.75)
    textbox(
        slide, x + 0.06, y + 0.06, w - 0.12, 0.23,
        [[(title, {"size": 10.2, "bold": True, "color": title_color})]],
        margin=0.0,
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--out", type=Path,
        default=OUT / "jiesheng-schema-guide.overview.pptx",
    )
    args = parser.parse_args()

    prs = Presentation()
    prs.slide_width = Inches(13.333)
    prs.slide_height = Inches(7.5)
    slide = prs.slides.add_slide(prs.slide_layouts[6])
    slide.background.fill.solid()
    slide.background.fill.fore_color.rgb = rgb("white")

    # ---- Header ---------------------------------------------------------
    textbox(
        slide, 0.31, 0.12, 6.4, 0.2,
        [[("结绳 Codec  ·  技术出版  ·  第一版  /  2026-12-31",
           {"size": 7.5, "color": "smoke", "bold": True})]],
        margin=0,
    )
    textbox(
        slide, 0.30, 0.34, 9.2, 0.5,
        [[("《结绳 Schema 语言与编写指南》",
           {"size": 24.5, "bold": True, "color": "cangdai"})]],
        margin=0,
    )
    textbox(
        slide, 0.32, 0.86, 9.8, 0.32,
        [[("一页技术总览：同一条 ",
           {"size": 11, "color": "smoke"}),
          ("Authentication Request",
           {"size": 11, "color": "mose", "font": MONO}),
          ("，从规范表到线上 24 字节",
           {"size": 11, "color": "smoke"})]],
        margin=0,
    )
    status = box(slide, 10.55, 0.27, 2.46, 0.36, fill="yuebai", line="zheshi",
                 width=0.8)
    status.text_frame.clear()
    status.text_frame.margin_left = Inches(0.04)
    status.text_frame.margin_right = Inches(0.04)
    status.text_frame.margin_top = Inches(0.02)
    status.text_frame.margin_bottom = Inches(0.02)
    p = status.text_frame.paragraphs[0]
    p.alignment = PP_ALIGN.CENTER
    r = p.add_run()
    r.text = "Draft  ·  for Owner review"
    set_run_font(r, 9.2, "zheshi", bold=True)
    textbox(
        slide, 10.55, 0.66, 2.46, 0.38,
        [[("Language V1 32435381\n#54 d81f0d28 → 7a735ab",
           {"size": 6.8, "color": "smoke", "font": MONO})]],
        margin=0,
    )

    # ---- Main grid ------------------------------------------------------
    box(slide, 0.28, 1.20, 8.95, 5.66, fill="white", line="qinghui", width=0.7)
    box(slide, 0.28, 1.20, 0.06, 5.66, fill="cangdai", line="cangdai", width=0)
    textbox(
        slide, 0.42, 1.28, 5.2, 0.25,
        [[("四层对齐：一条消息，四个观察层",
           {"size": 10.4, "bold": True, "color": "cangdai"})]],
        margin=0,
    )
    textbox(
        slide, 5.15, 1.29, 3.92, 0.24,
        [[("左：协议行  ·  右：与字段号/IEI/长度分开",
           {"size": 7.2, "color": "smoke"})]],
        margin=0,
    )

    # group header bars and column geometry
    cols = [
        ("头部  ·  4 B", 1.46, 1.75, "cangdai", "白底头部字段；M 协议 / IMPLICIT 载体", "yuebai"),
        ("ABBA  ·  M LV  ·  3 B", 3.28, 1.60, "shenzhu", "值 2–255  ·  L=2  ·  无 IEI", "suzhi"),
        ("RAND  ·  O TV  ·  17 B", 4.95, 2.42, "zheshi", "IEI 0x21  ·  固定 16 B  ·  无 L", "white"),
        ("AUTN / EAP  ·  缺席", 7.44, 1.62, "qinghui", "字段 9/10 存在，但本次值缺席", "white"),
    ]
    for label, x, w, fill, sub, body_fill in cols:
        hdr = box(slide, x, 1.54, w, 0.31, fill=fill, line=fill, width=0.3)
        tf = hdr.text_frame
        tf.clear()
        tf.margin_left = Inches(0.04)
        tf.margin_right = Inches(0.04)
        tf.margin_top = Inches(0.02)
        tf.margin_bottom = Inches(0.01)
        tf.vertical_anchor = MSO_ANCHOR.MIDDLE
        pp = tf.paragraphs[0]
        pp.alignment = PP_ALIGN.LEFT
        rr = pp.add_run()
        rr.text = label
        set_run_font(rr, 7.8 if x != 4.95 else 8.0, "white", bold=True)

    rows = [
        ("① 规范表", "TS 24.501 V19.6.2", 1.95, 1.35, "yuebai"),
        ("② Schema", "当前声明", 2.91, 1.35, "yuebai"),
        ("③ 结构值", "Python 生成类", 3.87, 1.35, "yuebai"),
        ("④ 线上字节", "NAS 载体", 4.83, 1.42, "suzhi"),
    ]
    for label, sub, y, h, fill in rows:
        rb = box(slide, 0.38, y, 0.97, h, fill=fill, line="qinghui", width=0.6)
        tf = rb.text_frame
        tf.clear()
        tf.word_wrap = True
        tf.margin_left = Inches(0.035)
        tf.margin_right = Inches(0.03)
        tf.margin_top = Inches(0.05)
        tf.margin_bottom = Inches(0.02)
        p1 = tf.paragraphs[0]
        p1.alignment = PP_ALIGN.LEFT
        r1 = p1.add_run()
        r1.text = label
        set_run_font(r1, 8.2, "cangdai", bold=True)
        p2 = tf.add_paragraph()
        p2.alignment = PP_ALIGN.LEFT
        r2 = p2.add_run()
        r2.text = sub
        set_run_font(r2, 6.7, "smoke")

    # Cell contents: one text run list per group and per row.
    cell_texts = [
        # row 1: specification
        [
            [("EPD 7E  ·  安全头/备用\n消息类型 56  ·  ngKSI/备用\n全部 M；M/C/O 由协议给", {"size": 7.2})],
            [("M  ·  LV\n长度只数值体\n值界 2–255", {"size": 7.3})],
            [("O  ·  TV  ·  IEI 0x21\n无长度；出现时 T + 16 B\n值宽 16–16 B（类型）", {"size": 7.2})],
            [("AUTN: O  ·  TLV\nEAP: O  ·  TLV-E\n本值：不出现", {"size": 7.0})],
        ],
        # row 2: Schema
        [
            [("AuthenticationRequest\n", {"size": 7.1, "bold": True}),
             ("字段 1–6：头部 / ngKSI\n字段号 ≠ 线上偏移", {"size": 7.0})],
            [("abba = 7\n", {"size": 7.2, "font": MONO}),
             ("[(M) = {format: LV}]", {"size": 6.8, "font": MONO})],
            [("authentication_parameter_rand = 8\n", {"size": 6.5, "font": MONO}),
             ("[(O) = {iei: 0x21 format: TV}]", {"size": 6.3, "font": MONO})],
            [("字段 9、10 已声明\n", {"size": 7.0}),
             ("但本次结构值省略", {"size": 6.9})],
        ],
        # row 3: value
        [
            [("EPD = 126  ·  sec = 0\nspare = 0  ·  type = 86\nngKSI = {id:3, tsc:false}\n", {"size": 6.8, "font": MONO}),
             ("SPARE 2 = 0", {"size": 6.8, "font": MONO})],
            [("abba.value = 00 00\n", {"size": 7.4, "font": MONO}),
             ("两个不透明零八位组", {"size": 6.8})],
            [("00 11 22 33 44 55 66 77\n88 99 AA BB CC DD EE FF\n", {"size": 6.9, "font": MONO}),
             ("rand.value 共 16 B", {"size": 6.8})],
            [("AUTN = absent\nEAP = absent", {"size": 7.0, "font": MONO})],
        ],
        # row 4: wire
        [
            [("7E 00 56 03\n", {"size": 8.4, "font": MONO, "bold": True, "color": "cangdai"}),
             ("4 B；第二/第四字节共享半字节", {"size": 6.6})],
            [("02 00 00\n", {"size": 8.4, "font": MONO, "bold": True, "color": "cangdai"}),
             ("L=2（不数自己）→ 3 B\nM / 无 IEI", {"size": 6.8})],
            [("21 00 11 22 33 44 55 66 77\n88 99 AA BB CC DD EE FF\n", {"size": 6.6, "font": MONO, "bold": True, "color": "cangdai"}),
             ("T + 16 B；无 L；O TV", {"size": 6.8})],
            [("不写字节\n", {"size": 7.0, "bold": True}),
             ("7 B 基线在 ABBA 后结束", {"size": 6.7})],
        ],
    ]
    row_y = [1.95, 2.91, 3.87, 4.83]
    for r_index, y in enumerate(row_y):
        h = rows[r_index][3]
        for c_index, (_, x, w, _, _, body_fill) in enumerate(cols):
            cell = box(
                slide, x, y, w, h,
                fill=body_fill,
                line="zheshi" if c_index == 2 and r_index in (0, 3) else "qinghui",
                width=0.65,
            )
            tf = cell.text_frame
            tf.clear()
            tf.word_wrap = True
            tf.margin_left = Inches(0.055)
            tf.margin_right = Inches(0.04)
            tf.margin_top = Inches(0.045)
            tf.margin_bottom = Inches(0.025)
            ps = cell_texts[r_index][c_index]
            if ps and isinstance(ps[0], tuple):
                ps = [ps]
            for p_index, runs in enumerate(ps):
                p = tf.paragraphs[0] if p_index == 0 else tf.add_paragraph()
                p.alignment = PP_ALIGN.LEFT
                p.space_after = Pt(0)
                p.line_spacing = 0.94
                for text, opts in runs:
                    run = p.add_run()
                    run.text = text
                    set_run_font(
                        run,
                        opts.get("size", 7.0),
                        opts.get("color", "mose"),
                        bold=opts.get("bold", False),
                        font=opts.get("font", SANS),
                    )

    # Length / ownership strip at the bottom of the grid.
    strip = box(slide, 0.38, 6.02, 8.66, 0.70, fill="suzhi", line="qinghui",
                width=0.6, rounded=False)
    tf = strip.text_frame
    tf.clear()
    tf.word_wrap = True
    tf.margin_left = Inches(0.08)
    tf.margin_right = Inches(0.08)
    tf.margin_top = Inches(0.045)
    tf.margin_bottom = Inches(0.03)
    lines = [
        [("长度归属　", {"size": 7.9, "bold": True, "color": "cangdai"}),
         ("头部 4 B 由位置决定　·　ABBA L=2 只数 V（2–255），不数 L 自己　·　RAND TV 无 L，16 B 值宽由类型给　·　总长 4+3+17 = 24 B（无 RAND：7 B）",
          {"size": 7.5, "color": "mose"})],
        [("字段归属　", {"size": 7.9, "bold": True, "color": "cangdai"}),
         ("字段号 ≠ IEI：abba 字段号 7（无 IEI）　·　RAND 字段号 8、IEI 0x21　·　M/C/O 是协议规则，调用方义务另判　·　NAS 网络字节不是 PB 序列化",
          {"size": 7.5, "color": "mose"})],
    ]
    for i, runs in enumerate(lines):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = PP_ALIGN.LEFT
        p.space_after = Pt(1)
        p.line_spacing = 0.96
        for text, opts in runs:
            r = p.add_run()
            r.text = text
            set_run_font(r, opts["size"], opts["color"], bold=opts.get("bold", False))

    # ---- Right column ---------------------------------------------------
    # Presence card
    card(slide, 9.38, 1.20, 3.67, 1.73, "Presence · 三个问题决定一条路径", title_color="cangdai")
    textbox(slide, 9.51, 1.52, 0.90, 0.26,
            [[("691", {"size": 22, "bold": True, "color": "zheshi"})]], margin=0)
    textbox(slide, 9.51, 1.82, 0.90, 0.32,
            [[("显式状态对", {"size": 6.8, "color": "smoke"}),
              ("\n638 + 53", {"size": 6.8, "color": "smoke", "font": MONO})]], margin=0)
    textbox(slide, 10.58, 1.52, 0.95, 0.26,
            [[("406", {"size": 22, "bold": True, "color": "shenzhu"})]], margin=0)
    textbox(slide, 10.58, 1.82, 1.05, 0.32,
            [[("隐式例外", {"size": 6.8, "color": "smoke"}),
              ("\n198+98+7+103", {"size": 6.8, "color": "smoke", "font": MONO})]], margin=0)
    textbox(slide, 11.52, 1.51, 1.45, 0.62,
            [[("691 不是\n", {"size": 7.6, "bold": True, "color": "cangdai"}),
              ("691 个必填字段", {"size": 7.6, "bold": True, "color": "cangdai"})],
             [("可观察 ≠ 要赋值", {"size": 7.1, "color": "smoke"})]], margin=0)
    textbox(
        slide, 9.50, 2.15, 3.42, 0.62,
        [[("① 协议 M/C/O？", {"size": 7.2, "color": "mose"}),
          ("　② 省略与 false/0 改变观察？", {"size": 7.2, "color": "mose"})],
         [("③ 当前设置保留差异？", {"size": 7.2, "color": "mose"}),
          ("　作者标注 ≠ 调用方赋值", {"size": 7.2, "color": "zheshi", "bold": True})]],
        margin=0,
    )

    # Python card
    card(slide, 9.38, 3.06, 3.67, 1.52, "Python 生成类 · 只观察 PB", title_color="haiqing")
    textbox(
        slide, 9.50, 3.35, 3.42, 0.98,
        [[("unset", {"size": 7.3, "font": MONO, "color": "mose"}),
          ("　　　　　HasField=false　PB ∅", {"size": 7.0, "font": MONO, "color": "smoke"})],
         [("pcp_present=false", {"size": 6.7, "font": MONO, "color": "mose"}),
          ("　HasField=true／PB 0800", {"size": 6.7, "font": MONO, "color": "smoke"})],
         [("ClearField", {"size": 7.0, "font": MONO, "color": "mose"}),
          ("　→　unset；PB ∅", {"size": 7.0, "font": MONO, "color": "smoke"})],
         [("pcp=0 + flag=false", {"size": 6.5, "font": MONO, "color": "mose"}),
          ("　both present，NAS 规则拒绝", {"size": 6.4, "color": "zhusha"})],
         [("SerializeToString() ≠ NAS wire：36 B ≠ 24 B", {"size": 6.8, "color": "zheshi", "bold": True})]],
        margin=0,
    )

    # Boundary card
    card(slide, 9.38, 4.70, 3.67, 2.16, "边界与状态", title_color="chenzhe")
    textbox(
        slide, 9.50, 4.99, 3.42, 1.80,
        [[("已接受　", {"size": 7.4, "bold": True, "color": "shenzhu"}),
          ("Language V1 32435381　·　#7/#39 a3561bf5\n#54 d81f0d28 并入 7a735ab；隔离验证", {"size": 6.4, "color": "mose"})],
         [("未验收　", {"size": 7.4, "bold": True, "color": "zhusha"}),
          ("生产 Descriptor Reader / Runtime\n跨平台 wheel / 完整 IDE；#44 PROPOSED", {"size": 6.9, "color": "mose"})],
         [("本页\n", {"size": 7.3, "bold": True, "color": "cangdai"}),
          ("NAS 字节：合同推演　·　生成类：隔离运行\nPB presence ≠ NAS 合规\n结构成功 ≠ 协议 / 过程合法", {"size": 6.8, "color": "mose"})]],
        margin=0,
    )

    # ---- Footer ---------------------------------------------------------
    box(slide, 0.28, 7.10, 12.77, 0.012, fill="qinghui", line="qinghui", width=0, rounded=False)
    textbox(
        slide, 0.28, 7.16, 10.0, 0.20,
        [[("文献基线：TS 24.501 V19.6.2　·　examples/NAS @ 7a735ab（58 入口 / 11 共享文件）　·　CPython 3.14 / protobuf 7.37.1 / grpcio-tools 1.86.1",
           {"size": 6.6, "color": "smoke"})]],
        margin=0,
    )
    textbox(
        slide, 10.20, 7.16, 2.85, 0.20,
        [[("1 / 1　·　第一版　·　2026-12-31　·　Draft",
           {"size": 6.6, "color": "smoke"})]],
        margin=0,
    )

    notes_path = OVERVIEW / "speaker-notes.md"
    notes = notes_path.read_text(encoding="utf-8")
    notes_plain = []
    for line in notes.splitlines():
        line = line.replace("**", "").replace("`", "")
        if line.startswith("## "):
            line = line[3:]
        elif line.startswith("# "):
            line = line[2:]
        notes_plain.append(line)
    slide.notes_slide.notes_text_frame.text = "\n".join(notes_plain).strip()

    args.out.parent.mkdir(parents=True, exist_ok=True)
    prs.save(args.out)
    print(f"wrote {args.out} with {len(slide.shapes)} editable shapes; "
          f"notes {len(slide.notes_slide.notes_text_frame.text)} chars")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
