//! Typed diagnostic identity and first-error tests.
use jiesheng_core::budget::Dimension;
use jiesheng_core::error::{Code, Diagnostic, Direction, FirstError, Operation, Phase, Stage};
use jiesheng_core::{BitOffset, UseSite};
use std::collections::BTreeSet;

fn base() -> Diagnostic<'static> {
    Diagnostic {
        operation: Operation::Decode,
        direction: Some(Direction::Decode),
        stage: Stage::Decode,
        phase: Phase::Precharge,
        owner: "NAS.AuthenticationRequest",
        use_site: UseSite {
            root: "NAS.AuthenticationRequest",
            path: "NAS.AuthenticationRequest.ies",
        },
        path: "ies[0].eapMessage",
        rule: Some("R2"),
        physical_ordinal: Some(0),
        event_ordinal: Some(7),
        row: Some(2),
        test_ordinal: Some(1),
        bit: Some(BitOffset(0)),
        code: Code::ResourceExhausted,
        dimension: Some(Dimension::EvaluationSteps),
    }
}

#[test]
fn bit_zero_is_distinct_from_no_coordinate() {
    let at_zero = base();
    let mut unlocated = base();
    unlocated.bit = None;
    unlocated.phase = Phase::Resolve;
    unlocated.code = Code::InvalidSource;
    unlocated.dimension = None;

    assert_eq!(at_zero.bit, Some(BitOffset(0)));
    assert_ne!(at_zero, unlocated);
    assert_ne!(unlocated.bit, Some(BitOffset(0)));

    let mut first = FirstError::new();
    assert!(first.freeze(at_zero));
    assert_eq!(first.frozen().unwrap().bit, Some(BitOffset(0)));

    let mut second = FirstError::new();
    assert!(second.freeze(unlocated));
    assert_eq!(second.frozen().unwrap().bit, None);
    assert_ne!(first.frozen(), second.frozen());
}

#[test]
fn frozen_error_retains_the_complete_identity() {
    let frozen = base();
    let mut slot = FirstError::new();
    assert!(slot.freeze(frozen));
    let got = *slot.frozen().unwrap();
    assert_eq!(got.operation, Operation::Decode);
    assert_eq!(got.direction, Some(Direction::Decode));
    assert_eq!(got.stage, Stage::Decode);
    assert_eq!(got.phase, Phase::Precharge);
    assert_eq!(got.owner, "NAS.AuthenticationRequest");
    assert_eq!(got.use_site.root, "NAS.AuthenticationRequest");
    assert_eq!(got.use_site.path, "NAS.AuthenticationRequest.ies");
    assert_eq!(got.path, "ies[0].eapMessage");
    assert_eq!(got.rule, Some("R2"));
    assert_eq!(got.physical_ordinal, Some(0));
    assert_eq!(got.event_ordinal, Some(7));
    assert_eq!(got.row, Some(2));
    assert_eq!(got.test_ordinal, Some(1));
    assert_eq!(got.bit, Some(BitOffset(0)));
    assert_eq!(got.code, Code::ResourceExhausted);
    assert_eq!(got.dimension, Some(Dimension::EvaluationSteps));
    assert_eq!(got, frozen);
}

#[test]
fn every_identity_field_contributes_to_distinction() {
    let original = base();
    let variants: Vec<Diagnostic<'static>> = vec![
        Diagnostic {
            operation: Operation::Encode,
            direction: Some(Direction::Encode),
            stage: Stage::Encode,
            ..original
        },
        Diagnostic {
            direction: None,
            ..original
        },
        Diagnostic {
            direction: Some(Direction::Encode),
            ..original
        },
        Diagnostic {
            stage: Stage::Delegate,
            ..original
        },
        Diagnostic {
            phase: Phase::Execute,
            ..original
        },
        Diagnostic {
            owner: "NAS.AuthenticationReject",
            ..original
        },
        Diagnostic {
            use_site: UseSite {
                root: "NAS.AuthenticationReject",
                path: "NAS.AuthenticationReject.ies",
            },
            ..original
        },
        Diagnostic {
            use_site: UseSite {
                root: original.use_site.root,
                path: "NAS.AuthenticationRequest.eapMessage",
            },
            ..original
        },
        Diagnostic {
            path: "ies[1]",
            ..original
        },
        Diagnostic {
            rule: None,
            ..original
        },
        Diagnostic {
            physical_ordinal: Some(1),
            ..original
        },
        Diagnostic {
            physical_ordinal: None,
            ..original
        },
        Diagnostic {
            event_ordinal: Some(8),
            ..original
        },
        Diagnostic {
            event_ordinal: None,
            ..original
        },
        Diagnostic {
            row: Some(3),
            ..original
        },
        Diagnostic {
            test_ordinal: Some(2),
            ..original
        },
        Diagnostic {
            bit: Some(BitOffset(1)),
            ..original
        },
        Diagnostic {
            bit: None,
            ..original
        },
        Diagnostic {
            code: Code::TruncatedInput,
            ..original
        },
        Diagnostic {
            dimension: None,
            ..original
        },
        Diagnostic {
            dimension: Some(Dimension::InputOctetsConsumed),
            ..original
        },
    ];
    for (index, variant) in variants.iter().enumerate() {
        assert_ne!(&original, variant, "variant {index}");
    }
}

