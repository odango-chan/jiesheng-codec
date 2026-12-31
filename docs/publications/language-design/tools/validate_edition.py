#!/usr/bin/env python3
"""Deterministic checks for the Issue #41 publication artifacts.

These checks establish that the expected artifacts exist, are searchable, have
the expected page counts and carry the key scope strings. They do not replace
technical or human review.
"""
from pathlib import Path
import re
import sys

from pypdf import PdfReader
from pptx import Presentation

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
PPTX = ROOT / "slides" / "overview.zh-CN.pptx"

EXPECTED = {
    "main.zh-CN.pdf": {
        "min_pages": 35,
        "terms": ["Language V1", "D07", "QC-06", "2/6", "列表终点", "附录"],
    },
    "main.en.pdf": {
        "min_pages": 35,
        "terms": ["Language V1", "D07", "QC-06", "2/6", "list endpoint", "Appendix"],
    },
}


def canon(value: str) -> str:
    value = value.replace("\u2011", "-").replace("\u2010", "-")
    return re.sub(r"\s+", "", value)


def check_pdf(path: Path, min_pages=None, terms=()):
    if not path.is_file():
        raise SystemExit(f"missing PDF: {path}")
    reader = PdfReader(str(path))
    pages = len(reader.pages)
    if min_pages and pages < min_pages:
        raise SystemExit(f"{path.name}: only {pages} pages")
    text = "\n".join((page.extract_text() or "") for page in reader.pages)
    probe = canon(text)
    for term in terms:
        if canon(term) not in probe:
            raise SystemExit(f"{path.name}: expected searchable term not found: {term!r}")
    if "\ufffd" in text:
        raise SystemExit(f"{path.name}: replacement characters in extracted text")
    return pages


def main():
    for name, spec in EXPECTED.items():
        pages = check_pdf(BUILD / name, spec["min_pages"], spec["terms"])
        print(f"{name}: {pages} pages, searchable key terms present")

    overview = BUILD / "overview.zh-CN.pdf"
    pages = check_pdf(overview, 1, ["技术总览", "QC-06", "2/6", "结论"])
    if pages != 1:
        raise SystemExit("overview must be exactly one page")
    page = PdfReader(str(overview)).pages[0]
    width = float(page.mediabox.width)
    height = float(page.mediabox.height)
    ratio = width / height
    if abs(ratio - 16 / 9) > 0.01:
        raise SystemExit(f"overview is not 16:9: {width:.2f} x {height:.2f} pt")
    print(f"overview.zh-CN.pdf: 1 page, {width:.2f} x {height:.2f} pt (16:9)")

    if not PPTX.is_file():
        raise SystemExit(f"missing PPTX: {PPTX}")
    prs = Presentation(str(PPTX))
    if len(prs.slides) != 1:
        raise SystemExit(f"expected one overview slide, got {len(prs.slides)}")
    slide = prs.slides[0]
    shape_texts = []
    for shape in slide.shapes:
        if shape.has_text_frame:
            shape_texts.append(shape.text_frame.text)
    text = "\n".join(shape_texts)
    for term in ["结论", "D07", "QC-06", "2/6", "Language V1"]:
        if term not in text:
            raise SystemExit(f"PPTX expected text not found: {term!r}")
    if len(slide.shapes) < 20:
        raise SystemExit("PPTX overview should be composed of editable native shapes")
    pictures = [s for s in slide.shapes if s.shape_type == 13]  # MSO_SHAPE_TYPE.PICTURE
    if pictures:
        raise SystemExit("PPTX overview unexpectedly contains a picture")
    notes = slide.notes_slide.notes_text_frame.text if slide.has_notes_slide else ""
    if "QC-06" not in notes or len(notes) < 300:
        raise SystemExit("PPTX speaker notes missing or too short")
    print(f"overview.zh-CN.pptx: 1 slide, {len(slide.shapes)} native shapes, "
          f"{len(notes)} characters of speaker notes, no bitmap pictures")


if __name__ == "__main__":
    main()
