"""Export independent, tightly framed Office SVGs from the v0.1 page."""
from xml.etree import ElementTree as ET
from pathlib import Path
import sys

SOURCE = Path(sys.argv[1] if len(sys.argv)>1 else "Jiesheng-NAS.svg")
TARGET = SOURCE.parent / (SOURCE.stem + "-parts")
TARGET.mkdir(exist_ok=True)
NS = "http://www.w3.org/2000/svg"
ET.register_namespace("", NS)
root = ET.parse(SOURCE).getroot()
frames = [
    ("wire-layout", (46, 175, 1828, 184), "NAS 字节布局"),
    ("nested-length", (46, 375, 1060, 405), "NAS 和 EAP 的两层长度"),
    ("boundary-check", (1136, 375, 742, 405), "父容器边界检查"),
    ("decode-path", (46, 798, 1828, 180), "解码顺序"),
]
for index,(key, (x,y,w,h), title) in enumerate(frames,1):
    layer=root.find(f"{{{NS}}}g[@id='{key}']")
    if layer is None:
        raise ValueError(f"Missing group {key}")
    svg = ET.Element(f"{{{NS}}}svg", {
        "width":f"{w*2/3:.3f}", "height":f"{h*2/3:.3f}",
        "viewBox":f"0 0 {w} {h}", "role":"img"})
    ET.SubElement(svg,f"{{{NS}}}title").text=title
    # Keep the viewBox at the origin for SVG importers that ignore nonzero minima.
    for obj in layer:
        if obj.tag.endswith("path"):
            coords=obj.get("d").split()
            for i,op in enumerate(coords):
                if op in ("M","L"):
                    coords[i+1]=f"{float(coords[i+1])-x:g}"
                    coords[i+2]=f"{float(coords[i+2])-y:g}"
            obj.set("d"," ".join(coords))
        else:
            obj.set("x",str(int(obj.get("x"))-x))
            obj.set("y",str(int(obj.get("y"))-y))
        svg.append(obj)
    target=TARGET/f"{index:02d}-{key}.svg"
    ET.ElementTree(svg).write(target,encoding="utf-8",xml_declaration=True)
    print(target)
