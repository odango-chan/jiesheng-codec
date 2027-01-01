//! Isolated accounting tests. Explicit demands here exercise only the budget
//! arithmetic and never stand for a scheduled codec event.
use jiesheng_core::budget::{Budget, BudgetFailure, Demand, Dimension, Limits};

fn demand(dimension: Dimension, amount: u64) -> Demand {
    Demand::ZERO.add(dimension, amount).unwrap()
}

fn budget_with(dimension: Dimension, limit: u64) -> Budget {
    Budget::new(Limits::ZERO.with(dimension, limit))
}

#[test]
fn refusal_order_and_ledger_names_are_frozen() {
    let expected = [
        "descriptor_bytes_scanned",
        "input_octets_consumed",
        "output_octets_written",
        "max_nesting_depth",
        "repeat_instances",
        "evaluation_steps",
        "cumulative_allocated_bytes",
        "peak_live_bytes",
    ];
    assert_eq!(Dimension::ALL.map(|d| d.name()), expected);
    assert_eq!(Dimension::ALL.map(|d| d.index()), [0, 1, 2, 3, 4, 5, 6, 7]);
    assert_eq!(
        Dimension::ALL.map(|d| d.is_peak()),
        [false, false, false, true, false, false, false, true]
    );
}

#[test]
fn zero_demand_is_admitted_at_every_limit_and_changes_nothing() {
    let mut budget = Budget::new(Limits::ZERO);
    let before = budget;
    let reservation = budget.precharge(Demand::ZERO).unwrap();
    assert_eq!(reservation.demand(), Demand::ZERO);
    assert_eq!(budget, before);
    budget.settle(reservation, Demand::ZERO).unwrap();
    assert_eq!(budget, before);

    for dimension in Dimension::ALL {
        let mut budget = Budget::new(Limits::ZERO);
        let before = budget;
        let reservation = budget.precharge(Demand::ZERO).unwrap();
        budget.release(reservation).unwrap();
        assert_eq!(budget, before);
        budget.release_live(Demand::ZERO).unwrap();
        assert_eq!(budget, before);
        assert_eq!(budget.limits().get(dimension), 0);
    }
}

#[test]
fn single_dimension_demand_hits_exact_one_short_and_zero() {
    for dimension in Dimension::ALL {
        for need in [0u64, 1, 2, 3, 5, 8, 13] {
            let mut exact = budget_with(dimension, need);
            let reservation = exact.precharge(demand(dimension, need)).unwrap();
            assert_eq!(exact.holds().get(dimension), need);
            exact.settle(reservation, demand(dimension, need)).unwrap();
            assert_eq!(exact.holds().get(dimension), 0);
            if dimension.is_peak() {
                assert_eq!(exact.live().get(dimension), need);
                assert_eq!(exact.high_water().get(dimension), need);
                assert_eq!(exact.usage().get(dimension), 0);
            } else {
                assert_eq!(exact.usage().get(dimension), need);
                assert_eq!(exact.live().get(dimension), 0);
                assert_eq!(exact.high_water().get(dimension), 0);
            }

            if need > 0 {
                let mut short = budget_with(dimension, need - 1);
                let before = short;
                assert_eq!(
                    short.precharge(demand(dimension, need)),
                    Err(BudgetFailure::Exhausted(dimension))
                );
                assert_eq!(short, before, "denial must change no component");
            }

            let mut zero = budget_with(dimension, need);
            let reservation = zero.precharge(demand(dimension, 0)).unwrap();
            zero.settle(reservation, demand(dimension, 0)).unwrap();
            assert_eq!(zero, budget_with(dimension, need));
        }
    }
}

