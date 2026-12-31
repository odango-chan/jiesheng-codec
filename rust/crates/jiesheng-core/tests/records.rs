//! Read the shared records without performing any wire operations.
use jiesheng_core::{BitOffset, BitSpan, ErrorBit, OctetCount, UseSite};
use serde_json::Value;
use std::fs;
use std::path::Path;

fn decimal(value: &Value) -> u64 {
    let text = value.as_str().expect("decimal string");
    let number = text.parse::<u64>().expect("unsigned integer");
    assert_eq!(number.to_string(), text);
    number
}

fn coordinate(value: &Value) -> ErrorBit {
    if value.is_null() {
        None
    } else {
        Some(BitOffset(decimal(value)))
    }
}

#[test]
fn missing_is_distinct_from_bit_zero() {
    assert_eq!(coordinate(&Value::Null), None);
    assert_eq!(coordinate(&Value::from("0")), Some(BitOffset(0)));
}

#[test]
fn consume_shared_primitive_records() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let manifest = fs::read_to_string(root.join("tests/vectors/SHA256SUMS")).unwrap();
    let mut outcomes = (0, 0);
    for entry in manifest.lines() {
        let (_, path) = entry.split_once("  ").unwrap();
        let case: Value = serde_json::from_slice(&fs::read(root.join(path)).unwrap()).unwrap();
        let site = UseSite {
            root: case["binding"]["root"].as_str().unwrap(),
            path: case["basis"]["use"].as_str().unwrap(),
        };
        assert_eq!(site.path.split_once('.').unwrap().0, site.root);
        let request = &case["input"];
        let initial = &request["initial"];
        let span = BitSpan {
            start: BitOffset(decimal(&initial["cursor"])),
            end: BitOffset(decimal(&initial["end"])),
        };
        assert!(span.start.0 <= span.end.0);
        assert_eq!(case["binding"]["unit"], "bit");
        assert!(span.end.0 <= decimal(&case["binding"]["extent"]));
        let expect = &case["expect"];
        let state = match (expect.get("ok"), expect.get("error")) {
            (Some(ok), None) => {
                outcomes.0 += 1;
                let returns = ok["returns"].as_array().unwrap();
                assert_eq!(returns.len(), request["actions"].as_array().unwrap().len());
                &ok["state"]
            }
            (None, Some(error)) => {
                outcomes.1 += 1;
                assert_eq!(error["published"], false);
                assert_eq!(error["owner"], site.path);
                assert_eq!(coordinate(&error["bit"]), Some(span.start));
                assert_eq!(error["state"], *initial);
                &error["state"]
            }
            _ => panic!("expected exactly one outcome"),
        };
        for snapshot in [initial, state] {
            let image = snapshot["image"].as_str().unwrap();
            let mask = snapshot["mask"].as_str().unwrap();
            assert_eq!(image.len(), mask.len());
            let bytes = OctetCount(u64::try_from(image.len() / 2).unwrap());
            assert_eq!(bytes.0 * 8, decimal(&case["binding"]["extent"]));
        }
    }
    assert_eq!(outcomes, (6, 1));
}
