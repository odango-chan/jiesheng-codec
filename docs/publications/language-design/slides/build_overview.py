#!/usr/bin/env python3
"""Build the editable one-slide PPTX overview for Issue #41.

The master text is kept here so the PDF and PPTX can be checked against one
content source. Requires python-pptx (bundled runtime provides 1.0.2).
"""
from pathlib import Path

from pptx import Presentation
from pptx.enum.shapes import MSO_SHAPE
from pptx.enum.text import PP_ALIGN, MSO_ANCHOR
from pptx.oxml.ns import qn
from pptx.dml.color import RGBColor
from pptx.util import Inches, Pt
from lxml import etree

HERE = Path(__file__).resolve().parent
OUT = HERE / "overview.zh-CN.pptx"

PALETTE = {
    "cangdai": "344F4A",
    "zhuqing": "789581",
    "zheshi": "B47A55",
    "mose": "292E2B",
    "yuebai": "F3F1E8",
    "qingci": "A5B9A5",
    "suzhi": "FAF9F3",
    "qinghui": "D5DCD3",
    "smoke": "5C6C65",
    "white": "FFFFFF",
}


def rgb(name):
    return RGBColor.from_string(PALETTE[name])


def set_run_font(run, name, size, bold=False, color="smoke"):
    run.font.name = name
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = rgb(color)
    rpr = run._r.get_or_add_rPr()
    ea = rpr.find(qn("a:ea"))
    if ea is None:
        ea = etree.SubElement(rpr, qn("a:ea"))
    ea.set("typeface", name)


def add_text(slide, left, top, width, height, lines, font="Source Han Sans CN",
             align=PP_ALIGN.LEFT, anchor=MSO_ANCHOR.TOP):
    box = slide.shapes.add_textbox(Inches(left), Inches(top), Inches(width), Inches(height))
    tf = box.text_frame
    tf.clear()
    tf.word_wrap = True
    tf.vertical_anchor = anchor
    tf.margin_left = Inches(0.02)
    tf.margin_right = Inches(0.02)
    tf.margin_top = Inches(0.01)
    tf.margin_bottom = Inches(0.01)
    for i, item in enumerate(lines):
        text, size, bold, color = item[:4]
        space_after = item[4] if len(item) > 4 else 0
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.alignment = align
        p.space_after = Pt(space_after)
        p.space_before = Pt(0)
        p.line_spacing = 1.0
        run = p.add_run()
        run.text = text
        set_run_font(run, font, size, bold, color)
    return box


def add_panel(slide, left, top, width, height, title, lines):
    shape = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(left), Inches(top),
                                   Inches(width), Inches(height))
    shape.fill.solid()
    shape.fill.fore_color.rgb = rgb("white")
    shape.line.color.rgb = rgb("qinghui")
    shape.line.width = Pt(0.8)
    shape.shadow.inherit = False
    shape.adjustments[0] = 0.06
    # Title strip inside the panel.
    add_text(slide, left + 0.16, top + 0.14, width - 0.30, 0.32,
             [(title, 12, True, "cangdai")])
    add_text(slide, left + 0.16, top + 0.52, width - 0.28, height - 0.62, lines)
    return shape


def add_footer_band(slide, left, top, width, height, conclusion, detail, evidence):
    shape = slide.shapes.add_shape(MSO_SHAPE.ROUNDED_RECTANGLE, Inches(left), Inches(top),
                                   Inches(width), Inches(height))
    shape.fill.solid()
    shape.fill.fore_color.rgb = rgb("white")
    shape.line.color.rgb = rgb("cangdai")
    shape.line.width = Pt(0.9)
    shape.shadow.inherit = False
    shape.adjustments[0] = 0.08
    add_text(slide, left + 0.18, top + 0.13, width - 0.35, 0.30,
             [(conclusion, 13, True, "cangdai")])
    add_text(slide, left + 0.18, top + 0.47, width - 0.35, 0.30,
             [(detail, 9.5, False, "smoke")])
    add_text(slide, left + 0.18, top + 0.80, width - 0.35, 0.28,
             [(evidence, 7.6, False, "smoke")])


