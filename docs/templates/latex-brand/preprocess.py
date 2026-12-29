"""Build a LaTeX-ready markdown copy from the origin/dev document.

Only touches the build copy under .latex-trial/build; the source copy under
.latex-trial/src is kept as extracted from git.
"""
import pathlib
import posixpath
import re
import shutil

root = pathlib.Path(__file__).resolve().parent
src = root / "src" / "docs" / "design" / "schema" / "language-design.zh-CN.md"
build_dir = root / "build"
if build_dir.exists():
    shutil.rmtree(build_dir)
shutil.copytree(root / "src", build_dir)

md_path = build_dir / "docs" / "design" / "schema" / "language-design.zh-CN.md"
text = md_path.read_text(encoding="utf-8-sig")

# 1) H1 改为 YAML 标题元数据，避免与模板标题重复
assert text.startswith("# "), "unexpected document head"
lines = text.splitlines()
title = lines[0][2:].strip()
body = "\n".join(lines[1:]).lstrip("\n")

# 1b) 去掉文档级 H1 后，把正文标题整体上提一级（## -> #，### -> ##）
body = re.sub(r"(?m)^(#{2,6}) ", lambda m: m.group(1)[1:] + " ", body)

front = (
    "---\n"
    f'title: "{title}"\n'
    'subtitle: "jiesheng-codec · dev 分支 · docs/design/schema/language-design.zh-CN.md"\n'
    'date: "2026-12-29"\n'
    "lang: zh-CN\n"
    "---\n\n"
)

# 2) Mermaid block-beta 位布局图替换为原生 TikZ 图（先写成图片占位，统一在下一步替换）
mermaid_re = re.compile(r"\*\*普通 5GMM Header 位布局\*\*\s*\n+```mermaid\n.*?\n```\s*\n", re.S)
body, n = mermaid_re.subn(
    "![普通 5GMM Header 位布局](../../assets/schema/5gmm-header-bit-layout.jpg)\n\n", body
)
print("mermaid blocks replaced:", n)

# 3) 图片替换为原生 TikZ figure（图形定义见 tikz/diagrams.tex）
FIG_MAP = {
    "普通 5GMM Header 位布局": "diagramGmmHeader",
    "ASN.1 抽象类型": "diagramASNOne",
    "SIZE 与 LENGTH 对比": "diagramSizeLength",
    "Option 分层": "diagramTypeOptions",
    "类型分层": "diagramTypeLayers",
}


def figure_repl(m: re.Match) -> str:
    alt = m.group(1)
    macro = FIG_MAP.get(alt)
    if not macro:
        return m.group(0)
    return (
        "\\begin{figure}[H]\n"
        "\\centering\n"
        "\\resizebox{0.98\\linewidth}{!}{\\" + macro + "}\n"
        "\\caption{" + alt + "}\n"
        "\\end{figure}"
    )


body, n_figs = re.subn(r"!\[([^\]]+)\]\(([^)]+)\)", figure_repl, body)
print("native TikZ figures:", n_figs)

# 4) 相对链接改为 dev 分支的 GitHub 链接，PDF 里可点击
REPO_BASE = "https://github.com/odango-chan/jiesheng-codec/blob/dev/"
DOC_DIR = "docs/design/schema"


def rewrite_link(m: re.Match) -> str:
    label, target = m.group(1), m.group(2)
    if target.startswith(("http://", "https://", "#", "mailto:")):
        return m.group(0)
    resolved = posixpath.normpath(posixpath.join(DOC_DIR, target))
    return f"[{label}]({REPO_BASE}{resolved})"


body, n_links = re.subn(r"(?<!!)\[([^\]]+)\]\(([^)\s]+)\)", rewrite_link, body)
print("relative links rewritten:", n_links)

out = front + body + "\n"
md_path.write_text(out, encoding="utf-8")
print("build markdown:", md_path, len(out), "chars")