#[test]
fn every_affordable_prefix_pays_and_the_first_unaffordable_event_stops() {
    for dimension in Dimension::ALL {
        for limit in 0u64..=13 {
            let mut budget = budget_with(dimension, limit);
            let mut spent = 0u64;
            for increment in [0u64, 1, 0, 2, 3, 5, 1, 0, 4] {
                let expected = spent + increment <= limit;
                let before = budget;
                match budget.precharge(demand(dimension, increment)) {
                    Ok(reservation) => {
                        assert!(expected, "{dimension:?} limit {limit} spent {spent}");
                        budget
                            .settle(reservation, demand(dimension, increment))
                            .unwrap();
                        spent += increment;
                        if budget_prepaid(dimension) {
                            assert_eq!(budget.usage().get(dimension), spent);
                        } else {
                            assert_eq!(budget.live().get(dimension), spent);
                            assert_eq!(budget.high_water().get(dimension), spent);
                        }
                        assert_eq!(budget.holds().get(dimension), 0);
                    }
                    Err(error) => {
                        assert!(!expected, "{dimension:?} limit {limit} spent {spent}");
                        assert_eq!(error, BudgetFailure::Exhausted(dimension));
                        assert_eq!(budget, before, "refusal must not partially charge");
                        assert_eq!(budget.holds().get(dimension), 0);
                        if budget_prepaid(dimension) {
                            assert_eq!(budget.usage().get(dimension), spent);
                        } else {
                            assert_eq!(budget.live().get(dimension), spent);
                        }
                        break;
                    }
                }
            }
        }
    }
}

fn budget_prepaid(dimension: Dimension) -> bool {
    !dimension.is_peak()
}

#[test]
fn exhaustive_single_dimension_state_matches_the_charge_contract() {
    for dimension in Dimension::ALL {
        for limit in 0u64..=4 {
            for base in 0u64..=limit {
                for held in 0u64..=limit - base {
                    for delta in 0u64..=6 {
                        let mut budget = budget_with(dimension, limit);
                        let base_demand = demand(dimension, base);
                        let held_demand = demand(dimension, held);
                        let delta_demand = demand(dimension, delta);

                        // Build the state without mutating a failing case.
                        let reservation = budget.precharge(base_demand).unwrap();
                        budget.settle(reservation, base_demand).unwrap();
                        let held_reservation = budget.precharge(held_demand).unwrap();

                        let before = budget;
                        let affordable = u128::from(base) + u128::from(held) + u128::from(delta)
                            <= u128::from(limit);
                        match budget.precharge(delta_demand) {
                            Ok(reservation) => {
                                assert!(
                                    affordable,
                                    "{dimension:?} limit {limit} base {base} held {held} delta {delta}"
                                );
                                assert_eq!(budget.holds().get(dimension), held + delta);
                                budget.settle(reservation, delta_demand).unwrap();
                                budget_after_settle(&budget, dimension, base + delta);
                            }
                            Err(error) => {
                                assert!(
                                    !affordable,
                                    "{dimension:?} limit {limit} base {base} held {held} delta {delta}"
                                );
                                assert_eq!(error, BudgetFailure::Exhausted(dimension));
                                assert_eq!(budget, before);
                            }
                        }
                        budget.release(held_reservation).unwrap();
                        assert_eq!(budget.holds().get(dimension), 0);
                    }
                }
            }
        }
    }
}

fn budget_after_settle(budget: &Budget, dimension: Dimension, expected: u64) {
    if dimension.is_peak() {
        assert_eq!(budget.live().get(dimension), expected);
        assert_eq!(budget.high_water().get(dimension), expected);
        assert_eq!(budget.usage().get(dimension), 0);
    } else {
        assert_eq!(budget.usage().get(dimension), expected);
        assert_eq!(budget.live().get(dimension), 0);
        assert_eq!(budget.high_water().get(dimension), 0);
    }
}

