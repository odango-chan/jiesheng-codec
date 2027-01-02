//! Value, presence, knowledge, checked assertion and fact isolation tests.
//!
//! Diagnostics stay inline on the allocation-free failure path.
#![allow(clippy::result_large_err)]
use jiesheng_core::budget::{Dimension, Limits};
use jiesheng_core::call::{CallStart, CallState, EventSite};
use jiesheng_core::error::{Code, Operation, Phase};
use jiesheng_core::value::{
    BranchId, CheckedAssertion, CheckedStore, Contradiction, EnumId, FactEnvironment, FactId,
    FactKey, FactNamespace, FieldId, FieldMap, InstancePath, Knowledge, MessageId, OneOfId,
    Presence, RuleId, UseId, Value, ValueOrigin, ValueSlot, ValueSlotKey, ValueStore,
};
use jiesheng_core::wire::{BitPos, Region, with_root};
use jiesheng_core::{BitOffset, UseSite};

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
    site
}

fn start<'a>(limits: Limits, staging: usize) -> CallStart<'a> {
    let mut entry = site(1);
    entry.phase = Phase::Entry;
    CallStart {
        operation: Operation::Encode,
        limits,
        output_staging_octets: staging,
        cursor: BitPos(0),
        entry,
    }
}

fn value_slot(field: u32, use_id: u32, instance: InstancePath, value: Value) -> ValueSlot {
    let field = FieldId(field);
    let use_id = UseId(use_id);
    let key = ValueSlotKey::new(field, use_id, instance);
    ValueSlot::new(
        key,
        Presence::Present(value),
        ValueOrigin {
            use_id,
            field,
            rule: Some(RuleId(3)),
            physical_ordinal: Some(2),
            event_ordinal: Some(8),
        },
    )
}

#[test]
fn presence_distinguishes_absence_zero_false_and_empty_values() {
    let absent: Presence<Value> = Presence::Absent;
    let zero = Presence::Present(Value::uint(8, 0).unwrap());
    let false_value = Presence::Present(Value::boolean(false));
    let empty_bytes = Presence::Present(Value::bytes_value(Vec::new()));
    let empty_message = Presence::Present(Value::message(MessageId(1), FieldMap::new()));
    let cases = [
        absent.clone(),
        zero.clone(),
        false_value.clone(),
        empty_bytes,
        empty_message,
    ];
    for (i, left) in cases.iter().enumerate() {
        for (j, right) in cases.iter().enumerate() {
            if i == j {
                assert_eq!(left, right);
            } else {
                assert_ne!(left, right, "cases {i} and {j} must stay distinct");
            }
        }
    }
    assert!(!absent.is_present());
    assert!(zero.is_present());
    assert_eq!(zero.as_option(), Some(&Value::UInt { width: 8, value: 0 }));
    assert_eq!(
        Presence::Present(2u8).map(|value| value + 1),
        Presence::Present(3u8)
    );
    assert_eq!(Presence::<u8>::Absent.into_option(), None);
    assert_eq!(Presence::<u8>::Present(0).into_option(), Some(0));

    let mut fields = FieldMap::new();
    fields.insert(FieldId(1), false_value.clone());
    assert_eq!(fields.get(FieldId(1)), Some(&false_value));
    assert_eq!(fields.get(FieldId(2)), None);
    assert_eq!(
        fields.insert(FieldId(1), zero),
        Some(false_value),
        "field keys are unique"
    );
    assert_eq!(fields.len(), 1);
}

