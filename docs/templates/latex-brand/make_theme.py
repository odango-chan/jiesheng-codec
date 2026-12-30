"""Generate Jiesheng code highlight themes from the compact review palette.

Source: 结绳-技术文档色谱-精简评审版.html (2026-12-30).
Light code block: 素纸 #FAF9F3 background.
Dark  code block: 墨色 #292E2B background.
"""
import json
import pathlib

root = pathlib.Path(__file__).resolve().parent
base = json.loads((root / "tango.theme").read_text(encoding="utf-8"))

# 五组语法色 + 错误强调（light / dark）
LIGHT = {
    "var": "#292E2B",      # 字段、变量、路径、标点、运算符：墨色
    "kw": "#344F4A",       # 关键字、属性、宏：苍黛（加粗）
    "type": "#225D75",     # 类型、函数、方法：海青
    "literal": "#915531",  # 字符串、数值、常量：沉赭
    "comment": "#5C6C65",  # 注释：烟灰（斜体）
    "error": "#B94E43",    # 错误：朱砂
}
DARK = {
    "var": "#FAF9F3",      # 素纸
    "kw": "#9DDECF",       # 浅玉
    "type": "#AAD4FA",     # 天青
    "literal": "#FFC49A",  # 杏色
    "comment": "#A5B9A5",  # 青瓷
    "error": "#FFC49A",    # 错误强调（深底复用杏色保证可读）
}
LIGHT_BG = "#FAF9F3"
DARK_BG = "#292E2B"
LIGHT_LINE = "#5C6C65"
DARK_LINE = "#A5B9A5"

# Pandoc token -> 语义组
ROLE = {
    "Normal": "var", "Variable": "var", "Operator": "var", "Other": "var",
    "Attribute": "kw", "ControlFlow": "kw", "ControlKeyword": "kw",
    "Extension": "kw", "Import": "kw", "Keyword": "kw", "Preprocessor": "kw",
    "BuiltIn": "type", "DataType": "type", "Function": "type", "Information": "type",
    "BaseN": "literal", "Char": "literal", "Constant": "literal", "DecVal": "literal",
    "Float": "literal", "SpecialChar": "literal", "SpecialString": "literal",
    "String": "literal", "VerbatimString": "literal",
    "Annotation": "comment", "Comment": "comment", "CommentVar": "comment", "Documentation": "comment",
    "Alert": "error", "Error": "error", "Warning": "error",
}
# 加粗/斜体按评审版：关键字、属性、宏加粗；注释斜体；错误加粗
BOLD = {"kw", "error"}
ITALIC = {"comment"}


def build(colors: dict, bg: str, line: str) -> dict:
    theme = {
        "text-color": colors["var"],
        "background-color": bg,
        "line-number-color": line,
        "line-number-background-color": None,
        "text-styles": {},
    }
    for name, role in ROLE.items():
        theme["text-styles"][name] = {
            "text-color": colors[role],
            "background-color": None,
            "bold": role in BOLD,
            "italic": role in ITALIC,
            "underline": False,
        }
    return theme


for fname, theme in (
    ("brand.theme", build(LIGHT, LIGHT_BG, LIGHT_LINE)),
    ("brand-dark.theme", build(DARK, DARK_BG, DARK_LINE)),
):
    out = root / fname
    out.write_text(json.dumps(theme, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("wrote", out.name, len(theme["text-styles"]), "styles")