#[test]
fn simultaneous_deficits_choose_the_first_dimension_and_change_nothing() {
    let generous = Limits::ZERO
        .with(Dimension::DescriptorBytesScanned, u64::MAX)
        .with(Dimension::InputOctetsConsumed, u64::MAX)
        .with(Dimension::OutputOctetsWritten, u64::MAX)
        .with(Dimension::MaxNestingDepth, u64::MAX)
        .with(Dimension::RepeatInstances, u64::MAX)
        .with(Dimension::EvaluationSteps, u64::MAX)
        .with(Dimension::CumulativeAllocatedBytes, u64::MAX)
        .with(Dimension::PeakLiveBytes, u64::MAX);

    for first in 0..Dimension::ALL.len() {
        for second in first + 1..Dimension::ALL.len() {
            let a = Dimension::ALL[first];
            let b = Dimension::ALL[second];
            let mut budget = Budget::new(generous.with(a, 0).with(b, 0));
            let before = budget;
            let need = demand(a, 1).add(b, 1).unwrap();
            assert_eq!(
                budget.precharge(need),
                Err(BudgetFailure::Exhausted(a)),
                "pair {a:?} and {b:?}"
            );
            assert_eq!(budget, before);
        }
    }

    let mut budget = Budget::new(Limits::ZERO);
    let before = budget;
    let need = Dimension::ALL
        .into_iter()
        .fold(Demand::ZERO, |acc, dimension| {
            acc.add(dimension, 1).unwrap()
        });
    assert_eq!(
        budget.precharge(need),
        Err(BudgetFailure::Exhausted(Dimension::DescriptorBytesScanned))
    );
    assert_eq!(budget, before);
}

#[test]
fn u64_extremes_are_checked_without_wrapping() {
    let steps = Dimension::EvaluationSteps;
    let bytes = Dimension::PeakLiveBytes;

    assert_eq!(
        Demand::ZERO.add(steps, u64::MAX).unwrap().add(steps, 1),
        Err(steps)
    );
    assert_eq!(
        Demand::ZERO
            .add(steps, u64::MAX)
            .unwrap()
            .combine(Demand::ZERO.add(steps, 1).unwrap()),
        Err(steps)
    );
    for dimension in Dimension::ALL {
        let big = Demand::ZERO.add(dimension, u64::MAX).unwrap();
        let one = Demand::ZERO.add(dimension, 1).unwrap();
        assert_eq!(big.combine(one), Err(dimension));
    }

    // Cumulative usage at the largest representable value.
    let mut cumulative = budget_with(steps, u64::MAX);
    let reservation = cumulative.precharge(demand(steps, u64::MAX - 1)).unwrap();
    cumulative
        .settle(reservation, demand(steps, u64::MAX - 1))
        .unwrap();
    let reservation = cumulative.precharge(demand(steps, 1)).unwrap();
    cumulative.settle(reservation, demand(steps, 1)).unwrap();
    assert_eq!(cumulative.usage().get(steps), u64::MAX);
    let before = cumulative;
    assert_eq!(
        cumulative.precharge(demand(steps, 1)),
        Err(BudgetFailure::Exhausted(steps))
    );
    assert_eq!(cumulative, before);
    let reservation = cumulative.precharge(demand(steps, 0)).unwrap();
    cumulative.settle(reservation, demand(steps, 0)).unwrap();
    assert_eq!(cumulative.usage().get(steps), u64::MAX);

    // Peak occupancy at the largest representable value, then release.
    let mut peak = budget_with(bytes, u64::MAX);
    let reservation = peak.precharge(demand(bytes, u64::MAX - 1)).unwrap();
    peak.settle(reservation, demand(bytes, u64::MAX - 1))
        .unwrap();
    let reservation = peak.precharge(demand(bytes, 1)).unwrap();
    peak.settle(reservation, demand(bytes, 1)).unwrap();
    assert_eq!(peak.live().get(bytes), u64::MAX);
    assert_eq!(peak.high_water().get(bytes), u64::MAX);
    let before = peak;
    assert_eq!(
        peak.precharge(demand(bytes, 1)),
        Err(BudgetFailure::Exhausted(bytes))
    );
    assert_eq!(peak, before);
    peak.release_live(demand(bytes, u64::MAX)).unwrap();
    assert_eq!(peak.live().get(bytes), 0);
    assert_eq!(peak.high_water().get(bytes), u64::MAX);
    let reservation = peak.precharge(demand(bytes, 1)).unwrap();
    peak.settle(reservation, demand(bytes, 1)).unwrap();
    assert_eq!(peak.live().get(bytes), 1);
    assert_eq!(peak.high_water().get(bytes), u64::MAX);

    // A full hold at the largest value leaves no room and releases cleanly.
    let mut held = budget_with(steps, u64::MAX);
    let hold = held.precharge(demand(steps, u64::MAX)).unwrap();
    let before = held;
    assert_eq!(
        held.precharge(demand(steps, 1)),
        Err(BudgetFailure::Exhausted(steps))
    );
    assert_eq!(held, before);
    held.release(hold).unwrap();
    let reservation = held.precharge(demand(steps, 1)).unwrap();
    held.settle(reservation, demand(steps, 1)).unwrap();
    assert_eq!(held.usage().get(steps), 1);
}

