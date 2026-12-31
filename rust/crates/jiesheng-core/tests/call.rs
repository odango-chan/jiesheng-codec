//! Access, coverage and transaction behavior of one call state.
//!
//! Diagnostics stay inline on the allocation-free failure path.
#![allow(clippy::result_large_err)]
use jiesheng_core::budget::{Dimension, Limits};
use jiesheng_core::call::{CallStart, CallState, EventSite};
use jiesheng_core::error::{Code, Operation, Phase};
use jiesheng_core::wire::{BitPos, Region, Scalar, with_root};
use jiesheng_core::{BitOffset, UseSite};

const ROOT_BYTES: u64 = 4_096 + 128;

fn roomy() -> Limits {
    let mut limits = Limits::ZERO;
    for dimension in Dimension::ALL {
        limits.set(dimension, 1_000_000);
    }
    limits
}

fn region(start: u64, end: u64) -> Region {
    Region::new(BitPos(start), BitPos(end)).unwrap()
}

fn site(event: u64) -> EventSite<'static> {
    let mut site = EventSite::new(
        "NAS.Test",
        UseSite {
            root: "NAS.Test",
            path: "NAS.Test.message",
        },
        "field",
        Phase::Execute,
    );
    site.rule = Some("R1");
    site.physical_ordinal = Some(0);
    site.event_ordinal = Some(event);
    site.row = Some(0);
    site
}

fn start<'a>(operation: Operation, limits: Limits, staging: usize, cursor: u64) -> CallStart<'a> {
    let mut entry = site(1);
    entry.phase = Phase::Entry;
    CallStart {
        operation,
        limits,
        output_staging_octets: staging,
        cursor: BitPos(cursor),
        entry,
    }
}

#[test]
fn calls_own_independent_cursor_budget_coverage_and_staging() {
    let input = [0x12u8, 0x34];
    let limits = roomy();
    with_root(region(0, 16), |frame| {
        let mut first =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        let mut second =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        let _ = first.read_bits(frame, site(2), 8).unwrap();
        assert_eq!(first.cursor_pos(), BitPos(8));
        assert_eq!(second.cursor_pos(), BitPos(0));
        assert!(first.input_covered(0));
        assert!(!second.input_covered(0));
        assert_eq!(
            first.budget().usage().get(Dimension::InputOctetsConsumed),
            1
        );
        assert_eq!(
            second.budget().usage().get(Dimension::InputOctetsConsumed),
            0
        );

        let value = second.read_bits(frame, site(3), 8).unwrap();
        assert_eq!(value, 0x12);
        assert_eq!(second.cursor_pos(), BitPos(8));
        assert!(second.input_covered(0));
        assert_eq!(
            second.budget().usage().get(Dimension::InputOctetsConsumed),
            1
        );
        assert_eq!(first.budget().usage().get(Dimension::EvaluationSteps), 10);
        assert_eq!(second.budget().usage().get(Dimension::EvaluationSteps), 10);
    });
}

#[test]
fn same_cursor_and_paid_work_but_different_coverage_history() {
    let input = [0x12u8, 0x34];
    let limits = roomy()
        .with(Dimension::InputOctetsConsumed, 1)
        .with(Dimension::EvaluationSteps, 18);

    with_root(region(0, 16), |frame| {
        let mut first =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        assert_eq!(first.read_bits(frame, site(2), 8).unwrap(), 0x12);
        assert_eq!(first.cursor_pos(), BitPos(8));
        assert!(first.input_covered(0));
        assert!(!first.input_covered(1));
        let before = first.budget();
        let error = first.read_bits(frame, site(3), 8).unwrap_err();
        assert_eq!(error.code, Code::ResourceExhausted);
        assert_eq!(error.dimension, Some(Dimension::InputOctetsConsumed));
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(first.budget(), before);
        assert_eq!(first.cursor_pos(), BitPos(8));
        assert!(first.input_covered(0));
        assert!(!first.input_covered(1));
    });

    with_root(region(0, 16), |frame| {
        let mut second =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 8)).unwrap();
        assert_eq!(
            second
                .peek_scalar(frame, site(2), frame.relative(8), Scalar::unsigned(8))
                .unwrap(),
            0x34
        );
        assert_eq!(second.cursor_pos(), BitPos(8));
        assert!(!second.input_covered(0));
        assert!(second.input_covered(1));
        assert_eq!(
            second.budget().usage().get(Dimension::InputOctetsConsumed),
            1
        );
        assert_eq!(second.budget().usage().get(Dimension::EvaluationSteps), 10);
        assert_eq!(second.read_bits(frame, site(3), 8).unwrap(), 0x34);
        assert_eq!(second.cursor_pos(), BitPos(16));
        assert_eq!(
            second.budget().usage().get(Dimension::InputOctetsConsumed),
            1
        );
        assert_eq!(second.budget().usage().get(Dimension::EvaluationSteps), 18);
        assert!(second.frozen_error().is_none());
    });
}