#[test]
fn knowledge_states_are_not_coerced_to_absence_or_false() {
    let known_false: Knowledge<Value> = Knowledge::Known(Value::boolean(false));
    let absent: Knowledge<Value> = Knowledge::KnownAbsent;
    let not_yet = Knowledge::<Value>::NotYetAvailable;
    let contradictory: Knowledge<Value> = Knowledge::Contradictory(Contradiction(9));
    let cases = [known_false, absent, not_yet, contradictory];
    for (i, left) in cases.iter().enumerate() {
        for (j, right) in cases.iter().enumerate() {
            if i == j {
                assert_eq!(left, right);
            } else {
                assert_ne!(left, right);
            }
        }
    }
    assert!(cases[0].is_known());
    assert_eq!(cases[0].known(), Some(&Value::boolean(false)));
    assert!(!cases[0].is_known_absent());
    assert!(cases[1].is_known_absent());
    assert!(cases[2].is_not_yet_available());
    assert!(!cases[2].is_known_absent());
    assert!(cases[3].is_contradictory());
    assert!(!cases[3].is_not_yet_available());
}

#[test]
fn value_shapes_enforce_width_range_and_bit_invariants() {
    assert!(Value::uint(0, 0).is_none());
    assert!(Value::uint(65, 0).is_none());
    assert_eq!(
        Value::uint(8, 255),
        Some(Value::UInt {
            width: 8,
            value: 255
        })
    );
    assert!(Value::uint(8, 256).is_none());
    assert!(Value::uint(64, u64::MAX).is_some());

    assert!(Value::sint(0, 0).is_none());
    assert!(Value::sint(65, 0).is_none());
    assert!(Value::sint(8, 127).is_some());
    assert!(Value::sint(8, -128).is_some());
    assert!(Value::sint(8, 128).is_none());
    assert!(Value::sint(8, -129).is_none());
    assert!(Value::sint(64, i64::MIN).is_some());

    let bits = Value::bits(5, vec![0xF8]).unwrap();
    assert_eq!(
        bits,
        Value::Bits {
            length: 5,
            bytes: vec![0xF8]
        }
    );
    assert!(Value::bits(5, vec![0xFF]).is_none());
    assert!(Value::bits(5, vec![0xF8, 0]).is_none());
    assert!(Value::bits(8, vec![0xA3]).is_some());
    assert!(Value::bits(0, Vec::new()).is_some());

    assert_ne!(
        Value::enum_number(EnumId(1), -1),
        Value::enum_number(EnumId(2), -1)
    );
    assert_ne!(
        Value::one_of(OneOfId(1), BranchId(1), Value::bytes_value(Vec::new())),
        Value::one_of(OneOfId(1), BranchId(2), Value::bytes_value(Vec::new()))
    );
    assert_ne!(
        Value::repeated(FieldId(1), Vec::new()),
        Value::repeated(FieldId(2), Vec::new())
    );
    assert_ne!(
        Value::message(MessageId(1), FieldMap::new()),
        Value::message(MessageId(2), FieldMap::new())
    );
    assert_ne!(
        Value::message(MessageId(1), FieldMap::new()),
        Value::bytes_value(Vec::new())
    );
}

#[test]
fn checked_assertions_are_a_separate_algebra_and_store() {
    let key = ValueSlotKey::root(FieldId(1), UseId(1));
    let mut values = ValueStore::new();
    values
        .insert(ValueSlot::new(
            key.clone(),
            Presence::Present(Value::uint(8, 0).unwrap()),
            ValueOrigin::new(UseId(1), FieldId(1)),
        ))
        .unwrap();
    let mut checked = CheckedStore::new();
    assert!(checked.is_empty());
    assert_eq!(checked.get(&key), None, "a zero value makes no assertion");

    let zero_assertion = CheckedAssertion::uint(8, 0).unwrap();
    checked.insert(key.clone(), zero_assertion.clone()).unwrap();
    assert_eq!(checked.get(&key), Some(&zero_assertion));
    assert_eq!(checked.len(), 1);
    assert_eq!(
        checked.insert(key.clone(), CheckedAssertion::boolean(false)),
        Err(jiesheng_core::value::SlotConflict { key: key.clone() })
    );
    assert_eq!(checked.get(&key), Some(&zero_assertion));

    let empty = ValueSlotKey::root(FieldId(2), UseId(1));
    checked
        .insert(empty.clone(), CheckedAssertion::bytes_value(Vec::new()))
        .unwrap();
    assert_eq!(
        checked.get(&empty),
        Some(&CheckedAssertion::Bytes(Vec::new()))
    );
    assert!(CheckedAssertion::uint(8, 256).is_none());
    assert!(CheckedAssertion::bits(5, vec![0xFF]).is_none());
    assert!(CheckedAssertion::sint(8, 128).is_none());

    let mut message_fields = std::collections::BTreeMap::new();
    message_fields.insert(FieldId(9), zero_assertion.clone());
    assert_eq!(
        CheckedAssertion::message(MessageId(3), message_fields),
        CheckedAssertion::Message {
            message_id: MessageId(3),
            fields: {
                let mut fields = std::collections::BTreeMap::new();
                fields.insert(FieldId(9), zero_assertion);
                fields
            },
        }
    );
}

