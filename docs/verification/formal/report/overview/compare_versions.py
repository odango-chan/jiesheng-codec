#!/usr/bin/env python3
"""Render the three overview versions at one display scale for review.

Requires: git, pdftoppm (Poppler), LibreOffice, Pillow and a CJK font.
The round-four PDF is extracted from the fixed baseline commit 7f63ecf so the
comparison does not depend on the current worktree's previous output.
"""

from __future__ import annotations

import shutil
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
OUT = HERE / "preview"
BASELINE = "7f63ecf"
R5_PDF = HERE / "out" / "jiesheng-proof-overview.zh-CN.pdf"
R5_PPTX = HERE / "out" / "jiesheng-proof-overview.zh-CN.pptx"
PARTITION_PDF = (
    ROOT
    / "docs"
    / "assets"
    / "verification"
    / "formal"
    / "history"
    / "2026-12-30"
    / "slides"
    / "Jiesheng-Codec-A0-A8-Partition.pdf"
)
R4_REL = "docs/verification/formal/report/overview/out/jiesheng-proof-overview.zh-CN.pdf"


def run(args: list[str], cwd: Path | None = None) -> None:
    result = subprocess.run(args, cwd=cwd, text=True, capture_output=True)
    if result.returncode:
        raise SystemExit(
            f"Command failed ({result.returncode}): {' '.join(args)}\n"
            + result.stdout
            + result.stderr
        )


def render_pdf(pdf: Path, png: Path) -> None:
    run(
        [
            "pdftoppm",
            "-f",
            "1",
            "-l",
            "1",
            "-singlefile",
            "-scale-to-x",
            "1280",
            "-scale-to-y",
            "720",
            "-png",
            str(pdf),
            str(png.with_suffix("")),
        ]
    )


def find_font() -> str:
    try:
        path = subprocess.check_output(
            ["fc-match", "-f", "%{file}", "Noto Sans CJK SC"],
            text=True,
        ).strip()
    except Exception:
        path = ""
    if path and Path(path).is_file():
        return path
    for candidate in (
        "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ):
        if Path(candidate).is_file():
            return candidate
    raise SystemExit("No usable font found for comparison labels")


def compose(
    rows: list[tuple[Path, str]],
    out: Path,
    *,
    pad: int = 24,
    header: int = 46,
    gap: int = 16,
) -> None:
    panels = [Image.open(path).convert("RGB") for path, _ in rows]
    width = 1280 + 2 * pad
    height = pad + sum(header + 720 + gap for _ in rows)
    canvas = Image.new("RGB", (width, height), "#FFFFFF")
    draw = ImageDraw.Draw(canvas)
    font = ImageFont.truetype(find_font(), 22)
    y = pad
    for (_, label), image in zip(rows, panels):
        draw.rectangle((pad, y, pad + 1280, y + header - 1), fill="#344F4A")
        draw.text((pad + 16, y + 9), label, font=font, fill="#FFFFFF")
        canvas.paste(image, (pad, y + header))
        y += header + 720 + gap
    canvas.save(out)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="jiesheng-overview-compare-") as td:
        tmp = Path(td)
        r4_pdf = tmp / "round4.pdf"
        r4_pdf.write_bytes(
            subprocess.check_output(["git", "show", f"{BASELINE}:{R4_REL}"], cwd=ROOT)
        )
        r1_png = OUT / "version-2026-12-30-partition-1280x720.png"
        r2_png = OUT / "version-2026-12-31-round4-1280x720.png"
        r3_png = OUT / "version-2026-12-31-round5-pdf-1280x720.png"
        render_pdf(PARTITION_PDF, r1_png)
        render_pdf(r4_pdf, r2_png)
        render_pdf(R5_PDF, r3_png)

        preview_dir = tmp / "lo"
        preview_dir.mkdir()
        run(
            [
                "libreoffice",
                "--headless",
                "--convert-to",
                "pdf",
                "--outdir",
                str(preview_dir),
                str(R5_PPTX),
            ],
            cwd=ROOT,
        )
        lo_pdf = next(preview_dir.glob("*.pdf"))
        p3_png = OUT / "version-2026-12-31-round5-pptx-1280x720.png"
        render_pdf(lo_pdf, p3_png)

    compose(
        [
            (r1_png, "① 2026-12-30 归档 Partition：构图基准（已完成评审的对照）"),
            (r2_png, "② 2026-12-31 第四轮文字四栏稿：本轮被否决的布局"),
            (r3_png, "③ 2026-12-31 第五轮重新设计：单页 PDF 复核对象"),
        ],
        OUT / "three-versions-same-scale-1280x720.png",
    )
    compose(
        [
            (r3_png, "第五轮矢量 PDF（XeLaTeX / Poppler 1280×720）"),
            (p3_png, "第五轮原生 PPTX（LibreOffice 渲染为 PDF 后 1280×720）"),
        ],
        OUT / "round5-pdf-vs-pptx-1280x720.png",
    )
    print("Generated:")
    for path in sorted(OUT.glob("*.png")):
        print(f"  {path.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
