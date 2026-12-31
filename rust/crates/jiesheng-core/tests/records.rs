//! Execute the admitted v1 actions before examining the expected outcome.
use jiesheng_core::wire::{
    BitPos, Fault, Region, Scalar, WireError, WriteMap, schema_offset, with_root,
};
use jiesheng_core::{BitOffset, ErrorBit, UseSite};
use serde_json::Value;
use std::fs;
use std::path::Path;

#[path = "records/properties.rs"]
mod properties;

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

fn octets(value: &Value) -> Vec<u8> {
    let hex = value.as_str().unwrap();
    assert!(hex.len().is_multiple_of(2));
    (0..hex.len())
        .step_by(2)
        .map(|i| u8::from_str_radix(&hex[i..i + 2], 16).unwrap())
        .collect()
}

#[test]
fn missing_is_distinct_from_bit_zero() {
    assert_eq!(coordinate(&Value::Null), None);
    assert_eq!(coordinate(&Value::from("0")), Some(BitOffset(0)));
}

fn replay(case: &Value) -> bool {
    let site = UseSite {
        root: case["binding"]["root"].as_str().unwrap(),
        path: case["basis"]["use"].as_str().unwrap(),
    };
    assert_eq!(site.path.split_once('.').unwrap().0, site.root);
    let request = &case["input"];
    let initial = &request["initial"];
    let mut image = octets(&initial["image"]);
    let mut mask = octets(&initial["mask"]);
    let region = Region::new(BitPos(0), BitPos(decimal(&initial["end"]))).unwrap();
    let mut results = Vec::new();
    let mut failure = None;
    let actual = with_root(region, |frame| {
        let mut cursor = frame.cursor(BitPos(decimal(&initial["cursor"]))).unwrap();
        for (i, action) in request["actions"].as_array().unwrap().iter().enumerate() {
            let result = match action["op"].as_str().unwrap() {
                "read" => {
                    assert_eq!(cursor.pos().0, decimal(&action["start"]));
                    let scalar = Scalar::unsigned(decimal(&action["width"]));
                    frame.read(&image, cursor, scalar).map(|(value, next)| {
                        cursor = next;
                        Value::from(value.to_string())
                    })
                }
                "write" => {
                    let mut map = WriteMap::new(&mut image, &mut mask).unwrap();
                    frame
                        .write(
                            &mut map,
                            frame.relative(decimal(&action["start"])),
                            Scalar::unsigned(decimal(&action["width"])),
                            decimal(&action["value"]),
                        )
                        .map(|()| Value::Null)
                }
                "coordinate" => schema_offset(
                    decimal(&action["octet"]),
                    u8::try_from(decimal(&action["bitNumberLSB"])).unwrap(),
                )
                .and_then(|offset| frame.to_abs(frame.relative(offset), 1))
                .map(|pos| Value::from(pos.0.to_string())),
                op => panic!("unadmitted action: {op}"),
            };
            match result {
                Ok(value) => results.push(value),
                Err(error) => {
                    failure = Some((i, error));
                    break;
                }
            }
        }
        cursor.pos()
    });
    let expect = &case["expect"];
    let state = match (failure, expect.get("error"), expect.get("ok")) {
        (None, None, Some(ok)) => {
            assert_eq!(Value::Array(results), ok["returns"]);
            &ok["state"]
        }
        (Some((i, WireError { fault, bit })), Some(error), None) => {
            assert_eq!(i.to_string(), error["ordinal"].as_str().unwrap());
            assert_eq!(format!("{fault:?}"), error["code"].as_str().unwrap());
            assert_eq!(bit, coordinate(&error["bit"]));
            let class = match fault {
                Fault::ValueOutOfRange => "range",
                Fault::ArithmeticOverflow => "arithmetic",
                Fault::InvalidFieldWidth | Fault::UnsupportedWidth => "width",
                Fault::OverlappingOwnership => "ownership",
                Fault::OutOfRegion | Fault::TruncatedInput | Fault::OutputTooSmall => "bounds",
                other => panic!("unexpected private rejection: {other:?}"),
            };
            assert_eq!(class, error["class"]);
            assert_eq!(error["owner"], site.path);
            assert_eq!(error["published"], false);
            assert_eq!(error["state"], *initial);
            &error["state"]
        }
        _ => panic!("outcome mismatch for {}: {failure:?}", case["id"]),
    };
    assert_eq!(actual.0, decimal(&state["cursor"]));
    assert_eq!(region.end().0, decimal(&state["end"]));
    assert_eq!(image, octets(&state["image"]));
    assert_eq!(mask, octets(&state["mask"]));
    failure.is_none()
}

#[test]
fn consume_shared_primitive_records() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    let manifest = fs::read_to_string(root.join("tests/vectors/SHA256SUMS")).unwrap();
    let mut outcomes = (0, 0);
    for entry in manifest.lines() {
        let (_, path) = entry.split_once("  ").unwrap();
        let case: Value = serde_json::from_slice(&fs::read(root.join(path)).unwrap()).unwrap();
        println!("replay {path}");
        if replay(&case) {
            outcomes.0 += 1;
        } else {
            outcomes.1 += 1;
        }
    }
    assert_eq!(outcomes, (12, 10));
}