#[test]
fn value_slots_separate_field_use_instance_and_invocation() {
    let field = FieldId(1);
    let root = InstancePath::root();
    let nested_zero = root.child(FieldId(7), 0);
    let nested_one = root.child(FieldId(7), 1);
    let mut store = ValueStore::new();
    store
        .insert(value_slot(1, 1, root.clone(), Value::boolean(false)))
        .unwrap();
    store
        .insert(value_slot(1, 2, root.clone(), Value::uint(8, 0).unwrap()))
        .unwrap();
    store
        .insert(value_slot(
            1,
            1,
            nested_zero.clone(),
            Value::bytes_value(Vec::new()),
        ))
        .unwrap();
    store
        .insert(value_slot(
            1,
            1,
            nested_one.clone(),
            Value::uint(8, 1).unwrap(),
        ))
        .unwrap();
    assert_eq!(store.len(), 4);
    let root_use1 = ValueSlotKey::new(field, UseId(1), root.clone());
    let root_use2 = ValueSlotKey::new(field, UseId(2), root);
    let child_use1 = ValueSlotKey::new(field, UseId(1), nested_zero);
    let child_use2 = ValueSlotKey::new(field, UseId(1), nested_one);
    assert_eq!(
        store.get(&root_use1).unwrap().presence,
        Presence::Present(Value::boolean(false))
    );
    assert_eq!(
        store.get(&root_use2).unwrap().presence,
        Presence::Present(Value::uint(8, 0).unwrap())
    );
    assert_eq!(
        store.get(&child_use1).unwrap().presence,
        Presence::Present(Value::bytes_value(Vec::new()))
    );
    assert_eq!(
        store.get(&child_use2).unwrap().presence,
        Presence::Present(Value::uint(8, 1).unwrap())
    );
    let origin = store.get(&root_use1).unwrap().origin;
    assert_eq!(origin.use_id, UseId(1));
    assert_eq!(origin.field, FieldId(1));
    assert_eq!(origin.rule, Some(RuleId(3)));
    assert_eq!(origin.physical_ordinal, Some(2));
    assert_eq!(origin.event_ordinal, Some(8));
    assert_ne!(child_use1.instance, child_use2.instance);
    assert_ne!(root_use1, root_use2);
    assert_ne!(root_use1, child_use1);

    assert_eq!(
        store.insert(value_slot(1, 1, InstancePath::root(), Value::boolean(true))),
        Err(jiesheng_core::value::SlotConflict {
            key: ValueSlotKey::new(field, UseId(1), InstancePath::root())
        })
    );
    assert_eq!(store.len(), 4);
    assert_eq!(
        store.get(&root_use1).unwrap().presence,
        Presence::Present(Value::boolean(false))
    );

    let mut other = ValueStore::new();
    let same_key = ValueSlotKey::root(FieldId(1), UseId(1));
    other
        .insert(ValueSlot::new(
            same_key.clone(),
            Presence::Present(Value::boolean(true)),
            ValueOrigin::new(UseId(1), FieldId(1)),
        ))
        .unwrap();
    let mark = store.mark();
    store
        .insert(value_slot(
            2,
            1,
            InstancePath::root(),
            Value::bytes_value(vec![9]),
        ))
        .unwrap();
    assert_eq!(store.len(), 5);
    assert!(store.rollback(mark));
    assert_eq!(store.len(), 4);
    assert!(!store.rollback(usize::MAX));
    assert_eq!(
        other.get(&same_key).unwrap().presence,
        Presence::Present(Value::boolean(true))
    );
    assert_eq!(other.len(), 1);
}

