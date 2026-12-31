"""Compare the checked-in author tree with an isolated Phase 3 build."""
import argparse
import shlex
from pathlib import Path
from tempfile import TemporaryDirectory

import grpc_tools
from grpc_tools import protoc


def inventory(folder, pattern):
    return {p.relative_to(folder).as_posix(): p for p in folder.rglob(pattern) if p.is_file()}


def same(left, right, pattern):
    a, b = inventory(left, pattern), inventory(right, pattern)
    if not a or a.keys() != b.keys():
        raise ValueError((pattern, "missing or unexpected files", sorted(a.keys() ^ b.keys())))
    for name in a:
        compare(a[name], b[name])
    return sorted(a)


def compare(a, b):
    if a.read_bytes() != b.read_bytes():
        raise ValueError(f"content differs: {a} vs {b}")


def check_guide(root, names, flags, work, expected):
    # Validate the published command without running shell text from Markdown.
    lines = (root / "README.md").read_text(encoding="utf-8").splitlines()
    command, = [shlex.split(line) for line in lines if line.startswith("python -m grpc_tools.protoc ")]
    output = "AuthenticationRequest.pb" if root.name == "NAS" else "NewNas.pb"
    prefix = ["python", "-m", "grpc_tools.protoc", f"-I{root.as_posix()}",
              "--include_imports", f"--descriptor_set_out={output}"]
    sources = command[len(prefix):]
    if command[:len(prefix)] != prefix or not sources or not set(sources) <= set(names):
        raise ValueError(("invalid README command", root))
    if protoc.main(flags + [f"--descriptor_set_out={work / output}"] + sources):
        raise ValueError(("README compile", root))
    compare(work / output, expected)
    print(root.name, "README descriptor matches", expected.name)


def check(profile, rebuilt, work):
    nas = profile == "NAS"
    root = Path("examples") / profile
    names = same(root, rebuilt / "src" if nas else rebuilt, "*.proto")
    bindings = rebuilt / "python" if nas else rebuilt
    inputs = names if nas else ["nas_newnas.proto", "core/options.proto", "nascodec/v1/nas_options.proto"]
    if not nas:
        inputs.extend(name for name in names if name not in inputs)
    include = Path(grpc_tools.__file__).parent / "_proto"
    flags = ["protoc", f"-I{root}", f"-I{include}", "--include_imports"]
    generators = [f"--python_out={work}"]
    if not nas:
        generators.append(f"--pyi_out={work}")
    output = f"--descriptor_set_out={work}/compiled.pb"
    if protoc.main(flags + generators + [output] + inputs):
        raise ValueError(profile)
    compare(work / "compiled.pb", rebuilt / ("python.pb" if nas else "candidate.pb"))
    expected = rebuilt / ("profiles/AuthenticationRequest.pb" if nas else "candidate.pb")
    check_guide(root, names, flags, work, expected)
    modules = same(work, bindings, "*_pb2.py")
    if not nas:
        same(work, bindings, "*_pb2.pyi")
    entries = [n for n in names if n.startswith("entry/")]
    for entry in entries:
        if protoc.main(flags + [output, entry]):
            raise ValueError(entry)
        compare(work / "compiled.pb", rebuilt / "profiles" / Path(entry).with_suffix(".pb").name)
    print(profile, len(names), "sources,", len(modules), "Python modules, descriptor and",
          len(entries), "individual entry descriptors match the rebuild")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", choices=["NAS", "NEWNAS"])
    parser.add_argument("rebuilt", type=Path)
    args = parser.parse_args()
    with TemporaryDirectory() as temp:
        check(args.profile, args.rebuilt, Path(temp))
