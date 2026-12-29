"""Crop whitespace out of brand logo SVGs using their rendered alpha bounding box."""
import pathlib
import re
import xml.etree.ElementTree as ET
from PIL import Image

root = pathlib.Path(__file__).resolve().parent
work = root / "brand-assets"
PAD_SVG = 5.0  # padding in SVG user units

# name -> (full rendered width px, rendered PNG, original SVG)
items = {
    "lockup": (1200, "lockup_full.png", "lockup.svg"),
    "mark": (1200, "mark_full.png", "mark.svg"),
    "micro": (1200, "micro_full.png", "micro.svg"),
    "stacked": (1200, "stacked_full.png", "stacked.svg"),
}
for name, (render_w, png_name, svg_name) in items.items():
    im = Image.open(work / png_name).convert("RGBA")
    bbox = im.getbbox()  # non-transparent bbox
    if not bbox:
        print(name, "EMPTY")
        continue
    svg_path = work / svg_name
    text = svg_path.read_text(encoding="utf-8")
    m = re.search(r'viewBox="([^"]+)"', text)
    vx, vy, vw, vh = [float(v) for v in m.group(1).split()]
    scale = render_w / vw  # rendered px per SVG unit
    x0, y0, x1, y1 = [v / scale for v in bbox]
    cx = vx + x0 - PAD_SVG
    cy = vy + y0 - PAD_SVG
    cw = (x1 - x0) + 2 * PAD_SVG
    ch = (y1 - y0) + 2 * PAD_SVG
    ET.register_namespace("", "http://www.w3.org/2000/svg")
    tree = ET.parse(svg_path)
    r = tree.getroot()
    r.set("viewBox", f"{cx:.2f} {cy:.2f} {cw:.2f} {ch:.2f}")
    r.set("width", f"{cw:.2f}")
    r.set("height", f"{ch:.2f}")
    out_svg = work / f"{name}_crop.svg"
    tree.write(out_svg, encoding="utf-8", xml_declaration=True)
    print(f"{name}: bbox_px={bbox} crop_units=({cx:.1f},{cy:.1f},{cw:.1f},{ch:.1f}) aspect={cw/ch:.2f}")