#[test]
fn peek_then_repeated_read_charges_work_but_one_input_octet() {
    let input = [0x12u8, 0x34];
    let limits = roomy().with(Dimension::InputOctetsConsumed, 1);

    with_root(region(0, 16), |frame| {
        let mut call =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        assert_eq!(
            call.peek_scalar(frame, site(2), frame.relative(0), Scalar::unsigned(1))
                .unwrap(),
            0
        );
        assert_eq!(call.cursor_pos(), BitPos(0));
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 1);
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 3);
        assert_eq!(call.read_bits(frame, site(3), 1).unwrap(), 0);
        assert_eq!(call.cursor_pos(), BitPos(1));
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 1);
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 4);
        assert!(call.input_covered(0));
        assert!(!call.input_covered(1));
    });

    with_root(region(0, 16), |frame| {
        let mut call =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        assert_eq!(
            call.peek_scalar(frame, site(2), frame.relative(8), Scalar::unsigned(1))
                .unwrap(),
            0
        );
        assert!(call.input_covered(1));
        assert!(!call.input_covered(0));
        let before = call.budget();
        let error = call.read_bits(frame, site(3), 1).unwrap_err();
        assert_eq!(error.code, Code::ResourceExhausted);
        assert_eq!(error.dimension, Some(Dimension::InputOctetsConsumed));
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(call.budget(), before);
        assert_eq!(call.cursor_pos(), BitPos(0));
        assert!(!call.input_covered(0));
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 1);
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 3);
    });
}

#[test]
fn cross_byte_skip_and_partial_body_retry_keep_coverage() {
    let input = [0x12u8, 0x34, 0x56, 0x78];
    let limits = roomy().with(Dimension::InputOctetsConsumed, 3);
    with_root(region(0, 32), |frame| {
        let mut call =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        call.skip_bits(frame, site(2), 12).unwrap();
        assert_eq!(call.cursor_pos(), BitPos(12));
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 2);
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 14);
        assert!(call.input_covered(0));
        assert!(call.input_covered(1));
        assert!(!call.input_covered(2));

        let checkpoint = call.checkpoint();
        assert_eq!(call.read_bits(frame, site(3), 4).unwrap(), 4);
        assert_eq!(call.cursor_pos(), BitPos(16));
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 2);
        assert_eq!(call.read_bits(frame, site(4), 4).unwrap(), 5);
        assert_eq!(call.cursor_pos(), BitPos(20));
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 3);
        assert!(call.input_covered(2));
        let paid_steps = call.budget().usage().get(Dimension::EvaluationSteps);
        assert_eq!(paid_steps, 22);

        call.rollback(checkpoint).unwrap();
        assert_eq!(call.cursor_pos(), BitPos(12));
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 3);
        assert_eq!(
            call.budget().usage().get(Dimension::EvaluationSteps),
            paid_steps
        );
        assert!(call.input_covered(2));

        assert_eq!(call.read_bits(frame, site(5), 4).unwrap(), 4);
        assert_eq!(call.read_bits(frame, site(6), 4).unwrap(), 5);
        assert_eq!(call.cursor_pos(), BitPos(20));
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 3);
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 30);

        let before = call.budget();
        call.skip_bits(frame, site(7), 0).unwrap();
        assert_eq!(call.budget(), before);
        assert_eq!(call.cursor_pos(), BitPos(20));
    });
}

