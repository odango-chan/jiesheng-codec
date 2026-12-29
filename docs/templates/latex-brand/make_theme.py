"""Derive a Jiesheng-branded Pandoc highlight theme from tango."""
import json
import pathlib

root = pathlib.Path(__file__).resolve().parent
theme = json.loads((root / "tango.theme").read_text(encoding="utf-8"))

# 月白代码底 + 墨色正文；仅用高对比品牌变体做语法强调
theme["text-color"] = "#292E2B"
theme["background-color"] = "#F3F1E8"
theme["line-number-color"] = "#627367"
theme["line-number-background-color"] = None

palette = {
    "Alert": "#A03D35",
    "Annotation": "#627367",
    "Attribute": "#526B58",
    "BaseN": "#A03D35",
    "BuiltIn": "#344F4A",
    "Char": "#815538",
    "Comment": "#627367",
    "CommentVar": "#815538",
    "Constant": "#A03D35",
    "ControlKeyword": "#344F4A",
    "DataType": "#526B58",
    "DecVal": "#A03D35",
    "Documentation": "#627367",
    "Error": "#A03D35",
    "Extension": "#815538",
    "Float": "#A03D35",
    "Function": "#344F4A",
    "Import": "#344F4A",
    "Information": "#526B58",
    "Keyword": "#344F4A",
    "Normal": "#292E2B",
    "Operator": "#627367",
    "Other": "#815538",
    "Preprocessor": "#344F4A",
    "SpecialChar": "#A03D35",
    "SpecialString": "#815538",
    "String": "#815538",
    "Variable": "#292E2B",
    "VerbatimString": "#815538",
    "Warning": "#A03D35",
}
for name, color in palette.items():
    style = theme["text-styles"].setdefault(
        name, {"text-color": None, "background-color": None, "bold": False, "italic": False, "underline": False}
    )
    style["text-color"] = color
    style["background-color"] = None

# 保留 tango 的粗体/斜体层级语义；只清理过于突兀的设置
for name, style in theme["text-styles"].items():
    style["underline"] = False

out = root / "brand.theme"
out.write_text(json.dumps(theme, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
print("wrote", out, len(theme["text-styles"]), "styles")
