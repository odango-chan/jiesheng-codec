"""Admit the reviewed unmetered v1 subset. Never execute a primitive."""

import hashlib
import json
from pathlib import Path
import re

ROOT = Path("tests/vectors")
CONTRACT = "ae60593f43b96acba889660555c86e6d321f46a3"
SOURCE = "https://github.com/odango-chan/jiesheng-codec/blob/" + CONTRACT + "/docs/engineering/architecture/wire-primitives-design.md"
# Review of the exact seven v1 records on PR #62. Change only with new review evidence.
REVIEWED = "367557c09c7f0a136b6e76e5bbc1e14bcdf4f2023e55616961f942e89e024fd6"
DIMENSIONS = {
    "descriptor_bytes_scanned", "input_octets_consumed", "output_octets_written",
    "max_nesting_depth", "repeat_instances", "evaluation_steps",
    "cumulative_allocated_bytes", "peak_live_bytes",
}
DIRECTIONS = {"read": "decode", "write": "encode", "coordinate": "coordinate"}


def require(condition, message):
    if not condition:
        raise ValueError(f"corpus: {message}")


def unique(pairs):
    obj = dict(pairs)
    require(len(obj) == len(pairs), "duplicate key")
    return obj


def keys(obj, fields):
    require(type(obj) is dict and obj.keys() == set(fields.split()), fields)


def number(value):
    require(isinstance(value, str) and re.fullmatch(r"0|[1-9][0-9]{0,19}", value)
            and int(value) < 2**64, "u64 decimal string")
    return int(value)


def inactive(vector):
    require(type(vector) is dict and vector.keys() == DIMENSIONS
            and set(vector.values()) == {"0"}, "inactive accounting")


def state(obj, extent):
    keys(obj, "image mask cursor end usage holds live peaks")
    for name in ("image", "mask"):
        raw = obj[name]
        require(isinstance(raw, str) and re.fullmatch(r"(?:[a-f0-9]{2})*", raw)
                and len(raw) * 4 == extent, "physical octets")
    require(number(obj["cursor"]) <= number(obj["end"]) <= extent, "bit bounds")
    for name in ("usage", "holds", "live", "peaks"):
        inactive(obj[name])


def validate(raw, path):
    case = json.loads(raw.decode("utf-8"), object_pairs_hook=unique)
    keys(case, "version id revision operation basis binding input expect trace")
    require(case["version"] == "1" and case["operation"] == "primitive"
            and case["revision"] == "1" and case["trace"] == [], "unmetered v1")
    protocol, message, rule, filename = path.relative_to(ROOT).parts
    require(protocol == "common" and filename == "case.json"
            and case["id"] == f"{protocol}/{message}/{rule}"
            and re.fullmatch(r"WIRE-0[0-9]{2}", rule), "case identity")
    basis, binding = case["basis"], case["binding"]
    keys(basis, "protocol message use source revision derivation exclusions mutation")
    require(basis["protocol"] == protocol and basis["message"] == message
            and basis["revision"] == CONTRACT and basis["mutation"] is None
            and basis["source"] == SOURCE + f"#L{291 + int(rule[5:])}"
            and isinstance(basis["derivation"], str) and basis["derivation"].strip()
            and basis["exclusions"] == ["metering", "layout", "public projection"],
            "contract provenance")
    keys(binding, "root direction policy costRevision extent unit limits schema descriptor scenario metered")
    require(binding["root"] == message and binding["unit"] == "bit"
            and binding["policy"] == "unsigned-msb-first-big-endian"
            and binding["costRevision"] == "1" and binding["metered"] is False
            and all(binding[k] is None for k in ("schema", "descriptor", "scenario")),
            "binding")
    inactive(binding["limits"])
    extent = number(binding["extent"])
    request = case["input"]
    keys(request, "initial actions")
    state(request["initial"], extent)
    actions = request["actions"]
    require(isinstance(actions, list) and actions, "actions")
    for item in actions:
        keys(item, "op start width value octet bitNumberLSB demand")
        op = item["op"]
        require(op in DIRECTIONS and DIRECTIONS[op] == binding["direction"], "operation")
        if op == "coordinate":
            require(message == "coordinate" and basis["use"] == "coordinate.position",
                    "coordinate use")
            required = {"octet", "bitNumberLSB"}
            require(number(item["octet"]) > 0 and 1 <= number(item["bitNumberLSB"]) <= 8,
                    "one-based position")
        else:
            require(message == "scalar" and basis["use"] in {"scalar.A", "scalar.B", "scalar.AB"},
                    "scalar use")
            required = {"start", "width"}
            if op == "write":
                required.add("value")  # Out-of-range arguments are valid corpus data.
        for key in required:
            number(item[key])
        for key in item.keys() - required - {"op"}:
            require(item[key] is None, "unused argument")
    outcome = case["expect"]
    if "ok" in outcome:
        keys(outcome, "ok")
        ok = outcome["ok"]
        keys(ok, "returns state")
        require(isinstance(ok["returns"], list), "ordered results")
        for item, result in zip(actions, ok["returns"], strict=True):
            if item["op"] == "write":
                require(result is None, "write return")
            else:
                number(result)
        state(ok["state"], extent)
    else:
        keys(outcome, "error")
        error = outcome["error"]
        keys(error, "stage phase class code owner path rule ordinal bit dimension state published")
        require(binding["direction"] == "encode" and error["stage"] == "Encode"
                and error["phase"] == "primitive" and error["class"] == "range"
                and error["code"] == "ValueOutOfRange" and error["owner"] == basis["use"]
                and error["path"] == basis["use"].split(".") and error["rule"] == rule
                and error["dimension"] is None and error["published"] is False,
                "private range error")
        ordinal = number(error["ordinal"])
        require(ordinal < len(actions), "action ordinal")
        failed = actions[ordinal]
        require(number(error["bit"]) == number(failed["start"]), "first error bit")
        state(error["state"], extent)


def verify_inventory(actual, manifest):
    require(actual == manifest, "stale digest or path")
    require(hashlib.sha256(manifest).hexdigest() == REVIEWED, "unreviewed inventory")


def check():
    paths = sorted(ROOT.rglob("case.json"))
    require(len(paths) == 7, "inventory")
    manifest = (ROOT / "SHA256SUMS").read_bytes()
    actual = bytearray()
    for path in paths:
        require(not path.is_symlink(), "symlink")
        raw = path.read_bytes()
        actual.extend(f"{hashlib.sha256(raw).hexdigest()}  {path.as_posix()}\n".encode())
        try:
            validate(raw, path)
        except (ValueError, TypeError, IndexError) as exc:
            raise ValueError(f"{path}: {exc}") from exc
    verify_inventory(actual, manifest)
    print(f"{len(paths)} reviewed inputs parsed, no codec executed")


if __name__ == "__main__":
    check()
