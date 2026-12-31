#!/usr/bin/env python3
"""Check the published PDFs, overview PPTX and vector overview PDF."""

from __future__ import annotations

import argparse
import json
from pathlib import Path

import fitz
from pptx import Presentation


GUIDE = Path(__file__).resolve().parents[1]
OUT = GUIDE / "out"


def pdf_fonts(doc: fitz.Document) -> set[str]:
    fonts: set[str] = set()
    for page in doc:
        for entry in page.get_fonts(full=True):
            fonts.add(entry[3])
    return fonts


def check_book(pdf: Path, needles: list[str], expected_fonts: list[str]) -> dict:
    if not pdf.is_file() or pdf.stat().st_size == 0:
        raise SystemExit(f"missing PDF: {pdf}")
    doc = fitz.open(pdf)
    pages = doc.page_count
    text = "\n".join(page.get_text() for page in doc)
    missing = [needle for needle in needles if needle not in text]
    if missing:
        raise SystemExit(f"{pdf.name}: missing text {missing}")
    fonts = pdf_fonts(doc)
    for expected in expected_fonts:
        if not any(expected in font for font in fonts):
            raise SystemExit(f"{pdf.name}: expected font family missing: {expected}")
    if not all(entry for entry in fonts):
        raise SystemExit(f"{pdf.name}: empty font name")
    toc = doc.get_toc()
    if len(toc) < 8:
        raise SystemExit(f"{pdf.name}: too few bookmarks")
    if pages < 20:
        raise SystemExit(f"{pdf.name}: unexpectedly few pages ({pages})")
    return {
        "file": pdf.name,
        "pages": pages,
        "characters": len(text),
        "bookmarks": len(toc),
        "fonts": sorted(fonts),
    }


def check_overview_pptx(path: Path) -> dict:
    if not path.is_file():
        raise SystemExit(f"missing PPTX: {path}")
    prs = Presentation(path)
    if len(prs.slides) != 1:
        raise SystemExit(f"overview must have one slide; found {len(prs.slides)}")
    if abs(prs.slide_width / 914400 - 13.333) > 0.01:
        raise SystemExit("overview is not 16:9 width")
    if abs(prs.slide_height / 914400 - 7.5) > 0.01:
        raise SystemExit("overview is not 16:9 height")
    slide = prs.slides[0]
    texts = []
    for shape in slide.shapes:
        if shape.has_text_frame:
            texts.append(shape.text)
    all_text = "\n".join(texts)
    for needle in (
        "Authentication Request",
        "691",
        "406",
        "7E 00 56 03",
        "02 00 00",
        "0x21",
        "Language V1",
        "合同推演",
    ):
        if needle not in all_text:
            raise SystemExit(f"overview PPTX lacks text: {needle}")
    notes = slide.notes_slide.notes_text_frame.text
    if len(notes) < 1000:
        raise SystemExit("overview speaker notes are too short or missing")
    if len(slide.shapes) < 30:
        raise SystemExit("overview is not made of enough editable shapes")
    return {
        "file": path.name,
        "slides": 1,
        "width_inches": round(prs.slide_width / 914400, 3),
        "height_inches": round(prs.slide_height / 914400, 3),
        "shapes": len(slide.shapes),
        "notes_chars": len(notes),
    }


def check_overview_pdf(path: Path) -> dict:
    if not path.is_file():
        raise SystemExit(f"missing overview PDF: {path}")
    doc = fitz.open(path)
    if doc.page_count != 1:
        raise SystemExit("overview PDF must have one page")
    page = doc[0]
    ratio = page.rect.width / page.rect.height
    if abs(ratio - 16 / 9) > 0.02:
        raise SystemExit(f"overview PDF is not 16:9: {page.rect}")
    text = page.get_text()
    if len(text) < 200:
        raise SystemExit("overview PDF is not searchable text")
    for needle in ("691", "406", "Authentication Request", "24"):
        if needle not in text:
            raise SystemExit(f"overview PDF lacks text: {needle}")
    if not pdf_fonts(doc):
        raise SystemExit("overview PDF has no fonts")
    if len(page.get_drawings()) < 20:
        raise SystemExit("overview PDF does not look like a vector composition")
    return {
        "file": path.name,
        "pages": 1,
        "width_pt": round(page.rect.width, 2),
        "height_pt": round(page.rect.height, 2),
        "characters": len(text),
        "fonts": sorted(pdf_fonts(doc)),
        "vector_drawings": len(page.get_drawings()),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--require-overview-pdf", action="store_true")
    args = parser.parse_args()

    result: dict[str, object] = {}
    result["zh-CN"] = check_book(
        OUT / "jiesheng-schema-guide.zh-CN.pdf",
        ["Authentication Request", "691", "406", "Registration Request", "参考文献"],
        ["SourceHanSerifCN", "SourceHanSansCN", "SourceSerif4", "LMMono", "STIXTwoMath"],
    )
    result["en"] = check_book(
        OUT / "jiesheng-schema-guide.en.pdf",
        [
            "Authentication Request",
            "691",
            "406",
            "Is omitted the same as written 0?",
            "Registration Request",
            "References",
        ],
        ["SourceSerif4", "SourceSans3", "LMMono", "STIXTwoMath"],
    )
    result["overview_pptx"] = check_overview_pptx(
        OUT / "jiesheng-schema-guide.overview.pptx"
    )
    if args.require_overview_pdf:
        result["overview_pdf"] = check_overview_pdf(
            OUT / "jiesheng-schema-guide.overview.pdf"
        )
    (OUT / "build-summary.json").write_text(
        json.dumps(result, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