#[test]
fn facts_are_unique_by_namespace_fact_and_instance() {
    let fact = FactId(1);
    let static_key = FactKey::root(FactNamespace::StaticLoad, fact);
    let message_key = FactKey::root(FactNamespace::ProtocolMessage, fact);
    let lexical_key = FactKey::new(
        FactNamespace::LexicalScope,
        fact,
        InstancePath::root().child(FieldId(2), 0),
    );
    let sibling_key = FactKey::new(
        FactNamespace::LexicalScope,
        fact,
        InstancePath::root().child(FieldId(2), 1),
    );
    let mut environment = FactEnvironment::new();
    assert_eq!(environment.lookup(&static_key), Knowledge::NotYetAvailable);
    environment
        .observe(static_key.clone(), Knowledge::Known(Value::boolean(false)))
        .unwrap();
    environment
        .observe(message_key.clone(), Knowledge::Known(Value::boolean(true)))
        .unwrap();
    environment
        .observe(lexical_key.clone(), Knowledge::KnownAbsent)
        .unwrap();
    environment
        .observe(
            sibling_key.clone(),
            Knowledge::Known(Value::uint(8, 0).unwrap()),
        )
        .unwrap();
    assert_eq!(environment.len(), 4);
    assert_eq!(
        environment.lookup(&static_key),
        Knowledge::Known(Value::boolean(false))
    );
    assert_eq!(
        environment.lookup(&message_key),
        Knowledge::Known(Value::boolean(true))
    );
    assert_eq!(environment.lookup(&lexical_key), Knowledge::KnownAbsent);
    assert_eq!(
        environment.lookup(&sibling_key),
        Knowledge::Known(Value::uint(8, 0).unwrap())
    );
    assert_eq!(
        environment.observe(static_key.clone(), Knowledge::Known(Value::boolean(false))),
        Ok(())
    );

    let conflict = environment
        .observe(static_key.clone(), Knowledge::Known(Value::boolean(true)))
        .unwrap_err();
    assert_eq!(conflict.previous, Knowledge::Known(Value::boolean(false)));
    assert_eq!(conflict.incoming, Knowledge::Known(Value::boolean(true)));
    assert_eq!(
        environment.lookup(&static_key),
        Knowledge::Contradictory(Contradiction(1))
    );
    assert!(
        environment
            .observe(static_key.clone(), Knowledge::Known(Value::boolean(false)))
            .is_err()
    );
    assert_eq!(
        environment.lookup(&static_key),
        Knowledge::Contradictory(Contradiction(1))
    );

    let absent_key = FactKey::root(FactNamespace::StaticLoad, FactId(2));
    environment
        .observe(absent_key.clone(), Knowledge::Known(Value::boolean(false)))
        .unwrap();
    assert!(
        environment
            .observe(absent_key.clone(), Knowledge::KnownAbsent)
            .is_err()
    );
    assert!(environment.lookup(&absent_key).is_contradictory());

    let later_key = FactKey::root(FactNamespace::ProtocolMessage, FactId(3));
    environment
        .observe(later_key.clone(), Knowledge::NotYetAvailable)
        .unwrap();
    assert_eq!(environment.lookup(&later_key), Knowledge::NotYetAvailable);
    environment
        .observe(
            later_key.clone(),
            Knowledge::Known(Value::uint(8, 7).unwrap()),
        )
        .unwrap();
    environment
        .observe(later_key.clone(), Knowledge::NotYetAvailable)
        .unwrap();
    assert_eq!(
        environment.lookup(&later_key),
        Knowledge::Known(Value::uint(8, 7).unwrap())
    );

    let mark = environment.mark();
    assert!(
        environment
            .observe(
                later_key.clone(),
                Knowledge::Known(Value::uint(8, 8).unwrap())
            )
            .is_err()
    );
    assert!(environment.lookup(&later_key).is_contradictory());
    assert!(environment.rollback(mark));
    assert_eq!(
        environment.lookup(&later_key),
        Knowledge::Known(Value::uint(8, 7).unwrap())
    );
    assert!(environment.rollback(0));
    assert_eq!(environment.lookup(&later_key), Knowledge::NotYetAvailable);
    assert_eq!(environment.len(), 0);
}