def main():
    prs = Presentation()
    prs.slide_width = Inches(13.333)
    prs.slide_height = Inches(7.5)
    slide = prs.slides.add_slide(prs.slide_layouts[6])  # blank
    slide.background.fill.solid()
    slide.background.fill.fore_color.rgb = rgb("white")

    # Brand text and title.
    add_text(slide, 0.42, 0.18, 2.2, 0.32,
             [("结绳  Jiesheng", 12, True, "cangdai")], font="Source Han Serif CN")
    add_text(slide, 0.42, 0.52, 9.4, 0.58,
             [("结绳 Schema 语言设计与推导", 28, True, "cangdai")], font="Source Han Serif CN")
    add_text(slide, 0.44, 1.10, 9.6, 0.34,
             [("为什么这些构造存在：一个 NAS 列表终点的反例", 14, False, "cangdai")])
    add_text(slide, 9.75, 0.22, 3.15, 1.05,
             [("Issue #41 · 技术总览", 9.2, False, "smoke"),
              ("Language V1 · 冻结基线 32435381", 9.2, False, "smoke"),
              ("出版稿 2026-12-31", 9.2, False, "smoke")], align=PP_ALIGN.RIGHT)

    top = 1.62
    height = 3.83
    lefts = [0.42, 3.56, 6.70, 9.84]
    width = 3.04
    panels = [
        ("1  需求与适用域", [
            ("QoS 规则，九个八位组：", 10, False, "smoke", 2),
            ("01 00 06 21 20 01 01 01 01", 8.6, False, "smoke", 4),
            ("过滤器止于八位组 7；PQ 在 [7,9)。", 10, False, "smoke", 3),
            ("问：列表在哪里停？谁拥有后面的字节？", 10, False, "smoke", 0),
        ]),
        ("2  候选淘汰", [
            ("A：每个站点手写长度/计数。", 10, False, "smoke", 1),
            ("    包络、类型、表行多源冲突。", 10, False, "smoke", 4),
            ("B：父容器末尾当作列表末尾。", 10, False, "smoke", 1),
            ("    列表继续到 9，吞掉 PQ。", 10, False, "smoke", 4),
            ("失败点：列表终止的语义步骤。", 10, True, "smoke", 0),
        ]),
        ("C  保留构造", [
            ("Count：物理项数", 10, False, "smoke", 1),
            ("FRAME：过滤器边界", 10, False, "smoke", 1),
            ("DERIVE：从内容测量长度", 10, False, "smoke", 1),
            ("后缀交给父级检查", 10, False, "smoke", 3),
            ("计数 02：在下一 QRI 前拒绝", 10, False, "smoke", 4),
            ("来源：D07，QC-06/P01；编码规则与 NAS 映射。", 8.0, False, "smoke", 0),
        ]),
        ("4  验证边界", [
            ("NAS：#7/#39 结构接受", 10, False, "smoke", 1),
            ("PFCP：#8 四份受限声明", 10, False, "smoke", 1),
            ("NGAP：#46 架构评估", 10, False, "smoke", 3),
            ("Lean：#55/#56 第一阶段 2/6 复审，4/6 未完成", 10, False, "smoke", 3),
            ("#10 B 已冻结；#59 00/01a 已验收，01b 实施中；未发布。", 9.2, False, "smoke", 0),
        ]),
    ]
    for left, (title, lines) in zip(lefts, panels):
        add_panel(slide, left, top, width, height, title, lines)

    # Flow arrows in the panel gutters.
    for i, left in enumerate(lefts[:-1]):
        arrow = slide.shapes.add_shape(MSO_SHAPE.RIGHT_ARROW, Inches(left + width + 0.015),
                                       Inches(top + height / 2 - 0.10), Inches(0.15), Inches(0.20))
        arrow.fill.solid()
        arrow.fill.fore_color.rgb = rgb("smoke")
        arrow.line.fill.background()
        arrow.shadow.inherit = False

    add_footer_band(
        slide, 0.42, 5.83, 12.50, 1.20,
        "结论　列表终点 ≠ 容器终点。",
        "最终构造让 Count、FRAME、DERIVE 各自拥有独立且及时的前提；父级后缀不被列表消费，失败发生在依赖读取之前。",
        "证据：QC-06/P01（#7/#39 接受范围）· D07 · Language V1 32435381 · #53 GO C（示例/优先目标）· #10 B 冻结 · 出版稿 2026-12-31",
    )

    notes = slide.notes_slide.notes_text_frame
    notes.text = (
        "【0:00–0:25】这不是“写法更短”的介绍。请听众看同一条 QoS 规则：九个八位组，"
        "过滤器在八位组 7 结束，PQ 尾随后缀在 [7,9)。真正的问题是列表在哪里停，谁拥有后面的字节。\n\n"
        "【0:25–1:05】候选 B 把父容器末尾当作列表末尾，列表继续到 9，吞掉 PQ。"
        "候选 A 在每个站点手写长度/计数，局部可改，但包络、类型、表行形成多个来源，冲突时无法判断谁真。"
        "两者失败在“列表终止”的语义步骤，而不是值域检查。\n\n"
        "【1:05–1:45】候选 C，最终构造：Count 选择物理项数；FRAME 建立过滤器边界；DERIVE 从内容测量长度；"
        "后缀留给父级检查。计数改成 02 时，必须在读取下一个 QRI 之前拒绝第一个子项。"
        "引用 D07、QC-06/P01，以及固定的编码规则与 NAS 映射。\n\n"
        "【1:45–2:20】边界要主动说出：NAS #7/#39 是限定结构接受；PFCP #8 只有四份受限声明；"
        "NGAP #46 只是架构评估。Lean #55/#56 第一阶段六项中 2/6 已复审、4/6 未完成。"
        "#53 已关闭：C（原生 Edition 2023）是隔离示例与优先工程目标的 GO，生产迁移暂不放行。"
        "#10 B 已冻结（eb844ace），#44 已合入；#59 单独授权实施，00/01a 已验收、01b 实施中、01c–08 未启动；A7/A8 仍待验证，未发布。"
        "不要在没有这些限定语的情况下说“已证明”或“完整支持”。\n\n"
        "收束：列表终点 ≠ 容器终点；最终构造让 Count、FRAME、DERIVE 各自拥有独立且及时的前提。"
        "如果听众只能记住一件事，就是同一串字节的成功解析不等于组合语义正确。"
    )

    OUT.parent.mkdir(parents=True, exist_ok=True)
    prs.save(OUT)
    print(OUT)


if __name__ == "__main__":
    main()
