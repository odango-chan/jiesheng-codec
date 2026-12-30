"""Expose the SC face as a separate OTF for XeTeX/dvipdfmx on TTC installations."""
import pathlib
import subprocess
import sys

target = pathlib.Path(sys.argv[1])
for weight in ("Regular", "Bold"):
    src = pathlib.Path(subprocess.check_output(
        ["fc-match", "-f", "%{file}", f"Noto Sans CJK SC:style={weight}"], text=True))
    if src.suffix.lower() != ".ttc":
        continue
    from fontTools.ttLib import TTCollection
    name = "NotoSansCJKsc-" + weight
    out = target / (name + ".otf")
    collection = TTCollection(src, lazy=True)
    face = next(font for font in collection.fonts if font["name"].getDebugName(6) == name)
    # The collection shares a CFF Name INDEX across locales. Keep the extracted
    # face name consistent with its own PostScript name in the PDF subset.
    if "CFF " in face:
        face["CFF "].cff.fontNames[0] = name
    face.recalcTimestamp = False
    face.save(out)
    collection.close()