#[test]
fn values_checked_and_facts_roll_back_together_with_masks_and_cursor() {
    let empty: [u8; 0] = [];
    let limits = roomy().with(Dimension::OutputOctetsWritten, 1);
    with_root(region(0, 8), |frame| {
        let mut call = CallState::new(frame, &empty, start(limits, 1)).unwrap();
        let root_key = ValueSlotKey::root(FieldId(1), UseId(1));
        call.values_mut()
            .insert(ValueSlot::new(
                root_key.clone(),
                Presence::Present(Value::boolean(false)),
                ValueOrigin::new(UseId(1), FieldId(1)),
            ))
            .unwrap();
        let checked_key = ValueSlotKey::root(FieldId(1), UseId(1));
        call.checked_mut()
            .insert(checked_key.clone(), CheckedAssertion::uint(8, 0).unwrap())
            .unwrap();
        let root_fact = FactKey::root(FactNamespace::StaticLoad, FactId(1));
        call.facts_mut()
            .observe(root_fact.clone(), Knowledge::Known(Value::boolean(false)))
            .unwrap();

        let checkpoint = call.checkpoint();
        let child_key = ValueSlotKey::new(
            FieldId(1),
            UseId(1),
            InstancePath::root().child(FieldId(4), 3),
        );
        call.values_mut()
            .insert(ValueSlot::new(
                child_key.clone(),
                Presence::Present(Value::bytes_value(Vec::new())),
                ValueOrigin::new(UseId(1), FieldId(1)),
            ))
            .unwrap();
        call.checked_mut()
            .insert(child_key.clone(), CheckedAssertion::bytes_value(Vec::new()))
            .unwrap();
        call.facts_mut()
            .observe(
                FactKey::root(FactNamespace::LexicalScope, FactId(2)),
                Knowledge::KnownAbsent,
            )
            .unwrap();
        call.write_bits(frame, site(2), frame.relative(0), 8, 0xAB)
            .unwrap();
        assert_eq!(call.staged_output(), &[0xAB]);
        assert_eq!(call.output_extent_bits(), 8);

        call.rollback(checkpoint).unwrap();
        assert_eq!(call.values().len(), 1);
        assert!(call.values().get(&root_key).is_some());
        assert!(call.values().get(&child_key).is_none());
        assert_eq!(call.checked().len(), 1);
        assert_eq!(
            call.checked().get(&checked_key),
            Some(&CheckedAssertion::uint(8, 0).unwrap())
        );
        assert!(call.checked().get(&child_key).is_none());
        assert_eq!(call.facts().len(), 1);
        assert_eq!(
            call.facts().lookup(&root_fact),
            Knowledge::Known(Value::boolean(false))
        );
        assert_eq!(
            call.facts()
                .lookup(&FactKey::root(FactNamespace::LexicalScope, FactId(2))),
            Knowledge::NotYetAvailable
        );
        assert_eq!(call.staged_output(), &[0]);
        assert_eq!(call.ownership_masks(), &[0]);
        assert_eq!(call.output_extent_bits(), 0);
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 10);
        assert_eq!(call.budget().usage().get(Dimension::OutputOctetsWritten), 1);
        assert!(call.output_covered(0));
        call.commit().unwrap();
        assert_eq!(call.published_output(), Some(&[][..]));
    });
}