#[test]
fn child_region_propagates_its_returned_cursor_to_the_parent() {
    let input = [0x12u8, 0x34];
    let limits = roomy();
    with_root(region(0, 16), |frame| {
        let mut call =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        let value = call
            .with_child(frame, region(8, 16), site(2), |state, frame| {
                state.read_bits(frame, site(3), 4)
            })
            .unwrap();
        assert_eq!(value, 3);
        assert_eq!(call.cursor_pos(), BitPos(12));
        assert_eq!(call.read_bits(frame, site(4), 4).unwrap(), 4);
        assert_eq!(call.cursor_pos(), BitPos(16));
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 11);
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 1);
        assert_eq!(
            call.budget()
                .usage()
                .get(Dimension::CumulativeAllocatedBytes),
            ROOT_BYTES + 128
        );
        assert_eq!(
            call.budget().high_water().get(Dimension::MaxNestingDepth),
            2
        );
        assert_eq!(call.budget().live().get(Dimension::MaxNestingDepth), 1);
        assert!(call.input_covered(1));
        assert!(!call.input_covered(0));
    });
}

#[test]
fn atomic_group_is_precharged_once_and_independent_fields_pay_in_order() {
    // A tighter inner region rejects the whole 8-bit group before any debit.
    let input = [0xA3u8];
    with_root(region(0, 4), |frame| {
        let limits = roomy();
        let mut call =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        let before = call.budget();
        let error = call.read_bits(frame, site(2), 8).unwrap_err();
        assert_eq!(error.code, Code::OutOfRegion);
        assert_eq!(error.bit, Some(BitOffset(4)));
        assert_eq!(call.budget(), before);
        assert_eq!(call.cursor_pos(), BitPos(0));
        assert!(!call.input_covered(0));
    });
    with_root(region(0, 4), |frame| {
        let limits = roomy();
        let mut call =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        assert_eq!(call.read_bits(frame, site(2), 4).unwrap(), 0xA);
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 6);
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 1);
        let error = call.read_bits(frame, site(3), 4).unwrap_err();
        assert_eq!(error.code, Code::OutOfRegion);
        assert_eq!(error.bit, Some(BitOffset(4)));
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 6);
        assert_eq!(call.cursor_pos(), BitPos(4));
    });

    // All eight bits fit, but five steps are not enough for the single group
    // event. Two 4-bit fields can pay the first one only.
    with_root(region(0, 8), |frame| {
        let limits = roomy().with(Dimension::EvaluationSteps, 6);
        let mut call =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        let before = call.budget();
        let error = call.read_bits(frame, site(2), 8).unwrap_err();
        assert_eq!(error.code, Code::ResourceExhausted);
        assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(call.budget(), before);
        assert_eq!(call.cursor_pos(), BitPos(0));
        assert!(!call.input_covered(0));
    });
    with_root(region(0, 8), |frame| {
        let limits = roomy().with(Dimension::EvaluationSteps, 6);
        let mut call =
            CallState::new(frame, &input, start(Operation::Decode, limits, 0, 0)).unwrap();
        assert_eq!(call.read_bits(frame, site(2), 4).unwrap(), 0xA);
        let before = call.budget();
        let error = call.read_bits(frame, site(3), 4).unwrap_err();
        assert_eq!(error.code, Code::ResourceExhausted);
        assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
        assert_eq!(error.bit, Some(BitOffset(4)));
        assert_eq!(call.budget(), before);
        assert_eq!(call.cursor_pos(), BitPos(4));
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 6);
        assert_eq!(call.budget().usage().get(Dimension::InputOctetsConsumed), 1);
        assert!(call.input_covered(0));
    });

    // The same distinction on output: one group event versus two fields.
    let empty: [u8; 0] = [];
    with_root(region(0, 4), |frame| {
        let limits = roomy();
        let mut call =
            CallState::new(frame, &empty, start(Operation::Encode, limits, 1, 0)).unwrap();
        let before = call.budget();
        let error = call
            .write_bits(frame, site(2), frame.relative(0), 8, 0xA3)
            .unwrap_err();
        assert_eq!(error.code, Code::OutOfRegion);
        assert_eq!(error.bit, Some(BitOffset(4)));
        assert_eq!(call.budget(), before);
        assert_eq!(call.staged_output(), &[0]);
        assert_eq!(call.ownership_masks(), &[0]);
        assert_eq!(call.output_extent_bits(), 0);
        assert!(!call.output_covered(0));
    });
    with_root(region(0, 8), |frame| {
        let limits = roomy().with(Dimension::EvaluationSteps, 6);
        let mut call =
            CallState::new(frame, &empty, start(Operation::Encode, limits, 2, 0)).unwrap();
        assert!(
            call.write_bits(frame, site(2), frame.relative(0), 4, 0xA)
                .is_ok()
        );
        assert_eq!(call.staged_output(), &[0xA0, 0]);
        assert_eq!(call.ownership_masks(), &[0xF0, 0]);
        assert_eq!(call.output_extent_bits(), 4);
        assert!(call.output_covered(0));
        assert!(!call.output_covered(1));
        let before = call.budget();
        let error = call
            .write_bits(frame, site(3), frame.relative(4), 4, 3)
            .unwrap_err();
        assert_eq!(error.code, Code::ResourceExhausted);
        assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
        assert_eq!(error.bit, Some(BitOffset(4)));
        assert_eq!(call.budget(), before);
        assert_eq!(call.staged_output(), &[0xA0, 0]);
        assert_eq!(call.ownership_masks(), &[0xF0, 0]);
        assert_eq!(call.output_extent_bits(), 4);
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 6);
        assert_eq!(call.budget().usage().get(Dimension::OutputOctetsWritten), 1);
    });
    with_root(region(0, 8), |frame| {
        let limits = roomy()
            .with(Dimension::EvaluationSteps, 6)
            .with(Dimension::OutputOctetsWritten, 1);
        let mut call =
            CallState::new(frame, &empty, start(Operation::Encode, limits, 2, 0)).unwrap();
        let before = call.budget();
        let error = call
            .write_bits(frame, site(2), frame.relative(0), 8, 0xA3)
            .unwrap_err();
        assert_eq!(error.code, Code::ResourceExhausted);
        assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
        assert_eq!(error.bit, Some(BitOffset(0)));
        assert_eq!(call.budget(), before);
        assert_eq!(call.staged_output(), &[0, 0]);
        assert_eq!(call.ownership_masks(), &[0, 0]);
        assert_eq!(call.output_extent_bits(), 0);
        assert!(!call.output_covered(0));
    });
}