#[test]
fn holds_usage_live_and_high_water_stay_distinct() {
    let steps = Dimension::EvaluationSteps;
    let mut budget = budget_with(steps, 5);

    let hold = budget.precharge(demand(steps, 4)).unwrap();
    assert_eq!(budget.usage().get(steps), 0);
    assert_eq!(budget.holds().get(steps), 4);
    let before = budget;
    assert_eq!(
        budget.precharge(demand(steps, 2)),
        Err(BudgetFailure::Exhausted(steps))
    );
    assert_eq!(budget, before, "first success then denial keeps the hole");
    budget.release(hold).unwrap();
    assert_eq!(budget.holds().get(steps), 0);

    let reservation = budget.precharge(demand(steps, 5)).unwrap();
    budget.settle(reservation, demand(steps, 3)).unwrap();
    assert_eq!(budget.usage().get(steps), 3);
    assert_eq!(budget.holds().get(steps), 0);
    let reservation = budget.precharge(demand(steps, 2)).unwrap();
    budget.settle(reservation, demand(steps, 2)).unwrap();
    assert_eq!(budget.usage().get(steps), 5);
    let before = budget;
    assert_eq!(
        budget.precharge(demand(steps, 1)),
        Err(BudgetFailure::Exhausted(steps))
    );
    assert_eq!(budget, before);
    assert_eq!(budget.usage().get(steps), 5);
    assert_eq!(budget.live().get(steps), 0);
    assert_eq!(budget.high_water().get(steps), 0);

    let bytes = Dimension::PeakLiveBytes;
    let mut peak = budget_with(bytes, 3);
    let reservation = peak.precharge(demand(bytes, 3)).unwrap();
    peak.settle(reservation, demand(bytes, 1)).unwrap();
    assert_eq!(peak.live().get(bytes), 1);
    assert_eq!(peak.high_water().get(bytes), 1);
    assert_eq!(peak.holds().get(bytes), 0);
    assert_eq!(peak.usage().get(bytes), 0);

    let hold = peak.precharge(demand(bytes, 2)).unwrap();
    assert_eq!(peak.holds().get(bytes), 2);
    let before = peak;
    assert_eq!(
        peak.precharge(demand(bytes, 1)),
        Err(BudgetFailure::Exhausted(bytes))
    );
    assert_eq!(peak, before);
    peak.settle(hold, demand(bytes, 2)).unwrap();
    assert_eq!(peak.live().get(bytes), 3);
    assert_eq!(peak.high_water().get(bytes), 3);

    peak.release_live(demand(bytes, 2)).unwrap();
    assert_eq!(peak.live().get(bytes), 1);
    assert_eq!(peak.high_water().get(bytes), 3);
    let hold = peak.precharge(demand(bytes, 2)).unwrap();
    peak.settle(hold, demand(bytes, 2)).unwrap();
    assert_eq!(peak.live().get(bytes), 3);
    peak.release_live(demand(bytes, 3)).unwrap();
    assert_eq!(peak.live().get(bytes), 0);
    assert_eq!(peak.high_water().get(bytes), 3);
    let hold = peak.precharge(demand(bytes, 3)).unwrap();
    peak.settle(hold, demand(bytes, 3)).unwrap();
    assert_eq!(peak.live().get(bytes), 3);
    assert_eq!(peak.usage().get(bytes), 0);
}