#[test]
fn child_success_then_parent_failure_restores_child_values_and_facts() {
    let empty: [u8; 0] = [];
    let limits = roomy()
        .with(Dimension::EvaluationSteps, 4)
        .with(Dimension::OutputOctetsWritten, 1);
    with_root(region(0, 16), |frame| {
        let mut call = CallState::new(frame, &empty, start(limits, 1)).unwrap();
        let root_key = ValueSlotKey::root(FieldId(1), UseId(1));
        call.values_mut()
            .insert(ValueSlot::new(
                root_key.clone(),
                Presence::Present(Value::boolean(false)),
                ValueOrigin::new(UseId(1), FieldId(1)),
            ))
            .unwrap();
        let root_fact = FactKey::root(FactNamespace::StaticLoad, FactId(1));
        call.facts_mut()
            .observe(root_fact.clone(), Knowledge::Known(Value::boolean(false)))
            .unwrap();
        call.checked_mut()
            .insert(root_key.clone(), CheckedAssertion::uint(8, 0).unwrap())
            .unwrap();

        let error = call
            .with_child(frame, region(0, 16), site(2), |state, frame| {
                state.with_child(frame, region(0, 8), site(3), |state, _frame| {
                    let child_key = ValueSlotKey::new(
                        FieldId(1),
                        UseId(1),
                        InstancePath::root().child(FieldId(5), 0),
                    );
                    state
                        .values_mut()
                        .insert(ValueSlot::new(
                            child_key.clone(),
                            Presence::Present(Value::uint(8, 0).unwrap()),
                            ValueOrigin::new(UseId(1), FieldId(1)),
                        ))
                        .unwrap();
                    state
                        .checked_mut()
                        .insert(child_key, CheckedAssertion::uint(8, 0).unwrap())
                        .unwrap();
                    state
                        .facts_mut()
                        .observe(
                            FactKey::root(FactNamespace::LexicalScope, FactId(9)),
                            Knowledge::Known(Value::bytes_value(Vec::new())),
                        )
                        .unwrap();
                    Ok(())
                })?;
                state.write_bits(frame, site(5), frame.relative(0), 4, 0xA)
            })
            .unwrap_err();
        assert_eq!(error.code, Code::ResourceExhausted);
        assert_eq!(error.dimension, Some(Dimension::EvaluationSteps));
        assert_eq!(error.bit, Some(BitOffset(0)));

        assert_eq!(call.values().len(), 1);
        assert!(call.values().get(&root_key).is_some());
        assert_eq!(call.checked().len(), 1);
        assert_eq!(
            call.checked().get(&root_key),
            Some(&CheckedAssertion::uint(8, 0).unwrap())
        );
        assert_eq!(call.facts().len(), 1);
        assert_eq!(
            call.facts().lookup(&root_fact),
            Knowledge::Known(Value::boolean(false))
        );
        assert_eq!(
            call.facts()
                .lookup(&FactKey::root(FactNamespace::LexicalScope, FactId(9))),
            Knowledge::NotYetAvailable
        );
        assert_eq!(call.staged_output(), &[0]);
        assert_eq!(call.ownership_masks(), &[0]);
        assert_eq!(call.output_extent_bits(), 0);
        assert_eq!(call.cursor_pos(), BitPos(0));
        assert_eq!(call.budget().usage().get(Dimension::EvaluationSteps), 4);
        assert_eq!(call.budget().usage().get(Dimension::OutputOctetsWritten), 0);
        assert_eq!(
            call.budget()
                .usage()
                .get(Dimension::CumulativeAllocatedBytes),
            4_096 + 128 + 128 + 128
        );
        assert_eq!(call.budget().live().get(Dimension::PeakLiveBytes), 4_224);
        assert_eq!(
            call.budget().high_water().get(Dimension::PeakLiveBytes),
            4_096 + 128 + 128 + 128
        );
        assert_eq!(call.frozen_error(), Some(&error));
        assert_eq!(call.commit(), Err(error));
        assert_eq!(call.published_output(), None);
    });
}