#[test]
fn nested_child_success_is_reverted_when_the_parent_fails() {
    let empty: [u8; 0] = [];
    let output_limit = 2;
    let limits = roomy()
        .with(Dimension::EvaluationSteps, 12)
        .with(Dimension::OutputOctetsWritten, output_limit)
        .with(Dimension::MaxNestingDepth, 3)
        .with(Dimension::CumulativeAllocatedBytes, ROOT_BYTES + 256)
        .with(Dimension::PeakLiveBytes, ROOT_BYTES + 256);

    with_root(region(0, 16), |frame| {
        let mut call =
            CallState::new(frame, &empty, start(Operation::Encode, limits, 2, 0)).unwrap();
        let error = call
            .with_child(frame, region(0, 16), site(2), |state, frame| {
                state.with_child(frame, region(0, 8), site(3), |state, frame| {
                    state.write_bits(frame, site(4), frame.relative(0), 8, 0xAB)
                })?;
                state.write_bits(frame, site(5), frame.relative(8), 8, 0xCD)
            })
            .unwrap_err();
        assert_eq!(error.code, Code::ResourceExhausted);
        assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(error.operation, Operation::Encode);
        assert_eq!(error.event_ordinal, Some(5));

        let budget = call.budget();
        assert_eq!(budget.usage().get(Dimension::EvaluationSteps), 12);
        assert_eq!(budget.usage().get(Dimension::OutputOctetsWritten), 1);
        assert_eq!(
            budget.usage().get(Dimension::CumulativeAllocatedBytes),
            ROOT_BYTES + 256
        );
        assert_eq!(budget.holds().get(Dimension::PeakLiveBytes), 0);
        assert_eq!(budget.live().get(Dimension::MaxNestingDepth), 1);
        assert_eq!(budget.live().get(Dimension::PeakLiveBytes), ROOT_BYTES);
        assert_eq!(budget.high_water().get(Dimension::MaxNestingDepth), 3);
        assert_eq!(
            budget.high_water().get(Dimension::PeakLiveBytes),
            ROOT_BYTES + 256
        );

        assert_eq!(call.cursor_pos(), BitPos(0));
        assert_eq!(call.staged_output(), &[0, 0]);
        assert_eq!(call.ownership_masks(), &[0, 0]);
        assert_eq!(call.output_extent_bits(), 0);
        assert!(call.output_covered(0));
        assert!(!call.output_covered(1));
        assert!(!call.input_covered(0));
        assert_eq!(call.frozen_error(), Some(&error));

        let before = call.budget();
        assert_eq!(call.read_bits(frame, site(6), 1), Err(error));
        assert_eq!(call.budget(), before);
        let before = call.budget();
        assert_eq!(call.commit(), Err(error));
        assert_eq!(call.budget(), before);
        assert!(!call.is_committed());
        assert_eq!(call.published_output(), None);
    });
}

