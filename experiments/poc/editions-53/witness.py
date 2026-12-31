"""Tiny A/B/C carrier witnesses. Each uses a clean default pool."""
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory


def check(mode):
    from google.protobuf.internal import api_implementation
    import root_pb2 as root
    import options_pb2 as options
    import values_pb2 as pb
    assert api_implementation.Type() == "upb"
    assert root.Root().value.DESCRIPTOR is pb.Value.DESCRIPTOR
    field = pb.Value.DESCRIPTOR.fields_by_number[1]
    assert field.GetOptions().Extensions[options.rule].HasField("value")
    assert field.GetOptions().Extensions[options.rule].value == 0
    assert pb.Value.DESCRIPTOR.fields_by_number[2].has_presence == (mode == "C")
    for name, v in [("rate", 0), ("flag", False), ("payload", b""), ("rate", 99)]:
        p = pb.Value()
        assert not p.HasField(name)
        setattr(p, name, v)
        q = pb.Value.FromString(p.SerializeToString())
        assert q.HasField(name) and getattr(q, name) == v
        q.ClearField(name)
        assert q == pb.Value()
    p = pb.Value()
    p.scalar = 0
    assert p.SerializeToString() == (bytes([16, 0]) if mode == "C" else b"")
    assert pb.Value.FromString(bytes([16, 0])).SerializeToString() == p.SerializeToString()
    p = pb.Value()
    assert len(p.child.ids) == 0 and not p.HasField("child")
    p.child.SetInParent()
    assert p.SerializeToString() == bytes([106, 0])
    p.ClearField("child")
    assert p.WhichOneof("arm") is None
    p.empty.SetInParent()
    assert pb.Value.FromString(p.SerializeToString()).WhichOneof("arm") == "empty"
    ordered = [[7], [2, 0, 1], [7], [9]]
    for ids in ordered:
        p.groups.add().ids.extend(ids)
    observed = [list(x.ids) for x in pb.Value.FromString(p.SerializeToString()).groups]
    assert observed == ordered and observed != ordered[::-1]
    assert len(pb.Value.DESCRIPTOR.oneofs) == (5 if mode == "A" else 1)
    # Local Checked assertion matrix from #44. This tests the object observation,
    # not the complete Encode strategy.
    def decision(measured, assertion):
        if measured is None:
            return "inactive" if assertion is None else "invalid input"
        return "emit" if assertion is None or assertion == measured else "invalid length"

    cases = (None, 0, 2, 3)
    outcomes = []
    for actual in cases:
        for h in cases:
            token = options.Rule()
            if h is not None:
                token.value = h
            seen = options.Rule.FromString(token.SerializeToString())
            got = seen.value if seen.HasField("value") else None
            assert got == h
            outcomes.append((decision(actual, got), decision(actual, None), decision(actual, got or None)))
    assert sum(a != b for a, b, _ in outcomes) == 9
    assert sum(a != c for a, _, c in outcomes) == 3
    print(mode, "generated Python passed, Checked 16 cells and 9/3 negative controls")


def run(mode, out):
    header = 'syntax = "proto3";' if mode == "A" else 'edition = "2023";'
    def write(name, body):
        (out / name).write_text(header + "\npackage witness;\n" + body, encoding="utf-8")
    write("options.proto", 'import "google/protobuf/descriptor.proto";\n'
          'message Rule { ' + ('optional ' if mode == 'A' else '') +
          'uint32 value = 1; }\nextend google.protobuf.FieldOptions { Rule rule = 51001; }')
    values = """import "options.proto";
enum Rate { ZERO = 0; ONE = 1; }
message Group { repeated uint32 ids = 1; }
message Value {
  optional Rate rate = 1 [(rule) = {value: 0}];
  uint32 scalar = 2;
  optional bool flag = 3;
  optional bytes payload = 4;
  oneof arm { Group empty = 5; }
  repeated Group groups = 6;
  optional Group child = 13;
}"""
    if mode != "A":
        values = values.replace("optional ", "")
    if mode == "B":
        values = values.replace("enum Rate", "option features.field_presence = IMPLICIT;\nenum Rate")
        values = values.replace("[(rule)", "[features.field_presence = EXPLICIT, (rule)")
        for n in (3, 4):
            values = values.replace(f"= {n};", f"= {n} [features.field_presence = EXPLICIT];")
    write("values.proto", values)
    write("root.proto", 'import "values.proto"; message Root { Value value = 1; }')
    sources = ["options.proto", "values.proto", "root.proto"]
    for args in (["--python_out=.", "--pyi_out=.", "--descriptor_set_out=run.pb"],
                 ["--retain_options", "--include_source_info", "--descriptor_set_out=audit.pb"]):
        subprocess.run(["protoc", "-I.", "--include_imports", *args, *sources], cwd=out, check=True)
    assert len(list(out.glob("*_pb2.pyi"))) == 3
    subprocess.run([sys.executable, "-B", "-c", Path(__file__).read_text(), mode], cwd=out, check=True)
    probe = Path("target/debug/probe").resolve()
    # Keep the known-incompatible library out of the raw reader process.
    result = subprocess.run([probe, "pool", "run.pb"], cwd=out, capture_output=True, text=True)
    if mode == "A":
        result.check_returncode()
        print("A pool accepted")
    else:
        assert result.returncode == 101 and "prost-reflect-0.16.5/src/descriptor/error.rs:782" in result.stderr, result
        assert "index out of bounds: the len is 1 but the index is 1" in result.stderr, result
        print(mode, "excluded comparator prost-reflect 0.16.5 panicked in Label::new (error.rs:782)")
        subprocess.run([probe, mode, "run.pb", "audit.pb"], cwd=out, check=True)


if __name__ == "__main__":
    if len(sys.argv) == 2:
        check(sys.argv[1])
    else:
        for mode in "ABC":
            with TemporaryDirectory() as tmp:
                run(mode, Path(tmp))