#[test]
fn same_coordinate_with_another_event_identity_is_not_merged() {
    let first = base();
    let mut later = base();
    later.event_ordinal = Some(8);
    later.physical_ordinal = Some(1);
    assert_eq!(first.bit, later.bit);
    assert_ne!(first, later);

    let mut slot = FirstError::new();
    assert!(slot.freeze(first));
    assert!(!slot.freeze(later));
    assert_eq!(slot.frozen(), Some(&first));
    assert_ne!(slot.frozen(), Some(&later));

    let second = Diagnostic {
        event_ordinal: Some(9),
        ..first
    };
    assert!(!slot.freeze(second));
    assert_eq!(slot.frozen(), Some(&first));
}

#[test]
fn the_first_error_is_never_replaced() {
    let first = base();
    let mut slot = FirstError::new();
    assert!(!slot.is_frozen());
    assert_eq!(slot.frozen(), None);
    assert!(slot.freeze(first));
    assert!(slot.is_frozen());

    let later_codes = [
        (Code::TruncatedInput, Some(BitOffset(1)), None),
        (
            Code::ArithmeticOverflow,
            None,
            Some(Dimension::PeakLiveBytes),
        ),
        (Code::InternalInvariantViolation, Some(BitOffset(0)), None),
        (Code::InvalidConditionState, Some(BitOffset(64)), None),
    ];
    for (code, bit, dimension) in later_codes {
        let later = Diagnostic {
            code,
            bit,
            dimension,
            event_ordinal: Some(99),
            ..first
        };
        assert!(!slot.freeze(later));
        assert_eq!(slot.frozen(), Some(&first));
    }
    assert!(!slot.freeze(first));
    assert_eq!(slot.frozen(), Some(&first));
}

#[test]
fn load_errors_have_no_direction_and_no_wire_coordinate() {
    let load = Diagnostic {
        operation: Operation::Load,
        direction: None,
        stage: Stage::Load,
        phase: Phase::Resolve,
        owner: "tests/fixtures/upstream/NAS/ies.proto",
        use_site: UseSite {
            root: "NAS",
            path: "NAS.ies",
        },
        path: "ies.fields[0]",
        rule: None,
        physical_ordinal: None,
        event_ordinal: Some(12),
        row: None,
        test_ordinal: None,
        bit: None,
        code: Code::InvalidSource,
        dimension: None,
    };
    assert_eq!(Operation::Load.direction(), None);
    assert_eq!(Operation::Decode.direction(), Some(Direction::Decode));
    assert_eq!(Operation::Encode.direction(), Some(Direction::Encode));
    assert_eq!(load.direction, None);
    assert_eq!(load.bit, None);

    let mut slot = FirstError::new();
    assert!(slot.freeze(load));
    assert_eq!(slot.frozen(), Some(&load));
}

#[test]
fn code_names_are_stable_and_unique() {
    let names: BTreeSet<&str> = Code::ALL.iter().map(|code| code.name()).collect();
    assert_eq!(names.len(), Code::ALL.len());
    assert_eq!(Code::InvalidSource.name(), "InvalidSource");
    assert_eq!(
        Code::UnsupportedRequiredConstruct.name(),
        "UnsupportedRequiredConstruct"
    );
    assert_eq!(Code::Unsupported.name(), "Unsupported");
    assert_eq!(Code::ResourceExhausted.name(), "ResourceExhausted");
    assert_eq!(
        Code::InternalInvariantViolation.name(),
        "InternalInvariantViolation"
    );
    assert_eq!(
        Code::DelegateContractViolation.name(),
        "DelegateContractViolation"
    );
}