#[test]
fn parent_occupancy_reduces_a_sibling_call_allowance() {
    let empty: [u8; 0] = [];
    // Root live is ROOT_BYTES. A child call needs 128 more live bytes.
    let tight = roomy().with(Dimension::PeakLiveBytes, ROOT_BYTES + 128);
    with_root(region(0, 16), |frame| {
        let mut call =
            CallState::new(frame, &empty, start(Operation::Encode, tight, 0, 0)).unwrap();
        let error = call
            .with_child(frame, region(0, 16), site(2), |state, frame| {
                state.with_child(frame, region(0, 8), site(3), |_, _| Ok(()))
            })
            .unwrap_err();
        assert_eq!(error.code, Code::ResourceExhausted);
        assert_eq!(error.dimension, Some(Dimension::PeakLiveBytes));
        assert_eq!(error.bit, None);
        assert_eq!(
            call.budget().live().get(Dimension::PeakLiveBytes),
            ROOT_BYTES
        );
        assert_eq!(
            call.budget().high_water().get(Dimension::PeakLiveBytes),
            ROOT_BYTES + 128
        );
    });

    // Without the active parent child, the same root can afford one child.
    with_root(region(0, 16), |frame| {
        let mut call =
            CallState::new(frame, &empty, start(Operation::Encode, tight, 0, 0)).unwrap();
        call.with_child(frame, region(0, 8), site(2), |_, _| Ok(()))
            .unwrap();
        assert_eq!(
            call.budget().live().get(Dimension::PeakLiveBytes),
            ROOT_BYTES
        );
        assert_eq!(
            call.budget().high_water().get(Dimension::PeakLiveBytes),
            ROOT_BYTES + 128
        );
        call.commit().unwrap();
        assert!(call.is_committed());
    });
}

#[test]
fn private_writer_short_after_reservation_changes_nothing() {
    let empty: [u8; 0] = [];
    let limits = roomy().with(Dimension::OutputOctetsWritten, 16);
    with_root(region(0, 16), |frame| {
        let mut call =
            CallState::new(frame, &empty, start(Operation::Encode, limits, 1, 0)).unwrap();
        let before = call.budget();
        let error = call
            .write_bits(frame, site(2), frame.relative(8), 8, 0xAB)
            .unwrap_err();
        assert_eq!(error.code, Code::InternalInvariantViolation);
        assert_eq!(error.bit, Some(BitOffset(8)));
        assert_eq!(call.budget(), before);
        assert_eq!(call.staged_output(), &[0]);
        assert_eq!(call.ownership_masks(), &[0]);
        assert_eq!(call.output_extent_bits(), 0);
        assert!(!call.output_covered(0));
        assert_eq!(call.commit(), Err(error));
        assert_eq!(call.published_output(), None);
    });
}

