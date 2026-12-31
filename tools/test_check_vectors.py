"""Negative controls use in-memory edits of the reviewed records."""

import json
from unittest import TestCase

from check_vectors import ROOT, validate, verify_inventory


class CorpusTests(TestCase):
    def setUp(self):
        self.path = ROOT / "common/scalar/WIRE-013/case.json"
        self.raw = self.path.read_bytes()

    def test_range_failure_is_valid_data(self):
        validate(self.raw, self.path)

    def test_invalid_bytes(self):
        for raw in (b"\xef\xbb\xbf" + self.raw, b"\xff" + self.raw,
                    self.raw.replace(b'"bit":', b'"bit":"0","bit":', 1)):
            with self.subTest(prefix=raw[:4]), self.assertRaises(ValueError):
                validate(raw, self.path)

    def test_bad_envelopes(self):
        for field, value in (
            ("version", "2"), ("revision", "01"), ("id", "wrong"), ("extra", None),
            ("expect.ok", {}), ("expect.error.bit", None), ("expect.error.published", 0),
            ("binding.schema", {}), ("binding.metered", 0), ("basis.revision", "dev"),
            ("input.initial.image", "A5"), ("input.initial.mask", "0"),
            ("input.initial.cursor", 0), ("input.initial.end", "18446744073709551616"),
            ("input.initial.usage", {}), ("input.actions", []), ("trace", [{}]),
        ):
            with self.subTest(field=field), self.assertRaises(ValueError):
                case = json.loads(self.raw)
                parent = case
                *parts, last = field.split(".")
                for key in parts:
                    parent = parent[key]
                parent[last] = value
                validate(json.dumps(case).encode(), self.path)

    def test_missing_key(self):
        case = json.loads(self.raw)
        del case["basis"]["mutation"]
        with self.assertRaises(ValueError):
            validate(json.dumps(case).encode(), self.path)

    def test_stale_digest_even_for_well_formed_input(self):
        validate(self.raw + b" ", self.path)
        with self.assertRaisesRegex(ValueError, "stale digest"):
            verify_inventory(b"changed", b"original")

    def test_substitution_with_new_digests_needs_review(self):
        manifest = (ROOT / "SHA256SUMS").read_bytes()
        other = manifest.replace(b"WIRE-003", b"WIRE-099")
        with self.assertRaisesRegex(ValueError, "unreviewed inventory"):
            verify_inventory(other, other)