#[test]
fn first_success_then_denial_keeps_the_paid_prefix() {
    let steps = Dimension::EvaluationSteps;
    let mut budget = budget_with(steps, 1);
    let reservation = budget.precharge(demand(steps, 1)).unwrap();
    budget.settle(reservation, demand(steps, 1)).unwrap();
    let before = budget;
    assert_eq!(
        budget.precharge(demand(steps, 2)),
        Err(BudgetFailure::Exhausted(steps))
    );
    assert_eq!(budget, before);
    assert_eq!(budget.usage().get(steps), 1);
    assert_eq!(budget.holds().get(steps), 0);
}

#[test]
fn invariant_violations_are_not_budget_denials() {
    let steps = Dimension::EvaluationSteps;
    let bytes = Dimension::PeakLiveBytes;

    let mut budget = budget_with(steps, 5);
    let reservation = budget.precharge(demand(steps, 1)).unwrap();
    let before = budget;
    assert_eq!(
        budget.settle(reservation, demand(steps, 2)),
        Err(BudgetFailure::Invariant(steps))
    );
    assert_eq!(budget, before);
    assert_eq!(budget.usage().get(steps), 0);
    assert_eq!(budget.holds().get(steps), 1);

    let mut peak = budget_with(bytes, 5);
    let reservation = peak.precharge(demand(bytes, 4)).unwrap();
    let before = peak;
    assert_eq!(
        peak.settle(reservation, demand(bytes, 5)),
        Err(BudgetFailure::Invariant(bytes))
    );
    assert_eq!(peak, before);
    assert_eq!(peak.live().get(bytes), 0);
    assert_eq!(peak.high_water().get(bytes), 0);
    assert_eq!(peak.holds().get(bytes), 4);

    let mut live = budget_with(bytes, 5);
    let reservation = live.precharge(demand(bytes, 4)).unwrap();
    live.settle(reservation, demand(bytes, 4)).unwrap();
    let before = live;
    assert_eq!(
        live.release_live(demand(bytes, 5)),
        Err(BudgetFailure::Invariant(bytes))
    );
    assert_eq!(live, before);
    assert_eq!(
        live.release_live(demand(steps, 1)),
        Err(BudgetFailure::Invariant(steps))
    );
    assert_eq!(live, before);
    assert_eq!(live.live().get(bytes), 4);
    assert_eq!(live.high_water().get(bytes), 4);
    assert!(!BudgetFailure::Invariant(bytes).is_exhausted());
    assert!(BudgetFailure::Exhausted(bytes).is_exhausted());
    assert_eq!(BudgetFailure::Exhausted(bytes).dimension(), bytes);
    assert_eq!(BudgetFailure::Invariant(bytes).dimension(), bytes);
}

#[test]
fn delegate_child_peak_adds_to_parent_live_without_double_counting() {
    let dimension = Dimension::PeakLiveBytes;
    let mut budget = budget_with(dimension, 6);
    let parent = demand(dimension, 4);
    let parent_reservation = budget.precharge(parent).unwrap();
    budget.settle(parent_reservation, parent).unwrap();
    assert_eq!(budget.live().get(dimension), 4);
    assert_eq!(budget.high_water().get(dimension), 4);

    let child = demand(dimension, 2);
    let child_reservation = budget.precharge(child).unwrap();
    budget.settle(child_reservation, child).unwrap();
    assert_eq!(budget.live().get(dimension), 6);
    assert_eq!(budget.high_water().get(dimension), 6);
    budget.release_live(child).unwrap();
    assert_eq!(budget.live().get(dimension), 4);
    assert_eq!(budget.high_water().get(dimension), 6);
}