#[test]
fn commit_is_explicit_and_failure_publishes_nothing() {
    let empty: [u8; 0] = [];
    let limits = roomy().with(Dimension::OutputOctetsWritten, 1);
    with_root(region(0, 8), |frame| {
        let mut call =
            CallState::new(frame, &empty, start(Operation::Encode, limits, 1, 0)).unwrap();
        assert!(call.published_output().is_none());
        let checkpoint = call.checkpoint();
        call.write_bits(frame, site(2), frame.relative(0), 8, 0xA3)
            .unwrap();
        assert_eq!(call.staged_output(), &[0xA3]);
        assert_eq!(call.ownership_masks(), &[0xFF]);
        assert_eq!(call.output_extent_bits(), 8);
        assert!(call.published_output().is_none());
        call.rollback(checkpoint).unwrap();
        assert_eq!(call.staged_output(), &[0]);
        assert_eq!(call.ownership_masks(), &[0]);
        assert_eq!(call.output_extent_bits(), 0);
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 10);
        assert_eq!(call.budget().usage().get(Dimension::OutputOctetsWritten), 1);
        assert!(call.output_covered(0));
        call.commit().unwrap();
        assert_eq!(call.published_output(), Some(&[][..]));
        assert_eq!(call.budget().live().get(Dimension::PeakLiveBytes), 0);
        assert_eq!(
            call.budget().high_water().get(Dimension::PeakLiveBytes),
            ROOT_BYTES
        );
        assert_eq!(call.budget().holds().get(Dimension::PeakLiveBytes), 0);
    });

    with_root(region(0, 8), |frame| {
        let mut call =
            CallState::new(frame, &empty, start(Operation::Encode, limits, 1, 0)).unwrap();
        call.write_bits(frame, site(2), frame.relative(0), 8, 0xA3)
            .unwrap();
        call.commit().unwrap();
        assert_eq!(call.published_output(), Some(&[0xA3u8][..]));
        assert_eq!(call.ownership_masks(), &[0xFF]);
    });
}

#[test]
fn first_denial_requests_no_new_storage_and_changes_nothing() {
    let input = [0xA3u8];
    let limits = roomy().with(Dimension::EvaluationSteps, 6);
    with_root(region(0, 8), |frame| {
        let mut call =
            CallState::new(frame, &input, start(Operation::Decode, limits, 2, 0)).unwrap();
        assert_eq!(call.read_bits(frame, site(2), 4).unwrap(), 0xA);
        let before = call.budget();
        let capacity = call.staged_capacity();
        let undo_len = call.undo_len();
        let undo_capacity = call.undo_capacity();
        let pointer = call.staged_output().as_ptr();
        let error = call.read_bits(frame, site(3), 4).unwrap_err();
        assert_eq!(error.code, Code::ResourceExhausted);
        assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
        assert_eq!(call.budget(), before);
        assert_eq!(call.staged_capacity(), capacity);
        assert_eq!(call.undo_len(), undo_len);
        assert_eq!(call.undo_capacity(), undo_capacity);
        assert_eq!(call.staged_output().as_ptr(), pointer);
        assert_eq!(call.staged_output(), &[0, 0]);
        assert_eq!(call.ownership_masks(), &[0, 0]);
        assert_eq!(call.cursor_pos(), BitPos(4));
        assert!(call.input_covered(0));
        assert!(!call.output_covered(0));
        assert_eq!(call.undo_len(), 0);
    });
}

#[test]
fn allocation_failure_returns_before_any_call_state_exists() {
    let input = [0xA3u8];
    let limits = roomy();
    with_root(region(0, 8), |frame| {
        let result = CallState::new(
            frame,
            &input,
            start(Operation::Decode, limits, usize::MAX, 0),
        );
        let error = result.err().unwrap();
        assert_eq!(error.code, Code::InternalInvariantViolation);
        assert_eq!(error.bit, None);
        assert_eq!(error.phase, Phase::Entry);
        assert_eq!(error.operation, Operation::Decode);
    });
}
